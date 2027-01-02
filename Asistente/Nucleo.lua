local _, A = ...
local activo, perfil, botonesDef = false, nil, {}
local bloqueo, pausa, ultima, botones = {}, 0, nil, {}
local ultimaHora = 0 -- cuando se pidio por ultima vez un boton
local raciales, baseRaciales = {}, 0
local botonAsistir = nil -- indice del boton "/target focustarget" (solo rotaciones DPS)
local caza = {} -- clave -> indice de las teclas de la caza de mision (buscar, tab, interactuar, parar, correr, girar)

function A.msg(t) DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Asistente:|r " .. t) end

-- 29 teclas que el navegador no usa. Antes habia Ctrl+numeros (en el navegador cambian
-- de pestana: Ctrl+5 = pestana 5), Ctrl+mas/menos (zoom) y Shift/Ctrl+F (recargar, etc.).
-- Las 5 ultimas (Alt+...) son para la caza de mision. El mismo orden esta en asistente.py.
local TECLAS = {}
for i = 0, 9 do TECLAS[#TECLAS + 1] = "NUMPAD" .. i end
for _, k in ipairs({ "NUMPADMULTIPLY", "NUMPADMINUS", "NUMPADPLUS", "NUMPADDECIMAL", "NUMPADDIVIDE",
  "SHIFT-NUMPADMULTIPLY", "SHIFT-NUMPADMINUS", "SHIFT-NUMPADPLUS", "SHIFT-NUMPADDIVIDE",
  "CTRL-NUMPADMULTIPLY", "CTRL-NUMPADDIVIDE", "CTRL-NUMPADDECIMAL",
  "CTRL-SHIFT-NUMPADMULTIPLY", "CTRL-SHIFT-NUMPADDIVIDE",
  "ALT-NUMPADMULTIPLY", "ALT-NUMPADMINUS", "ALT-NUMPADPLUS", "ALT-NUMPADDECIMAL", "ALT-NUMPADDIVIDE" }) do
  TECLAS[#TECLAS + 1] = k
end
A.maxBotones = #TECLAS

function A.clase() return select(2, UnitClass("player")) end

-- Rotacion en uso: al levear manda la rama recomendada de la clase
function A.indice()
  local plan = A.planLeveo()
  if A.db.modo == "LEVEO" and plan and plan.spec then return plan.spec end
  return A.especialidad()
end

-- Especialidad elegida a mano o, en automatico, la pestana con mas talentos
function A.especialidad()
  if A.db.spec > 0 then return A.db.spec end
  local mejor, puntos = 1, -1
  for i = 1, 3 do
    local _, _, p = GetTalentTabInfo(i)
    if (p or 0) > puntos then mejor, puntos = i, p or 0 end
  end
  return mejor
end

local raiz = CreateFrame("Frame")        -- teclas de habilidades
local duenoTecla = CreateFrame("Frame")  -- tecla de activar/pausar

-- Solo se puede fuera de combate (en combate queda pendiente para cuando termine)
function A.configurar()
  if not A.db then return end
  if InCombatLockdown() then return A.programarConfig(0.5) end
  local porClase = A.perfiles[A.clase()]
  perfil = porClase and porClase[A.indice()]
  ClearOverrideBindings(raiz)
  ClearOverrideBindings(duenoTecla)
  SetOverrideBindingClick(duenoTecla, true, A.db.tecla, "AsistenteToggle")
  if A.db.teclaAoe and A.db.teclaAoe ~= A.db.tecla then
    SetOverrideBindingClick(duenoTecla, true, A.db.teclaAoe, "AsistenteAoe")
  end
  if not perfil then
    activo = false
    if A.refrescarBotonMapa then A.refrescarBotonMapa() end
    if A.refrescarVentana then A.refrescarVentana() end
    return
  end
  -- Copia de los botones de la rotacion y, detras, las raciales (si estan activadas)
  botonesDef, raciales = {}, A.raciales()
  botonAsistir, caza = nil, {}
  local cazando = A.caza and A.caza.activo and A.enLeveo()
  -- Si la rotacion no cabe con las teclas de la caza / asistir y las raciales, se recorta ELLA
  -- (las de menos prioridad, guardando el relleno del final), nunca esas teclas.
  local rot = perfil.botones()
  local extra = (cazando and 7 or (A.puedeAsistir() and 1 or 0)) + #raciales
  if A.rolRotacion() ~= "SANADOR" and #rot + extra > #TECLAS and #rot > 2 then
    local fuera = {}
    while #rot + extra > #TECLAS and #rot > 2 do
      local r = table.remove(rot, #rot - 1)
      table.insert(fuera, 1, r.h or "?")
    end
    A.avisar("recorte" .. table.concat(fuera), "no caben todas tus habilidades en las " .. #TECLAS
      .. " teclas; se quedan fuera las de menos prioridad: " .. table.concat(fuera, ", ") .. ".")
  end
  for i, d in ipairs(rot) do botonesDef[i] = d end
  if cazando then
    -- Caza de mision: sus 7 teclas (sin asistir al foco: se caza solo)
    for _, d in ipairs({
      { clave = "buscar", h = "Caza: buscar por nombre", macro = "/cleartarget" },
      -- Fuera de combate: Tab (el enemigo mas cercano delante de ti). En combate: primero el
      -- enemigo de la mascota (el que la ataca) y, si no tiene, Tab. Antes tomaba SIEMPRE el de
      -- la mascota: con otro enemigo delante, seleccionaba el de la mascota.
      { clave = "tab", h = "Caza: enemigo mas cercano (en combate, el de la mascota)",
        macro = "/target [combat,target=pettarget,harm,nodead]\n/targetenemy [nocombat][noharm][dead][target=pettarget,noexists][target=pettarget,dead]" },
      { clave = "interactuar", h = "Caza: ir al objetivo / despojar", comando = "INTERACTTARGET" },
      { clave = "parar", h = "Caza: parar de correr", comando = "MOVEBACKWARD" },
      { clave = "correr", h = "Caza: correr automatico", comando = "TOGGLEAUTORUN" },
      { clave = "girar", h = "Caza: girar a la izquierda (mantenida)", comando = "TURNLEFT" },
      { clave = "girarD", h = "Caza: girar a la derecha (mantenida)", comando = "TURNRIGHT" },
    }) do
      botonesDef[#botonesDef + 1] = d
      caza[d.clave] = #botonesDef
      A.sinBloqueo[d.h] = true
    end
  elseif A.puedeAsistir() then
    botonesDef[#botonesDef + 1] = { h = "Asistir al foco", macro = "/target focustarget" }
    botonAsistir = #botonesDef
  end
  baseRaciales = #botonesDef
  for _, r in ipairs(raciales) do botonesDef[#botonesDef + 1] = r end
  if #botonesDef > #TECLAS then
    A.msg("|cffff4040esta rotacion tiene " .. #botonesDef .. " botones y solo hay " .. #TECLAS .. " teclas; sobran los ultimos.|r")
  end
  for i, d in ipairs(botonesDef) do
    local n = "AsistenteBoton" .. i
    if d.comando then
      -- Orden del juego (no es un boton): interactuar con el objetivo, moverse...
      if TECLAS[i] then SetOverrideBinding(raiz, true, TECLAS[i], d.comando) end
    else
    local b = botones[i] or CreateFrame("Button", n, UIParent, "SecureActionButtonTemplate")
    botones[i] = b
    local mt = d.macro
    if type(mt) == "function" then mt = mt() or "" end
    b:SetAttribute("type", mt and "macro" or "spell")
    b:SetAttribute("macrotext", mt)
    b:SetAttribute("spell", d.h)
    b:SetAttribute("unit", d.unidad)
    if TECLAS[i] then SetOverrideBindingClick(raiz, true, TECLAS[i], n) end
    end
  end
end
-- Tecla que tiene asignada una accion de la caza (para los avisos), p. ej. "ALT-NUMPADDECIMAL"
function A.teclaCaza(clave)
  local i = caza[clave]
  return i and TECLAS[i] or "?"
end
-- Cambia el texto de una macro de la caza (solo fuera de combate)
function A.ponerMacro(clave, texto)
  local i = caza[clave]
  if i and botones[i] and not InCombatLockdown() then botones[i]:SetAttribute("macrotext", texto) end
end

function A.activo() return activo end
function A.alternar()
  if not perfil then return A.msg("esta clase/especialidad todavia no tiene rotacion.") end
  activo = not activo
  A.msg(activo and "|cff00ff00ACTIVO|r" or "|cffff4040EN PAUSA|r")
  if A.refrescarBotonMapa then A.refrescarBotonMapa() end
  if A.refrescarVentana then A.refrescarVentana() end
end
CreateFrame("Button", "AsistenteToggle", UIParent):SetScript("OnClick", A.alternar)

-- AOE: varios enemigos. No cambia teclas (se puede en combate): las habilidades de area tienen
-- siempre su boton y con el AOE activado pasan delante de las de un solo objetivo.
function A.aoe() return A.db and A.db.aoe and true or false end
function A.alternarAoe()
  A.db.aoe = not A.db.aoe
  local t = A.db.aoe and "|cffff9900AOE ACTIVADO|r (varios enemigos)" or "|cffaaaaaaAOE desactivado|r (un objetivo)"
  A.msg(t)
  UIErrorsFrame:AddMessage(A.db.aoe and "AOE ACTIVADO" or "AOE desactivado", 1, A.db.aoe and 0.6 or 0.8, A.db.aoe and 0 or 0.8)
  if A.refrescarBotonMapa then A.refrescarBotonMapa() end
  if A.refrescarVentana then A.refrescarVentana() end
end
CreateFrame("Button", "AsistenteAoe", UIParent):SetScript("OnClick", A.alternarAoe)

-- Cuadro de senal y, a su derecha, una marca fija para que Python lo encuentre
local function cuadro(x)
  local f = CreateFrame("Frame", nil, UIParent)
  f:SetFrameStrata("TOOLTIP")
  f:SetWidth(14); f:SetHeight(14)
  f:SetPoint("TOPLEFT", x, 0)
  local t = f:CreateTexture(nil, "OVERLAY")
  t:SetAllPoints()
  return t
end
local senal, marca = cuadro(0), cuadro(14)
marca:SetTexture(240 / 255, 0, 120 / 255)
senal:SetTexture(0, 0, 0)

local function bloqueado(h) return (bloqueo[h] or 0) > GetTime() end

-- Asistir al foco: si tu foco (un aliado) ataca a un enemigo que esta a tu alcance,
-- 1 s despues lo seleccionas y empieza la rotacion. Si el foco cambia de enemigo, se repite.
local candidato, candidatoDesde, asistido = nil, 0, nil
local function asistir()
  if not botonAsistir or not A.esDPS() then candidato = nil; return false end
  if not UnitExists("focus") or UnitIsUnit("focus", "player") or not UnitIsFriend("player", "focus")
    or UnitIsDeadOrGhost("focus") or not UnitAffectingCombat("focus") then candidato = nil; return false end
  local u = "focustarget"
  if not (UnitExists(u) and UnitCanAttack("player", u) and not UnitIsDeadOrGhost(u)
    and UnitAffectingCombat(u)) then candidato = nil; return false end
  local g = UnitGUID(u)
  if g == asistido then return false end -- ya lo seguiste; esperar a que cambie de enemigo
  if UnitGUID("target") == g then
    -- Ya es tu objetivo (lo puso el boton o lo elegiste tu): la rotacion puede empezar
    A.aprobar(g); asistido = g; candidato = nil
    return false
  end
  if g ~= candidato then candidato, candidatoDesde = g, GetTime(); return false end
  if GetTime() - candidatoDesde < 1 then return false end
  return A.enRangoAsistir(u)
end

local t, ultimoColor = 0, nil
raiz:SetScript("OnUpdate", function(_, dt)
  t = t + dt
  if t < 0.1 then return end
  t = 0
  local i, foco
  local escribiendo = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
  if activo and perfil and not escribiendo and GetTime() >= pausa and not A.noMolestar()
    and not (UnitIsDeadOrGhost("player") or IsMounted() or UnitOnTaxi("player")
      or UnitCastingInfo("player") or UnitChannelInfo("player")) then
    -- Caza de mision (buscar, acercarse, despojar)
    -- (protegida: un error en la caza se avisa y no bloquea la rotacion)
    local c
    if A.caza and A.caza.activo then
      local ok, r = pcall(A.caza.decidir)
      if ok then c = r elseif GetTime() > (A.errorCazaHasta or 0) then
        A.errorCazaHasta = GetTime() + 10
        A.msg("|cffff4040error en la caza (mandaselo a Claude): " .. tostring(r) .. "|r")
      end
    end
    if c and caza[c] and caza[c] <= #TECLAS then
      i = caza[c]
      if c == "girar" or c == "girarD" then foco = 6 end -- R = 6: Python la mantiene pulsada mientras se pida
    end
    -- Luego asistir al foco; luego las raciales que tocan (cortar, salvarse, pelea dura) y la rotacion
    if not i and asistir() and botonAsistir <= #TECLAS and not bloqueado("Asistir al foco") then i = botonAsistir end
    for k, r in ipairs(raciales) do
      if i then break end
      if baseRaciales + k <= #TECLAS and A.listo(r.h) and not bloqueado(r.h) and r.si(perfil) then
        i = baseRaciales + k
        break
      end
    end
    if not i and not foco then i, foco = perfil.decidir(bloqueado, A.indice()) end
    if i and i > #TECLAS then i, foco = nil, nil end
  end
  -- Senal: R = boton de foco previo (sanadores, 0 = ninguno; 6 = mantener la tecla pulsada),
  -- G = fila, B = columna (pasos de 40)
  local fila, col = 0, 0
  if i then
    fila, col = math.floor((i - 1) / 5) + 1, (i - 1) % 5 + 1
    if A.ver and i ~= ultima then
      A.msg((botonesDef[i].h or "?") .. ((foco and foco < 6) and (" en " .. (botonesDef[foco].unidadFoco or "?")) or ""))
    end
    ultima = i
    ultimaHora = GetTime()
  end
  local color = (foco or 0) * 100 + fila * 10 + col
  if color ~= ultimoColor then -- solo se repinta si cambia
    ultimoColor = color
    senal:SetTexture((foco or 0) * 40 / 255, fila * 40 / 255, col * 40 / 255)
  end
end)

-- Cambios en las bolsas (venenos comprados): solo el picaro rehace sus macros
local bolsas = CreateFrame("Frame")
bolsas:RegisterEvent("BAG_UPDATE")
bolsas:SetScript("OnEvent", function() if A.clase() == "ROGUE" then A.programarConfig(1) end end)

A.sinBloqueo["Asistir al foco"] = true
for _, e in ipairs({ "PLAYER_LOGIN", "SPELLS_CHANGED",
  "PLAYER_TALENT_UPDATE", "UNIT_SPELLCAST_SENT", "UI_ERROR_MESSAGE" }) do
  raiz:RegisterEvent(e)
end
-- Leveo: si tienes un enemigo seleccionado 4 s y la pelea no empieza, recuerda el clic derecho
-- (una vez por enemigo)
local aviso, avisoObj, avisoDesde, avisados = CreateFrame("Frame"), nil, 0, {}
local avisoT = 0
aviso:SetScript("OnUpdate", function(_, dt)
  avisoT = avisoT + dt
  if avisoT < 0.5 then return end
  avisoT = 0
  if not (activo and A.db and A.enLeveo() and not (A.caza and A.caza.activo)) then avisoObj = nil; return end
  local g = A.p.obj() and not UnitAffectingCombat("player") and not A.p.pelea() and UnitGUID("target")
  if not g then avisoObj = nil; return end
  if g ~= avisoObj then avisoObj, avisoDesde = g, GetTime(); return end
  if GetTime() - avisoDesde > 4 and not avisados[g] then
    avisados[g] = true
    A.msg("|cffffff00en Leveo la pelea empieza con CLIC DERECHO sobre el enemigo (o con la caza de mision).|r")
  end
end)

-- A los pocos segundos de entrar: dice que identificadores fallan
local rep, esperado = CreateFrame("Frame"), 0
rep:RegisterEvent("PLAYER_ENTERING_WORLD")
rep:Hide()
rep:SetScript("OnEvent", function(self) esperado = 0; self:Show() end)
rep:SetScript("OnUpdate", function(self, dt)
  esperado = esperado + dt
  if esperado < 4 then return end
  self:Hide()
  for _, plan in ipairs(A.planes(A.clase())) do A.siguienteTalento(plan) end -- valida todos los planes
  if A.reporte() > 0 then A.msg("copia las lineas en rojo y mandaselas a Claude para corregirlas.") end
end)

-- Autoataque encendido (click derecho sobre un enemigo, aunque este lejos)
local auto = CreateFrame("Frame")
auto:RegisterEvent("PLAYER_ENTER_COMBAT")
auto:RegisterEvent("PLAYER_LEAVE_COMBAT")
auto:RegisterEvent("START_AUTOREPEAT_SPELL")
auto:SetScript("OnEvent", function(_, e)
  if e ~= "START_AUTOREPEAT_SPELL" then A.autoataque = (e == "PLAYER_ENTER_COMBAT") end
  -- Click derecho (o disparo automatico) = elegiste este enemigo: la pelea sigue aunque se pare el autoataque
  if e ~= "PLAYER_LEAVE_COMBAT" then A.aprobar(UnitGUID("target")) end
  -- PVE/PVP: recuerda a quien quisiste atacar 15 s
  if e == "PLAYER_ENTER_COMBAT" then A.intento, A.intentoHasta = UnitGUID("target"), GetTime() + 15 end
end)

local avisoNivel = CreateFrame("Frame")
avisoNivel:RegisterEvent("PLAYER_LEVEL_UP")
avisoNivel:SetScript("OnEvent", function(_, _, nivel)
  if nivel < 10 then return end
  local t = A.siguienteTalento()
  if t then A.msg("nivel " .. nivel .. ": talento recomendado para levear: |cffffd100" .. t .. "|r") end
end)

raiz:SetScript("OnEvent", function(_, e, unidad, hechizo)
  if e == "UNIT_SPELLCAST_SENT" then
    if unidad == "player" then
      pausa = GetTime() + 0.5
      if not A.sinBloqueo[hechizo] then bloqueo[hechizo] = GetTime() + 2 end
    end
  elseif e == "UI_ERROR_MESSAGE" then
    -- "Estas demasiado lejos" / "mirando al otro lado" vienen del autoataque cuerpo a cuerpo,
    -- no de un hechizo: no bloquean nada. Los demas errores solo bloquean el boton pedido
    -- hace menos de 0.6 s (antes bloqueaban el ultimo boton aunque fuera de hace rato).
    local m = unidad
    if m == ERR_BADATTACKPOS then A.errLejos = GetTime() + 0.8 end
    if m == ERR_BADATTACKPOS or m == ERR_BADATTACKFACING or m == SPELL_FAILED_UNIT_NOT_INFRONT then return end
    if activo and ultima and botonesDef[ultima] and GetTime() - ultimaHora < 0.6 then
      bloqueo[botonesDef[ultima].h or ""] = GetTime() + 2
    end
  else
    if e == "PLAYER_LOGIN" then
      AsistenteDB = AsistenteDB or { tecla = "F8", spec = 0, area = false }
      A.db = AsistenteDB
      A.db.reserva = A.db.reserva or 30
      A.db.rol = A.db.rol or "DPS"
      A.db.modo = A.db.modo or (UnitLevel("player") < 80 and "LEVEO" or "PVE")
      if A.db.cds == nil then A.db.cds = true end
      if A.db.raciales == nil then A.db.raciales = true end
      if A.db.autoTalentos == nil then A.db.autoTalentos = false end
      if A.db.guepardo == nil then A.db.guepardo = true end
      if A.db.ramaAuto == nil then A.db.ramaAuto = true end -- rama de leveo por talentos
      A.version = GetAddOnMetadata and GetAddOnMetadata("Asistente", "Version") or "?"
      if A.db.teclaAoe == nil then A.db.teclaAoe = "F9" end
      A.msg(A.version .. " cargado. Escribe /asis para configurar. Activar/pausar: " .. A.db.tecla
        .. ". AOE: " .. A.db.teclaAoe .. (A.db.aoe and " (|cffff9900activado|r)" or ""))
      A.configurar()
    else
      A.programarConfig(0.5) -- SPELLS_CHANGED llega en rafagas: una sola vez al final
    end
  end
end)

-- Rehacer los botones un poco despues (agrupa eventos seguidos); el marco solo corre si hay algo pendiente
local pend, pendHora = CreateFrame("Frame"), 0
pend:Hide()
pend:SetScript("OnUpdate", function(self)
  if GetTime() < pendHora or InCombatLockdown() then return end
  self:Hide()
  A.configurar()
end)
function A.programarConfig(espera)
  pendHora = math.max(pendHora, GetTime() + (espera or 0.5))
  pend:Show()
end
