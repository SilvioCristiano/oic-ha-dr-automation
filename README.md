# OIC Gen3 — HA, Resiliência e Disaster Recovery

Solução de automação para Oracle Integration Cloud Gen3 em duas regiões OCI, com Terraform como mecanismo declarativo principal, conectividade privada, observabilidade, endpoint único e runbooks de DR. Os diagramas estão em [`diagrams/`](diagrams/) e os scripts operacionais em [`scripts/`](scripts/).

## Valor para o negócio

- **Continuidade e SLA:** recuperação orientada por runbook reduz indisponibilidade e risco de perda de receita.
- **Menor RTO/RPO operacional:** DNS de TTL baixo, região standby e validações repetíveis aceleram o corte controlado.
- **Menor risco:** infraestrutura reproduzível e trilha de mudanças diminuem ações manuais e erros humanos.
- **Segurança e confiança:** acessos internos priorizam Private Endpoint e certificados/segredos ficam no Vault.
- **Escalabilidade:** o mesmo padrão atende dev, test e prod e prepara o caminho para CI/CD.

## Valor técnico

- OIC Gen3 multi-região, com modelos separados para Oracle-managed DR e customer-managed DR.
- Endpoint customer-managed único de runtime, publicado por CNAME em OCI DNS com TTL de 60 segundos.
- Private Endpoint para saída OIC a recursos privados; Connectivity Agents apenas para alvos sem caminho privado.
- Terraform para estado declarativo, OCI CLI/REST para ações operacionais e Monitoring/Logging/Events/Notifications para observabilidade.

## OIC Gen3 — Alta Disponibilidade, Resiliência e DR

![Arquitetura High Level OIC Gen3 HA, Resiliência e DR](docs/images/oic-gen3-ha-dr-high-level.png)

## Arquitetura Técnica — OIC Gen3 HA/DR

![Arquitetura Técnica OIC Gen3 HA/DR](docs/images/oic-gen3-ha-dr-technical.png)

## Modelos de DR: decisão obrigatória

| Tema | Oracle-managed DR | Customer-managed DR |
|---|---|---|
| Instâncias | Par de DR suportado pelo serviço | Duas instâncias independentes em regiões distintas e com capacidade equivalente |
| Endpoint | Validar a modalidade suportada pelo serviço | Endpoint customer-managed comum, de runtime, atrás de Load Balancer ou API Gateway |
| Sincronização | Conforme capacidade do serviço | CI/CD/API contínuo para metadados e parâmetros agendados |
| Failover | Ação de promoção suportada pelo serviço | Preparação manual do secundário, ativação de integrações e alteração DNS |
| Design time | URL regional/original | URL regional/original; custom endpoint não se aplica |

Não misture os dois runbooks. Em customer-managed DR, histórico de mensagens não é replicado; exporte-o para OCI Logging/Object Storage, data lake ou warehouse.

## Estrutura

```text
terraform/
  modules/       # módulos OCI reutilizáveis
  envs/          # roots por ambiente
scripts/
  cli/           # validação e mudança controlada de DNS
  rest/          # fallback REST com request signing OCI
diagrams/        # Mermaid e Draw.io XML
outputs/         # outputs esperados
```

## Pre-requisitos

1. Tenancy OCI, compartment dedicado e regiões habilitadas.
2. Terraform 1.6+ e OCI CLI instalados; autenticação OCI válida.
3. Edição/shape e pareamento regional elegíveis para Oracle-managed DR, quando esse for o modelo escolhido.
4. Para customer-managed DR, duas instâncias com ao menos um message pack e capacidade equivalente à carga esperada.
5. Domínio delegado a OCI DNS (ou DNS corporativo), certificado TLS armazenado no Vault e, em customer-managed DR, Load Balancer ou API Gateway de front-end.
6. CIDRs, subnets, NSGs e conectividade privada aprovados. Configure Private Endpoints equivalentes em ambas as regiões antes de um failover.
7. Backend Terraform remoto, locking, repositório Git e processo de mudança. Não use state local em produção.

## Configuração rápida

Para provisionar e executar a configuração pós-provisionamento por um único ponto de entrada:

```bash
cd project
cp terraform/envs/prod/terraform.tfvars.example terraform/envs/prod/terraform.tfvars
# Edite terraform.tfvars e crie o arquivo local oic-automation.env a partir das variáveis abaixo.
bash scripts/provision-all.sh --auto-approve --sync
```

O orquestrador executa `init`, `validate`, `plan`, `apply`, aguarda as instâncias OIC, valida a rede privada e sincroniza metadados/parâmetros quando as URLs e o token OIC forem fornecidos. O arquivo `oic-automation.env` é local e não deve ser versionado.

Ao final de cada componente, o console apresenta `✅` em verde e pergunta `Confirma continuar para a próxima etapa? [Y/N]`. Responder `N` encerra o workflow de forma segura, sem executar a etapa seguinte.

Exemplo mínimo de `oic-automation.env` para a sincronização inicial:

```bash
OIC_EXPORT_URL=https://primary.example/api/export
OIC_IMPORT_URL=https://secondary.example/api/import
PRIMARY_SCHEDULE_URL=https://primary.example/api/schedules
SECONDARY_SCHEDULE_URL=https://secondary.example/api/schedules
OIC_ACCESS_TOKEN=obtenha-do-cofre-ou-pipeline
```

Para somente provisionar a base OCI, omita `--sync`. Em Oracle-managed DR, a instância standby e o Private Endpoint correspondente ainda exigem validação no Console antes do corte: isso evita que o script declare pronto um recurso que o provider não configura por API.

### Ativação do workflow agendado de sincronização

O workflow `.github/workflows/oic-dr-sync.yml` é **desativado por padrão para execuções agendadas**, evitando alertas de falha enquanto a integração ainda não foi configurada. Antes de ativá-lo, cadastre em **GitHub > Settings > Secrets and variables > Actions** os secrets `OIC_EXPORT_URL`, `OIC_IMPORT_URL` e `OIC_ACCESS_TOKEN`.

Após validar uma execução manual com `confirm_sync` marcado, crie a variável de repositório `OIC_DR_SYNC_ENABLED` com o valor `true`. A partir daí, a sincronização será executada a cada 30 minutos. Para pausar o agendamento sem remover secrets, altere a variável para `false` ou remova-a.

```bash
cd terraform/envs/prod
cp terraform.tfvars.example terraform.tfvars
# Edite apenas valores não secretos.
terraform init
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

Após o apply, valide CNAME, certificado, endpoint de front-end (customer-managed), Private Endpoints nas duas regiões, alarmes e conectividade a cada dependência privada.

## Executando no VS Code

1. Abra o diretório `project/` em **File > Open Folder**.
2. Instale a extensão **HashiCorp Terraform** e mantenha Terraform/OCI CLI disponíveis no `PATH` do terminal integrado.
3. Abra o terminal integrado em `terraform/envs/prod` e execute a sequência de Configuração rápida.
4. Execute os scripts em `scripts/cli` ou `scripts/rest` com `bash` e variáveis de ambiente definidas no terminal.
5. Não armazene secrets em configurações de execução, histórico ou `.tfvars` versionado; use pipeline seguro e OCI Vault.

## Variáveis de configuração

| Variável | Finalidade | Observação |
|---|---|---|
| `primary_region` / `secondary_region` | Regiões DR | Ex.: São Paulo/Ashburn |
| `compartment_ocid` | Escopo OCI | Compartment dedicado |
| `dns_zone_name` / `custom_hostname` | Zona e endpoint único | Ex.: `example.com` / `oic.example.com` |
| `primary_cidr` / `secondary_cidr` | VCNs regionais | Nunca se sobrepõem |
| `certificate_secret_ocid` | Certificado Vault | Sensível; injete pelo pipeline |
| `oic_display_name` / `oic_message_packs` | Capacidade OIC | Igualar capacidade em customer-managed DR |
| `oic_allowed_cidrs` | Allowlist | Mínimo necessário; nunca `0.0.0.0/0` |
| `notification_email` | Alertas | Confirmar inscrição no topic |

Variáveis de failover: `PRIMARY_OIC_OCID`, `SECONDARY_OIC_OCID`, `DNS_ZONE`, `CUSTOM_HOSTNAME` e `SECONDARY_CNAME`.

## Módulos Terraform

| Módulo | Responsabilidade | Atenção |
|---|---|---|
| `network` | VCN, subnet privada, route table e NSG | Completar regras e rotas aprovadas; subnet bloqueia IP público. |
| `dns` | Zona OCI e RRSet CNAME TTL 60 | Altere somente via mudança aprovada. |
| `vault` | Vault e chave para certificados | Secret é administrado separadamente e passado por OCID. |
| `object-storage` | Bucket versionado e privado | Definir lifecycle/retenção/replicação corporativos. |
| `notifications` | Topic e e-mail | Adicionar PagerDuty/Slack/webhook conforme padrão. |
| `monitoring` | Alarme-base OIC | Confirmar namespace, métrica e dimensões reais. |
| `iam` | Dynamic group e policy inicial | Reduzir permissões ao principal e escopo reais. |
| `oic` | OIC Gen3, DR, allowlist e custom endpoint | Validar versão do provider, certificado e elegibilidade. |
| `dr` | Inputs para runbook | Não promove automaticamente: DR não é alteração de state. |

## Testes pelo Console

1. Em **Oracle Integration**, confirme estado, URL regional, endpoint customer-managed e papel da instância.
2. Em ambas as regiões, valide Private Endpoint e uma conexão privada de teste a cada dependência crítica.
3. Em **DNS Management**, confirme RRSet, TTL e resolução com `dig`.
4. Em **Monitoring**, force alarme seguro em test e confirme Notifications, Events e Logging.
5. Em test, realize failover completo: pré-requisitos, promoção/preparação, CNAME, smoke tests e failback planejado.

## Práticas implementadas

- Terraform como fonte declarativa, módulos pequenos e inputs explícitos.
- Sem OCIDs, URLs ou segredos reais no código.
- CNAME TTL baixo e endpoint comum de runtime; design time usa URL regional.
- Private Endpoint por padrão; agentes dedicados por região apenas quando inevitáveis.
- Bucket privado e versionado; certificados referenciados pelo Vault.
- Sincronização contínua de metadados/parâmetros em customer-managed DR; flows agendados e polling ativos somente na região corrente.
- Separação entre provisionamento e promoção/failover, protegida por runbook e aprovação.

## Observabilidade

Fluxo padrão: **Monitoring → Alarm → Notifications → e-mail/PagerDuty/Slack**, correlacionado com Logging e Events. Modele alarmes para disponibilidade, conexão, falhas de integração, latência, autenticação, expiração de certificado, Private Endpoint e sincronização regional.

O alarme do módulo é base: confirme na tenancy os nomes reais de métricas/dimensões antes de produção. Defina janela, severidade, supressão, destino e URL do runbook para cada sinal. Exporte logs/histórico para Object Storage conforme a política de retenção.

Para `oic_alarm_queries`, forneça somente queries confirmadas no Console. O projeto agora cria um log group e um alarme por entrada do mapa; não inventa métricas para sinais que a tenancy não expõe.

## Failover e failback

1. Declare o incidente, congele mudanças e registre estado/OCIDs. Não corte por um único alarme.
2. Confirme standby, Private Endpoints, front-end do endpoint e dependências privadas.
3. **Customer-managed:** pare o primário, sincronize snapshot/metadados e parâmetros agendados no secundário e ative as integrações necessárias. **Oracle-managed:** use exclusivamente a promoção suportada pelo serviço/Console.
4. Desative flows agendados/polling na instância antiga para evitar execução concorrente e duplicidades.
5. Atualize o CNAME, valide DNS, autenticação, integrações críticas, polling e transações assíncronas.
6. Trate backlog, registre RTO/RPO e mantenha a antiga região inativa até o failback aprovado.
7. Para failback, sincronize novamente, valide o destino, inverta DNS em janela aprovada e troque o papel operacional.

Exemplo de troca DNS controlada:

```bash
export PRIMARY_OIC_OCID='ocid-da-instancia-primaria'
export SECONDARY_OIC_OCID='ocid-da-instancia-standby'
export DNS_ZONE='example.com'
export CUSTOM_HOSTNAME='oic.example.com'
export SECONDARY_CNAME='alias-do-endpoint-secundario'
bash ../../../scripts/cli/failover.sh
```

O script muda apenas DNS e confirma resolução; a promoção deve ser executada pela ação Oracle compatível com o modelo de DR.

Use `scripts/cli/failback.sh` com `PRIMARY_CNAME` para o retorno aprovado. Antes de qualquer corte, `scripts/cli/validate-private-endpoints.sh` confere a condição de rede e orienta a verificação obrigatória dos Private Endpoints nas duas instâncias OIC.

## Sincronização CI/CD

Para customer-managed DR, o workflow `.github/workflows/oic-dr-sync.yml` executa a cada 30 minutos e pode ser disparado manualmente. Ele exige `OIC_EXPORT_URL`, `OIC_IMPORT_URL` e `OIC_ACCESS_TOKEN` como GitHub Secrets. O endpoint exato de exportação/importação deve ser preenchido com a API aprovada da versão OIC em uso.

`scripts/oic/sync-scheduled-parameters.sh` aplica parâmetros agendados da região ativa na standby. Execute-o em pipeline protegido e revise valores após o failover para evitar reprocessamento.

## Troubleshooting

| Sintoma | Verificação | Ação segura |
|---|---|---|
| `terraform validate` falha | Provider, versão, credenciais | Execute `terraform init -upgrade`; não altere state manualmente. |
| CNAME não resolve | Delegação, FQDN e TTL | Confira RRSet no Console e use `dig +short`. |
| Endpoint falha | Secret, TLS e hostname | Revise cadeia no Vault; não exponha certificado em logs. |
| Integração privada falha | Private Endpoint, NSG, rota, DNS | Compare regiões e teste dependência por dependência. |
| Standby não pronto | Capacidade, endpoints, metadados e parâmetros | Não corte; sincronize e teste primeiro. |
| Duplicidade após retorno | Polling, agendamentos e backlog | Desative no primário antigo e trate backlog. |
| Alarme não dispara | Namespace/dimensões/compartment | Consulte métricas no Console e ajuste query. |

## Segurança

- IAM least privilege por principal e compartment; revise a policy de exemplo com Segurança.
- Vault para certificados, chaves e tokens; nunca Git, `.tfvars` versionado ou logs.
- Private Endpoint para tráfego interno; não use regras públicas amplas como atalho.
- Agentes somente para destinos sem rota privada, um agente dedicado por instância/região em DR.
- State remoto criptografado, com acesso mínimo, locking e retenção. Audite OCI e alterações DNS.

## Comandos úteis

```bash
# Terraform
terraform fmt -recursive ../../
terraform validate
terraform plan -out=tfplan
terraform output

# Estado OIC
export OIC_OCID='ocid-da-instancia'
bash ../../../scripts/cli/validate-state.sh

# DNS
dig +short oic.example.com
oci dns record rrset get --zone-name-or-id example.com --domain oic.example.com --rtype CNAME

# REST assinado por OCI CLI
export INTEGRATION_API_URL='https://integration.<regiao>.oraclecloud.com/20190131'
bash ../../../scripts/rest/integration-instance-get.sh
```

## Limites operacionais

Não automatize promoção de DR a partir de alarme sem validação humana: pode ampliar o incidente. Em customer-managed DR, alteração DNS, front-end, sincronização de metadados/parâmetros e preparação do secundário são responsabilidades explícitas da operação/CI-CD. Registre evidências em cada exercício de DR.

## Referências

- [DR para Integrações — Oracle](https://docs.oracle.com/en/cloud/paas/application-integration/disaster-recovery/disaster-recovery-integrations.html)
- [Provider Terraform OCI — Integration Instance](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/integration_integration_instance)
- [Provider Terraform OCI — DNS RRSet](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/dns_rrset.html)
