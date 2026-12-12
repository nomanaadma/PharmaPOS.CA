param location string
param envId string
param tags object

resource acr 'Microsoft.ContainerRegistry/registries@2025-11-01' = {
  name: 'pcaregistry${envId}'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    adminUserEnabled: false
    publicNetworkAccess: 'Enabled'
  }
}

output name string = acr.name
output id string = acr.id
output loginServer string = acr.properties.loginServer
