// container-app-env.bicep  (replaces azure-container-app-env.tf)
param location string
param envId string
param tags object
param logAnalyticsWorkspaceName string

resource law 'Microsoft.OperationalInsights/workspaces@2026-03-01' existing = {
  name: logAnalyticsWorkspaceName
}

resource appEnv 'Microsoft.App/managedEnvironments@2026-07-01' = {
  name: 'pcaappenv${envId}'
  location: location
  tags: tags
  properties: {
    appLogsConfiguration: {
      destination: 'log-analytics'
      logAnalyticsConfiguration: {
        customerId: law.properties.customerId
        sharedKey: law.listKeys().primarySharedKey
      }
    }
  }
}

output id string = appEnv.id
output name string = appEnv.name
