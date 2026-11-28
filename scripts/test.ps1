# Checks that the deployed site works. Run from the repo root: .\scripts\test.ps1
$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

$url = terraform output -raw website_url
$alb = terraform output -raw alb_dns_name
$asg = terraform output -raw asg_name
$pass = 0; $fail = 0

function Check($name, $ok, $detail) {
    if ($ok) { Write-Host "[PASS] $name  $detail" -ForegroundColor Green; $script:pass++ }
    else     { Write-Host "[FAIL] $name  $detail" -ForegroundColor Red;   $script:fail++ }
}

Write-Host "== Testing $url" -ForegroundColor Cyan

# 1. site answers over HTTPS through CloudFront, served by nginx
$r = $null
for ($i = 1; $i -le 10; $i++) {
    try { $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 15; break }
    catch { Write-Host "  attempt $i failed, waiting 30s (CloudFront may still be deploying)"; Start-Sleep 30 }
}
Check "Site reachable"       ($r -and $r.StatusCode -eq 200)                 "HTTP $($r.StatusCode)"
Check "Served by nginx"      ($r.Headers["Server"] -like "nginx*")           $r.Headers["Server"]
Check "Through CloudFront"   ($r.Headers["Via"] -like "*CloudFront*")         $r.Headers["X-Amz-Cf-Pop"]
Check "Page content"         ($r.Content -like "*Hello World*")              ""

# 2. second request should come from the cache
$r2 = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 15
Check "Cached at edge"       ($r2.Headers["X-Cache"] -like "Hit*")           $r2.Headers["X-Cache"]

# 3. load balancer must not be reachable directly
$blocked = $true
try { Invoke-WebRequest -Uri "http://$alb" -UseBasicParsing -TimeoutSec 8 | Out-Null; $blocked = $false } catch {}
Check "ALB blocked directly" $blocked "http://$alb"

# 4. two healthy instances in two different AZs
$inst = aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names $asg `
        --query "AutoScalingGroups[0].Instances[?HealthStatus=='Healthy'].AvailabilityZone" --output text
$zones = ($inst -split "\s+") | Where-Object { $_ } | Sort-Object -Unique
Check "2+ healthy instances" (($inst -split "\s+").Count -ge 2)              "$inst"
Check "Spread over 2 AZs"    ($zones.Count -ge 2)                            ($zones -join ", ")

Write-Host ""
Write-Host "$pass passed, $fail failed" -ForegroundColor $(if ($fail -eq 0) { "Green" } else { "Red" })
exit $fail
