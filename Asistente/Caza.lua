local _, A = ...
-- CAZA DE MISION (solo Leveo). Tu llegas a la zona; el asistente busca los enemigos que
-- escribiste, los mata con la rotacion de leveo, los despoja y avisa al terminar.
-- Hasta 3 objetivos: enemigo + cantidad (+ objeto opcional: entonces cuenta el objeto en las bolsas).
-- Usa 7 teclas extra: buscar (/target nombre; tambien comer/beber al descansar), siguiente
-- enemigo (/targetenemy), interactuar con el objetivo (con "clic para moverse" corre hasta el y lo
-- ataca o lo despoja), parar (un toque hacia atras: corta la carrera y el correr automatico),
-- correr automatico y girar a la izquierda / a la derecha (se mantienen pulsadas: senal R = 6).

local C = { activo = false, filas = {}, tocados = {}, muertos = {}, estado = "", patrulla = true, radio = 25 }
local contados = {} -- muertes ya contadas (por GUID); declarada aqui porque la usa C.empezar
A.caza = C
for i = 1, 3 do C.filas[i] = { nombre = "", cantidad = 0, objeto = "", hechos = 0 } end

local function minus(s) return (s or ""):lower() end
local function itemsDe(f) return GetItemCount(f.objeto) or 0 end
-- Filas cargadas del registro de misiones: el progreso sale del propio registro (cuenta tambien
-- las muertes compartidas en grupo). Se busca la mision por su titulo (los indices cambian).
local function objetivoMision(f)
  local m = f.mision
  if not m then return nil end
  for q = 1, GetNumQuestLogEntries() do
    local titulo, _, _, _, cabecera = GetQuestLogTitle(q)
    if titulo == m.titulo and not cabecera then
      local texto, _, hecho = GetQuestLogLeaderBoard(m.obj, q)
      local tiene, total = (texto or ""):match("(%d+)%s*/%s*(%d+)")
      return tonumber(tiene) or (hecho and f.cantidad or 0), tonumber(total) or f.cantidad, hecho
    end
  end
  return nil -- ya no esta en el registro (entregada o abandonada)
end
local function filaLista(f)
  if f.nombre == "" or f.cantidad <= 0 then return true end
  if f.mision then
    local tiene, total, hecho = objetivoMision(f)
    if tiene then return hecho or tiene >= total end
  end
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
  if f.mision then
    local tiene, total = objetivoMision(f)
    if tiene then return tiene .. "/" .. total end
  end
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
  for k in pairs(contados) do contados[k] = nil end
  C.ultimaPelea, C.descansando, C.saltados, C.bolsasAvisado = GetTime(), false, {}, false
  C.iniciarPatrulla()
  -- Questie: cuantos puntos de aparicion de tus enemigos hay cerca (la patrulla ira a ellos)
  local Q = C.Q
  local qx, qy = Q.posicion()
  if qx then
    local n = #Q.puntosCerca(qx, qy, math.max(250, (C.radio or 25) * 4), GetTime())
    A.msg(n > 0 and ("Questie: " .. n .. " puntos de aparicion cerca; la patrulla ira de uno en uno.")
      or "Questie: no tiene puntos de estos enemigos cerca de aqui; patrullo alrededor.")
  end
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
function C.parar(motivo, yaMismo)
  if not C.activo then return end
  if yaMismo then C.P.activa = false end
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
-- Ataques que recibes tu o tu mascota (golpes, fallos, hechizos): quien te ataca y cuando
local ATAQUE = { SWING_DAMAGE = true, SWING_MISSED = true, RANGE_DAMAGE = true, RANGE_MISSED = true,
  SPELL_DAMAGE = true, SPELL_MISSED = true }
local atacantes = {}
local log = CreateFrame("Frame")
log:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
-- Enemigo muerto por ti o tu mascota: cuenta para su fila y queda pendiente de despojar.
-- Llega por el registro de combate o, si este no lo dice, al ver muerto a tu objetivo (paso 0).
local function registrarMuerte(g, nombre)
  if not g or contados[g] then return end
  contados[g] = GetTime()
  C.tocados[g] = nil
  C.muertos[g] = { hora = GetTime(), intentos = 0, busquedas = 0, nombre = nombre }
  local f = filaDe(nombre)
  if f then
    f.hechos = f.hechos + 1
    A.msg((nombre or "?") .. ": " .. C.progreso(f))
  end
  if A.ver then A.msg("caza: " .. (nombre or "?") .. " muerto, pendiente de despojar") end
  if C.refrescar then C.refrescar() end
end
log:SetScript("OnEvent", function(_, _, ...)
  if not C.activo then return end
  local ev, origen, _, destino, nombre = A.registro(...)
  local yo, mascota = UnitGUID("player"), UnitGUID("pet")
  if ATAQUE[ev] and origen and origen ~= yo and origen ~= mascota and (destino == yo or (mascota and destino == mascota)) then
    atacantes[origen] = GetTime()
  end
  if ev == "UNIT_DIED" then atacantes[destino] = nil end
  if DANO[ev] and (origen == yo or (mascota and origen == mascota)) then
    C.tocados[destino] = true
  elseif ev == "UNIT_DIED" and C.tocados[destino] then
    registrarMuerte(destino, nombre)
  end
end)
-- Botin: con la ventana abierta se coge TODO (aunque el cliente no tenga despojar automatico);
-- al cerrarse, ese cadaver queda despojado y no se vuelve a por el
local botin = CreateFrame("Frame")
botin:RegisterEvent("LOOT_OPENED")
botin:RegisterEvent("LOOT_CLOSED")
botin:SetScript("OnEvent", function(_, e)
  if not C.activo then return end
  local g = UnitGUID("target")
  if e == "LOOT_OPENED" then
    for i = (GetNumLootItems and GetNumLootItems() or 0), 1, -1 do LootSlot(i) end
  elseif g and C.muertos[g] then
    C.muertos[g] = nil
    C.fallosBotin = 0
  end
end)
-- Cadaver propio pendiente de despojar (el mas reciente; los de mas de 2 min se olvidan)
local function pendiente(ahora)
  local mejor, mg
  for g, m in pairs(C.muertos) do
    if ahora - m.hora > 120 or m.busquedas > 4 then
      C.muertos[g] = nil
    elseif not mejor or m.hora > mejor.hora then
      mejor, mg = m, g
    end
  end
  return mg, mejor
end
-- Los objetos se cuentan en las bolsas (y se avisa una vez si se llenan); al morir, la caza para
local function huecosLibres()
  local n = 0
  for b = 0, 4 do n = n + (GetContainerNumFreeSlots(b) or 0) end
  return n
end
local bolsas = CreateFrame("Frame")
bolsas:RegisterEvent("BAG_UPDATE")
bolsas:RegisterEvent("PLAYER_DEAD")
bolsas:RegisterEvent("QUEST_LOG_UPDATE")
bolsas:SetScript("OnEvent", function(_, e)
  if not C.activo then return end
  if e == "PLAYER_DEAD" then return C.parar("has muerto: caza detenida.", true) end
  if e == "BAG_UPDATE" and not C.bolsasAvisado and huecosLibres() == 0 then
    C.bolsasAvisado = true
    aviso("|cffff8000bolsas llenas: ya no podre recoger objetos.|r")
  end
  if C.refrescar then C.refrescar() end
end)
-- "El objetivo tiene que estar delante de ti"
local avisos = CreateFrame("Frame")
avisos:RegisterEvent("UI_ERROR_MESSAGE")
avisos:SetScript("OnEvent", function(_, _, a1)
  if not C.activo then return end
  if a1 == ERR_BADATTACKFACING or a1 == SPELL_FAILED_UNIT_NOT_INFRONT then C.deEspaldas = GetTime() end
end)
-- Hay peligro: un enemigo VIVO os ha atacado a ti o a tu mascota en los ultimos 3 s. Antes
-- contaba estar "en combate", y esa marca dura unos segundos despues de matar: en vez de
-- despojar, la caza buscaba con Tab, pillaba al siguiente enemigo y nunca despojaba.
local function peligro()
  local ahora = GetTime()
  for g, t in pairs(atacantes) do
    if ahora - t < 3 then return true end
    if ahora - t > 30 then atacantes[g] = nil end
  end
  return false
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
-- Elite (o jefe) de 2+ niveles mas que tu: no se empieza contra el (si te ataca, si se pelea)
local function duro(u)
  local c, nivel = UnitClassification(u), UnitLevel(u) or 0
  return c == "worldboss" or nivel < 0
    or ((c == "elite" or c == "rareelite") and nivel >= UnitLevel("player") + 2)
end
local function valido(u)
  if not enemigoVivo(u) then return false end
  if filaDe(UnitName(u)) then
    if not meAtaca(u) and duro(u) then
      local g = UnitGUID(u)
      if g and not C.saltados[g] then
        C.saltados[g] = true
        A.msg("|cffff8000" .. (UnitName(u) or "?") .. " es elite y de mas nivel: lo dejo (buscalo tu si quieres).|r")
      end
      return false
    end
    return true
  end
  return (UnitAffectingCombat("player") or (UnitExists("pet") and UnitAffectingCombat("pet"))) and meAtaca(u)
end
-- A tiro de tu ataque (para los de distancia; cuerpo a cuerpo: lo hace interactuar)
local function aTiro() return A.enRangoAsistir("target") end
-- Distancia aproximada del objetivo, por bandas: 1 a melee, 2 a menos de 28 m, 3 a tiro, 4 lejos
local function banda()
  if A.aMele() then return 1 end
  if CheckInteractDistance("target", 4) then return 2 end
  if aTiro() then return 3 end
  return 4
end
local function vidaP() return UnitHealth("player") / math.max(UnitHealthMax("player"), 1) end
local function manaP()
  if UnitPowerType("player") ~= 0 or UnitPowerMax("player", 0) <= 0 then return 1 end
  return UnitPower("player", 0) / UnitPowerMax("player", 0)
end
-- Descansa con vida <55% o mana <35% y, ya puesto, hasta el 90%
local function descansar()
  if UnitAffectingCombat("player") then C.descansando = false; return false end
  if vidaP() < 0.55 or manaP() < 0.35 then C.descansando = true end
  if C.descansando and vidaP() >= 0.9 and manaP() >= 0.9 then C.descansando = false end
  return C.descansando
end
-- Comiendo o bebiendo y ya lleno: se puede levantar (el Nucleo deja seguir a la caza)
function C.lleno() return vidaP() >= 0.97 and manaP() >= 0.97 end
-- Mejor comida y bebida de las bolsas para tu nivel (por el hechizo del objeto: "Comida"/"Bebida")
local function mejorDe(hechizo)
  local mejor, nivelMejor = nil, -1
  if not hechizo then return nil end
  for b = 0, 4 do
    for ranura = 1, GetContainerNumSlots(b) or 0 do
      local enlace = GetContainerItemLink(b, ranura)
      if enlace and GetItemSpell(enlace) == hechizo then
        local nombre, _, _, _, nivel = GetItemInfo(enlace)
        nivel = nivel or 0
        if nombre and nivel <= UnitLevel("player") and nivel > nivelMejor then mejor, nivelMejor = nombre, nivel end
      end
    end
  end
  return mejor
end
local ultimaComida = 0
local function macroComer()
  if GetTime() - ultimaComida < 4 then return nil end
  local COMIDA, BEBIDA = A.nombre(433), A.nombre(430)
  local t = {}
  if vidaP() < 0.9 and not UnitBuff("player", COMIDA or "") then
    local c = mejorDe(COMIDA)
    if c then t[#t + 1] = "/use " .. c end
  end
  if manaP() < 0.9 and not UnitBuff("player", BEBIDA or "") then
    local d = mejorDe(BEBIDA)
    if d then t[#t + 1] = "/use " .. d end
  end
  if #t == 0 then return nil end
  ultimaComida = GetTime()
  return table.concat(t, "\n")
end
-- Questie (opcional) --------------------------------------------------------------------
-- Si tienes Questie (Questie-335), sus datos dicen donde aparecen los enemigos de cada
-- objetivo de mision (tambien los que sueltan un objeto: "Ojo de makrura" -> los makrura). La
-- patrulla va entonces de punto en punto (el mas cercano sin visitar en 2 min) en vez de pasear
-- al azar. Posiciones en METROS del mundo con su HereBeDragons (QuestieCompat.HBD).
-- Nada de esto es obligatorio: sin Questie, o si algo falla, se patrulla como siempre.
local Q = { puntos = {}, visitados = {}, hora = 0 }
local function modulo(n)
  local L = rawget(_G, "QuestieLoader")
  if type(L) ~= "table" or type(L.ImportModule) ~= "function" then return nil end
  local ok, m = pcall(L.ImportModule, L, n)
  return ok and type(m) == "table" and m or nil
end
local function hbd()
  local qc = rawget(_G, "QuestieCompat")
  local h = type(qc) == "table" and rawget(qc, "HBD")
  return type(h) == "table" and type(h.GetPlayerWorldPosition) == "function" and h or nil
end
function Q.disponible() return hbd() ~= nil and modulo("QuestiePlayer") ~= nil end
-- Posicion del jugador en metros del mundo (x crece al oeste, y al norte) e instancia
function Q.posicion()
  local h = hbd()
  if not h then return nil end
  local ok, x, y, inst = pcall(h.GetPlayerWorldPosition, h)
  if ok and x then return x, y, inst end
end
-- Objetivos de Questie de tus misiones: f(titulo, indice, objetivo)
local function objetivosQuestie(f)
  local qp = modulo("QuestiePlayer")
  if not (qp and qp.currentQuestlog) then return end
  for _, q in pairs(qp.currentQuestlog) do
    if type(q) == "table" and q.Objectives then
      for i, o in pairs(q.Objectives) do
        if type(o) == "table" and o.spawnList then f(q.LocalizedName or q.name, i, o) end
      end
    end
  end
end
-- Nombres de los enemigos de un objetivo (para "De la mision" con objetos): si todos empiezan
-- igual ("Makrura arrastrarrocas", "Makrura escupefango") se usa lo comun ("Makrura")
function Q.enemigosDe(titulo, indice)
  local nombres = {}
  pcall(objetivosQuestie, function(t, i, o)
    if t == titulo and i == indice then
      for _, sp in pairs(o.spawnList) do if sp.Name then nombres[#nombres + 1] = sp.Name end end
    end
  end)
  if #nombres == 0 then return nil end
  local comun = nombres[1]
  for k = 2, #nombres do
    local a, b, n = comun, nombres[k], 0
    while n < #a and n < #b and a:sub(n + 1, n + 1):lower() == b:sub(n + 1, n + 1):lower() do n = n + 1 end
    comun = a:sub(1, n)
  end
  comun = comun:gsub("%s+%S*$", ""):gsub("^%s+", "") -- solo palabras enteras
  if #comun < 3 then comun = nombres[1] end
  return comun
end
-- Puntos de aparicion (metros del mundo, misma instancia) de los enemigos de tus filas
local function recalcularPuntos()
  local h = hbd()
  local zdb = modulo("ZoneDB")
  local px, py, inst = Q.posicion()
  local t = {}
  if not (h and zdb and px) then return t end
  objetivosQuestie(function(titulo, i, o)
    if o.Completed then return end
    for _, f in ipairs(C.filas) do
      local m = f.mision
      local porMision = m and m.titulo == titulo and m.obj == i
      for _, sp in pairs(o.spawnList) do
        local porNombre = f.nombre ~= "" and sp.Name and minus(sp.Name):find(minus(f.nombre), 1, true)
        if (porMision or porNombre) and not filaLista(f) and type(sp.Spawns) == "table" then
          for area, lista in pairs(sp.Spawns) do
            local ui = zdb.GetUiMapIdByAreaId and zdb:GetUiMapIdByAreaId(area)
            if ui and type(lista) == "table" then
              for _, c in ipairs(lista) do
                if c[1] and c[1] >= 0 then
                  local wx, wy, wi = h:GetWorldCoordinatesFromZone(c[1] / 100, c[2] / 100, ui)
                  if wx and wi == inst then t[#t + 1] = { wx, wy } end
                end
              end
            end
          end
        end
      end
    end
  end)
  return t
end
-- Puntos a menos de "limite" metros de donde empezaste (se recalcula cada 10 s)
function Q.puntosCerca(cx, cy, limite, ahora)
  if ahora - Q.hora > 10 then
    Q.hora = ahora
    local ok, t = pcall(recalcularPuntos)
    Q.puntos = ok and t or {}
    if not ok and A.ver then A.msg("caza: Questie no respondio (" .. tostring(t) .. ")") end
  end
  local r = {}
  for _, p in ipairs(Q.puntos) do
    if (p[1] - cx) ^ 2 + (p[2] - cy) ^ 2 < limite * limite then r[#r + 1] = p end
  end
  return r
end
-- El mas cercano a ti que no hayas pisado en 2 minutos (si ya pisaste todos, el mas antiguo)
function Q.siguiente(x, y, cerca, ahora)
  local mejor, dMejor, viejo, tViejo
  for _, p in ipairs(cerca) do
    local clave = math.floor(p[1]) .. ":" .. math.floor(p[2])
    local t = Q.visitados[clave] or 0
    local d = (p[1] - x) ^ 2 + (p[2] - y) ^ 2
    if ahora - t > 120 and d > 25 then
      if not dMejor or d < dMejor then mejor, dMejor = p, d end
    elseif not tViejo or t < tViejo then
      viejo, tViejo = p, t
    end
  end
  return mejor or viejo
end
function Q.visitar(p, ahora) Q.visitados[math.floor(p[1]) .. ":" .. math.floor(p[2])] = ahora end
function Q.reiniciar() Q.visitados, Q.hora, Q.puntos = {}, 0, {} end
C.Q = Q

-- Patrulla: pasea alrededor del punto donde empezaste ----------------------------------
-- Con posicion del mapa y orientacion elige destinos al azar dentro del radio (cada uno algo
-- mas adelante en el sentido de la marcha, a distinta distancia del centro) y va hacia ellos
-- corriendo y corrigiendo el rumbo con giros a la izquierda o a la derecha SIN pararse: curvas
-- suaves como las de una persona. Sin posicion (cuevas, interiores): corre y cambia de rumbo
-- al azar. Si se queda atascado (corre y no avanza) se desvia y, a la tercera, vuelve al centro.
local P = { activa = false, escala = 1 / 3000, muestra = nil, girarHasta = 0, atascos = 0 }
local ASPECTO = 1.5 -- el mapa de una zona es 1.5 veces mas ancho que alto
-- Unidades por metro del modo en uso (mapa: medida; estima y Questie: ya en metros)
local function escala() return (P.modo == "estima" or P.modo == "questie") and 1 or P.escala end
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
local function azar(a, b) return a + math.random() * (b - a) end
-- Sin posicion del mapa (cuevas, interiores) pero con orientacion: posicion a estima, en
-- metros, sumando lo corrido en cada direccion (velocidad x tiempo). Se desvia con los choques,
-- pero basta para pasear alrededor del punto de inicio en vez de alejarse sin rumbo.
local function estima(ahora, vel)
  if not GetPlayerFacing then return nil end
  local e = P.est
  if not e then e = { x = 0, y = 0, t = ahora }; P.est = e end
  local dt = math.min(ahora - e.t, 0.5)
  local f = GetPlayerFacing()
  e.x, e.y, e.t = e.x - math.sin(f) * vel * dt, e.y - math.cos(f) * vel * dt, ahora
  return e.x, e.y
end
local function iniciarPatrulla()
  local x, y = posicion()
  P.modo = x and "mapa" or "estima"
  P.est = nil
  Q.reiniciar()
  local qx, qy = Q.posicion()
  if qx then P.modo, x, y = "questie", qx, qy end
  if not x then x, y = estima(GetTime(), 0) end
  P.centro = x and { x, y } or nil
  P.destino, P.muestra, P.atascos, P.esquivar = nil, nil, 0, nil
  P.ang = azar(0, 2 * math.pi)
  P.sentido = math.random() < 0.5 and 1 or -1 -- vueltas a la izquierda o a la derecha
end
local function nuevoDestino(alCentro)
  local R = (C.radio or 25) * escala()
  if alCentro or not P.centro then
    P.destino = P.centro and { P.centro[1], P.centro[2] }
    return
  end
  P.ang = P.ang + P.sentido * azar(math.pi / 4, math.pi * 0.6)
  if math.random() < 0.15 then P.sentido = -P.sentido end -- de vez en cuando cambia de sentido
  local r = R * azar(0.4, 1)
  P.destino = { P.centro[1] + r * math.cos(P.ang), P.centro[2] + r * math.sin(P.ang) }
end
-- Escala (unidades de mapa por metro) medida en tramos rectos con la velocidad de GetUnitSpeed;
-- de paso detecta atascos: corriendo en linea recta casi sin moverse
local function medir(x, y, ahora, vel, recto)
  if vel == 0 or not recto then P.muestra = { x, y, ahora }; return end
  if not P.muestra then P.muestra = { x, y, ahora }; return end
  local dt = ahora - P.muestra[3]
  if dt < 1.2 then return end
  local d = math.sqrt((x - P.muestra[1]) ^ 2 + (y - P.muestra[2]) ^ 2)
  local metros = vel * dt
  if d < metros * escala() * 0.25 then
    P.atascado = true
  elseif metros > 4 and P.modo == "mapa" then
    P.escala = P.escala * 0.6 + (d / metros) * 0.4
  end
  P.muestra = { x, y, ahora }
end
local function girar(ahora, segundos, derecha)
  if P.est then estima(ahora, GetUnitSpeed("player")) end -- cerrar el tramo recto antes del giro
  P.girarHasta = ahora + segundos
  P.girarDer = derecha
  P.muestra = nil
  return derecha and "girarD" or "girar"
end
local function correr(ahora)
  if ahora - (P.ultimoCorrer or 0) < 1.6 then return end
  P.ultimoCorrer = ahora
  return "correr"
end
-- Que tecla toca para seguir la patrulla (nil = ninguna; se puede buscar mientras se corre)
local function patrullar(ahora)
  local vel = GetUnitSpeed("player")
  if ahora < P.girarHasta then return P.girarDer and "girarD" or "girar" end
  P.activa = true
  local x, y = posicion()
  local modo = x and "mapa" or "estima"
  local qx, qy = Q.posicion()
  if qx then modo, x, y = "questie", qx, qy end
  if not x then x, y = estima(ahora, vel) end
  if x and modo ~= P.modo then
    -- Entra o sale de una cueva: se empieza de nuevo alrededor de donde esta
    P.modo, P.centro, P.destino, P.muestra = modo, { x, y }, nil, nil
  end
  if not (x and P.centro) then
    -- A ciegas: corre haciendo lazos irregulares (casi siempre gira hacia el mismo lado, a
    -- veces un poco al otro) para no alejarse mucho sin saber donde esta
    if vel == 0 then return correr(ahora) end
    if ahora > (P.proximoGiro or 0) then
      P.proximoGiro = ahora + azar(2, 3.5)
      local s = P.sentido or 1
      if math.random() < 0.2 then return girar(ahora, azar(0.1, 0.25), s > 0) end
      return girar(ahora, azar(0.3, 0.55), s < 0)
    end
    return
  end
  if P.atascado then
    -- Atasco: desvio hacia un lado (corriendo se desliza por la pared) y otro destino
    P.atascado = nil
    P.atascos = P.atascos + 1
    if P.destino and P.destino.questie then Q.visitar(P.destino.questie, ahora) end
    nuevoDestino(P.atascos >= 3)
    if P.atascos >= 3 then P.atascos = 0 end
    return girar(ahora, azar(0.35, 0.7), math.random() < 0.5)
  end
  -- Con Questie: de punto de aparicion en punto de aparicion (a menos de 250 m del inicio)
  local cerca = P.modo == "questie" and Q.puntosCerca(P.centro[1], P.centro[2], math.max(250, (C.radio or 25) * 4), ahora) or {}
  if #cerca > 0 and not (P.destino and P.destino.questie) then P.destino = nil end
  if not P.destino then
    local p = #cerca > 0 and Q.siguiente(x, y, cerca, ahora)
    if p then P.destino = { p[1], p[2], questie = p } else nuevoDestino() end
    C.estado = p and ("Patrullando: punto de Questie (" .. #cerca .. " cerca)") or C.estado
  end
  local dx, dy = P.destino[1] - x, P.destino[2] - y
  if math.sqrt(dx * dx + dy * dy) < (P.destino.questie and 10 or 5) * escala() then
    if P.destino.questie then Q.visitar(P.destino.questie, ahora) end
    P.atascos = 0
    P.destino = nil
    return
  end
  -- Orientacion del juego: 0 = norte y crece hacia la izquierda; en el mapa la y crece hacia el
  -- sur. En metros de Questie la x crece al oeste y la y al norte.
  local rumbo = P.modo == "questie" and math.atan2(dx, dy) or math.atan2(-dx, -dy)
  local err = angulo(rumbo - GetPlayerFacing())
  if vel == 0 then
    -- Parado: primero mirar hacia el destino (giro corto) y luego correr
    if math.abs(err) > 0.5 then return girar(ahora, math.abs(err) / math.pi, err < 0) end
    return correr(ahora)
  end
  if P.modo == "mapa" or P.modo == "questie" then medir(x, y, ahora, vel, math.abs(err) < 0.3) end
  -- Corriendo: giro medido (180 grados/s) hacia el destino, sin pararse; desvios pequenos se
  -- dejan (se corrigen solos al acercarse). Asi hace curvas y tramos rectos, sin zigzag.
  if math.abs(err) > 0.3 then return girar(ahora, math.abs(err) / math.pi * 0.9, err < 0) end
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
  if terminado() and (C.sinInteract or not pendiente(ahora) or peligro()) then
    local p = dejarDePatrullar()
    if p then return p end
    if not UnitAffectingCombat("player") then C.parar("|cff00ff00mision completa! Vuelve al NPC a entregarla.|r") end
    return
  end
  -- 0) Tu objetivo acaba de morir y el cadaver es tuyo (lo "tocaste" tu): se apunta aunque el
  --    registro de combate no lo haya dicho (asi tambien cuenta y se despoja)
  local g = UnitGUID("target")
  if g and UnitIsDead("target") and not contados[g] and not UnitIsPlayer("target")
    and not UnitIsFriend("player", "target")
    and (C.tocados[g] or (UnitIsTappedByPlayer and UnitIsTappedByPlayer("target"))) then
    registrarMuerte(g, UnitName("target"))
  end
  -- 1) Despojar el cadaver seleccionado si lo matamos nosotros, solo si nadie te ataca
  --    a ti o a la mascota (si no, primero se matan esos: paso 3)
  local m = g and C.muertos[g]
  if m and UnitIsDead("target") and not peligro() then
    local p = dejarDePatrullar()
    if p then return p end
    if m.intentos < 4 and not C.sinInteract then
      if ahora - ultimoInteract > 1.5 then m.intentos = m.intentos + 1; ultimoInteract = ahora end
      C.estado = "Despojando " .. (m.nombre or "")
      return "interactuar"
    end
    C.muertos[g] = nil -- sin botin o no se puede llegar
    C.fallosBotin = (C.fallosBotin or 0) + 1
    if C.fallosBotin == 3 then
      A.msg("|cffff8000no consigo despojar (3 cadaveres seguidos). Revisa que la tecla "
        .. A.teclaCaza("interactuar") .. " haga 'Interactuar con el objetivo' y que este activado"
        .. " 'Clic para moverse'. Con /asis ver veras que intenta.|r")
    end
  end
  -- 1b) Sondeo (ver paso 2): si Tab encontro uno valido MAS CERCA, se queda; si no, se vuelve al
  --     que habia (/targetlasttarget)
  if C.sondeo then
    local antes = C.sondeo
    C.sondeo = nil
    local mejor = valido("target") and UnitGUID("target") ~= antes.g and banda() < antes.banda
    if not mejor and UnitGUID("target") ~= antes.g and not InCombatLockdown() then
      A.ponerMacro("buscar", "/targetlasttarget")
      return "buscar"
    end
    if mejor and A.ver then A.msg("caza: hay uno mas cerca, cambio a " .. (UnitName("target") or "?")) end
    g = UnitGUID("target")
  end
  -- 2) Objetivo valido: aprobarlo (la rotacion de leveo ya puede pelear) y acercarse si hace falta
  if valido("target") then
    A.aprobar(g)
    C.intentos, C.ultimaPelea = 0, ahora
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
      if C.sinInteract then return girar(ahora, 1) end
      ultimoInteract = ahora
      return "interactuar"
    end
    if ahora < (P.girarHasta or 0) then return P.girarDer and "girarD" or "girar" end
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
          A.msg("|cffff8000'Ir al objetivo' no mueve al personaje: revisa que la tecla "
            .. A.teclaCaza("interactuar") .. " haga 'Interactuar con el objetivo' y la opcion"
            .. " 'Clic para moverse'. Sigo sin acercarme.|r")
        end
      end
      -- Corriendo hacia uno lejano que aun no pelea: cada 2.5 s se mira con Tab si hay otro de
      -- la lista mas cerca delante (paso 1b decide si se queda con el nuevo o vuelve al de antes)
      if not C.sinInteract and vel > 0 and banda() >= 3 and not UnitAffectingCombat("player")
        and not meAtaca("target") and ahora - (C.ultimoSondeo or 0) > 2.5 then
        C.ultimoSondeo = ahora
        C.sondeo = { g = g, banda = banda() }
        return "tab"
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
  --    El boton "tab" toma (en combate) primero el objetivo de la mascota y si no, Tab. Si 4 Tab no lo encuentran
  --    (esta a tu espalda), un cuarto de vuelta y otra vez.
  if peligro() then
    C.ultimaPelea = ahora
    local p = dejarDePatrullar()
    if p then return p end
    if GetUnitSpeed("player") > 0 and ahora - ultimoInteract < 3 then ultimoInteract = 0; return "parar" end
    if ahora < (P.girarHasta or 0) then return P.girarDer and "girarD" or "girar" end
    C.estado = "Buscando a quien te ataca"
    if ahora - (C.ultimoTab or 0) < 0.5 then return end
    C.ultimoTab = ahora
    C.tabs = (C.tabs or 0) + 1
    if C.tabs > 4 then
      C.tabs = 0
      return girar(ahora, 0.5, math.random() < 0.5) -- un cuarto de vuelta a un lado u otro
    end
    return "tab"
  end
  C.tabs = 0
  -- 3b) Cadaveres propios sin despojar (p. ej. otro enemigo se metio en la pelea): se vuelve a
  --     seleccionar cada uno (primero el objetivo anterior, luego por nombre) y el paso 1 lo despoja
  if not C.sinInteract then
    local pg, pm = pendiente(ahora)
    if pg and ahora - (C.ultimaVuelta or 0) > 1 and not InCombatLockdown() then
      local p = dejarDePatrullar()
      if p then return p end
      C.ultimaVuelta = ahora
      pm.busquedas = pm.busquedas + 1
      C.estado = "Volviendo a despojar " .. (pm.nombre or "")
      A.ponerMacro("buscar", pm.busquedas == 1 and "/targetlasttarget"
        or ("/cleartarget\n/target " .. (pm.nombre or "")))
      return "buscar"
    end
    if pg then return end -- esperando a que el paso 1 actue
  end
  -- 4) Descansar antes de buscar otro
  if descansar() then
    local p = dejarDePatrullar()
    if p then return p end
    C.ultimaPelea = ahora
    local m = not InCombatLockdown() and macroComer()
    if m then
      C.estado = "Comiendo / bebiendo"
      A.ponerMacro("buscar", m)
      return "buscar"
    end
    C.estado = "Descansando (vida o mana bajos)"
    return
  end
  -- Mucho rato sin enemigos: se para (no dar vueltas para siempre en una zona vacia)
  if ahora - (C.ultimaPelea or ahora) > 180 then
    return C.parar("3 minutos sin encontrar enemigos de la lista: caza detenida. Prueba en otra parte de la zona.")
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
  -- Primero Tab (el enemigo mas cercano que tienes delante); luego /target nombre, que puede
  -- elegir uno lejano o a tu espalda
  if C.intentos % 2 == 0 and not InCombatLockdown() then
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
v:SetWidth(460); v:SetHeight(250)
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

texto(24, -18, "Caza de mision (Leveo)"):SetWidth(410)
texto(24, -40, "Enemigo (nombre o parte)", "GameFontNormalSmall")
texto(202, -40, "Cant.", "GameFontNormalSmall")
texto(246, -40, "Objeto (opcional, Shift+clic)", "GameFontNormalSmall")
local cajas = {}
-- Caja de objeto con el cursor dentro: Shift+clic en un objeto (bolsas, botin, misiones, chat)
-- escribe ahi su nombre en vez de pegarlo en el chat
local cajaObjeto
local function nombreDeEnlace(enlace)
  return (enlace and (GetItemInfo(enlace) or enlace:match("%[(.-)%]"))) or nil
end
local insertarOriginal = ChatEdit_InsertLink or function() return false end
ChatEdit_InsertLink = function(enlace, ...)
  if cajaObjeto and cajaObjeto:HasFocus() and enlace and enlace:find("item:") then
    local n = nombreDeEnlace(enlace)
    if n then cajaObjeto:SetText(n); cajaObjeto:ClearFocus(); return true end
  end
  return insertarOriginal(enlace, ...)
end
for i = 1, 3 do
  local y = -54 - (i - 1) * 26
  local nombre, cant, obj = caja(28, y, 165), caja(204, y, 34, true), caja(250, y, 100)
  -- Boton "Obj": pone en ESTA fila el enemigo que tienes seleccionado (el NPC que suelta el objeto)
  local bObj = CreateFrame("Button", nil, v, "UIPanelButtonTemplate")
  bObj:SetWidth(36); bObj:SetHeight(20); bObj:SetPoint("TOPLEFT", 356, y); bObj:SetText("Obj")
  bObj:SetScript("OnClick", function()
    if C.activo then return A.msg("para la caza antes de cambiar los enemigos.") end
    local n = UnitExists("target") and not UnitIsPlayer("target") and UnitName("target")
    if not n then return A.msg("selecciona antes al enemigo que tienes que matar.") end
    nombre:SetText(n)
  end)
  bObj:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Poner mi objetivo en esta fila")
    GameTooltip:AddLine("Selecciona al enemigo (el que suelta el objeto) y pulsa.", 1, 1, 1)
    GameTooltip:AddLine("Objeto: pulsa en su caja y haz Shift+clic en el objeto.", 1, 1, 1)
    GameTooltip:Show()
  end)
  bObj:SetScript("OnLeave", function() GameTooltip:Hide() end)
  obj:SetScript("OnEditFocusGained", function(self) cajaObjeto = self end)
  local prog = texto(398, y - 4, "", "GameFontHighlightSmall")
  cajas[i] = { nombre, cant, obj, prog, bObj }
end
local bPat = boton(24, -134, 250, "", function()
  C.patrulla = not C.patrulla; C.refrescar()
end)
texto(290, -138, "Radio (m)", "GameFontNormalSmall")
local cRadio = caja(352, -134, 34, true)
cRadio:SetText("25")
local estado = texto(24, -216, "", "GameFontHighlightSmall")
estado:SetWidth(410)

local function leer()
  for i, c in ipairs(cajas) do
    local f = C.filas[i]
    f.mision = c.mision
    f.nombre = (c[1]:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    f.cantidad = tonumber(c[2]:GetText()) or 0
    f.objeto = (c[3]:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
  end
  C.radio = math.max(10, math.min(60, tonumber(cRadio:GetText()) or 25))
end
-- Enemigo seleccionado ahora mismo -> primera fila vacia
boton(24, -160, 120, "Poner mi objetivo", function()
  local n = UnitExists("target") and UnitName("target")
  if not n then return A.msg("selecciona antes al enemigo.") end
  for _, c in ipairs(cajas) do
    if (c[1]:GetText() or "") == "" then c[1]:SetText(n); return end
  end
  cajas[1][1]:SetText(n)
end)
-- Objetivos de la mision seleccionada en el registro (L): "Lobo asesinado: 2/8" -> enemigo y
-- cantidad; "Piel de lobo: 1/6" -> objeto y cantidad (el enemigo que lo suelta lo escribes tu)
local SUFIJOS = { " asesinados?$", " asesinadas?$", " muertos?$", " muertas?$", " derrotados?$",
  " derrotadas?$", " slain$", " killed$" }
boton(150, -160, 120, "De la mision", function()
  if C.activo then return A.msg("para la caza antes de cambiar los enemigos.") end
  local q = GetQuestLogSelection and GetQuestLogSelection() or 0
  local titulo, _, _, _, cabecera = GetQuestLogTitle(q)
  if q == 0 or not titulo or cabecera then
    return A.msg("abre el registro de misiones (L), pulsa la mision y vuelve a probar.")
  end
  for _, c in ipairs(cajas) do c[1]:SetText(""); c[2]:SetText(""); c[3]:SetText(""); c.mision = nil end
  local i, faltaEnemigo = 0, false
  for o = 1, GetNumQuestLeaderBoards(q) do
    local texto, tipo = GetQuestLogLeaderBoard(o, q)
    local desc, total = (texto or ""):match("^(.-):%s*%d+%s*/%s*(%d+)")
    if desc and (tipo == "monster" or tipo == "item") and i < 3 then
      i = i + 1
      local c = cajas[i]
      if tipo == "monster" then
        for _, suf in ipairs(SUFIJOS) do desc = desc:gsub(suf, "") end
        c[1]:SetText(desc)
      else
        c[3]:SetText(desc)
        local enemigo = Q.enemigosDe(titulo, o)
        if enemigo then c[1]:SetText(enemigo) else faltaEnemigo = true end
      end
      c[2]:SetText(total)
      c.mision = { titulo = titulo, obj = o }
    end
  end
  if i == 0 then return A.msg("esa mision no pide matar enemigos ni recoger objetos.") end
  A.msg("cargada: " .. titulo .. (faltaEnemigo and
    " |cffffd100(escribe que enemigo suelta cada objeto)|r" or ""))
end)
boton(276, -160, 158, "Borrar", function()
  if C.activo then return A.msg("para la caza antes de borrar.") end
  for _, c in ipairs(cajas) do c[1]:SetText(""); c[2]:SetText(""); c[3]:SetText(""); c.mision = nil end
end)
local bIr = boton(24, -188, 410, "", function()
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
    if C.activo then c[5]:Disable() else c[5]:Enable() end
  end
  bIr:SetText(C.activo and "Parar la caza" or "Empezar la caza")
  bPat:SetText("Dar vueltas buscando enemigos: " .. (C.patrulla and "SI" or "NO"))
  estado:SetText(C.activo and ("|cff00ff00Cazando|r - " .. (C.estado or "")) or
    "Escribe los enemigos (o \"De la mision\" / \"Obj\") y pulsa Empezar en la zona.")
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
