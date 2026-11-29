# Plan de pruebas

| # | Prueba | Cómo | Resultado esperado | Evidencia |
|---|---|---|---|---|
| 1 | Límite de memoria | En el terminal del IDE: `python3 -c "a=bytearray(3*10**9)"` | El proceso muere por OOM; otros entornos no se afectan | Captura + `kubectl describe pod` |
| 2 | Límite de CPU | `yes > /dev/null &` y `kubectl top pod` | CPU estabilizada en el límite (500m) | Captura |
| 3 | Persistencia | Crear archivo → Apagar → Iniciar | El archivo sigue | Captura |
| 4 | Apagado por inactividad | Cerrar pestaña; esperar `IDLE_SECONDS` | Pod `Completed`; Service/Ingress eliminados por el reaper | `kubectl get pods` |
| 5 | Tope de horas | (opcional) bajar `MAX_HORAS` | Pod termina por `DeadlineExceeded` | `kubectl describe pod` |
| 6 | Aislamiento de red | Desde un pod: `curl http://svc-<otro>` | Bloqueado por NetworkPolicy | Salida de `curl` |
| 7 | Cuota | Crear más de 20 entornos | Rechazo claro en el portal | Captura del mensaje |
| 8 | Carga | `bash scripts/04-pruebas.sh 10` | Todos Ready; registrar tiempo medio | Tabla de tiempos |
| 9 | Costos | Facturación → Informes tras la demo | Costo por hora-estudiante estimado | Captura de informe |
