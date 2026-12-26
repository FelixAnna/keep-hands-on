env=$1
app=$2

ns="${app}ns"
values_file=${3:-./$app-chart/values_aks_$env.yaml}

## deploy services
echo "deploy $app micro services"

cd ../../

helm upgrade --install "$app" "./$app-chart/" --namespace "$ns" --create-namespace --values "$values_file"

echo "done"
