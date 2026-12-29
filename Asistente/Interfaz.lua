local _, A = ...

local v = CreateFrame("Frame", "AsistenteVentana", UIParent)
v:SetWidth(420); v:SetHeight(390)
v:SetPoint("CENTER", -140, 0)
v:SetFrameStrata("DIALOG")
v:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
  edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
  tile = true, tileSize = 32, edgeSize = 32,
  insets = { left = 11, right = 12, top = 12, bottom = 11 } })
v:EnableMouse(true); v:SetMovable(true); v:RegisterForDrag("LeftButton")
v:SetScript("OnDragStart", v.StartMoving)
v:SetScript("OnDragStop", v.StopMovingOrSizing)
v:Hide()
tinsert(UISpecialFrames, "AsistenteVentana") -- se cierra con Esc
CreateFrame("Button", nil, v, "UIPanelCloseButton"):SetPoint("TOPRIGHT", -6, -6)

local function texto(x, y, t)
  local f = v:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f:SetPoint("TOPLEFT", x, y); f:SetText(t)
  return f
end
local function mostrarSi(f, si) if si then f:Show() else f:Hide() end end -- 3.3.5 no tiene SetShown
local function boton(x, y, ancho, t, alPulsar)
  local b = CreateFrame("Button", nil, v, "UIPanelButtonTemplate")
  b:SetWidth(ancho); b:SetHeight(22)
  b:SetPoint("TOPLEFT", x, y); b:SetText(t)
  b:SetScript("OnClick", alPulsar)
  return b
end

local cabecera = texto(24, -18, "Asistente")
cabecera:SetWidth(370); cabecera:SetJustifyH("CENTER")
texto(24, -44, "Rotacion")

-- Panel lateral con la rotacion de la especialidad pulsada
local panel = CreateFrame("Frame", nil, v)
panel:SetWidth(300); panel:SetHeight(500)
panel:SetPoint("TOPLEFT", v, "TOPRIGHT", -6, 0)
panel:SetBackdrop(v:GetBackdrop())
local titulo = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
titulo:SetPoint("TOP", 0, -18); titulo:SetWidth(270)
local filas = {}
for i = 1, 24 do
  local icono = panel:CreateTexture(nil, "ARTWORK")
  icono:SetWidth(15); icono:SetHeight(15)
  icono:SetPoint("TOPLEFT", 18, -24 - i * 16)
  local t = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  t:SetPoint("LEFT", icono, "RIGHT", 6, 0)
  t:SetWidth(250); t:SetHeight(15); t:SetJustifyH("LEFT")
  filas[i] = { icono, t }
end
local consejo = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
consejo:SetPoint("BOTTOMLEFT", 18, 18); consejo:SetWidth(265); consejo:SetJustifyH("LEFT")

local function mostrar(clase, s)
  local propia = true
  local lista = A.perfiles[clase[1]]
  local p = lista and lista[s]
  local guia = p and p.guia
  if type(guia) == "function" then guia = guia(s) end
  local o = A.opcionLeveo()
  titulo:SetText(clase[2] .. " - " .. (A.db.modo == "LEVEO" and ("Leveo " .. (o and o.rama or "")) or clase[3][s] .. " " .. A.db.modo))
  for i, f in ipairs(filas) do
    local g = guia and guia[i]
    if g then
      local nombre, _, textura = GetSpellInfo(g[1])
      if not nombre then
        f[1]:Hide()
        f[2]:SetText("|cffff4040" .. i .. ". ID invalido " .. g[1] .. " (" .. g[2] .. ")")
      else
        local aprendido = not propia or A.sabe(nombre)
        f[1]:SetTexture(textura); f[1]:SetDesaturated(not aprendido); f[1]:Show()
        f[2]:SetText((aprendido and "" or "|cff777777") .. i .. ". " .. g[2])
      end
    else
      f[1]:Hide(); f[2]:SetText("")
    end
  end
  if not guia then filas[1][2]:SetText("Todavia sin rotacion.") end
  local n = guia and #guia or 0
  if guia and A.puedeAsistir() and filas[n + 1] then
    n = n + 1
    filas[n][1]:Hide(); filas[n][2]:SetText("|cff66ff66" .. n .. ". Asistir al foco (1 s despues de que ataque)")
  end
  -- Raciales de tu raza, detras de la rotacion
  if propia and guia and A.db.raciales then
    for _, t in ipairs(A.textosRaciales()) do
      n = n + 1
      local f = filas[n]
      if f then f[1]:Hide(); f[2]:SetText("|cff66ccff" .. n .. ". Racial: " .. t) end
    end
  end
  local plan = A.planLeveo(clase[1], propia and A.rol() or "DPS")
  if A.db.modo ~= "LEVEO" then consejo:SetText("")
  elseif not plan then consejo:SetText("Guia de leveo pendiente para esta clase.")
  else
    local t = propia and A.siguienteTalento()
    local extra
    if t then extra = "\nSiguiente talento: " .. t
    elseif #plan.talentos == 0 then extra = "\n(orden de talentos pendiente)"
    else extra = "\nTalentos del plan completos" end
    consejo:SetText("Rama recomendada: " .. plan.rama .. (plan.parcial and " (orden parcial)" or "") .. extra)
  end
end

-- Solo la clase del personaje: modo (Leveo/PVE/PVP) y, en PVE/PVP, la especialidad
local vistaSpec, specs, modos, refrescar = nil, {}, {}
local function miClase()
  for _, c in ipairs(A.clases) do if c[1] == A.clase() then return c end end
end
for k, m in ipairs({ "LEVEO", "PVE", "PVP" }) do
  modos[m] = boton(20 + (k - 1) * 128, -62, 124, m == "LEVEO" and "Leveo" or m, function()
    if InCombatLockdown() then return A.msg("no se puede cambiar en combate.") end
    if A.db.modo ~= m then A.db.modo = m; vistaSpec = nil; A.configurar(); A.msg("modo " .. m) end
    refrescar()
  end)
end
-- Los 4 botones sirven para la especialidad (PVE/PVP) o para la rama de leveo (Leveo)
local tSpec = texto(24, -94, "")
for s = 0, 3 do
  specs[s] = boton(s % 2 == 0 and 20 or 210, -112 - math.floor(s / 2) * 26, s % 2 == 0 and 180 or 190, "", function()
    if InCombatLockdown() then A.msg("no se puede cambiar en combate.") return refrescar() end
    if A.db.modo == "LEVEO" then
      local o = A.opcionesLeveo()[s + 1]
      if o then
        A.db.leveoSel = o.rama; A.db.ramaAuto = false; vistaSpec = nil; A.configurar()
        A.msg("leveo con " .. o.rama .. " (" .. o.rol .. ")")
        if A.db.autoTalentos then A.ponerTalentos() end
      end
    else
      vistaSpec = s > 0 and s or nil
      A.db.spec = s; A.configurar()
    end
    refrescar()
  end)
end
local estado = texto(24, -170, "")
estado:SetWidth(370); estado:SetJustifyH("LEFT")

local captura = CreateFrame("Frame", nil, v)
captura:SetAllPoints(); captura:Hide()
local campoTecla = "tecla"  -- que tecla se esta eligiendo: activar/pausar o AOE
local bTecla = boton(20, -344, 180, "", function(self)
  if InCombatLockdown() then return A.msg("no se puede cambiar en combate.") end
  campoTecla = "tecla"
  self:SetText("Pulsa una tecla")
  captura:Show()
end)
local bTeclaAoe = boton(210, -344, 190, "", function(self)
  if InCombatLockdown() then return A.msg("no se puede cambiar en combate.") end
  campoTecla = "teclaAoe"
  self:SetText("Pulsa una tecla")
  captura:Show()
end)
captura:EnableKeyboard(true)
captura:SetScript("OnKeyDown", function(self, k)
  if k:match("SHIFT") or k:match("CTRL") or k:match("ALT") then return end
  if k:match("NUMPAD") then return A.msg("el teclado numerico lo usan las habilidades.") end
  self:Hide()
  if k ~= "ESCAPE" then
    A.db[campoTecla] = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
      .. (IsShiftKeyDown() and "SHIFT-" or "") .. k
    A.configurar()
  end
  refrescar()
end)
boton(210, -316, 190, "Activar/Pausar", A.alternar)
local bArea = boton(210, -288, 190, "", function() A.alternarAoe() end)

local bMana = boton(20, -316, 180, "", function()
  A.db.reserva = (A.db.reserva + 10) % 70
  refrescar()
end)

-- PVE/PVP: iniciar combate con solo seleccionar (al levear la pelea va por click derecho o el foco)
local bIni = boton(210, -204, 190, "", function() A.db.iniciar = not A.db.iniciar; refrescar() end)
-- Cazador al levear: Aspecto del guepardo fuera de combate (cambia los botones: solo fuera de combate)
local bGuep = boton(210, -204, 190, "", function()
  if InCombatLockdown() then return A.msg("no se puede cambiar en combate.") end
  A.db.guepardo = not A.db.guepardo; A.configurar(); refrescar()
end)
local bTal = boton(20, -204, 180, "", function()
  A.db.autoTalentos = not A.db.autoTalentos
  if A.db.autoTalentos then A.ponerTalentos() end
  refrescar()
end)
local bRac = boton(210, -232, 190, "", function()
  if InCombatLockdown() then return A.msg("no se puede cambiar en combate.") end
  A.db.raciales = not A.db.raciales; A.configurar(); refrescar()
end)
local bCds = boton(20, -232, 180, "", function() A.db.cds = not A.db.cds; refrescar() end)
-- Leveo: caza de mision (matar X enemigos / recoger X objetos en la zona donde estas)
local bCaza = boton(20, -260, 180, "Caza de mision...", function() A.abrirCaza() end)
local bRama = boton(210, -260, 190, "", function()
  if InCombatLockdown() then A.msg("no se puede cambiar en combate.") return refrescar() end
  A.db.ramaAuto = not A.db.ramaAuto
  local o = A.opcionLeveo()
  if A.db.ramaAuto then
    A.msg(A.ramaPorTalentos() and ("rama por talentos: " .. o.rama)
      or ("rama por talentos (aun sin puntos: " .. (o and o.rama or "?") .. ")"))
  end
  vistaSpec = nil; A.configurar()
  if A.db.autoTalentos then A.ponerTalentos() end
  refrescar()
end)

function refrescar()
  local clase = miClase()
  if not clase then return end
  cabecera:SetText("Asistente " .. (A.version or "") .. " - " .. clase[2] .. " (" .. (UnitName("player") or "") .. ")")
  for m, b in pairs(modos) do
    if A.db.modo == m then b:LockHighlight() else b:UnlockHighlight() end
  end
  local leveo = A.db.modo == "LEVEO"
  local plan = A.planLeveo()
  -- Leveo: ramas de leveo de la clase; PVE/PVP: especialidad
  tSpec:SetText(leveo and (A.db.ramaAuto and A.ramaPorTalentos() and "Rama de leveo (sale de tus talentos)"
    or "Rama de leveo (rotacion y talentos)") or "Especialidad (PVE y PVP)")
  local ops, elegida = A.opcionesLeveo(), A.opcionLeveo()
  for s = 0, 3 do
    local t
    if leveo then
      local o = ops[s + 1]
      t = o and (o.rama .. (o.rol ~= "DPS" and (" (" .. (o.rol == "SANADOR" and "sanador" or "tanque") .. ")") or ""))
      if o and o == elegida then t = "> " .. t .. " <" end
    else
      t = s == 0 and "Automatica (talentos)" or clase[3][s]
      if A.db.spec == s then t = "> " .. t .. " <" end
    end
    if t then specs[s]:SetText(t) end
    mostrarSi(specs[s], t ~= nil)
  end
  bGuep:SetText("Aspecto del guepardo: " .. (A.db.guepardo and "SI" or "NO"))
  mostrarSi(bGuep, A.clase() == "HUNTER" and A.db.modo == "LEVEO")
  bIni:SetText("Iniciar combate: " .. (A.db.iniciar and "SI" or "NO"))
  mostrarSi(bIni, A.db.modo ~= "LEVEO")
  mostrarSi(bCaza, A.db.modo == "LEVEO")
  bRama:SetText("Rama por talentos: " .. (A.db.ramaAuto and "SI" or "NO"))
  mostrarSi(bRama, A.db.modo == "LEVEO")
  bCds:SetText("Cooldowns: " .. (A.db.cds and "SI" or "NO"))
  bTal:SetText("Talentos automaticos: " .. (A.db.autoTalentos and "SI" or "NO"))
  bRac:SetText("Raciales: " .. (A.db.raciales and "SI" or "NO"))
  bMana:SetText("Reserva de mana: " .. A.db.reserva .. "%")
  bTecla:SetText("Pausa: " .. A.db.tecla)
  bTeclaAoe:SetText("Tecla AOE: " .. (A.db.teclaAoe or "-"))
  bArea:SetText("AOE (varios enemigos): " .. (A.db.aoe and "|cffff9900SI|r" or "NO"))
  local hay = A.perfiles[clase[1]] and A.perfiles[clase[1]][A.indice()]
  estado:SetText((hay and "|cff00ff00Rotacion disponible|r" or "|cffff4040Sin rotacion todavia|r")
    .. "  -  " .. ((A.activo and A.activo()) and "ACTIVO" or "EN PAUSA")
    .. (A.aoe() and "  -  |cffff9900AOE|r" or ""))
  mostrar(clase, vistaSpec or A.indice())
end
A.refrescarVentana = function() if v:IsShown() then refrescar() end end

SLASH_ASISTENTE1 = "/asis"
SlashCmdList.ASISTENTE = function(cmd)
  if cmd == "ids" then
    A.siguienteTalento()
    if A.reporte(true) == 0 then A.msg("ningun identificador con error.") end
    return
  end
  if cmd == "boton" then return A.alternarBotonMapa() end
  if cmd == "caza" then return A.abrirCaza() end
  if cmd == "aoe" then return A.alternarAoe() end
  if cmd == "ver" then A.ver = not A.ver; return A.msg("diagnostico " .. (A.ver and "SI" or "NO")) end
  vistaSpec = nil
  refrescar()
  if v:IsShown() then v:Hide() else v:Show() end
end
