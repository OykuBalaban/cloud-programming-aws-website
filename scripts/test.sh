#!/usr/bin/env bash
# Checks that the deployed site works. Run from the repo root: ./scripts/test.sh
set -uo pipefail
cd "$(dirname "$0")/.."

URL=$(terraform output -raw website_url)
ALB=$(terraform output -raw alb_dns_name)
ASG=$(terraform output -raw asg_name)
PASS=0; FAIL=0
check() { if [[ "$2" == "1" ]]; then echo "[PASS] $1  $3"; PASS=$((PASS+1)); else echo "[FAIL] $1  $3"; FAIL=$((FAIL+1)); fi; }

echo "== Testing $URL"
H=""
for i in $(seq 1 10); do
  H=$(curl -sI --max-time 15 "$URL" || true)
  [[ "$H" == *"200"* ]] && break
  echo "  attempt $i failed, waiting 30s (CloudFront may still be deploying)"; sleep 30
done
check "Site reachable"     "$([[ "$H" == *" 200"* ]] && echo 1 || echo 0)"             "$(echo "$H" | head -1 | tr -d '\r')"
check "Served by nginx"    "$([[ "$H" == *"nginx"* ]] && echo 1 || echo 0)"             "$(echo "$H" | grep -i '^server' | tr -d '\r')"
check "Through CloudFront" "$([[ "$H" == *"CloudFront"* ]] && echo 1 || echo 0)"        "$(echo "$H" | grep -i 'x-amz-cf-pop' | tr -d '\r')"
check "Page content"       "$(curl -s --max-time 15 "$URL" | grep -q 'Hello World' && echo 1 || echo 0)" ""

H2=$(curl -sI --max-time 15 "$URL")
check "Cached at edge"     "$([[ "$H2" == *"Hit from cloudfront"* ]] && echo 1 || echo 0)" "$(echo "$H2" | grep -i '^x-cache' | tr -d '\r')"

if curl -s --max-time 8 "http://$ALB" >/dev/null 2>&1; then B=0; else B=1; fi
check "ALB blocked directly" "$B" "http://$ALB"

INST=$(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$ASG" \
       --query "AutoScalingGroups[0].Instances[?HealthStatus=='Healthy'].AvailabilityZone" --output text)
N=$(echo "$INST" | wc -w); Z=$(echo "$INST" | tr '\t ' '\n' | sort -u | wc -l)
check "2+ healthy instances" "$([[ $N -ge 2 ]] && echo 1 || echo 0)" "$INST"
check "Spread over 2 AZs"    "$([[ $Z -ge 2 ]] && echo 1 || echo 0)" "$Z zones"

echo; echo "$PASS passed, $FAIL failed"
exit $FAIL
