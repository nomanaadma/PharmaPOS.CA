// =============================================================================
// main.bicep  (replaces setup.tf + vars.tf + resource-group.tf)
// Deployed at SUBSCRIPTION scope because it creates the resource group.
//   az deployment sub create -l eastasia -f iac/main.bicep -p iac/dev.bicepparam
// No backend / state file is needed: Azure itself is the "state".
// =============================================================================
targetScope = 'subscription'

@description('The environment id')
param envId string = 'dev'

@description('The infrastructure source tag')
param srcKey string = 'bicep'

@description('Azure region for all resources')
param location string = 'eastasia'

@description('Resource group name')
param resourceGroupName string = 'pca-rg'

@description('The PostgreSQL administrator password')
@secure()
param sqlPass string

@description('Image for the container app. The pipeline passes the currently running image so infra deploys do not roll the app back.')
param containerImage string = 'mcr.microsoft.com/k8se/quickstart:latest'

var tags = {
  environment: envId
  src: srcKey
}

resource rg 'Microsoft.Resources/resourceGroups@2025-04-01' = {
  name: resourceGroupName
  location: location
  tags: tags
}

module acr 'acr.bicep' = {
  name: 'acr-${envId}'
  scope: rg
  params: {
    location: location
    envId: envId
    tags: tags
  }
}

module law 'log-analytics.bicep' = {
  name: 'law-${envId}'
  scope: rg
  params: {
    location: location
    envId: envId
    tags: tags
  }
}

module appEnv 'container-app-env.bicep' = {
  name: 'appenv-${envId}'
  scope: rg
  params: {
    location: location
    envId: envId
    tags: tags
    logAnalyticsWorkspaceName: law.outputs.name
  }
}

module postgres 'postgresql.bicep' = {
  name: 'postgres-${envId}'
  scope: rg
  params: {
    location: location
    envId: envId
    tags: tags
    adminPassword: sqlPass
  }
}

module app 'container-app.bicep' = {
  name: 'app-${envId}'
  scope: rg
  params: {
    location: location
    envId: envId
    tags: tags
    environmentId: appEnv.outputs.id
    acrName: acr.outputs.name
    containerImage: containerImage
    dbConnectionString: 'Host=${postgres.outputs.fqdn};Database=${postgres.outputs.databaseName};Username=${postgres.outputs.adminLogin};Password=${sqlPass};Ssl Mode=Require'
  }
}

output resourceGroupName string = rg.name
output acrName string = acr.outputs.name
output acrLoginServer string = acr.outputs.loginServer
output containerAppName string = app.outputs.name
output containerAppUrl string = app.outputs.url
output postgresFqdn string = postgres.outputs.fqdn
