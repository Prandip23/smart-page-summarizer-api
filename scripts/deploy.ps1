# =============================================================================
# Smart Page Summarizer API — Full Azure Deployment Script
# Deploys: Resource Group, App Service, Azure OpenAI, API Management
# Usage: powershell -ExecutionPolicy Bypass -File .\deploy.ps1
# =============================================================================

# -----------------------------------------------------------------------------
# CONFIGURATION — edit these values before running
# -----------------------------------------------------------------------------

$RESOURCE_GROUP     = "rg-summarizer"  // Feel free to change this
$LOCATION           = "southindia"  // Feel free to change this
$OPENAI_LOCATION    = "eastus"  // Feel free to change this

$APP_PLAN_NAME      = "summarizer-plan"  // Feel free to change this
$APP_NAME           = "summarizer-plan"
$PYTHON_VERSION     = "PYTHON:3.12"

$OPENAI_NAME        = "summarizerturbo"  // Feel free to change this
$OPENAI_DEPLOYMENT  = "gpt-5.1"
$OPENAI_MODEL       = "gpt-5.1"
$OPENAI_CAPACITY    = 10

$APIM_NAME          = "summarizer-apim"  // Feel free to change this
$APIM_ORG           = "User234"  // CHANGE THIS
$APIM_EMAIL         = "your-email@example.com"    # <-- CHANGE THIS
$APIM_SKU           = "Developer"

$APP_ZIP_PATH       = ".\app.zip"

# -----------------------------------------------------------------------------
# STEP 0 — Login check
# -----------------------------------------------------------------------------

Write-Host ""
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "  Smart Page Summarizer - Azure Deployment  " -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""

Write-Host "[0/9] Checking Azure login..." -ForegroundColor Yellow
$account = az account show 2>$null | ConvertFrom-Json
if (-not $account) {
    Write-Host "Not logged in. Running az login..." -ForegroundColor Red
    az login
    $account = az account show | ConvertFrom-Json
}
Write-Host "Logged in as: $($account.user.name)" -ForegroundColor Green
Write-Host "Subscription: $($account.name)" -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# STEP 1 — Resource Group
# -----------------------------------------------------------------------------

Write-Host "[1/9] Creating Resource Group: $RESOURCE_GROUP..." -ForegroundColor Yellow
az group create `
    --name $RESOURCE_GROUP `
    --location $LOCATION `
    --output none

Write-Host "Resource Group ready." -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# STEP 2 — App Service Plan
# -----------------------------------------------------------------------------

Write-Host "[2/9] Creating App Service Plan: $APP_PLAN_NAME..." -ForegroundColor Yellow
az appservice plan create `
    --name $APP_PLAN_NAME `
    --resource-group $RESOURCE_GROUP `
    --location $LOCATION `
    --sku B1 `
    --is-linux `
    --output none

Write-Host "App Service Plan ready." -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# STEP 3 — Web App
# -----------------------------------------------------------------------------

Write-Host "[3/9] Creating Web App: $APP_NAME..." -ForegroundColor Yellow
az webapp create `
    --name $APP_NAME `
    --resource-group $RESOURCE_GROUP `
    --plan $APP_PLAN_NAME `
    --runtime $PYTHON_VERSION `
    --output none

az webapp config set `
    --name $APP_NAME `
    --resource-group $RESOURCE_GROUP `
    --startup-file "/home/site/wwwroot/startup.sh" `
    --output none

Write-Host "Web App ready: https://$APP_NAME.azurewebsites.net" -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# STEP 4 — Azure OpenAI Resource
# -----------------------------------------------------------------------------

Write-Host "[4/9] Creating Azure OpenAI resource: $OPENAI_NAME..." -ForegroundColor Yellow
az cognitiveservices account create `
    --name $OPENAI_NAME `
    --resource-group $RESOURCE_GROUP `
    --location $OPENAI_LOCATION `
    --kind OpenAI `
    --sku S0 `
    --output none

Write-Host "Azure OpenAI resource ready." -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# STEP 5 — Deploy gpt-5.1 Model
# -----------------------------------------------------------------------------

Write-Host "[5/9] Deploying model: $OPENAI_DEPLOYMENT..." -ForegroundColor Yellow
Write-Host "Note: Not specifying model version - Azure will use latest available." -ForegroundColor Yellow

az cognitiveservices account deployment create `
    --name $OPENAI_NAME `
    --resource-group $RESOURCE_GROUP `
    --deployment-name $OPENAI_DEPLOYMENT `
    --model-name $OPENAI_MODEL `
    --model-format OpenAI `
    --sku-capacity $OPENAI_CAPACITY `
    --sku-name "GlobalStandard" `
    --output none

if ($LASTEXITCODE -ne 0) {
    Write-Host ""
    Write-Host "Model deployment failed. gpt-5.1 may not be available in $OPENAI_LOCATION." -ForegroundColor Red
    Write-Host "Please deploy the model manually at https://ai.azure.com then continue." -ForegroundColor Yellow
    Write-Host "Press Enter when model is deployed to continue..." -ForegroundColor Yellow
    Read-Host
}

# Get OpenAI endpoint
$OPENAI_ENDPOINT = (az cognitiveservices account show `
    --name $OPENAI_NAME `
    --resource-group $RESOURCE_GROUP `
    --query "properties.endpoint" `
    --output tsv)

Write-Host "Model deployed. Endpoint: $OPENAI_ENDPOINT" -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# STEP 5b — Get API Key manually from ai.azure.com
# -----------------------------------------------------------------------------

Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "  ACTION REQUIRED - Get your OpenAI Key     " -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  1. Open: https://ai.azure.com" -ForegroundColor Yellow
Write-Host "  2. Select resource: $OPENAI_NAME" -ForegroundColor Yellow
Write-Host "  3. Go to: Deployments -> $OPENAI_DEPLOYMENT" -ForegroundColor Yellow
Write-Host "  4. Click the deployment and copy the API Key" -ForegroundColor Yellow
Write-Host ""
$OPENAI_KEY = Read-Host "Paste your Azure OpenAI API Key here"
Write-Host "Key saved." -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# STEP 6 — Set App Service Environment Variables
# -----------------------------------------------------------------------------

Write-Host "[6/9] Configuring App Service environment variables..." -ForegroundColor Yellow
az webapp config appsettings set `
    --name $APP_NAME `
    --resource-group $RESOURCE_GROUP `
    --settings `
        AZURE_OPENAI_ENDPOINT=$OPENAI_ENDPOINT `
        AZURE_OPENAI_DEPLOYMENT=$OPENAI_DEPLOYMENT `
        AZURE_OPENAI_KEY=$OPENAI_KEY `
    --output none

Write-Host "Environment variables set." -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# STEP 7 — Enable Managed Identity + Role Assignment
# -----------------------------------------------------------------------------

Write-Host "[7/9] Enabling Managed Identity on Web App..." -ForegroundColor Yellow
$identity = az webapp identity assign `
    --name $APP_NAME `
    --resource-group $RESOURCE_GROUP `
    --output json | ConvertFrom-Json

$PRINCIPAL_ID = $identity.principalId

$OPENAI_RESOURCE_ID = (az cognitiveservices account show `
    --name $OPENAI_NAME `
    --resource-group $RESOURCE_GROUP `
    --query "id" `
    --output tsv)

az role assignment create `
    --assignee $PRINCIPAL_ID `
    --role "Cognitive Services OpenAI User" `
    --scope $OPENAI_RESOURCE_ID `
    --output none

Write-Host "Managed Identity enabled. Principal ID: $PRINCIPAL_ID" -ForegroundColor Green
Write-Host "Role assigned: Cognitive Services OpenAI User" -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# STEP 8 — Deploy App Code
# -----------------------------------------------------------------------------

Write-Host "[8/9] Deploying application code..." -ForegroundColor Yellow

if (Test-Path $APP_ZIP_PATH) {
    az webapp deploy `
        --resource-group $RESOURCE_GROUP `
        --name $APP_NAME `
        --src-path $APP_ZIP_PATH `
        --type zip `
        --output none
    Write-Host "Code deployed successfully." -ForegroundColor Green
} else {
    Write-Host "app.zip not found at $APP_ZIP_PATH - skipping code deploy." -ForegroundColor Yellow
    Write-Host "Create it with:" -ForegroundColor Yellow
    Write-Host "  Compress-Archive -Path main.py,summarizer.py,html_cleaner.py,requirements.txt,startup.sh -DestinationPath app.zip" -ForegroundColor White
    Write-Host "Then deploy with:" -ForegroundColor Yellow
    Write-Host "  az webapp deploy --resource-group $RESOURCE_GROUP --name $APP_NAME --src-path app.zip --type zip" -ForegroundColor White
}
Write-Host ""

# -----------------------------------------------------------------------------
# STEP 9 — API Management
# -----------------------------------------------------------------------------

Write-Host "[9/9] Creating API Management instance: $APIM_NAME..." -ForegroundColor Yellow
Write-Host "Note: APIM creation takes 20-30 minutes. Starting in background..." -ForegroundColor Yellow

az apim create `
    --name $APIM_NAME `
    --resource-group $RESOURCE_GROUP `
    --location $LOCATION `
    --publisher-name $APIM_ORG `
    --publisher-email $APIM_EMAIL `
    --sku-name $APIM_SKU `
    --no-wait `
    --output none

Write-Host "APIM creation started (runs in background)." -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# SUMMARY
# -----------------------------------------------------------------------------

Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "  Deployment Complete!                       " -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Resource Group:    $RESOURCE_GROUP" -ForegroundColor White
Write-Host "App Service:       https://$APP_NAME.azurewebsites.net" -ForegroundColor White
Write-Host "OpenAI Endpoint:   $OPENAI_ENDPOINT" -ForegroundColor White
Write-Host "OpenAI Deployment: $OPENAI_DEPLOYMENT" -ForegroundColor White
Write-Host "APIM:              https://$APIM_NAME.azure-api.net (provisioning...)" -ForegroundColor White
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "  1. Wait for APIM to finish provisioning (~20-30 mins)" -ForegroundColor White
Write-Host "  2. Run .\configure-apim.ps1 to set up APIM API and product" -ForegroundColor White
Write-Host "  3. Test: Invoke-RestMethod -Uri https://$APIM_NAME.azure-api.net/summarize ..." -ForegroundColor White
Write-Host ""

# Save outputs to file
$outputs = @{
    ResourceGroup    = $RESOURCE_GROUP
    AppServiceUrl    = "https://$APP_NAME.azurewebsites.net"
    OpenAIEndpoint   = $OPENAI_ENDPOINT
    OpenAIDeployment = $OPENAI_DEPLOYMENT
    APIMGateway      = "https://$APIM_NAME.azure-api.net"
}
$outputs | ConvertTo-Json | Out-File -FilePath ".\deployment-outputs.json" -Encoding utf8
Write-Host "Outputs saved to: deployment-outputs.json" -ForegroundColor Green
