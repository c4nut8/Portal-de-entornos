# Informe — Plataforma en la nube para prácticas de programación

1. **Problema y objetivos**
2. **Arquitectura** (diagrama) y justificación de AKS (Azure Kubernetes Service) frente a alternativas (Docker en una VM, Cloud Run, JupyterHub)
3. **Diseño:** ciclo de vida del entorno, límites de recursos, persistencia, apagado automático
4. **Implementación:** imagen, manifiestos, API, interfaz, reaper (fragmentos clave)
5. **Pruebas y resultados:** tabla de `plan_de_pruebas.md` con capturas
6. **Costos y escalabilidad:** costo por hora-estudiante, capacidad con la cuota actual, cómo crecer
7. **Seguridad:** RBAC, NetworkPolicy, claves por entorno, límites de cuota
8. **Conclusiones y trabajo futuro:** HTTPS (cert-manager), SSO institucional, imágenes por curso, precalentamiento de nodos
