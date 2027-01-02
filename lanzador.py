"""Asistente.exe: instala o actualiza el addon, se actualiza a si mismo y arranca el lector de teclas.

Al abrirlo:
  1. Si hay una version nueva publicada (Releases del repositorio publico en GitHub), la
     descarga, se reemplaza y vuelve a arrancar.
  2. Copia el addon que lleva dentro a la carpeta AddOns de Last Havens si falta o es mas viejo.
  3. Arranca asistente.py (lee el cuadro del addon y pulsa las teclas).

config.json (lo crea GitHub al compilar): {"repo": "usuario/Asistente"}. Repositorio publico: sin token.
(Si algun dia el repositorio pasa a privado, se puede anadir "token" de solo lectura y sigue funcionando.)
"""
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request

NOMBRE_EXE = "Asistente.exe"
API = "https://api.github.com"


# ------------------------------------------------------------------ rutas
def base():
    """Carpeta con los archivos empaquetados (dentro del .exe) o la del script."""
    return getattr(sys, "_MEIPASS", os.path.dirname(os.path.abspath(__file__)))


def congelado():
    return bool(getattr(sys, "frozen", False))


def carpeta_datos():
    """Ajustes del lanzador (ruta de AddOns elegida a mano)."""
    d = os.path.join(os.environ.get("APPDATA", os.path.expanduser("~")), "AsistenteLH")
    os.makedirs(d, exist_ok=True)
    return d


def leer_json(ruta):
    try:
        with open(ruta, encoding="utf-8-sig") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def guardar_json(ruta, datos):
    with open(ruta, "w", encoding="utf-8") as f:
        json.dump(datos, f, indent=2)


# ------------------------------------------------------------------ versiones
def version_toc(carpeta_addon):
    """Lee '## Version: x.y.z' del .toc del addon ('0' si no hay)."""
    try:
        with open(os.path.join(carpeta_addon, "Asistente.toc"), encoding="utf-8-sig") as f:
            for linea in f:
                if linea.lower().startswith("## version:"):
                    return linea.split(":", 1)[1].strip()
    except OSError:
        pass
    return "0"


def como_tupla(v):
    partes = []
    for p in v.strip().lstrip("vV").split("."):
        num = "".join(c for c in p if c.isdigit())
        partes.append(int(num) if num else 0)
    return tuple(partes + [0] * (3 - len(partes)))


VERSION = version_toc(os.path.join(base(), "Asistente"))


# ------------------------------------------------------------------ addon
def normalizar(c):
    """Acepta la carpeta AddOns, la del addon (.../AddOns/Asistente) o la del juego (con AddOns dentro)."""
    if not c:
        return c
    c = os.path.normpath(c.strip().strip('"'))
    if os.path.basename(c).lower() == "asistente":
        c = os.path.dirname(c)
    if os.path.basename(c).lower() != "addons":
        for nombre in ("AddOns", os.path.join("Interface", "AddOns")):
            if os.path.isdir(os.path.join(c, nombre)):
                return os.path.join(c, nombre)
    return c


def carpeta_addons():
    """AddOns de la aplicacion de Last Havens: %APPDATA%\\Lasthavens\\AddOns (o la elegida)."""
    ajustes_ruta = os.path.join(carpeta_datos(), "ajustes.json")
    ajustes = leer_json(ajustes_ruta)
    candidatas = [normalizar(ajustes.get("addons")),
                  os.path.join(os.environ.get("APPDATA", ""), "Lasthavens", "AddOns")]
    for c in candidatas:
        if c and os.path.isdir(c):
            if ajustes.get("addons") and c != ajustes["addons"] and c == candidatas[0]:
                ajustes["addons"] = c  # corrige una ruta pegada de mas (...\AddOns\Asistente)
                guardar_json(ajustes_ruta, ajustes)
            return c
    print("No encuentro la carpeta AddOns de Last Havens.")
    print(r"Suele estar en C:\Users\<usuario>\AppData\Roaming\Lasthavens\AddOns")
    while True:
        c = normalizar(input("Pega aqui la ruta de la carpeta AddOns (Enter para saltar): "))
        if not c:
            return None
        if os.path.isdir(c):
            ajustes["addons"] = c
            guardar_json(ajustes_ruta, ajustes)
            return c
        print("Esa carpeta no existe.")


def _igual(a, b):
    """Mismo contenido (los archivos del addon son pequenos: se comparan enteros)."""
    try:
        with open(a, "rb") as fa, open(b, "rb") as fb:
            return fa.read() == fb.read()
    except OSError:
        return False


def instalar_addon():
    """Deja AddOns\\Asistente identica a la copia que lleva el .exe, archivo por archivo.
    Antes se borraba la carpeta entera y se ponia la nueva: con el juego abierto el borrado
    podia quedarse a medias (archivos en uso) y la carpeta quedaba sin algunos archivos
    (p. ej. sin Nucleo.lua: el addon no cargaba). Ahora se comprueba siempre al abrir: si falta o
    cambia algun archivo se copia encima (con reintentos), sin borrar la carpeta."""
    origen = os.path.join(base(), "Asistente")
    if not os.path.isdir(origen):
        return
    addons = carpeta_addons()
    if not addons:
        print("Addon sin instalar: copia la carpeta Asistente a AddOns a mano.")
        return
    destino = os.path.join(addons, "Asistente")
    instalada = version_toc(destino)
    shutil.rmtree(destino + ".nuevo", ignore_errors=True)  # resto de versiones anteriores
    os.makedirs(destino, exist_ok=True)
    nuevos, malos = [], []
    for nombre in sorted(os.listdir(origen)):
        a, b = os.path.join(origen, nombre), os.path.join(destino, nombre)
        if not os.path.isfile(a) or _igual(a, b):
            continue
        for intento in range(5):
            try:
                shutil.copyfile(a, b)
                break
            except OSError:
                time.sleep(0.5)
        (nuevos if _igual(a, b) else malos).append(nombre)
    if malos:
        print("NO se pudieron copiar: " + ", ".join(malos) + ". Cierra el juego y vuelve a abrir el Asistente.")
    elif not nuevos:
        print(f"Addon al dia (version {instalada}) en {destino}")
    elif instalada == "0":
        print(f"Addon instalado (version {VERSION}) en {destino}")
    else:
        cambio = f"{instalada} -> {VERSION}" if como_tupla(instalada) != como_tupla(VERSION) else "reparado"
        print(f"Addon actualizado ({cambio}: {len(nuevos)} archivos) en {destino}. Si el juego esta abierto, escribe /reload")


# ------------------------------------------------------------------ actualizacion
class _SinRedireccion(urllib.request.HTTPRedirectHandler):
    """GitHub redirige la descarga a otro servidor que no acepta el token: se sigue a mano."""

    def redirect_request(self, *args, **kwargs):
        return None


def _pedir(url, token=None, accept="application/vnd.github+json", seguir=True):
    cab = {"User-Agent": "AsistenteLH", "Accept": accept}
    if token:
        cab["Authorization"] = "Bearer " + token
    req = urllib.request.Request(url, headers=cab)
    abridor = urllib.request.build_opener(_SinRedireccion) if not seguir else urllib.request.build_opener()
    try:
        return abridor.open(req, timeout=20)
    except urllib.error.HTTPError as e:
        if e.code in (301, 302, 303, 307, 308) and e.headers.get("Location"):
            # Descarga real, sin el token
            return urllib.request.urlopen(
                urllib.request.Request(e.headers["Location"], headers={"User-Agent": "AsistenteLH"}),
                timeout=120)
        raise


def buscar_actualizacion(cfg):
    """(version, url del .exe) si hay una version mas nueva publicada; si no, None."""
    repo, token = cfg.get("repo"), cfg.get("token")
    if not repo:
        return None
    with _pedir(f"{API}/repos/{repo}/releases/latest", token) as r:
        datos = json.load(r)
    nueva = (datos.get("tag_name") or "").lstrip("vV")
    if not nueva or como_tupla(nueva) <= como_tupla(VERSION):
        return None
    for a in datos.get("assets", []):
        if a.get("name", "").lower() == NOMBRE_EXE.lower():
            # Publico: enlace directo de descarga. Privado (con token): por la API.
            return nueva, (a["url"] if token else a.get("browser_download_url") or a["url"])
    return None


def descargar(url, token, destino):
    with _pedir(url, token, accept="application/octet-stream", seguir=not token) as r, open(destino, "wb") as f:
        shutil.copyfileobj(r, f)
    if os.path.getsize(destino) < 1_000_000:  # un .exe de PyInstaller pesa varios MB
        raise IOError("la descarga salio incompleta")


def autoactualizar():
    """Solo en el .exe: descarga la version nueva, se reemplaza y vuelve a arrancar."""
    if not congelado():
        return
    exe = sys.executable
    viejo = exe + ".old"
    try:
        os.remove(viejo)  # restos de la actualizacion anterior
    except OSError:
        pass
    cfg = leer_json(os.path.join(base(), "config.json"))
    try:
        hay = buscar_actualizacion(cfg)
    except Exception as e:  # sin internet, GitHub caido...: se sigue con esta version
        print(f"No se pudo buscar actualizaciones ({e}). Sigo con la version {VERSION}.")
        return
    if not hay:
        print(f"Asistente al dia (version {VERSION}).")
        return
    nueva, url = hay
    print(f"Descargando la version {nueva}...")
    temporal = exe + ".nuevo"
    try:
        descargar(url, cfg.get("token"), temporal)
    except Exception as e:
        print(f"No se pudo descargar la actualizacion ({e}). Sigo con la version {VERSION}.")
        try:
            os.remove(temporal)
        except OSError:
            pass
        return
    # El .exe abierto esta bloqueado (PyInstaller lo mantiene abierto mientras corre): no se puede
    # renombrar ni sobrescribir desde dentro. Lo cambia un .bat cuando este proceso se cierra.
    try:
        reemplazar_al_cerrar(exe, temporal)
    except Exception as e:
        print(f"No se pudo actualizar ({e}). Sigo con la version {VERSION}.")
        return
    print(f"Version {nueva} descargada. Se cierra y vuelve a abrir sola en unos segundos...")
    time.sleep(1)
    sys.exit(0)


def reemplazar_al_cerrar(exe, nuevo):
    """Escribe y lanza un .bat que espera a que se cierre el .exe, lo cambia por el nuevo y lo abre.
    Reintenta hasta 60 s (antivirus o el propio cierre pueden tardar); si no puede, deja el viejo."""
    bat = os.path.join(os.path.dirname(exe), "actualizar_asistente.bat")
    texto = f"""@echo off
chcp 65001 >nul
title Actualizando Asistente
echo Actualizando Asistente, espera unos segundos...
set /a n=0
:espera
timeout /t 1 /nobreak >nul
move /y "{nuevo}" "{exe}" >nul 2>&1 && goto listo
set /a n+=1
if %n% lss 60 goto espera
echo No se pudo reemplazar {os.path.basename(exe)}. Descargalo a mano de Releases.
pause
goto fin
:listo
start "" "{exe}"
:fin
del "%~f0"
"""
    with open(bat, "w", encoding="utf-8") as f:
        f.write(texto)
    # Ventana propia: se ve que esta actualizando y, si falla, el aviso (con pausa)
    flags = getattr(subprocess, "CREATE_NEW_CONSOLE", 0)
    subprocess.Popen(["cmd", "/c", bat], cwd=os.path.dirname(exe), creationflags=flags, close_fds=True)


# ------------------------------------------------------------------ inicio
def main():
    print(f"=== Asistente {VERSION} ===")
    autoactualizar()
    try:
        instalar_addon()
    except Exception as e:
        print(f"No se pudo instalar el addon ({e}).")
    print("Lector de teclas en marcha. Entra al juego y activa el asistente. Cerrar: Ctrl+C o cerrar esta ventana.\n")
    import asistente  # solo Windows: teclado y captura de pantalla
    asistente.main()


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
    except Exception as e:
        print(f"\nError: {e}")
        input("Pulsa Enter para cerrar.")
