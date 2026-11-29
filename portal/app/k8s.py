"""Ciclo de vida de los entornos: Pod + Service + Ingress + Secret por estudiante; PVC persistente."""
import os, secrets, time
from kubernetes import client, config

try:
    config.load_incluster_config()
except config.ConfigException:          # desarrollo local con kubectl configurado
    config.load_kube_config()

core, net = client.CoreV1Api(), client.NetworkingV1Api()
NS = "practicas"
BASE = os.environ.get("BASE_DOMAIN", "127-0-0-1.sslip.io")
IMAGE = os.environ.get("ENV_IMAGE", "codercom/code-server:latest")
CPU = os.environ.get("ENV_CPU", "500m")          # límite de CPU del entorno
MEM = os.environ.get("ENV_MEM", "1Gi")           # límite de memoria del entorno
CPU_REQ = os.environ.get("ENV_CPU_REQ", "100m")  # reserva (permite más entornos por nodo)
MEM_REQ = os.environ.get("ENV_MEM_REQ", "384Mi")
STORAGE_CLASS = os.environ.get("STORAGE_CLASS", "managed-csi")   # AKS: Azure Disk
STORAGE_SIZE = os.environ.get("STORAGE_SIZE", "4Gi")
IDLE = os.environ.get("IDLE_SECONDS", "1800")
MAX_HORAS = int(os.environ.get("MAX_HORAS", "4"))


def _labels(uid):
    return {"app": "entorno", "user": uid}


def _ignorar_404(fn, *a, **kw):
    try:
        return fn(*a, **kw)
    except client.ApiException as e:
        if e.status == 404:
            return None
        raise


def _pod(uid):
    return _ignorar_404(core.read_namespaced_pod, f"ide-{uid}", NS)


def asegurar_disco(uid):
    if _ignorar_404(core.read_namespaced_persistent_volume_claim, f"disco-{uid}", NS):
        return
    core.create_namespaced_persistent_volume_claim(NS, client.V1PersistentVolumeClaim(
        metadata=client.V1ObjectMeta(name=f"disco-{uid}", labels=_labels(uid)),
        spec=client.V1PersistentVolumeClaimSpec(
            access_modes=["ReadWriteOnce"], storage_class_name=STORAGE_CLASS,
            resources=client.V1VolumeResourceRequirements(requests={"storage": STORAGE_SIZE}))))


def clave(uid):
    s = _ignorar_404(core.read_namespaced_secret, f"clave-{uid}", NS)
    if not s:
        return None
    import base64
    return base64.b64decode(s.data["PASSWORD"]).decode()


def estado(uid):
    pod = _pod(uid)
    if not pod or pod.metadata.deletion_timestamp or pod.status.phase in ("Succeeded", "Failed"):
        return {"estado": "Detenido"}
    corriendo = pod.status.phase == "Running" and all(
        cs.ready for cs in (pod.status.container_statuses or []))
    return {"estado": "Corriendo" if corriendo else "Pendiente",
            "url": f"http://{uid}.{BASE}", "clave": clave(uid),
            "cpu": CPU, "memoria": MEM, "inactividad_s": int(IDLE)}


def _esperar_sin_pod(uid, timeout=60):
    t0 = time.time()
    while _pod(uid) and time.time() - t0 < timeout:
        time.sleep(2)


def iniciar(uid):
    if estado(uid)["estado"] in ("Corriendo", "Pendiente"):
        return estado(uid)
    detener(uid)                       # limpia restos de una sesión anterior
    _esperar_sin_pod(uid)
    asegurar_disco(uid)
    core.create_namespaced_secret(NS, client.V1Secret(
        metadata=client.V1ObjectMeta(name=f"clave-{uid}", labels=_labels(uid)),
        string_data={"PASSWORD": secrets.token_urlsafe(9)}))
    core.create_namespaced_pod(NS, client.V1Pod(
        metadata=client.V1ObjectMeta(name=f"ide-{uid}", labels=_labels(uid)),
        spec=client.V1PodSpec(
            restart_policy="Never", active_deadline_seconds=MAX_HORAS * 3600,
            security_context=client.V1PodSecurityContext(run_as_user=1000, fs_group=1000),
            containers=[client.V1Container(
                name="ide", image=IMAGE,
                args=["--bind-addr", "0.0.0.0:8080", "--idle-timeout-seconds", IDLE,
                      "/home/coder/project"],
                env_from=[client.V1EnvFromSource(
                    secret_ref=client.V1SecretEnvSource(name=f"clave-{uid}"))],
                ports=[client.V1ContainerPort(container_port=8080)],
                readiness_probe=client.V1Probe(
                    http_get=client.V1HTTPGetAction(path="/healthz", port=8080),
                    period_seconds=3),
                resources=client.V1ResourceRequirements(
                    requests={"cpu": CPU_REQ, "memory": MEM_REQ}, limits={"cpu": CPU, "memory": MEM}),
                volume_mounts=[client.V1VolumeMount(name="trabajo", mount_path="/home/coder/project")])],
            volumes=[client.V1Volume(name="trabajo",
                persistent_volume_claim=client.V1PersistentVolumeClaimVolumeSource(
                    claim_name=f"disco-{uid}"))])))
    core.create_namespaced_service(NS, client.V1Service(
        metadata=client.V1ObjectMeta(name=f"svc-{uid}", labels=_labels(uid)),
        spec=client.V1ServiceSpec(selector=_labels(uid),
            ports=[client.V1ServicePort(port=80, target_port=8080)])))
    net.create_namespaced_ingress(NS, client.V1Ingress(
        metadata=client.V1ObjectMeta(name=f"ing-{uid}", labels=_labels(uid), annotations={
            "nginx.ingress.kubernetes.io/proxy-read-timeout": "3600",
            "nginx.ingress.kubernetes.io/proxy-send-timeout": "3600"}),
        spec=client.V1IngressSpec(ingress_class_name="nginx", rules=[client.V1IngressRule(
            host=f"{uid}.{BASE}",
            http=client.V1HTTPIngressRuleValue(paths=[client.V1HTTPIngressPath(
                path="/", path_type="Prefix",
                backend=client.V1IngressBackend(service=client.V1IngressServiceBackend(
                    name=f"svc-{uid}", port=client.V1ServiceBackendPort(number=80))))]))])))
    return estado(uid)


def detener(uid, borrar_disco=False):
    """Apaga el entorno. El disco (PVC) se conserva salvo borrar_disco=True."""
    _ignorar_404(net.delete_namespaced_ingress, f"ing-{uid}", NS)
    _ignorar_404(core.delete_namespaced_service, f"svc-{uid}", NS)
    _ignorar_404(core.delete_namespaced_pod, f"ide-{uid}", NS)
    _ignorar_404(core.delete_namespaced_secret, f"clave-{uid}", NS)
    if borrar_disco:
        _ignorar_404(core.delete_namespaced_persistent_volume_claim, f"disco-{uid}", NS)


def reaper():
    """Limpia Service/Ingress/Secret de entornos cuyo pod ya terminó (inactividad o tope de horas)."""
    vivos = set()
    for p in core.list_namespaced_pod(NS, label_selector="app=entorno").items:
        uid = p.metadata.labels["user"]
        if p.status.phase in ("Succeeded", "Failed"):
            detener(uid)
        else:
            vivos.add(uid)
    for s in core.list_namespaced_service(NS, label_selector="app=entorno").items:
        uid = s.metadata.labels["user"]
        if uid not in vivos and not _pod(uid):
            detener(uid)


def listar_activos():
    out = []
    for p in core.list_namespaced_pod(NS, label_selector="app=entorno").items:
        out.append({"usuario": p.metadata.labels["user"], "fase": p.status.phase,
                    "inicio": p.metadata.creation_timestamp.isoformat()
                              if p.metadata.creation_timestamp else None,
                    "cpu": CPU, "memoria": MEM})
    return out
