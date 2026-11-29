import asyncio, csv, io, os
from fastapi import FastAPI, File, Form, HTTPException, Request, UploadFile
from fastapi.responses import JSONResponse, RedirectResponse
from fastapi.templating import Jinja2Templates
from starlette.middleware.sessions import SessionMiddleware

from . import db, k8s

app = FastAPI(title="Plataforma de prácticas de programación")
app.add_middleware(SessionMiddleware, secret_key=os.environ.get("SECRET_KEY", "cambiar-en-produccion"),
                   max_age=8 * 3600, same_site="lax")
plantillas = Jinja2Templates(directory="templates")


@app.on_event("startup")
async def _inicio():
    db.init()

    async def bucle():
        while True:
            try:
                await asyncio.to_thread(k8s.reaper)
            except Exception as e:                      # el reaper nunca debe tumbar el portal
                print("reaper:", e, flush=True)
            await asyncio.sleep(60)
    asyncio.create_task(bucle())


def _usuario(request: Request):
    uid = request.session.get("uid")
    if not uid:
        raise HTTPException(401, "No autenticado")
    return {"id": uid, "rol": request.session.get("rol", "estudiante")}


def _docente(request: Request):
    u = _usuario(request)
    if u["rol"] != "docente":
        raise HTTPException(403, "Solo docentes")
    return u


@app.get("/")
def inicio(request: Request):
    if not request.session.get("uid"):
        return RedirectResponse("/login")
    return plantillas.TemplateResponse(request, "index.html", {
        "uid": request.session["uid"], "rol": request.session.get("rol")})


@app.get("/login")
def login_form(request: Request):
    return plantillas.TemplateResponse(request, "login.html", {"error": None})


@app.post("/login")
def login(request: Request, usuario: str = Form(...), password: str = Form(...)):
    u = db.verificar(usuario.strip().lower(), password)
    if not u:
        return plantillas.TemplateResponse(request, "login.html",
                                           {"error": "Usuario o contraseña incorrectos"}, status_code=401)
    request.session.update(uid=u["id"], rol=u["rol"])
    return RedirectResponse("/", status_code=303)


@app.post("/logout")
def logout(request: Request):
    request.session.clear()
    return RedirectResponse("/login", status_code=303)


# ---- Entorno del estudiante -------------------------------------------------
@app.get("/entorno")
def ver(request: Request):
    return k8s.estado(_usuario(request)["id"])


@app.post("/entorno")
def crear(request: Request):
    uid = _usuario(request)["id"]
    try:
        return k8s.iniciar(uid)
    except Exception as e:                              # p. ej. cuota excedida (403 Forbidden)
        msg = "Se alcanzó el máximo de entornos simultáneos. Intenta en unos minutos." \
            if "exceeded quota" in str(e) else f"No se pudo iniciar: {e}"
        raise HTTPException(409, msg)


@app.delete("/entorno")
def apagar(request: Request):
    k8s.detener(_usuario(request)["id"])
    return {"estado": "Detenido"}


# ---- Administración (docente) ----------------------------------------------
@app.get("/admin/entornos")
def admin_entornos(request: Request):
    _docente(request)
    return k8s.listar_activos()


@app.get("/admin/usuarios")
def admin_usuarios(request: Request):
    _docente(request)
    return db.listar()


@app.post("/admin/usuarios")
def admin_crear(request: Request, usuario: str = Form(...), password: str = Form(...),
                rol: str = Form("estudiante")):
    _docente(request)
    try:
        db.crear(usuario.strip().lower(), password, rol)
    except ValueError as e:
        raise HTTPException(400, str(e))
    return {"ok": True}


@app.post("/admin/usuarios/csv")
async def admin_csv(request: Request, archivo: UploadFile = File(...)):
    """CSV con columnas: usuario,password"""
    _docente(request)
    texto = (await archivo.read()).decode("utf-8-sig")
    creados, errores = 0, []
    for fila in csv.DictReader(io.StringIO(texto)):
        try:
            db.crear(fila["usuario"].strip().lower(), fila["password"])
            creados += 1
        except Exception as e:
            errores.append(f'{fila.get("usuario")}: {e}')
    return {"creados": creados, "errores": errores}


@app.delete("/admin/entorno/{uid}")
def admin_apagar(request: Request, uid: str):
    _docente(request)
    k8s.detener(uid)
    return {"estado": "Detenido"}


@app.get("/healthz")
def salud():
    return JSONResponse({"ok": True})
