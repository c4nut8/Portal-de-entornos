#!/usr/bin/env bash
# Prueba de carga: crea N pods de entorno (sin portal) y mide el tiempo hasta Ready.
set -euo pipefail
source "$(dirname "$0")/config.sh"
N="${1:-6}"; start=$(date +%s)
for i in $(seq 1 "$N"); do
cat <<YAML | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata: { name: ide-carga$i, namespace: practicas, labels: { app: entorno, user: carga$i } }
spec:
  restartPolicy: Never
  securityContext: { runAsUser: 1000, fsGroup: 1000 }
  containers:
  - name: ide
    image: ${ENV_IMAGE}
    args: ["--bind-addr","0.0.0.0:8080","--auth","none","/home/coder/project"]
    resources:
      requests: { cpu: ${ENV_CPU_REQ}, memory: ${ENV_MEM_REQ} }
      limits:   { cpu: ${ENV_CPU}, memory: ${ENV_MEM} }
YAML
done
for i in $(seq 1 "$N"); do
  kubectl -n practicas wait --for=condition=Ready "pod/ide-carga$i" --timeout=600s || echo "carga$i NO llegó a Ready"
  echo "carga$i listo a los $(( $(date +%s) - start )) s"
done
kubectl -n practicas get pods -o wide
echo "Limpiar: kubectl -n practicas delete pod -l 'user in ($(seq -s, -f 'carga%g' 1 "$N"))'"
