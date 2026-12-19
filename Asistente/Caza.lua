local _, A = ...
-- CAZA DE MISION (solo Leveo). Tu llegas a la zona; el asistente busca los enemigos que
-- escribiste, los mata con la rotacion de leveo, los despoja y avisa al terminar.
-- Hasta 3 objetivos: enemigo + cantidad (+ objeto opcional: entonces cuenta el objeto en las bolsas).
-- Usa 6 teclas extra: buscar (/target nombre), siguiente enemigo (/targetenemy),
-- interactuar con el objetivo (con "clic para moverse" corre hasta el y lo ataca o lo despoja),
-- parar (un toque hacia atras: corta la carrera y el correr automatico),
-- correr automatico y girar a la izquierda (esta se mantiene pulsada: senal R = 6).

local C = { activo = false, filas = {}, tocados = {}, muertos = {}, estado = "", patrulla = true, radio = 25 }
A.caza = C
for i = 1, 3 do C.filas[i] = { nombre = "", cantidad = 0, objeto = "", hechos = 0 } end

local function minus(s) return (s or ""):lower() end
local function itemsDe(f) return GetItemCount(f.objeto) or 0 end
local function filaLista(f)
  if f.nombre == "" or f.cantidad <= 0 then return true end
  if f.objeto ~= "" then return itemsDe(f) >= f.cantidad end
  return f.hechos >= f.cantidad
end
-- Fila pendiente cuyo enemigo se llama asi
local function filaDe(nombre)
  for _, f in ipairs(C.filas) do
    local a, b = minus(f.nombre), minus(nombre)
    if a ~= "" and b ~= "" and (a == b or b:find(a, 1, true)) and not filaLista(f) then return f end
  end
end
local function terminado()
  for _, f in ipairs(C.filas) do if not filaLista(f) then return false end end
  return true
end
function C.progreso(f)
  if f.nombre == "" or f.cantidad <= 0 then return "" end
  if f.objeto ~= "" then return itemsDe(f) .. "/" .. f.cantidad end
  return f.hechos .. "/" .. f.cantidad
end

-- Avisos ---------------------------------------------------------------------
local function aviso(t)
  A.msg(t)
  if RaidNotice_AddMessage and RaidWarningFrame and type(ChatTypeInfo) == "table" then
    RaidNotice_AddMessage(RaidWarningFrame, "Asistente: " .. t, ChatTypeInfo["RAID_WARNING"])
  end
  PlaySound("RaidWarning")
end

-- Empezar / parar ------------------------------------------------------------
local cvars = {}
-- Pone una opcion del juego sin romper nada si el cliente del navegador no la tiene
local function ponerCVar(n, v)
  local ok, actual = pcall(GetCVar, n)
  if not ok or actual == nil then return false end
  if cvars[n] == nil then cvars[n] = actual end
  return pcall(SetCVar, n, v) and true or false
end
function C.empezar()
  if InCombatLockdown() then return A.msg("la caza se empieza fuera de combate.") end
  if not A.enLeveo() then return A.msg("la caza de mision es solo para el modo Leveo.") end
  local alguna = false
  for _, f in ipairs(C.filas) do
    f.hechos = 0
    if f.nombre ~= "" and f.cantidad > 0 then alguna = true end
  end
  if not alguna then return A.msg("escribe al menos un enemigo y una cantidad.") end
  if terminado() then return aviso("ya tienes todo lo que pide.") end
  C.tocados, C.muertos, C.intentos, C.sinInteract = {}, {}, 0, false
  C.iniciarPatrulla()
  -- "Clic para moverse" (interactuar = correr hasta el objetivo) y despojar automatico
  if not ponerCVar("autoInteract", "1") then
    A.msg("|cffff8000este cliente no tiene 'Clic para moverse': no podre correr hasta los enemigos"
      .. " ni despojarlos (la busqueda, las vueltas y la rotacion si funcionan).|r")
    C.sinInteract = true
  end
  ponerCVar("autoLootDefault", "1")
  C.activo = true
  A.configurar()
  -- La rotacion se activa con la caza
  if A.activo and not A.activo() then A.alternar() end
  if A.activo and not A.activo() then
    C.activo = false
    A.configurar()
    return A.msg("|cffff4040no se pudo activar la rotacion (esta rama no tiene rotacion).|r")
  end
  A.msg("caza empezada. Quedate en la zona de los enemigos.")
  A.abrirCaza()
  if C.refrescar then C.refrescar() end
end
function C.parar(motivo)
  if not C.activo then return end
  -- Si esta corriendo en la patrulla, primero un toque de "parar" (lo da decidir) y luego se cierra
  if C.P and C.P.activa and A.activo() and not C.cierre then
    C.cierre = { motivo = motivo }
    return
  end
  C.cierre = nil
  C.activo = false
  for n, v in pairs(cvars) do pcall(SetCVar, n, v) end
  cvars = {}
  A.programarConfig(0.2) -- quita las teclas de caza (fuera de combate)
  if motivo then aviso(motivo) end
  if C.refrescar then C.refrescar() end
end

-- Conteo de muertes: enemigos a los que pegaste tu o tu mascota -------------------
local DANO = { SWING_DAMAGE = true, RANGE_DAMAGE = true, SPELL_DAMAGE = true, SPELL_PERIODIC_DAMAGE = true }
local log = CreateFrame("Frame")
log:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
log:SetScript("OnEvent", function(_, _, _, ev, origen, _, _, destino, nombre)
  if not C.activo then return end
  if DANO[ev] and (origen == UnitGUID("player") or origen == UnitGUID("pet")) then
    C.tocados[destino] = true
  elseif ev == "UNIT_DIED" and C.tocados[destino] then
    C.tocados[destino] = nil
    C.muertos[destino] = { hora = GetTime(), intentos = 0 } -- para despojarlo
    local f = filaDe(nombre)
    if f then
      f.hechos = f.hechos + 1
      A.msg(nombre .. ": " .. C.progreso(f))
    end
    if C.refrescar then C.refrescar() end
  end
end)
-- Los objetos se cuentan en las bolsas
local bolsas = CreateFrame("Frame")
bolsas:RegisterEvent("BAG_UPDATE")
bolsas:SetScript("OnEvent", function() if C.activo and C.refrescar then C.refrescar() end end)
-- Golpes que recibes tu o tu mascota, y "el objetivo tiene que estar delante de ti"
local ultimoGolpe = 0
local avisos = CreateFrame("Frame")
avisos:RegisterEvent("UNIT_COMBAT")
avisos:RegisterEvent("UI_ERROR_MESSAGE")
avisos:SetScript("OnEvent", function(_, e, a1, a2)
  if not C.activo then return end
  if e == "UNIT_COMBAT" then
    if (a1 == "player" or a1 == "pet") and a2 ~= "HEAL" and a2 ~= "ENERGIZE" then ultimoGolpe = GetTime() end
  elseif a1 == ERR_BADATTACKFACING or a1 == SPELL_FAILED_UNIT_NOT_INFRONT then
    C.deEspaldas = GetTime()
  end
end)
-- Hay peligro: tu o tu mascota estais en combate o acabais de recibir un golpe
local function peligro()
  return UnitAffectingCombat("player") or (UnitExists("pet") and UnitAffectingCombat("pet"))
    or GetTime() - ultimoGolpe < 3
end

-- Decision (la llama el Nucleo antes de la rotacion) --------------------------------
local function enemigoVivo(u)
  return UnitExists(u) and UnitCanAttack("player", u) and not UnitIsDeadOrGhost(u)
    and not (UnitIsTapped(u) and not UnitIsTappedByPlayer(u)) -- no robar enemigos de otros
end
local function meAtaca(u)
  return UnitIsUnit(u .. "target", "player") or (UnitExists("pet") and UnitIsUnit(u .. "target", "pet"))
end
-- Objetivo que vale: uno de la lista, o cualquiera que te este pegando a ti o a tu mascota
local function valido(u)
  if not enemigoVivo(u) then return false end
  if filaDe(UnitName(u)) then return true end
  return (UnitAffectingCombat("player") or (UnitExists("pet") and UnitAffectingCombat("pet"))) and meAtaca(u)
end
-- A tiro de tu ataque (para los de distancia; cuerpo a cuerpo: lo hace interactuar)
local function aTiro() return A.enRangoAsistir("target") end
local function descansar()
  if UnitAffectingCombat("player") then return false end
  local mana = UnitPowerType("player") == 0 and UnitPowerMax("player") > 0
    and UnitPower("player") / UnitPowerMax("player") < 0.35
  return UnitHealth("player") / UnitHealthMax("player") < 0.55 or mana
end
-- Patrulla: da vueltas alrededor del punto donde empezaste ------------------------------
-- Con posicion del mapa y orientacion: 6 puntos en un circulo de C.radio metros, en sentido
-- antihorario (casi siempre se gira a la izquierda). Sin ellas (cuevas, interiores): a ciegas,
-- correr y girar un poco a la izquierda cada 3 s (un circulo de unos 15-20 m).
-- Avanza con "correr automatico" y gira manteniendo pulsado "girar a la izquierda".
local P = { activa = false, k = 1, escala = 1 / 3000, muestra = nil, girarHasta = 0, proximoGiro = 0 }
local ASPECTO = 1.5 -- el mapa de una zona es 1.5 veces mas ancho que alto
local function posicion()
  local x, y = GetPlayerMapPosition("player")
  if not x or (x == 0 and y == 0) or not GetPlayerFacing then return nil end
  return x * ASPECTO, y
end
local function angulo(a) -- a (-pi, pi]
  while a > math.pi do a = a - 2 * math.pi end
  while a <= -math.pi do a = a + 2 * math.pi end
  return a
end
local function iniciarPatrulla()
  local x, y = posicion()
  P.centro = x and { x, y } or nil
  P.k, P.muestra, P.atascado = 1, nil, nil
end
-- Escala (unidades de mapa por metro) medida en tramos rectos: velocidad real de GetUnitSpeed
local function calibrar(x, y, ahora, vel)
  if not P.muestra or ahora - (P.ultimoGiro or 0) < 0.3 then P.muestra = { x, y, ahora }; return end
  local dt = ahora - P.muestra[3]
  if dt < 1 then return end
  local d = math.sqrt((x - P.muestra[1]) ^ 2 + (y - P.muestra[2]) ^ 2)
  local metros = vel * dt
  if vel > 0 and metros > 4 then
    if d < metros * P.escala * 0.2 then
      P.atascado = ahora -- casi no se movio corriendo en linea recta: algo lo tapa
    else
      P.escala = P.escala * 0.5 + (d / metros) * 0.5
    end
  end
  P.muestra = { x, y, ahora }
end
local function girar(ahora, segundos)
  P.girarHasta = ahora + segundos
  P.ultimoGiro = ahora + segundos
  return "girar"
end
-- Que tecla toca para seguir la patrulla (nil = ninguna; se puede buscar mientras se corre)
local function patrullar(ahora)
  local vel = GetUnitSpeed("player")
  if ahora < P.girarHasta then P.ultimoGiro = ahora; return "girar" end
  P.activa = true
  local x, y = posicion()
  if not (x and P.centro) then
    -- A ciegas: correr y un giro corto cada 3 s
    if vel == 0 and ahora - (P.ultimoCorrer or 0) > 1.6 then P.ultimoCorrer = ahora; return "correr" end
    if ahora > P.proximoGiro then P.proximoGiro = ahora + 3; return girar(ahora, 0.4) end
    return
  end
  if P.atascado and ahora - P.atascado < 0.2 then
    P.atascado = nil
    P.k = P.k % 6 + 1 -- saltar al siguiente punto y salir girando
    return girar(ahora, 0.6)
  end
  local r = (C.radio or 25) * P.escala
  local a = P.k * math.pi / 3
  local px, py = P.centro[1] + r * math.cos(a), P.centro[2] + r * math.sin(a)
  local dx, dy = px - x, py - y
  if math.sqrt(dx * dx + dy * dy) < 6 * P.escala then P.k = P.k % 6 + 1; return end
  -- Orientacion del juego: 0 = norte y crece hacia la izquierda; en el mapa la y crece hacia el sur
  local err = angulo(math.atan2(-dx, -dy) - GetPlayerFacing())
  -- Solo hay "girar a la izquierda" (180 grados/s): un desvio pequeno a la derecha se deja;
  -- uno grande se corrige parado (dar la vuelta corriendo haria circulos sin fin).
  local giro = err >= 0 and err or (err > -0.7 and 0 or 2 * math.pi + err)
  if giro > 1.2 then
    if vel > 0 then return "parar" end
    P.reanudar = true
    return girar(ahora, giro / math.pi)
  end
  if vel == 0 then
    if ahora - (P.ultimoCorrer or 0) > 1.6 or P.reanudar then
      P.reanudar, P.ultimoCorrer = false, ahora
      calibrar(x, y, ahora, 0)
      return "correr"
    end
    return
  end
  calibrar(x, y, ahora, vel)
  if giro > 0.25 then return girar(ahora, giro / math.pi) end
end

local rr, ultimoInteract, ultimaBusqueda = 0, 0, 0
local interactSinMover, ultimoAvisoInteract = 0, 0
local function dejarDePatrullar()
  if P.activa then P.activa = false; P.girarHasta = 0; return "parar" end
end
function C.decidir()
  if not C.activo then return end
  if C.cierre then
    if not C.cierre.enviado then C.cierre.enviado = true; P.activa = false; return "parar" end
    local m = C.cierre.motivo
    C.cierre = nil
    C.parar(m)
    return
  end
  if not A.enLeveo() then return C.parar("caza detenida: no estas en modo Leveo.") end
  local ahora = GetTime()
  if terminado() then
    local p = dejarDePatrullar()
    if p then return p end
    if not UnitAffectingCombat("player") then C.parar("|cff00ff00mision completa! Vuelve al NPC a entregarla.|r") end
    return
  end
  -- 1) Despojar el cadaver seleccionado si lo matamos nosotros, solo si nadie te ataca
  --    a ti o a la mascota (si no, primero se matan esos: paso 3)
  local g = UnitGUID("target")
  local m = g and C.muertos[g]
  if m and UnitIsDead("target") and not peligro() then
    local p = dejarDePatrullar()
    if p then return p end
    if m.intentos < 3 and ahora - m.hora < 30 and not C.sinInteract then
      if ahora - ultimoInteract > 1.5 then m.intentos = m.intentos + 1; ultimoInteract = ahora end
      C.estado = "Despojando"
      return "interactuar"
    end
    C.muertos[g] = nil
  end
  -- 2) Objetivo valido: aprobarlo (la rotacion de leveo ya puede pelear) y acercarse si hace falta
  if valido("target") then
    A.aprobar(g)
    C.intentos = 0
    C.estado = "Peleando con " .. (UnitName("target") or "?")
    local p = dejarDePatrullar() -- deja de dar vueltas
    if p then return p end
    local vel = GetUnitSpeed("player")
    -- De espaldas ("tiene que estar delante de ti"): "ir al objetivo" gira hacia el al instante y,
    -- para los de distancia, un toque de "parar" corta la carrera (paso de abajo).
    -- Sin "clic para moverse": media vuelta con "girar" (1 s = 180 grados).
    if C.deEspaldas and ahora - C.deEspaldas < 1.5 then
      C.deEspaldas = nil
      C.estado = "Girando hacia " .. (UnitName("target") or "?")
      if C.sinInteract then P.girarHasta = ahora + 1; P.ultimoGiro = ahora + 1; return "girar" end
      ultimoInteract = ahora
      return "interactuar"
    end
    if ahora < (P.girarHasta or 0) then return "girar" end
    -- Guerrero: si la Carga (o Interceptar) esta lista y a tiro, la usa la rotacion en vez de correr
    -- (con la postura equivocada, la rotacion cambia antes a la de batalla)
    if not aTiro() and not UnitAffectingCombat("player") and A.cargaPosible and A.cargaPosible() then return end
    if not aTiro() and not C.sinInteract then
      -- Si "interactuar" no mueve al personaje (tecla o "clic para moverse" sin efecto),
      -- tras 3 intentos se deja de usar y la rotacion sigue sola.
      if vel > 0 then interactSinMover = 0 end
      if ahora - ultimoInteract > 1.5 then
        if vel == 0 then interactSinMover = interactSinMover + 1 end
        ultimoInteract = ahora
        if interactSinMover > 3 then
          C.sinInteract = true
          A.msg("|cffff8000'Ir al objetivo' no mueve al personaje: revisa que funcione Alt+teclado numerico"
            .. " y la opcion 'Clic para moverse'. Sigo sin acercarme.|r")
        end
      end
      if not C.sinInteract then return "interactuar" end
    end
    -- Los de distancia: ya a tiro (y aun lejos del cuerpo a cuerpo), se corta la carrera para poder lanzar
    if vel > 0 and ahora - ultimoInteract < 6 and aTiro() and not CheckInteractDistance("target", 3) then
      ultimoInteract = 0
      return "parar"
    end
    return -- la rotacion se encarga
  end
  -- 3) Algo te pega (o a la mascota) y no lo tienes seleccionado: buscarlo antes de despojar.
  --    El boton "tab" toma primero el objetivo de la mascota y si no, Tab. Si 4 Tab no lo encuentran
  --    (esta a tu espalda), un cuarto de vuelta y otra vez.
  if peligro() then
    local p = dejarDePatrullar()
    if p then return p end
    if GetUnitSpeed("player") > 0 and ahora - ultimoInteract < 3 then ultimoInteract = 0; return "parar" end
    if ahora < (P.girarHasta or 0) then return "girar" end
    C.estado = "Buscando a quien te ataca"
    if ahora - (C.ultimoTab or 0) < 0.5 then return end
    C.ultimoTab = ahora
    C.tabs = (C.tabs or 0) + 1
    if C.tabs > 4 then
      C.tabs = 0
      P.girarHasta, P.ultimoGiro = ahora + 0.5, ahora + 0.5
      return "girar"
    end
    return "tab"
  end
  C.tabs = 0
  -- 4) Descansar antes de buscar otro
  if descansar() then
    local p = dejarDePatrullar()
    if p then return p end
    C.estado = "Descansando (vida o mana bajos)"
    return
  end
  -- 5) Patrulla (tras unos intentos de busqueda sin suerte) y busqueda mientras tanto
  if C.patrulla and (C.intentos or 0) >= 6 then
    local mov = patrullar(ahora)
    C.estado = "Dando vueltas y buscando enemigos"
    if mov then return mov end
  end
  if ahora - ultimaBusqueda < 0.6 then return end
  ultimaBusqueda = ahora
  C.intentos = (C.intentos or 0) + 1
  if not P.activa then C.estado = "Buscando enemigos" end
  if C.intentos % 2 == 1 and not InCombatLockdown() then
    -- siguiente fila pendiente para /target (acepta el nombre parcial)
    for _ = 1, 3 do
      rr = rr % 3 + 1
      local f = C.filas[rr]
      if f.nombre ~= "" and not filaLista(f) then
        A.ponerMacro("buscar", "/cleartarget\n/target " .. f.nombre)
        return "buscar"
      end
    end
  end
  return "tab"
end
C.iniciarPatrulla = iniciarPatrulla
C.P = P
-- Con /asis ver: cada cambio de estado de la caza al chat
local ultimoEstado
local diag = CreateFrame("Frame")
diag:SetScript("OnUpdate", function()
  if A.ver and C.activo and C.estado ~= ultimoEstado then
    ultimoEstado = C.estado
    A.msg("caza: " .. (C.estado or "") .. (UnitExists("target") and (" [objetivo: " .. (UnitName("target") or "?") .. "]") or ""))
  end
end)

-- Ventana -----------------------------------------------------------------------
local v = CreateFrame("Frame", "AsistenteCaza", UIParent)
v:SetWidth(420); v:SetHeight(262)
v:SetPoint("CENTER", 0, 160)
v:SetFrameStrata("DIALOG")
v:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
  edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
  tile = true, tileSize = 32, edgeSize = 32,
  insets = { left = 11, right = 12, top = 12, bottom = 11 } })
v:EnableMouse(true); v:SetMovable(true); v:RegisterForDrag("LeftButton")
v:SetScript("OnDragStart", v.StartMoving)
v:SetScript("OnDragStop", v.StopMovingOrSizing)
v:Hide()
tinsert(UISpecialFrames, "AsistenteCaza")
CreateFrame("Button", nil, v, "UIPanelCloseButton"):SetPoint("TOPRIGHT", -6, -6)

local function texto(x, y, t, plantilla)
  local f = v:CreateFontString(nil, "OVERLAY", plantilla or "GameFontNormal")
  f:SetPoint("TOPLEFT", x, y); f:SetText(t); f:SetJustifyH("LEFT")
  return f
end
local function caja(x, y, ancho, numerica)
  local e = CreateFrame("EditBox", nil, v, "InputBoxTemplate")
  e:SetWidth(ancho); e:SetHeight(20); e:SetPoint("TOPLEFT", x, y)
  e:SetAutoFocus(false)
  if numerica then e:SetNumeric(true); e:SetMaxLetters(3) end
  e:SetScript("OnEnterPressed", e.ClearFocus)
  e:SetScript("OnEscapePressed", e.ClearFocus)
  return e
end
local function boton(x, y, ancho, t, alPulsar)
  local b = CreateFrame("Button", nil, v, "UIPanelButtonTemplate")
  b:SetWidth(ancho); b:SetHeight(22); b:SetPoint("TOPLEFT", x, y); b:SetText(t)
  b:SetScript("OnClick", alPulsar)
  return b
end

texto(24, -18, "Caza de mision (Leveo)"):SetWidth(370)
texto(24, -40, "Enemigo (nombre o parte)", "GameFontNormalSmall")
texto(202, -40, "Cant.", "GameFontNormalSmall")
texto(246, -40, "Objeto que suelta (opcional)", "GameFontNormalSmall")
local cajas = {}
for i = 1, 3 do
  local y = -54 - (i - 1) * 26
  local nombre, cant, obj = caja(28, y, 165), caja(204, y, 34, true), caja(250, y, 100)
  local prog = texto(358, y - 4, "", "GameFontHighlightSmall")
  cajas[i] = { nombre, cant, obj, prog }
end
local bPat = boton(24, -134, 250, "", function()
  C.patrulla = not C.patrulla; C.refrescar()
end)
texto(290, -138, "Radio (m)", "GameFontNormalSmall")
local cRadio = caja(352, -134, 34, true)
cRadio:SetText("25")
local estado = texto(24, -216, "", "GameFontHighlightSmall")
local pide = texto(24, -232, "", "GameFontDisableSmall")
pide:SetWidth(370)
estado:SetWidth(370)

local function leer()
  for i, c in ipairs(cajas) do
    local f = C.filas[i]
    f.nombre = (c[1]:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    f.cantidad = tonumber(c[2]:GetText()) or 0
    f.objeto = (c[3]:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
  end
  C.radio = math.max(10, math.min(60, tonumber(cRadio:GetText()) or 25))
end
-- Enemigo seleccionado ahora mismo -> primera fila vacia
boton(24, -160, 180, "Poner mi objetivo", function()
  local n = UnitExists("target") and UnitName("target")
  if not n then return A.msg("selecciona antes al enemigo.") end
  for _, c in ipairs(cajas) do
    if (c[1]:GetText() or "") == "" then c[1]:SetText(n); return end
  end
  cajas[1][1]:SetText(n)
end)
boton(214, -160, 180, "Borrar", function()
  if C.activo then return A.msg("para la caza antes de borrar.") end
  for _, c in ipairs(cajas) do c[1]:SetText(""); c[2]:SetText(""); c[3]:SetText("") end
end)
local bIr = boton(24, -188, 370, "", function()
  if C.activo then C.parar() else leer(); C.empezar() end
end)

function C.refrescar()
  if not v:IsShown() then return end
  for i, c in ipairs(cajas) do
    local f = C.filas[i]
    c[4]:SetText(C.activo and C.progreso(f) or "")
    for k = 1, 3 do
      if C.activo then c[k]:ClearFocus(); c[k]:EnableMouse(false) else c[k]:EnableMouse(true) end
    end
  end
  bIr:SetText(C.activo and "Parar la caza" or "Empezar la caza")
  bPat:SetText("Dar vueltas buscando enemigos: " .. (C.patrulla and "SI" or "NO"))
  -- Que esta pidiendo el addon ahora mismo (y con que tecla): si Python no la pulsa, se ve aqui
  pide:SetText(C.activo and ("Pide: " .. (A.ultimaOrden or "nada")) or "")
  estado:SetText(C.activo and ("|cff00ff00Cazando|r - " .. (C.estado or "")) or
    "Ve a la zona de la mision, escribe los enemigos y pulsa Empezar.")
end
-- El estado cambia a menudo: se repinta 2 veces por segundo mientras esta abierta
local t = 0
v:SetScript("OnUpdate", function(_, dt)
  t = t + dt
  if t > 0.5 then t = 0; C.refrescar() end
end)
v:SetScript("OnShow", C.refrescar)
function A.abrirCaza()
  if v:IsShown() and not C.activo then v:Hide() else v:Show() end
end
-- Fija mientras la caza esta activa: si se cierra (Esc, la X u otra ventana) vuelve a salir
local fija = CreateFrame("Frame")
fija:SetScript("OnUpdate", function()
  if C.activo and not v:IsShown() then v:Show() end
end)
