#!/usr/bin/env bash
# Builds the whole infrastructure. Run from the repo root: ./scripts/deploy.sh [email] [--waf]
set -euo pipefail
cd "$(dirname "$0")/.."

EMAIL="${1:-}"
WAF="false"
[[ "${2:-}" == "--waf" || "${1:-}" == "--waf" ]] && WAF="true"

echo "== Checking tools"
for t in terraform aws; do
  command -v "$t" >/dev/null || { echo "$t is not installed or not in PATH."; exit 1; }
done
terraform -version | head -1

echo "== Checking AWS login"
WHO=$(aws sts get-caller-identity --output text --query Arn 2>/dev/null || true)
[[ -n "$WHO" ]] || { echo "AWS CLI is not configured. Run 'aws configure' first."; exit 1; }
echo "Logged in as $WHO"

if [[ ! -f terraform.tfvars ]]; then
  if [[ -z "$EMAIL" || "$EMAIL" == "--waf" ]]; then read -rp "E-mail address for CloudWatch alarms: " EMAIL; fi
  printf 'alert_email = "%s"\nenable_waf  = %s\n' "$EMAIL" "$WAF" > terraform.tfvars
  echo "Created terraform.tfvars"
fi

echo "== terraform init";     terraform init -input=false
echo "== terraform validate"; terraform validate
echo "== terraform apply (takes 5-10 minutes)"
terraform apply -input=false -auto-approve

echo
echo "Done. Website: $(terraform output -raw website_url)"
echo "CloudFront needs a few more minutes before the address works."
echo "Check your inbox and confirm the SNS subscription mail."
echo "Run ./scripts/test.sh to verify, ./scripts/destroy.sh to remove everything."
