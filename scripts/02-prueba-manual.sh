#!/usr/bin/env bash
# Prueba manual de un entorno (sin portal). Se accede por el ingress: http://prueba.<BASE_DOMAIN>  (clave: clave-de-prueba)
set -euo pipefail
source "$(dirname "$0")/config.sh"; source .base_domain; export BASE_DOMAIN
envsubst < k8s/prueba-pod.yaml.tpl | kubectl apply -f -
kubectl -n practicas wait --for=condition=Ready pod/entorno-prueba --timeout=600s
echo ">> Abre: http://prueba.$BASE_DOMAIN   (clave: clave-de-prueba)"
echo ">> Limpieza: kubectl -n practicas delete pod,svc,ingress,pvc -l user=prueba"
