set -eu

script_dir=$(CDPATH= cd "$(dirname "$0")" && pwd)
cd "$script_dir"

env=${1:-}
tag=${2:-latest}
app=${3:-demo}

case "$env" in
    dev|prod) ;;
    *) echo "Usage: sh install.sh {dev|prod} [image-tag] [app]" >&2; exit 2 ;;
esac

## define your variables somewhere
## AWS_ACCESS_KEY_ID=xxx
## AWS_SECRET_ACCESS_KEY=xxx
. d:/code/config.sh
: "${AWS_ACCESS_KEY_ID:?AWS_ACCESS_KEY_ID must be set in the config file}"
: "${AWS_SECRET_ACCESS_KEY:?AWS_SECRET_ACCESS_KEY must be set in the config file}"

plan_file=$(mktemp)
values_file=
cleanup() {
    rm -f "$plan_file"
    if [ -n "$values_file" ]; then
        rm -f "$values_file"
    fi
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

cd ./terraform/profiles/$env
terraform init -reconfigure
terraform plan -out="$plan_file"
terraform show -no-color "$plan_file"

printf 'Apply this Terraform plan? Type yes to continue: '
IFS= read -r confirmation
if [ "$confirmation" != "yes" ]; then
    echo "Terraform apply cancelled." >&2
    exit 1
fi

terraform apply "$plan_file"


## install basic 

cd ../../../../
values_file=$(mktemp)
cp "./$app-chart/values_aks_$env.yaml" "$values_file"
sed -i "s|awsKeyIdPlaceHolder|$(printf '%s' "$AWS_ACCESS_KEY_ID" | base64)|" "$values_file"
sed -i "s|awsSecretKeyPlaceHolder|$(printf '%s' "$AWS_SECRET_ACCESS_KEY" | base64)|" "$values_file"
sed -i "s|imageVersion|$tag|" "$values_file"

cd aks/services

sh basic_services.sh "$env" "$app"
sh main_services.sh "$env" "$app" "$values_file"
