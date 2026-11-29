#!/usr/bin/env bash
# Variables comunes (Azure for Students). Edita GHCR_USER con tu usuario de GitHub (en minúsculas).
export RG="${RG:-rg-practicas-cloud}"
export CLUSTER="${CLUSTER:-aks-practicas}"
# Regiones a probar, en orden. Azure for Students limita las regiones permitidas: el script intenta leer la política.
export REGIONS="${REGIONS:-brazilsouth eastus2 southcentralus centralus westus3 francecentral uksouth}"
# Tamaños de VM candidatos (2 vCPU / 4 GB). Con ~4 vCPU de cuota caben 2 nodos.
export NODE_SIZES="${NODE_SIZES:-Standard_B2s Standard_B2as_v2 Standard_B2ls_v2 Standard_D2as_v5 Standard_D2s_v3}"
export NODE_COUNT="${NODE_COUNT:-2}"
# Imágenes: se construyen con GitHub Actions y se publican en GHCR (ACR Tasks no funciona en suscripciones de estudiante).
export GHCR_USER="${GHCR_USER:-CAMBIAR_USUARIO_GITHUB}"
export IMAGE_PREFIX="${IMAGE_PREFIX:-ghcr.io/${GHCR_USER}/practicas}"
export ENV_IMAGE="${ENV_IMAGE:-${IMAGE_PREFIX}-entorno:v1}"
export PORTAL_IMAGE="${PORTAL_IMAGE:-${IMAGE_PREFIX}-portal:v1}"
# Almacenamiento y recursos de cada entorno (requests bajos, límites altos: el límite es lo que protege a los demás)
export STORAGE_CLASS="${STORAGE_CLASS:-managed-csi}"
export STORAGE_SIZE="${STORAGE_SIZE:-4Gi}"
export ENV_CPU="${ENV_CPU:-500m}"
export ENV_MEM="${ENV_MEM:-1Gi}"
export ENV_CPU_REQ="${ENV_CPU_REQ:-100m}"
export ENV_MEM_REQ="${ENV_MEM_REQ:-384Mi}"
