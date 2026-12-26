tag=$1
app=$2  # microservice/deployment name

if [ "$app" == '' ];
then
    app=demo
fi

if [ "$tag" == '' ];
then
    tag=latest
fi

ns="${app}ns"
kind_node_image="${KIND_NODE_IMAGE:-docker.m.daocloud.io/kindest/node:v1.37.0}"

case "$kind_node_image" in
  *:v1.37.0)
    docker_cgroup_version=$(docker info --format '{{.CgroupVersion}}' 2>/dev/null)
    if [ "$docker_cgroup_version" != "2" ]; then
      echo "Kubernetes v1.37.0 requires cgroup v2; Docker reports cgroup v${docker_cgroup_version:-unknown}." >&2
      echo "Update Docker Desktop and WSL, restart Docker Desktop, then verify with: docker info --format '{{.CgroupVersion}}'" >&2
      exit 1
    fi
    ;;
esac

## define your variables somewhere
## AWS_ACCESS_KEY_ID=xxx
## AWS_SECRET_ACCESS_KEY=xxx
## ACR=xxx
## ACR_USER=xxx
## ACR_KEY=xxx
source d:/code/config.sh
ACR="${ACR:-hssdevacr.azurecr.io}"

kind delete clusters $app-cluster

kind create cluster --config "$app-cluster.yml" --image "$kind_node_image" --retain --wait 5m

echo "install nginx  ..."
echo "(if you need kong, please uninstall nginx, then follow readme.md)"
# Upstream: https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml
curl -fsSL https://gitee.com/mirrors/ingress-nginx/raw/main/deploy/static/provider/kind/deploy.yaml \
  | sed 's#registry.k8s.io/#k8s.m.daocloud.io/#g' \
  | sed '/^        kubernetes.io\/os: linux$/i\
        ingress-ready: "true"' \
  | kubectl apply -f -

echo "install metrics server ..."
kubectl apply -f ../components/metrics/metrics.yaml

echo "wait for nginx controller up before install services ..."
kubectl wait --namespace ingress-nginx \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller \
  --timeout=600s

echo "install services ..."
cd ..

sed -i "s/awsKeyIdPlaceHolder/$(echo -n $AWS_ACCESS_KEY_ID | base64)/" ./$app-chart-nossl/values_dev.yaml
sed -i "s/awsSecretKeyPlaceHolder/$(echo -n $AWS_SECRET_ACCESS_KEY | base64)/" ./$app-chart-nossl/values_dev.yaml
sed -i "s/imageVersion/$tag/" ./$app-chart-nossl/values_dev.yaml

price_image="$ACR/$app-price-api:$tag"
product_image="$ACR/$app-product-api:$tag"

docker build -t "$price_image" ../src/price-service
docker build -t "$product_image" ../src/product-service

kind load docker-image "$price_image" -n $app-cluster
kind load docker-image "$product_image" -n $app-cluster

helm upgrade --install $app ./$app-chart-nossl/ \
--namespace $ns \
--create-namespace \
--values ./$app-chart-nossl/values_dev.yaml \
--wait

kubectl get all -n $ns

sed -i "s/$(echo -n $AWS_ACCESS_KEY_ID | base64)/awsKeyIdPlaceHolder/" ./$app-chart-nossl/values_dev.yaml
sed -i "s/$(echo -n $AWS_SECRET_ACCESS_KEY | base64)/awsSecretKeyPlaceHolder/" ./$app-chart-nossl/values_dev.yaml
sed -i "s/$tag/imageVersion/" ./$app-chart-nossl/values_dev.yaml
echo "done"