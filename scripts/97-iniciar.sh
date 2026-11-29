#!/usr/bin/env bash
# Vuelve a encender el clúster (tras 98-detener.sh).
set -euo pipefail
source "$(dirname "$0")/config.sh"
az aks start -g "$RG" -n "$CLUSTER"
az aks get-credentials -g "$RG" -n "$CLUSTER" --overwrite-existing
kubectl get nodes; kubectl -n ingress-nginx get svc ingress-nginx-controller
echo "Comprueba que la EXTERNAL-IP sea la misma de .base_domain; si cambió, actualiza ese archivo."
