"""Usuarios en SQLite con hash PBKDF2 (solo biblioteca estándar)."""
import hashlib, hmac, os, re, secrets, sqlite3

DB_PATH = os.environ.get("DB_PATH", "portal.db")
UID_RE = re.compile(r"^[a-z0-9]([a-z0-9-]{0,28}[a-z0-9])?$")  # válido como nombre DNS/K8s


def _con():
    con = sqlite3.connect(DB_PATH)
    con.row_factory = sqlite3.Row
    return con


def init():
    with _con() as c:
        c.execute("""CREATE TABLE IF NOT EXISTS usuarios(
            id TEXT PRIMARY KEY, hash TEXT NOT NULL, rol TEXT NOT NULL DEFAULT 'estudiante')""")
    admin, pw = os.environ.get("ADMIN_USER"), os.environ.get("ADMIN_PASS")
    if admin and pw and not obtener(admin):
        crear(admin, pw, "docente")


def _hash(pw, salt=None):
    salt = salt or secrets.token_hex(8)
    h = hashlib.pbkdf2_hmac("sha256", pw.encode(), salt.encode(), 200_000).hex()
    return f"{salt}${h}"


def crear(uid, pw, rol="estudiante"):
    if not UID_RE.match(uid):
        raise ValueError("Usuario inválido: use minúsculas, números y guiones (máx. 30).")
    if rol not in ("estudiante", "docente"):
        raise ValueError("Rol inválido")
    with _con() as c:
        c.execute("INSERT OR REPLACE INTO usuarios(id,hash,rol) VALUES(?,?,?)", (uid, _hash(pw), rol))


def obtener(uid):
    with _con() as c:
        return c.execute("SELECT * FROM usuarios WHERE id=?", (uid,)).fetchone()


def verificar(uid, pw):
    u = obtener(uid)
    if not u:
        return None
    salt, _ = u["hash"].split("$")
    return u if hmac.compare_digest(_hash(pw, salt), u["hash"]) else None


def listar():
    with _con() as c:
        return [dict(r) for r in c.execute("SELECT id, rol FROM usuarios ORDER BY id")]
