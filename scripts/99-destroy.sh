#!/usr/bin/env bash
# Borra TODO (clúster, discos, IP, balanceador) eliminando el grupo de recursos. Irreversible.
set -euo pipefail
source "$(dirname "$0")/config.sh"
read -r -p "Esto borra el grupo $RG con todo su contenido. Escribe BORRAR para continuar: " c
[ "$c" = "BORRAR" ] || { echo "Cancelado"; exit 1; }
az group delete -n "$RG" --yes --no-wait
echo "Eliminación iniciada (tarda unos minutos). Verifica en el portal que el grupo $RG desaparezca."
