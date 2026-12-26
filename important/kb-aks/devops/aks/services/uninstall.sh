


set -eu

env=${1:-}
app=${2:-demo}

case "$env" in
	dev|prod) ;;
	*) echo "Usage: sh uninstall.sh {dev|prod} [app]" >&2; exit 2 ;;
esac

rgName="demo-$env-rg"
clusterName="${env}Cluster"
ns="${app}ns"

## installing all services
echo "removing all services"

## switch context
az aks get-credentials --resource-group $rgName --name $clusterName --overwrite-existing

## uninstall services
helm uninstall --ignore-not-found "$app" -n "$ns"
helm uninstall --ignore-not-found consul -n consul
helm uninstall --ignore-not-found cert-manager -n cert-manager
helm uninstall --ignore-not-found ingress-nginx -n ingress-basic

echo "done"
