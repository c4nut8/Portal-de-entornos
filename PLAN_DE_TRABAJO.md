# Plan de trabajo — Plataforma en la nube para prácticas de programación (Azure)

Runbook de **desarrollo y despliegue** en Azure for Students. Cada paso indica quién lo hace, el comando, cómo verificarlo y qué hacer si falla. 🚦 = puerta de confirmación: preguntar a la usuaria y esperar un sí claro.

## 0. Datos del entorno
| Dato | Valor |
|---|---|
| Nube | Azure for Students ($100 de crédito por 12 meses, sin tarjeta) |
| Servicios | AKS (nivel Free), Azure Disk, IP pública + Load Balancer |
| Imágenes | GitHub Actions → GHCR (`ghcr.io/<usuario>/practicas-entorno` y `-portal`) |
| Dominio | `<usuario>.<IP-con-guiones>.sslip.io` (HTTP) |
| Grupo de recursos / clúster | `rg-practicas-cloud` / `aks-practicas` (en `scripts/config.sh`) |
| Límites conocidos | ≈4 vCPU por región, regiones permitidas limitadas, sin aumento de cuota, **ACR Tasks bloqueado** |

## 1. Reglas de ejecución
- **Usuaria:** inicio de sesión y credenciales (Azure, GitHub), crear el repositorio de GitHub y subir los archivos, cualquier pago o conversión de suscripción.
- **Claude (con la extensión o guiando comandos):** revisar el estado de la suscripción, preparar y probar el código, ejecutar o guiar los scripts, tomar evidencias, corregir fallos.
- **🚦 Puertas:** (1) antes de `01-setup.sh` (crea el clúster, consume crédito); (2) antes de `03-deploy.sh` (publica el portal); (3) antes de `04-pruebas.sh` con más de 6 entornos; (4) antes de `99-destroy.sh`.
- **Nunca:** escribir contraseñas/tokens de la usuaria, convertir la suscripción a pago por uso, ni dejar recursos encendidos sin avisar.
- **Cloud Shell desde el navegador:** la extensión falló al escribir en terminales embebidas; lo más fiable es que la usuaria pegue los comandos y Claude interprete los resultados. Terminar cada paso con `echo FIN_OK`.

## 2. Hoja de ruta
| Fase | Contenido | Dueño | Tiempo | Hito |
|---|---|---|---|---|
| A. Desarrollo | Código, pruebas, adaptación a Azure | Claude | hecho | 22 pruebas del portal en verde, paquete `.zip` |
| B0. Pre-vuelo | Suscripción activa, crédito, GitHub | Usuaria + Claude | 20 min | Crédito visible, repo público creado |
| B1. Imágenes | GitHub Actions → GHCR | Usuaria | 15 min | Dos paquetes publicados |
| B2. Infraestructura 🚦 | `01-setup.sh` | Usuaria/Claude | 15-25 min | AKS listo, IP del ingress |
| B3. Prueba manual | `02-prueba-manual.sh` | Claude | 15 min | IDE abre, archivo persiste |
| B4. Portal 🚦 | `03-deploy.sh` y prueba de humo | Claude | 20 min | Login + entorno funcionando |
| C. Pruebas | Plan de pruebas con evidencias | Claude | 1-2 h | Tabla de resultados |
| D. Operación | Costos, apagado entre sesiones | Claude + usuaria | 30 min | Crédito revisado |
| E. Informe y demo | Informe y ensayo | Usuaria + Claude | 1-2 días | Listo para sustentar |

## Parte A — Desarrollo (estado)
- [x] Portal: login, entorno (crear/ver/apagar), panel docente, CSV, reaper. 22 pruebas con Kubernetes simulado.
- [x] Adaptación a Azure: almacenamiento `managed-csi`, `requests` bajos y `limits` altos, cuotas para ~4 vCPU, NetworkPolicy con Cilium, ingress con sonda de salud de Azure, scripts `az`.
- [x] Construcción de imágenes por GitHub Actions (ACR Tasks no está permitido).
- [ ] Mejoras para subir la nota (después de desplegar la base): HTTPS (cert-manager), métricas por estudiante, imágenes por curso, límite por usuario, panel con uso de recursos.

## Parte B — Despliegue

### B0. Pre-vuelo (usuaria)
- [ ] Entrar a `https://portal.azure.com` con la cuenta de estudiante. Menú → **Suscripciones**: debe aparecer *Azure for Students*, estado **Activa**, y en **Costos** el crédito restante.
- [ ] Si la suscripción no existe o pide verificación como estudiante, resolverlo en `https://azure.microsoft.com/free/students` (verificación con el correo `@undc.edu.pe`). No se necesita tarjeta.
- [ ] Cuenta de GitHub lista.

### B1. Imágenes (usuaria)
1. En GitHub: **New repository** → público (por ejemplo `practicas-cloud`).
2. Subir el contenido de esta carpeta a la rama `main` (arrastrando los archivos en *Add file → Upload files*, o con `git push`).
3. Pestaña **Actions** → el flujo `build-images` debe terminar en verde (≈5 min).
4. En tu perfil → **Packages**: `practicas-entorno` y `practicas-portal`. Deben ser **públicos** (heredan la visibilidad del repositorio; si salen privados: Package settings → Change visibility → Public).
5. Si falla: abrir el log del job; los errores típicos son el nombre del repo con mayúsculas o falta de permisos de Actions (Settings → Actions → General → *Read and write permissions*).

### B2. 🚦 Infraestructura — `01-setup.sh`
Pedir confirmación ("voy a crear un clúster AKS con 2 nodos; consume crédito mientras esté encendido").
```bash
# En Azure Cloud Shell (Bash)
git clone https://github.com/<usuario>/<repo>.git practicas && cd practicas
sed -i 's/CAMBIAR_USUARIO_GITHUB/<usuario-en-minusculas>/' scripts/config.sh
az account show -o table                 # suscripción Azure for Students
bash scripts/01-setup.sh 2>&1 | tee /tmp/setup.log; echo FIN_$?
```
Qué hace: registra proveedores, detecta las regiones permitidas, prueba combinaciones región/VM hasta que AKS se cree, aplica cuotas y RBAC e instala ingress-nginx. Escribe `.base_domain` y `.azure_region`.

**Verificaciones**
```bash
kubectl get nodes                                  # 2 nodos Ready
kubectl get ns practicas ingress-nginx
kubectl -n ingress-nginx get svc ingress-nginx-controller   # EXTERNAL-IP
cat .base_domain
```
**Si falla**
| Síntoma | Causa probable | Acción |
|---|---|---|
| `RequestDisallowedByPolicy` | Región no permitida | El script salta a la siguiente; si todas fallan, ver regiones permitidas en Policy → Assignments |
| `Insufficient vcpu quota` / `SkuNotAvailable` | Cuota (≈4 vCPU) o capacidad | Probar `NODE_COUNT=1` con VM de 4 vCPU (`NODE_SIZES=Standard_D4as_v5`), o otra región |
| `TasksOperationsNotAllowed` | Se usó `az acr build` | No usar ACR Tasks; las imágenes vienen de GHCR |
| `ImagePullBackOff` en los pods | Paquetes de GHCR privados | Hacerlos públicos (B1.4) |
| EXTERNAL-IP `<pending>` | Balanceador en creación | Esperar 5 min; `kubectl -n ingress-nginx describe svc ingress-nginx-controller` |

### B3. Prueba manual — `02-prueba-manual.sh`
```bash
bash scripts/02-prueba-manual.sh
```
- [ ] Abrir `http://prueba.<BASE_DOMAIN>` (clave `clave-de-prueba`), crear `hola.py` y ejecutarlo.
- [ ] `kubectl -n practicas delete pod entorno-prueba` y volver a aplicar con el script: `hola.py` sigue (persistencia).
- [ ] Apagado por inactividad: la plantilla usa 300 s; tras ~5 min sin conexiones el pod pasa a `Completed`.
- Limpieza: `kubectl -n practicas delete pod,svc,ingress,pvc -l user=prueba`.

### B4. 🚦 Portal — `03-deploy.sh`
Pedir confirmación ("voy a publicar el portal con login en Internet").
```bash
ADMIN_USER=docente bash scripts/03-deploy.sh 2>&1 | tee /tmp/deploy.log | tail -n 15
kubectl -n practicas get deploy,pods,svc,ing
kubectl -n practicas logs deploy/portal --tail=30
```
Mostrar la línea de la clave docente a la usuaria para que la guarde. **Prueba de humo** (`http://portal.<BASE_DOMAIN>`): login docente → crear `alumno1` → entrar como `alumno1` → **Iniciar entorno** (1-3 min) → abrir el enlace, ingresar la clave, crear un archivo → **Apagar** → **Iniciar** (el archivo sigue) → el panel docente lo muestra y puede apagarlo.

### B5. Cierre de cada sesión
- `bash scripts/98-detener.sh` apaga los nodos (no consumen cómputo). Reanudar con `97-iniciar.sh`.
- Al terminar el proyecto: 🚦 `bash scripts/99-destroy.sh` y confirmar en el portal que desaparezca el grupo `rg-practicas-cloud`.

## Parte C — Pruebas y evidencias
| # | Prueba | Cómo | Esperado |
|---|---|---|---|
| 1 | Memoria | En el IDE: `python3 -c "a=bytearray(3*10**9)"` | OOM del proceso; otros entornos intactos |
| 2 | CPU | `yes > /dev/null &` y `kubectl -n practicas top pod` | CPU estable ≈ 500m |
| 3 | Persistencia | Crear archivo, apagar, iniciar | El archivo sigue |
| 4 | Inactividad | Cerrar la pestaña y esperar `IDLE_SECONDS` (para la demo bajar a 300) | Pod `Completed`; recursos limpiados por el reaper en ≤1 min |
| 5 | Aislamiento | Desde un pod: `curl -m 3 http://svc-<otro>.practicas` | Sin respuesta (NetworkPolicy) |
| 6 | Cuota | Superar 12 pods | Mensaje claro en el portal |
| 7 | Carga | 🚦 `bash scripts/04-pruebas.sh 6` | Todos Ready; anotar tiempos y pods Pending si la capacidad no alcanza |
| 8 | Costos | Cost Management tras la demo | Costo estimado por hora-estudiante |
Registrar solo lo medido en `docs/resultados_pruebas.md`, con capturas.

## Parte D — Operación, costos y seguridad
- **Costos:** nodos (mientras estén encendidos) + discos + IP pública/balanceador. Revisar *Cost Management* cada 2-3 días y apagar con `98-detener.sh`.
- **Seguridad:** RBAC mínimo, NetworkPolicy, clave por entorno, PBKDF2 para contraseñas, nombres de usuario validados.
- **Limitaciones (decirlas en el informe):** HTTP sin cifrar en la demo, capacidad limitada por la cuota de estudiante, `sslip.io` es de terceros, claves del IDE visibles en el portal.

## Parte E — Informe y sustentación
- Completar `docs/informe_esqueleto.md`: arquitectura, decisiones (AKS, GHCR por restricción de ACR Tasks, requests/limits), resultados, costos, limitaciones.
- Guion de demo (8-10 min): login docente y alta; estudiante programa; apagar/reiniciar con persistencia; panel docente; prueba de límites; costos.
- Antes de sustentar: encender con `97-iniciar.sh` (o recrear) y ensayar una vez completa.

## Riesgos
| Riesgo | Mitigación |
|---|---|
| Suscripción de estudiante sin crédito o sin verificar | Comprobar en B0 antes de nada |
| Cuota de ≈4 vCPU o región sin capacidad | El script prueba combinaciones; alternativa de 1 nodo de 4 vCPU |
| Imágenes privadas en GHCR | Repo público y verificar en B1 |
| Arranque lento de entornos | Mensaje "Preparando…" y precalentar antes de la demo |
| Consumo de crédito olvidado | `98-detener.sh` y revisar costos |

## Checklist final
- [x] Código verificado (22 pruebas) y adaptado a Azure
- [ ] Suscripción y crédito comprobados (B0)
- [ ] Imágenes en GHCR (B1)
- [ ] AKS + ingress (B2)
- [ ] Entorno de prueba con límites, persistencia y apagado (B3)
- [ ] Portal publicado y probado (B4)
- [ ] Pruebas con evidencias (Parte C)
- [ ] Informe y demo (Parte E)
- [ ] Recursos apagados o destruidos (B5)
