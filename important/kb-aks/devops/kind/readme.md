# kind
To work with kind, you need docker installed first, kind create docker containers and use them as nodes to construct the cluster. You may have multiple control planes to make the cluster high availability.

## **All-In-One** (provisioning infrastructure + deploy microservice)
```
sh kind_provisioning.sh
```


*if you still want manual install, please following blow instructions.*

## install kind
install kind with go: [install kind with go](https://kind.sigs.k8s.io/docs/user/quick-start/#installing-with-go-get--go-install)

## create cluster
create a cluster with a worker and control plane. The worker is labeled for ingress, and host port 8080 maps to port 80 on that worker so you can access ingress without requiring host port 80 to be free. The provisioning script schedules the ingress controller on this worker.

```
kind create cluster --config demo-cluster.yml
```

Access HTTP ingress at `http://localhost:8080`.

The provisioning script retains node containers if cluster creation fails so you
can inspect the cause. Export kind logs before retrying (the script deletes the
previous cluster at the start of each run):

```
kind export logs --name demo-cluster ./kind-logs
docker exec demo-cluster-worker journalctl -u kubelet --no-pager -n 100
```

The provisioning script uses DaoCloud's Docker Hub mirror for the kind node image
because direct access to Docker Hub may be unavailable in some regions. Override
the image with `KIND_NODE_IMAGE` if you use another mirror or have the image
available from a different registry:

```
KIND_NODE_IMAGE=your-mirror/kindest/node:v1.37.0 sh kind_provisioning.sh
```

The default Kubernetes node image is `v1.37.0`, which requires cgroup v2. On
Windows, update WSL (`wsl --update`) and Docker Desktop, run `wsl --shutdown`,
then restart Docker Desktop. Verify the Docker engine reports cgroup version 2:

```
docker info --format '{{.CgroupVersion}}'
```

The provisioning script checks this before creating the cluster and stops with
an actionable message if Docker still reports cgroup v1. The kind config cannot
change the Docker engine's cgroup version.

## enable ingress nginx (skip kong)
kind don't support Loadbalance type service, so please use below nginx for kind:

```
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml
```

## enable ingress kong (skip nginx) (with 2 kind special changes)
```
kubectl apply -f https://raw.githubusercontent.com/Kong/kubernetes-ingress-controller/master/deploy/single/all-in-one-dbless.yaml

kubectl patch deployment -n kong ingress-kong -p '{"spec":{"template":{"spec":{"containers":[{"name":"proxy","ports":[{"containerPort":8000,"hostPort":80,"name":"proxy","protocol":"TCP"},{"containerPort":8443,"hostPort":43,"name":"proxy-ssl","protocol":"TCP"}]}],"nodeSelector":{"ingress-ready":"true"},"tolerations":[{"key":"node-role.kubernetes.io/control-plane","operator":"Equal","effect":"NoSchedule"},{"key":"node-role.kubernetes.io/master","operator":"Equal","effect":"NoSchedule"}]}}}}'

kubectl patch service -n kong kong-proxy -p '{"spec":{"type":"NodePort"}}'
```

## install metrics

install metrics by apply [metrics](../components/metrics/metrics.yaml)

## pull image issue

    in case pull image is very slow in kind cluster's node, you can pull it to local system first and then load to kind's nodes by:

```
kind load docker-image xxx:versionxxx --name yourclustername
```

helm upgrade --install demo ./demo-chart-nossl/ --namespace demons --create-namespace --values ./demo-chart-nossl/values_dev.yaml
