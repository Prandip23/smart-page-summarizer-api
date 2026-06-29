# =============================================================================
# Smart Page Summarizer API — APIM Configuration Script
# Run this AFTER deploy.ps1 and after APIM finishes provisioning (~30 mins)
# Usage: powershell -ExecutionPolicy Bypass -File .\configure-apim.ps1
# =============================================================================

$RESOURCE_GROUP  = "rg-summarizer"   // Feel free to change this
$APIM_NAME       = "summarizer-apim" // Feel free to change this
$APP_NAME        = "summarizer-plan" // Feel free to change this
$API_ID          = "smart-page-summarizer" // Feel free to change this
$API_DISPLAY     = "Smart Page Summarizer" // Feel free to change this
$API_PATH        = "summarizer" // Feel free to change this
$PRODUCT_ID      = "summarizer-free" // Feel free to change this
$PRODUCT_DISPLAY = "Summarizer Free Tier" // Feel free to change this
$BACKEND_URL     = "https://$APP_NAME.azurewebsites.net"

Write-Host ""
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "  APIM Configuration                        " -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""

# -----------------------------------------------------------------------------
# [1/5] Check APIM is ready
# -----------------------------------------------------------------------------

Write-Host "[1/5] Checking APIM status..." -ForegroundColor Yellow
$apimStatus = az apim show `
    --name $APIM_NAME `
    --resource-group $RESOURCE_GROUP `
    --query "provisioningState" `
    --output tsv 2>$null

if ($apimStatus -ne "Succeeded") {
    Write-Host "APIM is not ready yet (status: $apimStatus)." -ForegroundColor Red
    Write-Host "Please wait for APIM to finish provisioning and try again." -ForegroundColor Yellow
    exit 1
}
Write-Host "APIM is ready." -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# [2/5] Create API
# -----------------------------------------------------------------------------

Write-Host "[2/5] Creating API: $API_DISPLAY..." -ForegroundColor Yellow

# Delete existing API if it exists (clean slate)
az apim api delete `
    --api-id $API_ID `
    --resource-group $RESOURCE_GROUP `
    --service-name $APIM_NAME `
    --yes `
    --output none 2>$null

az apim api create `
    --resource-group $RESOURCE_GROUP `
    --service-name $APIM_NAME `
    --api-id $API_ID `
    --display-name $API_DISPLAY `
    --path $API_PATH `
    --service-url $BACKEND_URL `
    --protocols https `
    --output none

if ($LASTEXITCODE -ne 0) {
    Write-Host "Failed to create API. Check your APIM name and resource group." -ForegroundColor Red
    exit 1
}

Write-Host "API created at path: /$API_PATH" -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# [3/5] Add Operations
# -----------------------------------------------------------------------------

Write-Host "[3/5] Adding API operations..." -ForegroundColor Yellow

# Health Check — GET /
az apim api operation create `
    --resource-group $RESOURCE_GROUP `
    --service-name $APIM_NAME `
    --api-id $API_ID `
    --operation-id "health-check" `
    --display-name "Health Check" `
    --method GET `
    --url-template "/" `
    --output none

if ($LASTEXITCODE -eq 0) {
    Write-Host "  GET  /         Health Check added." -ForegroundColor Green
} else {
    Write-Host "  GET  / failed." -ForegroundColor Red
}

# Summarize — POST /summarize
az apim api operation create `
    --resource-group $RESOURCE_GROUP `
    --service-name $APIM_NAME `
    --api-id $API_ID `
    --operation-id "summarize-page" `
    --display-name "Summarize Page" `
    --method POST `
    --url-template "/summarize" `
    --output none

if ($LASTEXITCODE -eq 0) {
    Write-Host "  POST /summarize  Summarize Page added." -ForegroundColor Green
} else {
    Write-Host "  POST /summarize failed." -ForegroundColor Red
}
Write-Host ""

# -----------------------------------------------------------------------------
# [4/5] Apply Rate Limit Policy via REST API
# (az apim api policy create is not available in all CLI versions)
# -----------------------------------------------------------------------------

Write-Host "[4/5] Applying rate limit policy..." -ForegroundColor Yellow

$policyXml = @"
<policies>
  <inbound>
    <base />
    <rate-limit calls="10" renewal-period="60" />
  </inbound>
  <backend>
    <base />
  </backend>
  <outbound>
    <base />
    <set-header name="X-RateLimit-Limit" exists-action="override">
      <value>10</value>
    </set-header>
  </outbound>
  <on-error>
    <base />
  </on-error>
</policies>
"@

# Save policy to temp file
$policyFile = "$env:TEMP\apim-policy.xml"
$policyXml | Out-File -FilePath $policyFile -Encoding utf8

# Get subscription ID and access token
$subscriptionId = (az account show --query "id" --output tsv)
$token = (az account get-access-token --query "accessToken" --output tsv)

# Apply policy via REST
$policyUrl = "https://management.azure.com/subscriptions/$subscriptionId/resourceGroups/$RESOURCE_GROUP/providers/Microsoft.ApiManagement/service/$APIM_NAME/apis/$API_ID/policies/policy?api-version=2022-08-01"

$headers = @{
    "Authorization" = "Bearer $token"
    "Content-Type"  = "application/vnd.ms-azure-apim.policy.raw+xml"
}

try {
    Invoke-RestMethod -Uri $policyUrl -Method PUT -Headers $headers -Body $policyXml
    Write-Host "Rate limit policy applied (10 calls/min)." -ForegroundColor Green
} catch {
    Write-Host "Policy apply failed: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "You can set the policy manually in the Azure Portal." -ForegroundColor Yellow
}

Remove-Item $policyFile -ErrorAction SilentlyContinue
Write-Host ""

# -----------------------------------------------------------------------------
# [5/5] Create Product + Link API
# -----------------------------------------------------------------------------

Write-Host "[5/5] Creating product and linking API..." -ForegroundColor Yellow

az apim product create `
    --resource-group $RESOURCE_GROUP `
    --service-name $APIM_NAME `
    --product-id $PRODUCT_ID `
    --product-name $PRODUCT_DISPLAY `
    --subscription-required true `
    --state published `
    --output none

if ($LASTEXITCODE -eq 0) {
    Write-Host "Product created: $PRODUCT_DISPLAY" -ForegroundColor Green
} else {
    Write-Host "Product may already exist, continuing..." -ForegroundColor Yellow
}

az apim product api add `
    --resource-group $RESOURCE_GROUP `
    --service-name $APIM_NAME `
    --product-id $PRODUCT_ID `
    --api-id $API_ID `
    --output none

if ($LASTEXITCODE -eq 0) {
    Write-Host "API linked to product." -ForegroundColor Green
} else {
    Write-Host "API link failed - check portal." -ForegroundColor Red
}
Write-Host ""

# -----------------------------------------------------------------------------
# Get Gateway URL
# -----------------------------------------------------------------------------

$gatewayUrl = az apim show `
    --name $APIM_NAME `
    --resource-group $RESOURCE_GROUP `
    --query "gatewayUrl" `
    --output tsv

# -----------------------------------------------------------------------------
# SUMMARY
# -----------------------------------------------------------------------------

Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "  APIM Configuration Complete!              " -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Gateway URL:       $gatewayUrl" -ForegroundColor White
Write-Host "Health Check URL:  $gatewayUrl/$API_PATH/" -ForegroundColor White
Write-Host "Summarize URL:     $gatewayUrl/$API_PATH/summarize" -ForegroundColor White
Write-Host ""
Write-Host "Get your subscription key:" -ForegroundColor Yellow
Write-Host "  Portal -> $APIM_NAME -> Subscriptions -> Show Keys" -ForegroundColor White
Write-Host ""
Write-Host "Test command:" -ForegroundColor Yellow
Write-Host "  Invoke-RestMethod -Uri '$gatewayUrl/$API_PATH/summarize' -Method POST -ContentType 'application/json' -Headers @{'Ocp-Apim-Subscription-Key'='YOUR-KEY'} -Body '{""html_content"":""<p>Azure test</p>"",""mode"":""tldr""}'" -ForegroundColor White
Write-Host ""
