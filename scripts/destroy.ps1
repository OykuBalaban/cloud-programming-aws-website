# Removes everything Terraform created. Run from the repo root: .\scripts\destroy.ps1
$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

Write-Host "== terraform destroy (takes about 5-8 minutes)" -ForegroundColor Cyan
terraform destroy -input=false -auto-approve
Write-Host "All resources removed." -ForegroundColor Green
