using 'main.bicep'

param envId = 'dev'
param srcKey = 'bicep'
param location = 'eastasia'
param resourceGroupName = 'pca-rg'

// Secrets come from environment variables - never commit them.
// Locally:  export SQL_PASS='...'      In GitHub: the SQL_PASS secret.
param sqlPass = readEnvironmentVariable('SQL_PASS')

// The pipeline sets CONTAINER_IMAGE to the image that is currently running,
// so an infra deploy never resets the app to the quickstart image.
param containerImage = readEnvironmentVariable('CONTAINER_IMAGE', 'mcr.microsoft.com/k8se/quickstart:latest')
