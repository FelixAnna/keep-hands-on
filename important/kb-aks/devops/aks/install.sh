## provision infrastructure 
env=$1  # dev or prod
tag=$2
app=$3  # microservice/deployment name

if [ "$app" == '' ];
then
    app=demo
fi

if [ "$tag" == '' ];
then
    tag=latest
fi

echo $app

## define your variables somewhere
## AWS_ACCESS_KEY_ID=xxx
## AWS_SECRET_ACCESS_KEY=xxx
source d:/code/config.sh

cd ./terraform/profiles/$env
terraform init -reconfigure

terraform apply -auto-approve


## install basic 

cd ../../../../
values_file=$(mktemp)
cleanup() {
    rm -f "$values_file"
}
trap cleanup EXIT HUP INT TERM

cp "./$app-chart/values_aks_$env.yaml" "$values_file"
sed -i "s|awsKeyIdPlaceHolder|$(printf '%s' "$AWS_ACCESS_KEY_ID" | base64)|" "$values_file"
sed -i "s|awsSecretKeyPlaceHolder|$(printf '%s' "$AWS_SECRET_ACCESS_KEY" | base64)|" "$values_file"
sed -i "s|imageVersion|$tag|" "$values_file"

cd aks/services

sh basic_services.sh $env $app
sh main_services.sh "$env" "$app" "$values_file"

cd ../../
