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
kernel32 = ctypes.windll.kernel32
user32.GetForegroundWindow.restype = wintypes.HWND
user32.PostMessageW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
user32.IsWindow.argtypes = user32.IsIconic.argtypes = [wintypes.HWND]
user32.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.c_void_p]
user32.GetClassNameW.argtypes = [wintypes.HWND, wintypes.LPWSTR, ctypes.c_int]


def proceso(hwnd):
    """Programa (PID) al que pertenece una ventana."""
    pid = wintypes.DWORD(0)
    user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
    return pid.value


def clase(hwnd):
    nombre = ctypes.create_unicode_buffer(64)
    user32.GetClassNameW(hwnd, nombre, 64)
    return nombre.value


def es_el_juego(frente, juego):
    """La ventana del frente es el juego: la misma ventana u OTRA del mismo programa. La app de
    Last Havens puede tener varias ventanas propias; antes, si la del frente no era justo la de
    la marca, se creia en segundo plano y mandaba las teclas por PostMessage (y las de Alt, como
    interactuar/despojar, no llegaban)."""
    return bool(frente) and (frente == juego or proceso(frente) == proceso(juego))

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


def modificador_pulsado():
    """Shift, Ctrl o Alt pulsados a mano: una tecla ahora llegaria como otra combinacion."""
    return any(user32.GetAsyncKeyState(vk) & 0x8000 for vk in (0x10, 0x11, 0x12))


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


# ------------------------------------------------- teclas al juego en segundo plano
# Con el juego al frente se usa SendInput (lo de siempre). Si haces clic en otra ventana (un video
# en la otra pantalla), SendInput iria a ESA ventana: entonces las teclas se mandan directamente a
# la ventana del juego con PostMessage, sin tocar la ventana que estas usando.
WM_KEYDOWN, WM_KEYUP, WM_SYSKEYDOWN, WM_SYSKEYUP = 0x0100, 0x0101, 0x0104, 0x0105
VK = {(0x52, False): 0x60, (0x4F, False): 0x61, (0x50, False): 0x62, (0x51, False): 0x63,
      (0x4B, False): 0x64, (0x4C, False): 0x65, (0x4D, False): 0x66, (0x47, False): 0x67,
      (0x48, False): 0x68, (0x49, False): 0x69, POR: 0x6A, MAS: 0x6B, MENOS: 0x6D, PUNTO: 0x6E,
      DIV: 0x6F, SHIFT: 0x10, CTRL: 0x11, ALT: 0x12}
VK_IZQ = {SHIFT: 0xA0, CTRL: 0xA2, ALT: 0xA4}  # izquierda de cada modificador
destinos = {}


def destino(hwnd):
    """Ventana que recibe el teclado: en las apps hechas con Chromium/Electron es una ventana
    hija (Chrome_RenderWidgetHostHWND); si no hay, la propia ventana del juego."""
    if hwnd in destinos:
        return destinos[hwnd]
    hallada = []
    PROC = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)

    def mirar(h, _):
        nombre = ctypes.create_unicode_buffer(64)
        user32.GetClassNameW(h, nombre, 64)
        if nombre.value == "Chrome_RenderWidgetHostHWND":
            hallada.append(h)
            return False
        return True
    user32.EnumChildWindows(hwnd, PROC(mirar), 0)
    destinos[hwnd] = hallada[0] if hallada else hwnd
    return destinos[hwnd]


def mensaje(hwnd, clave, soltar, alt):
    scan, ext = clave
    lp = 1 | (scan << 16) | ((1 << 24) if ext else 0) | ((1 << 29) if alt else 0)
    if soltar:
        lp |= (1 << 30) | (1 << 31)
    sistema = alt or clave == ALT
    tipo = (WM_SYSKEYUP if soltar else WM_SYSKEYDOWN) if sistema else (WM_KEYUP if soltar else WM_KEYDOWN)
    user32.PostMessageW(hwnd, tipo, VK[clave], lp & 0xFFFFFFFF)


def con_modificadores(hwnd, mods, accion):
    """Shift/Ctrl/Alt: el juego mira si estan pulsados con GetKeyState. Se comparte el estado del
    teclado con su hilo un momento y se marcan como pulsados mientras procesa la tecla."""
    if not mods:
        accion()
        return
    tid = user32.GetWindowThreadProcessId(hwnd, None)
    yo = kernel32.GetCurrentThreadId()
    unido = bool(user32.AttachThreadInput(yo, tid, True))
    viejo = (ctypes.c_ubyte * 256)()
    try:
        if unido:
            user32.GetKeyboardState(viejo)
            nuevo = (ctypes.c_ubyte * 256)(*viejo)
            for m in mods:
                nuevo[VK[m]] = nuevo[VK_IZQ[m]] = 0x80
            user32.SetKeyboardState(nuevo)
        accion()
        time.sleep(0.06)  # que el juego lo procese con los modificadores puestos
    finally:
        if unido:
            user32.SetKeyboardState(viejo)
            user32.AttachThreadInput(yo, tid, False)


def bajar_en(hwnd, n):
    mods, clave = TECLAS[n - 1]
    h, alt = destino(hwnd), ALT in mods

    def accion():
        for m in mods:
            mensaje(h, m, False, alt)
        mensaje(h, clave, False, alt)
    con_modificadores(hwnd, mods, accion)


def subir_en(hwnd, n):
    mods, clave = TECLAS[n - 1]
    h, alt = destino(hwnd), ALT in mods
    mensaje(h, clave, True, alt)
    for m in reversed(mods):
        mensaje(h, m, True, alt and m != ALT)


def pulsar_en(hwnd, n):
    bajar_en(hwnd, n)
    time.sleep(0.02)
    subir_en(hwnd, n)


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
    """Posicion (relativa a la ventana) de la marca fija del addon. Primero en la esquina de
    arriba a la izquierda (el addon la pone ahi; asi casi no gasta CPU) y, si no, en toda la ventana."""
    x0, y0, ancho, alto = origen(hwnd)
    if ancho < 40 or alto < 20:
        return None
    for w, h in ((min(ancho, 320), min(alto, 160)), (ancho, alto)):
        img = captura.grab({"left": x0, "top": y0, "width": w, "height": h})
        for y in range(0, img.height - 4, 4):
            for x in range(0, img.width - 4, 4):
                if es_marca(img.pixel(x, y)) and es_marca(img.pixel(x + 4, y + 4)):
                    while x > 0 and es_marca(img.pixel(x - 1, y)):
                        x -= 1
                    return x, y
        if (w, h) == (ancho, alto):
            break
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
    print("  Pon el juego al frente la primera vez y activa el asistente (/asis).")


def main():
    posiciones, busquedas = {}, {}
    sin_marca, avisado = time.monotonic(), False
    ultimo, anterior = 0.0, None
    juego = None       # ventana donde se encontro la marca: solo se trabaja con ella
    fondo_avisado = False
    mantenida = None   # (boton, ventana o None si fue con SendInput): girar en la caza

    def soltar_mantenida():
        nonlocal mantenida
        if mantenida:
            boton, ventana = mantenida
            if ventana:
                subir_en(ventana, boton)
            else:
                subir(boton)
            mantenida = None
    print("Esperando al addon. Deja el juego al frente.")
    try:
        with mss.mss() as captura:
            while True:
                time.sleep(0.05)
                frente = user32.GetForegroundWindow()
                if juego and not user32.IsWindow(juego):
                    juego = None  # el juego se cerro: se vuelve a buscar en la ventana del frente
                hwnd = juego or frente
                if not hwnd or user32.IsIconic(hwnd):
                    soltar_mantenida()
                    continue
                pos = posiciones.get(hwnd)
                senal = leer(captura, hwnd, pos) if pos else None
                if senal is None:
                    soltar_mantenida()
                    if time.monotonic() - busquedas.get(hwnd, 0) > 2:
                        busquedas[hwnd] = time.monotonic()
                        posiciones[hwnd] = buscar(captura, hwnd)
                        if posiciones[hwnd]:
                            if not pos:
                                print("Addon encontrado.")
                            juego = hwnd
                            sin_marca, avisado = time.monotonic(), False
                        elif not avisado and time.monotonic() - sin_marca > 20 and hwnd == frente:
                            avisar_sin_marca(captura, hwnd)
                            avisado = True
                    continue
                al_frente = es_el_juego(frente, hwnd)
                if not al_frente and not fondo_avisado:
                    print("El juego no esta al frente (delante: " + (clase(frente) if frente else "nada")
                          + "): las teclas van directas a su ventana.")
                    fondo_avisado = True
                elif al_frente and fondo_avisado:
                    print("El juego vuelve a estar al frente.")
                    fondo_avisado = False
                foco, boton = senal
                if foco == 6 and boton and boton <= len(TECLAS):
                    # Mantener pulsada mientras el addon la pida (girar)
                    quien = None if al_frente else hwnd
                    if mantenida != (boton, quien):
                        soltar_mantenida()
                        if al_frente:
                            bloq_num_encendido()
                            bajar(boton)
                        else:
                            bajar_en(hwnd, boton)
                        mantenida = (boton, quien)
                        print("mantener " + NOMBRES[boton - 1])
                    continue
                soltar_mantenida()
                if not boton or boton > len(TECLAS):
                    continue
                espera = 1.5 if senal == anterior else 0.4
                if time.monotonic() - ultimo < espera:
                    continue
                if al_frente:
                    if modificador_pulsado():
                        continue  # esperar a que sueltes Shift/Ctrl/Alt
                    bloq_num_encendido()
                    if foco:  # sanadores: primero poner el foco en quien hay que curar
                        pulsar(foco)
                        time.sleep(0.05)
                    pulsar(boton)
                else:
                    if foco:
                        pulsar_en(hwnd, foco)
                        time.sleep(0.05)
                    pulsar_en(hwnd, boton)
                ultimo, anterior = time.monotonic(), senal
                print((NOMBRES[foco - 1] + " -> " if foco else "") + NOMBRES[boton - 1]
                      + ("" if al_frente else "  (fondo)"))

    finally:
        soltar_mantenida()  # nunca dejar una tecla pulsada al salir


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
