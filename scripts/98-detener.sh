#!/usr/bin/env bash
# Apaga el clúster para no gastar crédito de cómputo entre sesiones (conserva discos, ingress y portal).
set -euo pipefail
source "$(dirname "$0")/config.sh"
az aks stop -g "$RG" -n "$CLUSTER"
echo "Clúster detenido. Los discos y la IP pública siguen existiendo (costo pequeño). Para reanudar: bash scripts/97-iniciar.sh"
