#!/usr/bin/env bash
# Build, push and deploy a new image to the container app WITHOUT running Bicep.
# Same method as the "Deploy new image (PATCH)" step in deploy-app.yaml.
#
# Usage (from the repo root, after `az login`):
#   ./scripts/deploy-image.sh            # tag = short git commit hash
#   ./scripts/deploy-image.sh mytag      # custom tag
#
# Why not `az containerapp update`? It reads the app first, gets
# registries = null back from the API, writes that null back and wipes
# the ACR pull identity. A PATCH with only the container template leaves
# the registry setting untouched.
#
# The containers list is replaced as a whole, so env and resources are
# repeated below. KEEP THEM IN SYNC with iac/container-app.bicep.
set -euo pipefail
export MSYS_NO_PATHCONV=1   # stop Git Bash turning /subscriptions/... into a Windows path

RG=pca-rg
ACR=pcaregistrydev
APP=pca-razor-app-dev
IMAGE_NAME=pcaapp
DOCKERFILE=PharmaPOS.Dockerfile
API_VERSION=2025-01-01   # keep in sync with container-app.bicep

TAG="${1:-$(git rev-parse --short HEAD)}"
IMAGE="$ACR.azurecr.io/$IMAGE_NAME:$TAG"
URL="https://management.azure.com/subscriptions/{subscriptionId}/resourceGroups/$RG/providers/Microsoft.App/containerApps/$APP?api-version=$API_VERSION"
PATCH_FILE="$(mktemp ./patch.XXXXXX.json)"
trap 'rm -f "$PATCH_FILE"' EXIT

echo "==> Building and pushing $IMAGE"
az acr login -n "$ACR"
docker build -f "$DOCKERFILE" -t "$IMAGE" .
docker push "$IMAGE"

echo "==> Deploying $IMAGE"
cat > "$PATCH_FILE" <<EOF
{ "properties": { "template": { "containers": [ {
  "name": "$APP",
  "image": "$IMAGE",
  "resources": { "cpu": 0.25, "memory": "0.5Gi" },
  "env": [
    { "name": "ASPNETCORE_ENVIRONMENT", "value": "Development" },
    { "name": "ASPNETCORE_URLS", "value": "http://+:8080" },
    { "name": "ConnectionStrings__DefaultConnection", "secretRef": "db-conn" }
  ]
} ] } } }
EOF

az rest --method patch --url "$URL" \
  --headers "Content-Type=application/json" --body @"$PATCH_FILE" -o none

# az rest returns as soon as Azure accepts the request - wait for the result.
STATE=""
for i in $(seq 1 30); do
  STATE=$(az rest --method get --url "$URL" --query properties.provisioningState -o tsv)
  echo "    provisioning state: $STATE"
  [ "$STATE" = "Succeeded" ] && break
  [ "$STATE" = "Failed" ] && { echo "ERROR: container app update failed"; exit 1; }
  sleep 10
done
[ "$STATE" = "Succeeded" ] || { echo "ERROR: timed out waiting for the update"; exit 1; }

echo "==> Active revision"
az containerapp revision list -n "$APP" -g "$RG" \
  --query "[?properties.active].{name:name, image:properties.template.containers[0].image, health:properties.healthState, state:properties.runningState}" \
  -o table

FQDN=$(az containerapp show -n "$APP" -g "$RG" --query properties.configuration.ingress.fqdn -o tsv)
echo "==> Done: https://$FQDN"
