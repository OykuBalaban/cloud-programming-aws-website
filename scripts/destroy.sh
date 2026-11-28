#!/usr/bin/env bash
# Removes everything Terraform created. Run from the repo root: ./scripts/destroy.sh
set -euo pipefail
cd "$(dirname "$0")/.."
echo "== terraform destroy (takes about 5-8 minutes)"
terraform destroy -input=false -auto-approve
echo "All resources removed."
