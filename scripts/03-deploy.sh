#!/usr/bin/env bash
# Despliega el portal (las imágenes ya deben estar en GHCR: ver README, paso GitHub Actions).
set -euo pipefail
source "$(dirname "$0")/config.sh"; source .base_domain; export BASE_DOMAIN
ADMIN_USER="${ADMIN_USER:-docente}"
ADMIN_PASS="${ADMIN_PASS:-$(openssl rand -base64 12 | tr -d '=+/')}"
kubectl -n practicas create secret generic portal-secretos \
  --from-literal=SECRET_KEY="$(openssl rand -hex 24)" \
  --from-literal=ADMIN_USER="$ADMIN_USER" --from-literal=ADMIN_PASS="$ADMIN_PASS" \
  --dry-run=client -o yaml | kubectl apply -f -
envsubst < k8s/20-portal.yaml.tpl | kubectl apply -f -
kubectl -n practicas rollout status deploy/portal --timeout=300s
echo; echo "Portal:  http://portal.$BASE_DOMAIN"
echo "Docente: $ADMIN_USER / $ADMIN_PASS   (guárdalo; crea los estudiantes desde el panel docente)"
