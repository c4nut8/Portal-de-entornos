#!/usr/bin/env bash
# Infraestructura en Azure: grupo de recursos, AKS, cuotas, ingress-nginx.
# Ejecutar desde la raíz del repo en Azure Cloud Shell (bash).
set -euo pipefail
source "$(dirname "$0")/config.sh"

if [[ "$GHCR_USER" == CAMBIAR_* ]]; then echo "Edita scripts/config.sh: GHCR_USER"; exit 1; fi

echo ">> Suscripción activa:"; az account show --query "{nombre:name, id:id, estado:state}" -o table

echo ">> Registrando proveedores de recursos (puede tardar unos minutos)…"
for p in Microsoft.ContainerService Microsoft.Compute Microsoft.Network Microsoft.Storage Microsoft.ManagedIdentity; do
  az provider register --namespace "$p" >/dev/null
done
for p in Microsoft.ContainerService Microsoft.Compute Microsoft.Network Microsoft.Storage; do
  until [ "$(az provider show --namespace "$p" --query registrationState -o tsv)" = "Registered" ]; do sleep 10; done
done

# Regiones permitidas por la política de la suscripción de estudiante (si se puede leer)
PERMITIDAS=$(az policy assignment list --query "[].parameters.listOfAllowedLocations.value[]" -o tsv 2>/dev/null | sort -u | tr '\n' ' ' || true)
if [ -n "${PERMITIDAS// }" ]; then
  echo ">> Regiones permitidas por la política: $PERMITIDAS"
  ORDEN=""; for r in $REGIONS; do [[ " $PERMITIDAS " == *" $r "* ]] && ORDEN="$ORDEN $r"; done
  for r in $PERMITIDAS; do [[ " $ORDEN " == *" $r "* ]] || ORDEN="$ORDEN $r"; done
  REGIONS="$ORDEN"
fi

CREADO=""
for r in $REGIONS; do
  for s in $NODE_SIZES; do
    ok=$(az vm list-skus --location "$r" --size "$s" --resource-type virtualMachines \
         --query "[?name=='$s' && length(restrictions)==\`0\`] | length(@)" -o tsv 2>/dev/null || echo 0)
    [ "${ok:-0}" -ge 1 ] || continue
    echo ">> Probando $s en $r …"
    az group create -n "$RG" -l "$r" >/dev/null 2>&1 || { echo "   región no permitida: $r"; continue 2; }
    if az aks create -g "$RG" -n "$CLUSTER" -l "$r" --tier free \
         --node-count "$NODE_COUNT" --node-vm-size "$s" --nodepool-name system \
         --network-plugin azure --network-plugin-mode overlay --network-dataplane cilium \
         --generate-ssh-keys --only-show-errors; then
      CREADO="$r $s"; break 2
    else
      echo "   falló en $r con $s (cuota o capacidad); sigo con la siguiente combinación"
    fi
  done
done
[ -n "$CREADO" ] || { echo "No se pudo crear el clúster en ninguna combinación. Revisa cuota (Suscripciones → Usos y cuotas) y regiones."; exit 1; }
echo "$CREADO" > .azure_region
echo ">> Clúster creado: $CREADO"

az aks get-credentials -g "$RG" -n "$CLUSTER" --overwrite-existing
kubectl get nodes

kubectl apply -f k8s/00-base.yaml
kubectl apply -f k8s/10-rbac.yaml

echo ">> Instalando ingress-nginx…"
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx >/dev/null 2>&1 || true
helm repo update >/dev/null
helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx -n ingress-nginx --create-namespace \
  --set controller.replicaCount=1 \
  --set controller.resources.requests.cpu=100m --set controller.resources.requests.memory=128Mi \
  --set controller.service.annotations."service\.beta\.kubernetes\.io/azure-load-balancer-health-probe-request-path"=/healthz
echo ">> Esperando la IP pública del balanceador…"
IP=""
for i in $(seq 1 60); do
  IP=$(kubectl -n ingress-nginx get svc ingress-nginx-controller -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || true)
  [ -n "$IP" ] && break; sleep 10
done
[ -n "$IP" ] || { echo "No se obtuvo IP del balanceador"; exit 1; }
echo "IP del ingress: $IP"
echo "BASE_DOMAIN=${IP//./-}.sslip.io" | tee .base_domain
