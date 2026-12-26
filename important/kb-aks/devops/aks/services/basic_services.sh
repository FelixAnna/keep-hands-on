
set -eu

env=${1:-}
app=${2:-demo}

case "$env" in
  dev|prod) ;;
  *) echo "Usage: sh basic_services.sh {dev|prod} [app]" >&2; exit 2 ;;
esac

rgName="demo-$env-rg"
ipName=nginxIp
clusterName="${env}Cluster"

## installing basic services
echo "installing basic services ..."

## switch context
az aks get-credentials --resource-group $rgName --name $clusterName --overwrite-existing

## deploy nginx
nodeResourceGroup=$(az aks show -n $clusterName -g $rgName -o tsv --query "nodeResourceGroup")
NAMESPACE=ingress-basic
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update

helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
    --create-namespace \
    --namespace $NAMESPACE \
    --set-string controller.service.annotations."service\.beta\.kubernetes\.io/azure-pip-name"=$ipName \
    --set-string controller.service.annotations."service\.beta\.kubernetes\.io/azure-load-balancer-resource-group"=$nodeResourceGroup \
    --set controller.service.annotations."service\.beta\.kubernetes\.io/azure-load-balancer-health-probe-request-path"=/healthz \
    --set controller.service.externalTrafficPolicy=Local \
    --wait

echo "wait for nginx controller up before install services ..."
kubectl wait  --namespace $NAMESPACE \
              --for=condition=ready pod \
              --selector=app.kubernetes.io/component=controller \
              --timeout=600s

## deploy consul
echo "deploy consul for service discovery ..."
cd ../../components/consul
sh install.sh
# Read more about the installation in the HashiCorp Consul packaged by Bitnami Chart Github repository

echo "installing cert-manager ..."
## config cert-manager
helm repo add jetstack https://charts.jetstack.io
helm repo update

helm upgrade --install cert-manager jetstack/cert-manager \
  --namespace cert-manager \
  --create-namespace \
  --version v1.22.0 \
  --set crds.enabled=true \
  --wait
