// postgresql.bicep  (replaces azure-sql-db.tf)
param location string
param envId string
param tags object

@secure()
param adminPassword string

param adminLogin string = 'psqladmino'
param databaseName string = 'pharmapos-db'

resource server 'Microsoft.DBforPostgreSQL/flexibleServers@2026-10-01' = {
  name: 'pharmapos-psql-${envId}a1q'
  location: location
  tags: tags
  sku: {
    name: 'Standard_B1ms' // Terraform "B_Standard_B1ms"
    tier: 'Burstable'
  }
  properties: {
    version: '16'
    administratorLogin: adminLogin
    administratorLoginPassword: adminPassword
    storage: {
      storageSizeGB: 32 // Terraform storage_mb = 32768
    }
    highAvailability: {
      mode: 'Disabled'
    }
    // availabilityZone is not set, so Azure picks one and Bicep never
    // tries to change it (same effect as Terraform's ignore_changes = [zone]).
  }
}

resource db 'Microsoft.DBforPostgreSQL/flexibleServers/databases@2026-10-01' = {
  parent: server
  name: databaseName
  properties: {
    charset: 'UTF8'
    collation: 'en_US.utf8'
  }
}

// 0.0.0.0 - 0.0.0.0 = "Allow public access from any Azure service"
resource allowAzure 'Microsoft.DBforPostgreSQL/flexibleServers/firewallRules@2026-10-01' = {
  parent: server
  name: 'all_azure'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

output fqdn string = server.properties.fullyQualifiedDomainName
output databaseName string = db.name
output adminLogin string = adminLogin
