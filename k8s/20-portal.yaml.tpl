# Plantilla: scripts/03-deploy.sh la rellena con envsubst
apiVersion: v1
kind: PersistentVolumeClaim
metadata: { name: portal-datos, namespace: practicas }
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: ${STORAGE_CLASS}
  resources: { requests: { storage: 4Gi } }
---
apiVersion: apps/v1
kind: Deployment
metadata: { name: portal, namespace: practicas }
spec:
  replicas: 1
  strategy: { type: Recreate }
  selector: { matchLabels: { app: portal } }
  template:
    metadata: { labels: { app: portal } }
    spec:
      serviceAccountName: portal
      containers:
      - name: portal
        image: ${PORTAL_IMAGE}
        ports: [{ containerPort: 8000 }]
        env:
        - { name: BASE_DOMAIN,   value: "${BASE_DOMAIN}" }
        - { name: ENV_IMAGE,     value: "${ENV_IMAGE}" }
        - { name: ENV_CPU,       value: "${ENV_CPU}" }
        - { name: ENV_MEM,       value: "${ENV_MEM}" }
        - { name: ENV_CPU_REQ,   value: "${ENV_CPU_REQ}" }
        - { name: ENV_MEM_REQ,   value: "${ENV_MEM_REQ}" }
        - { name: STORAGE_CLASS, value: "${STORAGE_CLASS}" }
        - { name: STORAGE_SIZE,  value: "${STORAGE_SIZE}" }
        - { name: IDLE_SECONDS,  value: "1800" }
        - { name: DB_PATH,       value: "/data/portal.db" }
        envFrom:
        - secretRef: { name: portal-secretos }
        readinessProbe:
          httpGet: { path: /healthz, port: 8000 }
        resources:
          requests: { cpu: 100m, memory: 192Mi }
          limits:   { cpu: 250m, memory: 384Mi }
        volumeMounts: [{ name: datos, mountPath: /data }]
      volumes:
      - name: datos
        persistentVolumeClaim: { claimName: portal-datos }
---
apiVersion: v1
kind: Service
metadata: { name: portal, namespace: practicas }
spec:
  selector: { app: portal }
  ports: [{ port: 80, targetPort: 8000 }]
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata: { name: portal, namespace: practicas }
spec:
  ingressClassName: nginx
  rules:
  - host: portal.${BASE_DOMAIN}
    http:
      paths:
      - path: /
        pathType: Prefix
        backend: { service: { name: portal, port: { number: 80 } } }
