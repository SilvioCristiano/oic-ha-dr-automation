#!/usr/bin/env bash
# Provisions the OCI foundation and performs the post-provisioning OIC checks
# from one entry point. Secrets must be supplied via a local environment file
# or the CI/CD secret store; never commit them to terraform.tfvars.
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
TF_DIR="$ROOT_DIR/terraform/envs/prod"
TFVARS_FILE="$TF_DIR/terraform.tfvars"
ENV_FILE="${OIC_AUTOMATION_ENV_FILE:-$ROOT_DIR/oic-automation.env}"
AUTO_APPROVE=false
RUN_INITIAL_SYNC="${RUN_INITIAL_SYNC:-false}"
SKIP_PRIVATE_ENDPOINT_CHECK="${SKIP_PRIVATE_ENDPOINT_CHECK:-false}"

green='\033[0;32m'
blue='\033[0;34m'
yellow='\033[0;33m'
reset='\033[0m'

start_component() {
  printf "${blue}▶ Iniciando: %s${reset}\n" "$1"
}

complete_component() {
  printf "${green}✅ Concluído: %s${reset}\n" "$1"
}

stop_workflow() {
  printf "${yellow}⏸ Execução interrompida pelo operador. Nenhuma etapa posterior será executada.${reset}\n"
  exit 0
}

confirm_continue() {
  local component="$1" answer
  while true; do
    read -r -p "✅ ${component} concluído. Confirma continuar para a próxima etapa? [Y/N]: " answer
    case "$answer" in
      Y|y|S|s|SIM|sim|YES|yes) return 0 ;;
      N|n|NAO|não|nao|NO|no) stop_workflow ;;
      *) echo "Resposta inválida. Digite Y para continuar ou N para encerrar." ;;
    esac
  done
}

verify_terraform_component() {
  local label="$1"; shift
  local state="$(terraform -chdir="$TF_DIR" state list)" prefix
  for prefix in "$@"; do
    if [[ "$state" == *"$prefix"* ]]; then
      complete_component "$label"
      confirm_continue "$label"
      return 0
    fi
  done
  echo "Componente não localizado no state Terraform: $label" >&2
  exit 1
}

usage() {
  cat <<'EOF'
Usage: bash scripts/provision-all.sh [options]

Options:
  --tfvars <path>       Terraform variables file (default: terraform/envs/prod/terraform.tfvars)
  --env-file <path>     Local non-versioned file with OIC API variables
  --auto-approve        Apply Terraform without an interactive prompt
  --sync                Run initial metadata and scheduled-parameter synchronization
  --skip-private-check  Skip the OCI CLI network validation (not recommended)
  -h, --help            Show this help

The script executes: Terraform init/validate/plan/apply → waits for OIC →
validates private-network prerequisites → optionally syncs metadata and
scheduled parameters to the standby instance.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --tfvars) TFVARS_FILE="$2"; shift 2 ;;
    --env-file) ENV_FILE="$2"; shift 2 ;;
    --auto-approve) AUTO_APPROVE=true; shift ;;
    --sync) RUN_INITIAL_SYNC=true; shift ;;
    --skip-private-check) SKIP_PRIVATE_ENDPOINT_CHECK=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

require_command() { command -v "$1" >/dev/null 2>&1 || { echo "Required command not found: $1" >&2; exit 1; }; }
for cmd in terraform oci jq; do require_command "$cmd"; done
[[ -f "$TFVARS_FILE" ]] || { echo "Terraform variables file not found: $TFVARS_FILE" >&2; exit 1; }

if [[ -f "$ENV_FILE" ]]; then
  # The file is intentionally local and must contain only KEY=value assignments.
  set -a
  # shellcheck disable=SC1090
  source "$ENV_FILE"
  set +a
fi

start_component "Inicialização do Terraform"
terraform -chdir="$TF_DIR" init
complete_component "Inicialização do Terraform"
confirm_continue "Inicialização do Terraform"

start_component "Validação da configuração Terraform"
terraform -chdir="$TF_DIR" validate
complete_component "Validação da configuração Terraform"
confirm_continue "Validação da configuração Terraform"

PLAN_FILE=$(mktemp "${TMPDIR:-/tmp}/oic-ha-dr.XXXXXX.tfplan")
trap 'rm -f "$PLAN_FILE"' EXIT
start_component "Plano de provisionamento OCI"
terraform -chdir="$TF_DIR" plan -var-file="$TFVARS_FILE" -out="$PLAN_FILE"
complete_component "Plano de provisionamento OCI"
confirm_continue "Plano de provisionamento OCI"

start_component "Provisionamento integrado da fundação OCI (rede, Vault, Storage, notificações, OIC, DNS, monitoramento e DR)"
if [[ "$AUTO_APPROVE" == "true" ]]; then
  terraform -chdir="$TF_DIR" apply -auto-approve "$PLAN_FILE"
else
  terraform -chdir="$TF_DIR" apply "$PLAN_FILE"
fi
complete_component "Provisionamento integrado da fundação OCI"
confirm_continue "Provisionamento integrado da fundação OCI"

# Terraform resolves dependencies as one transaction. Report each module after
# apply so the operator has a clear, auditable checkpoint for every component.
start_component "Verificação da rede privada regional (VCN, subnets e NSGs)"
verify_terraform_component "Rede privada regional (VCN, subnets e NSGs)" "module.primary_network." "module.secondary_network."
start_component "Verificação de Vault e criptografia"
verify_terraform_component "Vault e criptografia" "module.vault."
start_component "Verificação de Object Storage para artefatos"
verify_terraform_component "Object Storage para artefatos" "module.artifacts."
start_component "Verificação de Notifications"
verify_terraform_component "Notifications e canal de alertas" "module.notifications."
start_component "Verificação do OIC Gen3 primário"
verify_terraform_component "OIC Gen3 primário" "module.primary_oic."
start_component "Verificação do DNS e Custom Endpoint"
verify_terraform_component "DNS e Custom Endpoint" "module.dns."
start_component "Verificação de Monitoring e Logging"
verify_terraform_component "Monitoring e Logging" "module.monitoring."
start_component "Verificação dos inputs de Disaster Recovery"
verify_terraform_component "Inputs de Disaster Recovery" "module.dr."

primary_oic_ocid=$(terraform -chdir="$TF_DIR" output -raw primary_oic_ocid)
primary_subnet_ocid=$(terraform -chdir="$TF_DIR" output -raw primary_private_subnet_ocid)
secondary_oic_ocid=$(terraform -chdir="$TF_DIR" output -raw secondary_oic_ocid 2>/dev/null || true)
secondary_subnet_ocid=$(terraform -chdir="$TF_DIR" output -raw secondary_private_subnet_ocid)

wait_for_oic() {
  local ocid="$1" attempts=60
  while (( attempts > 0 )); do
    state=$(oci integration integration-instance get --integration-instance-id "$ocid" --query 'data."lifecycle-state"' --raw-output 2>/dev/null || true)
    [[ "$state" == "ACTIVE" ]] && return 0
    printf 'Waiting for OIC instance %s to become ACTIVE (current: %s)\n' "$ocid" "${state:-unknown}"
    sleep 30
    ((attempts--))
  done
  echo "Timed out waiting for OIC instance: $ocid" >&2
  return 1
}

start_component "Configuração e ativação do OIC Gen3 primário"
wait_for_oic "$primary_oic_ocid"
complete_component "Configuração e ativação do OIC Gen3 primário"
confirm_continue "Configuração e ativação do OIC Gen3 primário"

if [[ -n "$secondary_oic_ocid" && "$secondary_oic_ocid" != "null" ]]; then
  start_component "Configuração e ativação do OIC Gen3 standby"
  wait_for_oic "$secondary_oic_ocid"
  complete_component "Configuração e ativação do OIC Gen3 standby"
  confirm_continue "Configuração e ativação do OIC Gen3 standby"
fi

if [[ "$SKIP_PRIVATE_ENDPOINT_CHECK" != "true" ]]; then
  start_component "Validação de conectividade privada e Private Endpoints"
  if [[ -n "$secondary_oic_ocid" && "$secondary_oic_ocid" != "null" ]]; then
    PRIMARY_OIC_OCID="$primary_oic_ocid" SECONDARY_OIC_OCID="$secondary_oic_ocid" \
      PRIMARY_SUBNET_OCID="$primary_subnet_ocid" SECONDARY_SUBNET_OCID="$secondary_subnet_ocid" \
      bash "$ROOT_DIR/scripts/cli/validate-private-endpoints.sh"
  else
    echo "Oracle-managed DR detected: validate the paired standby and its Private Endpoint in the OCI Console before production cutover."
    PRIMARY_OIC_OCID="$primary_oic_ocid" PRIMARY_SUBNET_OCID="$primary_subnet_ocid" \
      oci integration integration-instance get --integration-instance-id "$primary_oic_ocid" --query 'data.{name:"display-name",state:"lifecycle-state",network:"network-endpoint-details"}' --output json
  fi
  complete_component "Validação de conectividade privada e Private Endpoints"
  confirm_continue "Validação de conectividade privada e Private Endpoints"
fi

if [[ "$RUN_INITIAL_SYNC" == "true" ]]; then
  : "${OIC_EXPORT_URL:?Set OIC_EXPORT_URL in the environment file or CI/CD secret store}"
  : "${OIC_IMPORT_URL:?Set OIC_IMPORT_URL in the environment file or CI/CD secret store}"
  : "${OIC_ACCESS_TOKEN:?Set OIC_ACCESS_TOKEN in the environment file or CI/CD secret store}"
  start_component "Sincronização inicial de metadados OIC"
  bash "$ROOT_DIR/scripts/oic/sync-metadata.sh"
  complete_component "Sincronização inicial de metadados OIC"
  confirm_continue "Sincronização inicial de metadados OIC"

  : "${PRIMARY_SCHEDULE_URL:?Set PRIMARY_SCHEDULE_URL to synchronize scheduled parameters}"
  : "${SECONDARY_SCHEDULE_URL:?Set SECONDARY_SCHEDULE_URL to synchronize scheduled parameters}"
  start_component "Sincronização de parâmetros de integrações agendadas"
  bash "$ROOT_DIR/scripts/oic/sync-scheduled-parameters.sh"
  complete_component "Sincronização de parâmetros de integrações agendadas"
  confirm_continue "Sincronização de parâmetros de integrações agendadas"
fi

complete_component "Workflow de provisionamento e configuração"
echo "Primary OIC OCID: $primary_oic_ocid"
echo "Custom endpoint: $(terraform -chdir="$TF_DIR" output -raw primary_oic_url)"
echo "Confirm Custom Endpoint, certificate, Private Endpoints and the notification subscription before accepting production traffic."
