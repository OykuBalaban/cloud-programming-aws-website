# Builds the whole infrastructure. Run from the repo root: .\scripts\deploy.ps1
param(
    [string]$Email = "",
    [switch]$Waf
)

$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

Write-Host "== Checking tools" -ForegroundColor Cyan
foreach ($tool in "terraform", "aws") {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        Write-Host "$tool is not installed or not in PATH." -ForegroundColor Red
        exit 1
    }
}
terraform -version | Select-Object -First 1

Write-Host "== Checking AWS login" -ForegroundColor Cyan
$who = aws sts get-caller-identity --output text --query Arn 2>$null
if (-not $who) {
    Write-Host "AWS CLI is not configured. Run 'aws configure' first." -ForegroundColor Red
    exit 1
}
Write-Host "Logged in as $who"

# terraform.tfvars is only needed for the e-mail; create it if missing
if (-not (Test-Path "terraform.tfvars")) {
    if (-not $Email) { $Email = Read-Host "E-mail address for CloudWatch alarms" }
    $wafValue = if ($Waf) { "true" } else { "false" }
    "alert_email = `"$Email`"`nenable_waf  = $wafValue" | Set-Content "terraform.tfvars"
    Write-Host "Created terraform.tfvars"
}

Write-Host "== terraform init" -ForegroundColor Cyan
terraform init -input=false

Write-Host "== terraform validate" -ForegroundColor Cyan
terraform validate

Write-Host "== terraform apply (takes 5-10 minutes)" -ForegroundColor Cyan
terraform apply -input=false -auto-approve

$url = terraform output -raw website_url
Write-Host ""
Write-Host "Done. Website: $url" -ForegroundColor Green
Write-Host "CloudFront needs a few more minutes before the address works."
Write-Host "Check your inbox and confirm the SNS subscription mail."
Write-Host "Run .\scripts\test.ps1 to verify, .\scripts\destroy.ps1 to remove everything."
