// log-analytics.bicep  (replaces azure-law.tf)
param location string
param envId string
param tags object

resource law 'Microsoft.OperationalInsights/workspaces@2026-03-01'= {
  name: 'pcalaw${envId}'
  location: location
  tags: union(tags, { review: 'demo' })
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

output name string = law.name
output id string = law.id
