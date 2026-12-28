"""Lee el cuadro del addon Asistente y pulsa la tecla. Solo Windows.
pip install mss
Activar y pausar se hace dentro del juego. Cerrar: Ctrl+C.

Las teclas son solo del teclado numerico, sin Ctrl+numeros ni teclas F
(Alt+* - + . / son las 5 de la caza de mision):
en el navegador Ctrl+numero cambia de pestana, Ctrl+mas/menos hace zoom y
las teclas F recargan, abren menus o ponen pantalla completa.
"""
import ctypes
import time
from ctypes import wintypes

import mss

user32 = ctypes.windll.user32


def escala_por_monitor():
    """Coordenadas reales (pixeles fisicos) en TODOS los monitores, aunque tengan distinta escala
    (p. ej. portatil al 125% y otra pantalla al 100%). Con SetProcessDPIAware (solo la escala del
    monitor principal) la ventana en la otra pantalla daba coordenadas que no coincidian con la
    captura y la marca no aparecia. Solo se puede fijar una vez por proceso: va antes de mss."""
    try:  # Windows 10 1703+: por monitor v2
        user32.SetProcessDpiAwarenessContext.restype = wintypes.BOOL
        if user32.SetProcessDpiAwarenessContext(ctypes.c_void_p(-4)):
            return
    except (AttributeError, OSError):
        pass
    try:  # Windows 8.1+: por monitor
        if ctypes.windll.shcore.SetProcessDpiAwareness(2) == 0:
            return
    except (AttributeError, OSError):
        pass
    user32.SetProcessDPIAware()


escala_por_monitor()
user32.GetForegroundWindow.restype = wintypes.HWND

# ---------------------------------------------------------------- teclado
ULONG_PTR = ctypes.c_size_t


class KEYBDINPUT(ctypes.Structure):
    _fields_ = [("wVk", wintypes.WORD), ("wScan", wintypes.WORD), ("dwFlags", wintypes.DWORD),
                ("time", wintypes.DWORD), ("dwExtraInfo", ULONG_PTR)]


class MOUSEINPUT(ctypes.Structure):
    _fields_ = [("dx", wintypes.LONG), ("dy", wintypes.LONG), ("mouseData", wintypes.DWORD),
                ("dwFlags", wintypes.DWORD), ("time", wintypes.DWORD), ("dwExtraInfo", ULONG_PTR)]


class _UNION(ctypes.Union):
    _fields_ = [("ki", KEYBDINPUT), ("mi", MOUSEINPUT)]


class INPUT(ctypes.Structure):
    _fields_ = [("type", wintypes.DWORD), ("u", _UNION)]


SCANCODE, EXTENDIDA, SOLTAR = 0x0008, 0x0001, 0x0002


def tecla(scan, extendida=False, soltar=False):
    flags = SCANCODE | (EXTENDIDA if extendida else 0) | (SOLTAR if soltar else 0)
    ev = INPUT(type=1, u=_UNION(ki=KEYBDINPUT(0, scan, flags, 0, 0)))
    user32.SendInput(1, ctypes.byref(ev), ctypes.sizeof(INPUT))


# codigo de cada tecla: (scan, extendida)
NUM = {i: (s, False) for i, s in enumerate((0x52, 0x4F, 0x50, 0x51, 0x4B, 0x4C, 0x4D, 0x47, 0x48, 0x49))}
POR, MENOS, MAS, PUNTO, DIV = (0x37, False), (0x4A, False), (0x4E, False), (0x53, False), (0x35, True)
CTRL, SHIFT, ALT = (0x1D, False), (0x2A, False), (0x38, False)

# Mismo orden que TECLAS en Nucleo.lua (29 teclas)
TECLAS = ([((), NUM[i]) for i in range(10)]
          + [((), k) for k in (POR, MENOS, MAS, PUNTO, DIV)]
          + [((SHIFT,), k) for k in (POR, MENOS, MAS, DIV)]
          + [((CTRL,), k) for k in (POR, DIV, PUNTO)]
          + [((CTRL, SHIFT), k) for k in (POR, DIV)]
          + [((ALT,), k) for k in (POR, MENOS, MAS, PUNTO, DIV)])
NOMBRES = ([f"num{i}" for i in range(10)] + ["num*", "num-", "num+", "num.", "num/"]
           + ["shift+num*", "shift+num-", "shift+num+", "shift+num/"]
           + ["ctrl+num*", "ctrl+num/", "ctrl+num."] + ["ctrl+shift+num*", "ctrl+shift+num/"]
           + ["alt+num*", "alt+num-", "alt+num+", "alt+num.", "alt+num/"])


def bloq_num_encendido():
    """Con Bloq Num apagado el teclado numerico manda flechas: hay que encenderlo."""
    if not user32.GetKeyState(0x90) & 1:
        user32.keybd_event(0x90, 0x45, 1, 0)
        user32.keybd_event(0x90, 0x45, 3, 0)
        time.sleep(0.02)


def bajar(n):
    mods, (scan, ext) = TECLAS[n - 1]
    for m in mods:
        tecla(*m)
    tecla(scan, ext)


def subir(n):
    mods, (scan, ext) = TECLAS[n - 1]
    tecla(scan, ext, soltar=True)
    for m in reversed(mods):
        tecla(*m, soltar=True)


def pulsar(n):
    bajar(n)
    time.sleep(0.02)
    subir(n)


# ---------------------------------------------------------------- pantalla
def decodificar(rgb):
    """Senal: R = boton de foco previo (0-5; 6 = mantener la tecla pulsada), G = fila (0-6),
    B = columna (0-5); pasos de 40."""
    vals = [round(c / 40) for c in rgb]
    if any(abs(c - v * 40) > 8 or v > tope for c, v, tope in zip(rgb, vals, (6, 6, 5))):
        return None
    foco, fila, col = vals
    if not fila or not col:
        return 0, 0
    return foco, (fila - 1) * 5 + col


def es_marca(rgb):
    return all(abs(c - d) <= 6 for c, d in zip(rgb, (240, 0, 120)))


def origen(hwnd):
    """Esquina y tamano del interior de la ventana, en coordenadas de pantalla."""
    p, rect = wintypes.POINT(0, 0), wintypes.RECT()
    user32.ClientToScreen(hwnd, ctypes.byref(p))
    user32.GetClientRect(hwnd, ctypes.byref(rect))
    return p.x, p.y, rect.right, rect.bottom


def buscar(captura, hwnd):
    """Posicion (relativa a la ventana) de la marca fija del addon."""
    x0, y0, ancho, alto = origen(hwnd)
    if ancho < 40 or alto < 20:
        return None
    img = captura.grab({"left": x0, "top": y0, "width": ancho, "height": alto})
    for y in range(0, img.height - 4, 4):
        for x in range(0, img.width - 4, 4):
            if es_marca(img.pixel(x, y)) and es_marca(img.pixel(x + 4, y + 4)):
                while x > 0 and es_marca(img.pixel(x - 1, y)):
                    x -= 1
                return x, y
    return None


def leer(captura, hwnd, pos):
    """Senal del addon, o None si la marca ya no esta donde estaba."""
    x0, y0, _, _ = origen(hwnd)
    zona = {"left": x0 + pos[0] - 4, "top": y0 + pos[1], "width": 8, "height": 1}
    img = captura.grab(zona)
    if not es_marca(img.pixel(5, 0)):
        return None
    return decodificar(img.pixel(0, 0))


def avisar_sin_marca(captura, hwnd):
    """Una vez: donde cree que esta la ventana y que monitores ve, para saber que falla."""
    x0, y0, ancho, alto = origen(hwnd)
    print(f"No encuentro la marca del addon. Ventana del frente: x={x0} y={y0} {ancho}x{alto}.")
    for i, m in enumerate(captura.monitors[1:], 1):
        print(f"  Monitor {i}: x={m['left']} y={m['top']} {m['width']}x{m['height']}")
    print("  Comprueba que el juego este al frente y el asistente activo (/asis).")


def main():
    posiciones, busquedas = {}, {}
    sin_marca, avisado = time.monotonic(), False
    ultimo, anterior = 0.0, None
    mantenida = None  # tecla que se esta manteniendo pulsada (girar en la caza)

    def soltar_mantenida():
        nonlocal mantenida
        if mantenida:
            subir(mantenida)
            mantenida = None
    print("Esperando al addon. Deja el juego al frente.")
    try:
        with mss.mss() as captura:
            while True:
                time.sleep(0.05)
                hwnd = user32.GetForegroundWindow()
                if not hwnd:
                    soltar_mantenida()
                    continue
                pos = posiciones.get(hwnd)
                senal = leer(captura, hwnd, pos) if pos else None
                if senal is None:
                    soltar_mantenida()
                    if time.monotonic() - busquedas.get(hwnd, 0) > 2:
                        busquedas[hwnd] = time.monotonic()
                        posiciones[hwnd] = buscar(captura, hwnd)
                        if posiciones[hwnd] and not pos:
                            print("Addon encontrado.")
                            sin_marca, avisado = time.monotonic(), False
                        elif not posiciones[hwnd] and not avisado and time.monotonic() - sin_marca > 20:
                            avisar_sin_marca(captura, hwnd)
                            avisado = True
                    continue
                foco, boton = senal
                if foco == 6 and boton and boton <= len(TECLAS):
                    # Mantener pulsada mientras el addon la pida (girar)
                    if mantenida != boton:
                        soltar_mantenida()
                        bloq_num_encendido()
                        bajar(boton)
                        mantenida = boton
                        print("mantener " + NOMBRES[boton - 1])
                    continue
                soltar_mantenida()
                if not boton or boton > len(TECLAS):
                    continue
                espera = 1.5 if senal == anterior else 0.4
                if time.monotonic() - ultimo < espera:
                    continue
                bloq_num_encendido()
                if foco:  # sanadores: primero poner el foco en quien hay que curar
                    pulsar(foco)
                    time.sleep(0.05)
                pulsar(boton)
                ultimo, anterior = time.monotonic(), senal
                print((NOMBRES[foco - 1] + " -> " if foco else "") + NOMBRES[boton - 1])

    finally:
        soltar_mantenida()  # nunca dejar una tecla pulsada al salir

if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
