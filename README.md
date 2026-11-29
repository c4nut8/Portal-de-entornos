# Plataforma en la nube para prácticas de programación (Azure)

Portal que aprovisiona un **entorno temporal por estudiante** (VS Code en el navegador) a partir de una imagen de contenedor, con **límites de CPU/memoria**, **archivos persistentes** y **apagado automático por inactividad**. Corre en **Azure Kubernetes Service (AKS)** con la suscripción *Azure for Students*.

```
Estudiante → Portal (FastAPI) → API de Kubernetes → Pod code-server + disco persistente (Azure Disk)
                    ↑                                   ↑
                ingress-nginx (IP pública)  ←  <usuario>.<IP-con-guiones>.sslip.io
Imágenes: GitHub Actions → GHCR (ghcr.io/<usuario>/practicas-entorno | practicas-portal)
```

## Por qué estas decisiones (Azure for Students)
- **Imágenes con GitHub Actions + GHCR:** `az acr build` (ACR Tasks) está bloqueado en suscripciones con crédito gratuito. GHCR es gratis y AKS lo descarga sin credenciales si el repositorio es público.
- **Pocos vCPU (≈4) y regiones limitadas:** el script prueba regiones y tamaños de VM hasta que uno funcione. Los entornos reservan poco (`requests` 100m/384Mi) y limitan alto (`limits` 500m/1Gi), así caben ~8-10 por clúster y el límite sigue protegiendo a los demás.
- **Control de costos:** AKS en nivel *Free*, sin monitoreo de pago, y `98-detener.sh` apaga los nodos entre sesiones. El crédito de Azure for Students es de $100 por 12 meses, sin tarjeta.

## Estructura
| Carpeta | Contenido |
|---|---|
| `image/` | Dockerfile del entorno (code-server + Python/Java/Node) |
| `k8s/` | Namespace, cuotas, NetworkPolicy, RBAC y plantillas del portal / pod de prueba |
| `portal/` | API + interfaz web (login, entorno, panel docente, reaper) |
| `scripts/` | `az` / `kubectl` / `helm` para crear, probar, detener y destruir |
| `.github/workflows/` | Construcción de imágenes |
| `docs/` | Plan de pruebas y esqueleto del informe |
| `PLAN_DE_TRABAJO.md` | Runbook completo del desarrollo y despliegue |

## Despliegue rápido
1. **GitHub:** crea un repositorio **público** y sube esta carpeta (rama `main`). La pestaña *Actions* construirá y publicará las dos imágenes (≈5 min). Comprueba que en tu perfil → *Packages* aparezcan `practicas-entorno` y `practicas-portal`.
2. **Azure Cloud Shell (Bash)** en `portal.azure.com` (icono `>_`): `git clone https://github.com/<usuario>/<repo>.git practicas && cd practicas`.
3. Edita `scripts/config.sh` → `GHCR_USER` (tu usuario de GitHub en minúsculas).
4. Ejecuta, en orden:
   ```bash
   bash scripts/01-setup.sh         # AKS, cuotas, ingress (~15 min)
   bash scripts/02-prueba-manual.sh # opcional: un entorno a mano
   bash scripts/03-deploy.sh        # portal; imprime URL y clave docente
   bash scripts/04-pruebas.sh 6     # opcional: prueba de carga
   bash scripts/98-detener.sh       # apagar nodos entre sesiones
   bash scripts/97-iniciar.sh       # volver a encender
   bash scripts/99-destroy.sh       # al terminar: borra TODO
   ```
5. Entra a `http://portal.<IP-con-guiones>.sslip.io` como docente y crea los estudiantes (uno a uno o con CSV `usuario,password`).

## Diseño
- **Un pod por estudiante** + `LimitRange` y `ResourceQuota` como red de seguridad.
- **Persistencia:** un PVC (`managed-csi`, Azure Disk) por estudiante; apagar borra pod/service/ingress pero **no el disco**.
- **Inactividad:** `code-server --idle-timeout-seconds` termina el proceso; el pod queda `Completed` y el *reaper* del portal limpia el resto. `activeDeadlineSeconds` pone un tope de horas.
- **Aislamiento:** `NetworkPolicy` (Cilium) y RBAC mínimo para el portal.

## Desarrollo local del portal
```bash
cd portal && pip install -r requirements.txt
ADMIN_USER=docente ADMIN_PASS=demo DB_PATH=./portal.db uvicorn app.main:app --reload
```
(Requiere un `kubeconfig` válido; sin él falla al importar `k8s.py`.)
