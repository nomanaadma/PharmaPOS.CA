using 'main.bicep'

param envId = 'dev'
param srcKey = 'bicep'
param location = 'eastasia'
param resourceGroupName = 'pca-rg'

param sqlPass = readEnvironmentVariable('SQL_PASS')

param containerImage = readEnvironmentVariable('CONTAINER_IMAGE', 'mcr.microsoft.com/k8se/quickstart:latest')