set -eu

script_dir=$(CDPATH= cd "$(dirname "$0")" && pwd)
cd "$script_dir"

env=${1:-}
app=${2:-demo}

case "$env" in
    dev|prod) ;;
    *) echo "Usage: sh uninstall.sh {dev|prod} [app]" >&2; exit 2 ;;
esac

plan_file=$(mktemp)
cleanup() {
    rm -f "$plan_file"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

cd "./terraform/profiles/$env"
terraform init -reconfigure
terraform plan -destroy -out="$plan_file"
terraform show -no-color "$plan_file"

if [ "${TERRAFORM_AUTO_APPROVE:-false}" != "true" ]; then
    printf 'Destroy this Terraform plan? Type yes to continue: '
    IFS= read -r confirmation
    if [ "$confirmation" != "yes" ]; then
        echo "Terraform destroy cancelled." >&2
        exit 1
    fi
fi

cd ../../../../
cd aks/services

sh uninstall.sh $env $app

cd ../terraform/profiles/$env
terraform apply "$plan_file"
