# =============================================================================
# Smart Page Summarizer API — Teardown Script
# Deletes ALL resources in the resource group
# Usage: .\teardown.ps1
# =============================================================================

$RESOURCE_GROUP = "rg-summarizer"

Write-Host ""
Write-Host "=============================================" -ForegroundColor Red
Write-Host "  WARNING: This will DELETE all resources!  " -ForegroundColor Red
Write-Host "=============================================" -ForegroundColor Red
Write-Host ""
Write-Host "Resource Group: $RESOURCE_GROUP" -ForegroundColor Yellow
Write-Host ""
$confirm = Read-Host "Type 'yes' to confirm deletion"

if ($confirm -ne "yes") {
    Write-Host "Cancelled." -ForegroundColor Green
    exit 0
}

Write-Host ""
Write-Host "Deleting resource group $RESOURCE_GROUP..." -ForegroundColor Red
az group delete `
    --name $RESOURCE_GROUP `
    --yes `
    --no-wait

Write-Host "Deletion started. Resources will be removed in a few minutes." -ForegroundColor Yellow
Write-Host "Run 'az group show --name $RESOURCE_GROUP' to check status." -ForegroundColor White
