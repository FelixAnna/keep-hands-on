set -eu

env=${1:-}
app=${2:-demo}

case "$env" in
	dev|prod) ;;
	*) echo "Usage: sh main_services.sh {dev|prod} [app] [values-file]" >&2; exit 2 ;;
esac

ns="${app}ns"
values_file=${3:-}

## deploy services
echo "deploy $app micro services"

cd ../../

if [ -z "$values_file" ]; then
	values_file="./$app-chart/values_aks_$env.yaml"
fi

helm upgrade --install "$app" "./$app-chart/" \
	--namespace "$ns" \
	--create-namespace \
	--values "$values_file" \
	--wait \
	--timeout 10m

echo "done"
