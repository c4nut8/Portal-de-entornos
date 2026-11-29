# Prueba manual de un entorno (Fase 6). scripts/02-prueba-manual.sh la rellena con envsubst.
apiVersion: v1
kind: PersistentVolumeClaim
metadata: { name: disco-prueba, namespace: practicas, labels: { user: prueba } }
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: ${STORAGE_CLASS}
  resources: { requests: { storage: ${STORAGE_SIZE} } }
---
apiVersion: v1
kind: Pod
metadata:
  name: entorno-prueba
  namespace: practicas
  labels: { app: entorno, user: prueba }
spec:
  restartPolicy: Never
  activeDeadlineSeconds: 14400
  securityContext: { runAsUser: 1000, fsGroup: 1000 }
  containers:
  - name: ide
    image: ${ENV_IMAGE}
    args: ["--bind-addr","0.0.0.0:8080","--idle-timeout-seconds","300","/home/coder/project"]
    env: [{ name: PASSWORD, value: "clave-de-prueba" }]
    ports: [{ containerPort: 8080 }]
    readinessProbe:
      httpGet: { path: /healthz, port: 8080 }
      periodSeconds: 3
    resources:
      requests: { cpu: ${ENV_CPU_REQ}, memory: ${ENV_MEM_REQ} }
      limits:   { cpu: ${ENV_CPU}, memory: ${ENV_MEM} }
    volumeMounts: [{ name: trabajo, mountPath: /home/coder/project }]
  volumes:
  - name: trabajo
    persistentVolumeClaim: { claimName: disco-prueba }
---
apiVersion: v1
kind: Service
metadata: { name: svc-prueba, namespace: practicas, labels: { user: prueba } }
spec:
  selector: { app: entorno, user: prueba }
  ports: [{ port: 80, targetPort: 8080 }]
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: ing-prueba
  namespace: practicas
  labels: { user: prueba }
  annotations:
    nginx.ingress.kubernetes.io/proxy-read-timeout: "3600"
    nginx.ingress.kubernetes.io/proxy-send-timeout: "3600"
spec:
  ingressClassName: nginx
  rules:
  - host: prueba.${BASE_DOMAIN}
    http:
      paths:
      - path: /
        pathType: Prefix
        backend: { service: { name: svc-prueba, port: { number: 80 } } }
