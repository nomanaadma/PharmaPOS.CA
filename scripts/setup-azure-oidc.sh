#!/usr/bin/env bash
# One-time setup: creates the Azure identity GitHub Actions logs in with (OIDC).
# Run locally after `az login`.  Usage:
#   ./scripts/setup-azure-oidc.sh <github-owner> <github-repo>
set -euo pipefail
export MSYS_NO_PATHCONV=1   # stop Git Bash turning /subscriptions/... into a Windows path

GH_OWNER="${1:?github owner (user or org) required}"
GH_REPO="${2:?github repo name required}"
APP_NAME="gh-${GH_REPO}-oidc"
GH_ENV="dev"

SUBSCRIPTION_ID=$(az account show --query id -o tsv)
TENANT_ID=$(az account show --query tenantId -o tsv)
echo "Subscription: $SUBSCRIPTION_ID   Tenant: $TENANT_ID"

# 1. App registration + service principal
APP_ID=$(az ad app list --display-name "$APP_NAME" --query "[0].appId" -o tsv)
if [ -z "$APP_ID" ]; then
  APP_ID=$(az ad app create --display-name "$APP_NAME" --query appId -o tsv)
fi
az ad sp show --id "$APP_ID" >/dev/null 2>&1 || az ad sp create --id "$APP_ID" >/dev/null
SP_OBJECT_ID=$(az ad sp show --id "$APP_ID" --query id -o tsv)
echo "App (client) id: $APP_ID"

# 2. Federated credential: trust jobs that run in the GitHub environment "dev"
SUBJECT="repo:${GH_OWNER}/${GH_REPO}:environment:${GH_ENV}"
if ! az ad app federated-credential list --id "$APP_ID" --query "[?subject=='$SUBJECT']" -o tsv | grep -q .; then
  az ad app federated-credential create --id "$APP_ID" --parameters "{
    \"name\": \"github-${GH_ENV}\",
    \"issuer\": \"https://token.actions.githubusercontent.com\",
    \"subject\": \"${SUBJECT}\",
    \"audiences\": [\"api://AzureADTokenExchange\"]
  }" >/dev/null
fi
echo "Federated credential subject: $SUBJECT"

# 3. Roles on the subscription
#    Contributor  -> create the resource group and all resources
#    Role Based Access Control Administrator -> let Bicep create the AcrPull assignment
#    AcrPush      -> let the app pipeline push images
SCOPE="/subscriptions/$SUBSCRIPTION_ID"
for ROLE in "Contributor" "Role Based Access Control Administrator" "AcrPush"; do
  az role assignment create --assignee-object-id "$SP_OBJECT_ID" \
    --assignee-principal-type ServicePrincipal --role "$ROLE" --scope "$SCOPE" >/dev/null
  echo "Granted: $ROLE"
done

cat <<EOF

Done. Add these as secrets in GitHub -> Settings -> Environments -> ${GH_ENV}:
  AZURE_CLIENT_ID        = $APP_ID
  AZURE_TENANT_ID        = $TENANT_ID
  AZURE_SUBSCRIPTION_ID  = $SUBSCRIPTION_ID
  SQL_PASS               = <your PostgreSQL admin password>
EOF
