local _, A = ...
local N, sabe, listo = A.nombre, A.sabe, A.listo
local P = {}
A.p = P

function P.obj()
  return UnitExists("target") and UnitCanAttack("player", "target")
    and not UnitIsDeadOrGhost("target") and not UnitIsFriend("player", "target")
end
-- PVE/PVP, con "Iniciar combate": tambien sirve un enemigo sin pelear (que no sea de otro jugador)
local function ajeno()
  return UnitIsTapped and UnitIsTapped("target") and not UnitIsTappedByPlayer("target")
end
-- LEVEO: objetivos aprobados. Solo se pelea contra un enemigo que elegiste con click derecho
-- (autoataque o disparo automatico) o al que te llevo la asistencia al foco.
A.aprobados = {}
function A.aprobar(guid)
  if not guid then return end
  local ahora = GetTime()
  for g, t in pairs(A.aprobados) do -- limpieza de los viejos
    if ahora - t > 120 then A.aprobados[g] = nil end
  end
  A.aprobados[guid] = ahora
end
-- Autoataque encendido (click derecho sobre un enemigo, aunque este lejos)
function P.autoataque()
  return A.autoataque or (IsCurrentSpell and A.nombre(6603) and IsCurrentSpell(A.nombre(6603))) and true or false
end
-- A melee de verdad: el primer golpe cuerpo a cuerpo conocido de la lista que de respuesta;
-- si no hay ninguno (niveles bajos, sanadores), el propio "Atacar"; y solo si el cliente no
-- contesta, la distancia de duelo (unos 10 m). Antes se iba directo a los 10 m y algunas
-- habilidades de area (Consagracion, Atronar...) salian a 8-10 m sin alcanzar al enemigo.
function A.aMele(lista, u)
  u = u or "target"
  for _, id in ipairs(lista or {}) do
    local h = N(id)
    local r = h and sabe(h) and IsSpellInRange(h, u)
    if r == 0 or r == 1 then return r == 1 end
  end
  local at = N(6603)
  local r = at and IsSpellInRange(at, u)
  if r == 0 or r == 1 then return r == 1 end
  return CheckInteractDistance(u, 3) and true or false
end
-- Jefe (calavera o worldboss): su cuerpo es tan grande que la distancia de duelo no sirve
function P.jefe()
  return UnitClassification("target") == "worldboss" or (UnitLevel("target") or 0) < 0
end
-- Enemigos distintos que te pegan CUERPO A CUERPO (golpes blancos) en los ultimos s segundos.
-- Solo los golpes blancos: un lanzador a 30 m tambien "te pega" y no lo alcanza un Atronar.
local golpeadores, yoG = {}, nil
local regG = CreateFrame("Frame")
regG:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
regG:SetScript("OnEvent", function(_, _, ...)
  local ev, origen, _, destino = A.registro(...)
  yoG = yoG or UnitGUID("player")
  if destino == yoG and origen and (ev == "SWING_DAMAGE" or ev == "SWING_MISSED") then
    golpeadores[origen] = GetTime()
  end
end)
function A.cuantosMele(s)
  local n, ahora = 0, GetTime()
  for g, t in pairs(golpeadores) do
    if ahora - t < (s or 4) then n = n + 1 elseif ahora - t > 30 then golpeadores[g] = nil end
  end
  return n
end
-- Fuera del alcance cuerpo a cuerpo (o el juego acaba de decir "Estas demasiado lejos")
function P.lejosMele()
  return (A.errLejos or 0) > GetTime() or not CheckInteractDistance("target", 3)
end
-- Autoataque cuerpo a cuerpo encendido contra un enemigo que esta lejos
function P.detenerAuto() return P.autoataque() and P.obj() and P.lejosMele() end
-- PVE/PVP: como siempre (combate, click derecho o "iniciar combate")
local function peleaClasica()
  if UnitAffectingCombat("player") or UnitAffectingCombat("target") then return true end
  if ajeno() then return false end
  if P.autoataque() then return true end
  -- Sigue contando aunque se apague el autoataque (lo apaga "detener" para castear de lejos)
  if A.intento and A.intento == UnitGUID("target") and GetTime() < (A.intentoHasta or 0) then return true end
  return A.db and A.db.iniciar and true or false
end
function P.pelea()
  if not P.obj() then return false end
  if not A.enLeveo() then return peleaClasica() end
  local g = UnitGUID("target")
  -- Atacando ahora mismo (cuerpo a cuerpo o disparo automatico): queda aprobado
  if P.autoataque() or (IsAutoRepeatSpell and A.nombre(75) and IsAutoRepeatSpell(A.nombre(75))) then
    A.aprobar(g)
    return true
  end
  local t = A.aprobados[g]
  if not t then return false end
  -- Sigue valiendo en combate (aunque "detener" apague el autoataque) o 15 s desde que lo elegiste
  return UnitAffectingCombat("player") or GetTime() - t < 15
end
function P.pj() return UnitIsPlayer("target") end
function P.casteando() return UnitCastingInfo("target") or UnitChannelInfo("target") end
function P.movil() return GetUnitSpeed("player") > 0 end
function P.mio(h) return UnitDebuff("target", h, nil, "PLAYER") end
function P.puntos() return GetComboPoints("player", "target") end
function P.tengo(n) return n and UnitBuff("player", n) end
function P.stacks(n) local _, _, _, c = UnitBuff("player", n); return c or 0 end
function P.pct(tipo) local m = UnitPowerMax("player", tipo); return m > 0 and UnitPower("player", tipo) / m or 0 end
function P.vida(u) return UnitHealth(u) / math.max(UnitHealthMax(u), 1) end
function P.rango(r) return IsSpellInRange(r.h, "target") == 1 end
function P.fuerte() return A.db.cds and P.obj() and (P.pj() or UnitClassification("target") ~= "normal") end
-- posturas, formas, presencias y auras
function P.forma(n)
  for i = 1, GetNumShapeshiftForms() do
    local _, nombre, activo = GetShapeshiftFormInfo(i)
    if nombre == n and activo then return true end
  end
end
function A.tipoDebuff(x, tipos)
  for i = 1, 40 do
    local n, _, _, _, t = UnitDebuff(x, i)
    if not n then return false end
    if t and tipos[t] then return true end
  end
  return false
end

-- Fabrica de rotaciones: cada entrada es un hechizo con su condicion;
-- las listas (por modo y especialidad) dan la prioridad.
function A.fabrica(cfg)
  local F, cat, orden, ultimoMele = {}, {}, {}, 0
  local MELE = type(cfg.mele) == "table" and cfg.mele or { cfg.mele }
  local meleHora, meleOk = -1, false
  function F.mele()
    -- Se calcula una vez por vuelta (muchas entradas lo preguntan en la misma decision)
    if GetTime() == meleHora then return meleOk end
    meleHora = GetTime()
    -- Primer golpe cuerpo a cuerpo conocido que de respuesta (5 m reales); si ninguno,
    -- "Atacar" y, en ultimo caso, la distancia de duelo. Varios porque algunos solo valen en una forma.
    local ok = P.obj() and A.aMele(MELE) or false
    if ok then ultimoMele = GetTime() end
    meleOk = ok
    return ok
  end
  function F.cerca() return F.mele() or GetTime() - ultimoMele < 1.5 end
  -- Pegado al enemigo, para lo que sale de ti (Atronar, Torbellino, Consagracion, Vapuleo...):
  -- a melee ahora mismo (sin el margen de F.cerca), sin "Estas demasiado lejos" reciente y
  -- dentro de la distancia de duelo (salvo jefes, que son enormes).
  function F.pegado()
    return F.mele() and (A.errLejos or 0) <= GetTime()
      and (P.jefe() or CheckInteractDistance("target", 3)) and true or false
  end

  function F.h(k, id, texto, si, op)
    local r = op or {}
    r.id, r.h, r.texto = id, N(id), texto
    if not r.h then A.fallo(A.cargando, id, texto) end
    r.si = si or function(x) return P.rango(x) end
    r.i = #orden + 1
    orden[r.i] = r; cat[k] = r
    return r
  end
  function F.buff(k, id, texto, extra, op)
    op = op or {}; op.libre = true
    return F.h(k, id, texto, function(r)
      return not UnitBuff("player", r.h) and (not extra or extra(r)) end, op)
  end
  function F.forma(k, id, texto, extra, op)
    op = op or {}; op.libre = true
    return F.h(k, id, texto, function(r)
      return not P.forma(r.h) and (not extra or extra(r)) end, op)
  end
  function F.dot(k, id, texto, extra, op)
    return F.h(k, id, texto, function(r)
      return P.rango(r) and not P.mio(r.aura and N(r.aura) or r.h) and (not extra or extra(r)) end, op)
  end
  function F.golpe(k, id, texto, extra, op)
    return F.h(k, id, texto, function(r) return P.rango(r) and (not extra or extra(r)) end, op)
  end
  -- Clases a distancia: apaga el ataque cuerpo a cuerpo que enciende el click derecho
  function F.detener(extra)
    local r = F.h("detener", 6603, "Parar el ataque cuerpo a cuerpo si estas lejos", function()
      return P.detenerAuto() and (not extra or extra()) end, { simple = true, libre = true, macro = "/stopattack" })
    A.sinBloqueo[r.h or ""] = true
  end
  -- Una entrada por hechizo de arma; devuelve las claves para las listas
  function F.arma(prefijo, mh, oh, textos)
    local claves, vistos = {}, {}
    for _, lista in ipairs({ mh, oh or {} }) do
      for _, id in ipairs(lista) do
        if not vistos[id] then
          vistos[id] = true
          local k = prefijo .. string.char(96 + #claves + 1) -- las claves solo llevan letras
          F.h(k, id, "Arma: " .. (textos[id] or tostring(id)), function(r)
            return A.armaQueToca(mh, oh) == r.id end, { libre = true, unidad = "player" })
          claves[#claves + 1] = k
        end
      end
    end
    return table.concat(claves, " ")
  end
  -- Cura propia de emergencia (hibridos levando): la primera que sepa de la lista
  function F.curarme(k, id, texto, umbral, extra, op)
    op = op or {}; op.libre = true; op.unidad = "player"
    return F.h(k, id, texto, function(r)
      return P.vida("player") < umbral and (not extra or extra(r)) end, op)
  end
  function F.ataque()
    local r = F.h("atacar", 6603, "Atacar con el arma", function(x)
      return F.mele() and not IsCurrentSpell(x.h) end, { simple = true, macro = "/startattack" })
    A.sinBloqueo[r.h or ""] = true
  end

  -- extra: entradas de leveo que se anaden delante cuando la rama levea con su lista PVE
  -- ramas: listas de leveo completas para ramas sin lista propia ([spec] = "..."), en lugar de extra + PVE
  function F.perfil(modos, leveo, extra, ramas)
    local function lista(s)
      local texto
      if A.db.modo == "LEVEO" then
        local o = A.opcionLeveo()
        if o and o.propia and o.spec == s then
          texto = type(leveo) == "table" and (leveo[o.rol] or leveo.DPS) or leveo
        elseif ramas and ramas[s] then
          texto = ramas[s]
        else
          texto = (extra or "") .. " " .. (modos.PVE[s] or "")
        end
      else
        texto = modos[A.db.modo][s] or modos[A.db.modo][1]
      end
      texto = A.conTalentos(texto, F.talentos)
      texto = A.conTalentos(texto, F.aoe) -- habilidades de area: con el AOE activado van delante
      -- Solo lo que conoces ocupa tecla (se rehace al aprender hechizos o cambiar talentos)
      local t = {}
      for k in texto:gmatch("%a+") do
        local r = assert(cat[k], "falta la entrada " .. k)
        if r.h and sabe(r.h) then t[#t + 1] = r end
      end
      return t
    end
    local perfil, activa = { mele = F.mele }, nil
    -- Solo hacen falta botones para la lista en uso (modo, rama y rol actuales)
    function perfil.botones()
      activa = lista(A.indice())
      return activa
    end
    function perfil.guia(s)
      local g = {}
      for _, r in ipairs(lista(s)) do g[#g + 1] = { r.id, r.texto } end
      return g
    end
    -- Durante el tiempo global (GCD) no se corta la decision: las habilidades que lo usan no
    -- estan listas (A.listo mira su enfriamiento) y las que no lo usan (Golpe heroico, Rabia
    -- sangrienta, Orden de matar, cortes de hechizo, cooldowns...) se pueden usar ya.
    function perfil.decidir(bloq, s)
      local pelea, movil = P.pelea(), P.movil()
      -- Bajo la reserva de mana, con varita: solo hechizos sin coste de mana (la varita sigue)
      local ahorro = cfg.varita and not A.hayMana() and A.tieneVarita()
      for j, r in ipairs(activa or lista(s)) do
        local ok = r.simple and sabe(r.h) or (not r.simple and listo(r.h))
        if ok and ahorro and not r.libre and A.gastaMana(r.h) then ok = false end
        if ok and not bloq(r.h) and not (r.casteo and movil) and (r.libre or pelea) and r:si() then
          return j
        end
      end
    end
    return perfil
  end
  return F
end

-- Coste de mana del hechizo (GetSpellInfo: 4.o valor coste, 6.o tipo de poder; 0 = mana)
function A.gastaMana(h)
  local _, _, _, coste, _, tipo = GetSpellInfo(h)
  return (coste or 0) > 0 and (tipo or 0) == 0
end
function A.tieneVarita()
  if HasWandEquipped then return HasWandEquipped() and true or false end
  return GetInventoryItemLink("player", 18) ~= nil
end
-- No molestar: comiendo/bebiendo, en sigilo fuera de combate o en forma de viaje
function A.noMolestar()
  if UnitBuff("player", N(433) or "") or UnitBuff("player", N(430) or "") then
    -- La caza, ya con vida y mana llenos, se levanta y sigue (no espera a que acabe la comida)
    if not (A.caza and A.caza.activo and A.caza.lleno and A.caza.lleno()) then return true end
  end
  if IsStealthed and IsStealthed() and not UnitAffectingCombat("player") then return true end
  if UnitBuff("player", N(2645) or "") then return true end -- lobo fantasmal
  for _, id in ipairs({ 783, 1066, 33943, 40120 }) do     -- viaje, acuatica, vuelo
    if P.forma(N(id)) then return true end
  end
  return false
end

-- Encantamientos temporales de arma (chaman) y venenos (picaro)
function A.manoSinEncantar(mano)
  local mh, _, _, oh = GetWeaponEnchantInfo()
  if mano == 1 then return not mh and GetInventoryItemLink("player", 16) ~= nil end
  return (mh and not oh and OffhandHasWeapon and OffhandHasWeapon()) and true or false
end
local function primeroQueSabe(lista)
  for _, id in ipairs(lista or {}) do if sabe(N(id)) then return id end end
end
-- Hechizo de arma que toca ahora: primero la mano derecha, luego la izquierda
-- (en 3.3.5 el encantamiento va a la mano derecha y, si ya tiene uno, a la izquierda)
function A.armaQueToca(mh, oh)
  if A.manoSinEncantar(1) then return primeroQueSabe(mh) end
  if oh and A.manoSinEncantar(2) then return primeroQueSabe(oh) end
end

-- Sanadores: cada accion tiene una fila de 5 botones (una por unidad del grupo)
function A.detenerSanador(extra)
  A.sinBloqueo[A.nombre(6603) or ""] = true
  return { id = 6603, texto = "Parar el ataque cuerpo a cuerpo si estas lejos", simple = true, libre = true,
    sinRango = true, macro = "/stopattack", si = function() return P.detenerAuto() and (not extra or extra()) end }
end
-- Ataque cuerpo a cuerpo para sanadores que levean (sin heridos y con el enemigo encima)
function A.atacarSanador(cerca)
  A.sinBloqueo[A.nombre(6603) or ""] = true
  return { id = 6603, texto = "A melee: atacar con el arma", simple = true, sinRango = true, macro = "/startattack",
    si = function(h) return cerca() and not IsCurrentSpell(h) end }
end
function A.sanadores(cfg)
  for _, ac in ipairs(cfg.acciones) do
    if type(ac.id) == "number" and not GetSpellInfo(ac.id) then A.fallo(A.cargando, ac.id, ac.texto) end
    if ac.gid and not GetSpellInfo(ac.gid) then A.fallo(A.cargando, ac.gid, ac.texto) end
  end
  local U = { "player", "party1", "party2", "party3", "party4" }
  local function hechizo(a) return type(a.id) == "function" and a.id() or N(a.id) end
  local nAcc = #cfg.acciones
  local ataques = cfg.ataques or {}
  for _, at in ipairs(ataques) do
    if not GetSpellInfo(at.id) then A.fallo(A.cargando, at.id, at.texto) end
  end
  -- Botones: 5 para poner el foco en cada miembro del grupo, uno por cura (sobre el foco)
  -- y uno por relleno. Python pulsa primero el foco y luego la cura.
  assert(5 + nAcc + #ataques <= 24, "demasiados botones")
  local perfil = {}
  function perfil.botones()
    local t = {}
    for u, x in ipairs(U) do t[u] = { h = "foco", unidadFoco = x, macro = "/focus " .. x } end
    for a, ac in ipairs(cfg.acciones) do t[5 + a] = { h = hechizo(ac), unidad = "focus" } end
    for k, at in ipairs(ataques) do
      t[5 + nAcc + k] = { h = N(at.id), unidad = at.unidad or (at.buff and "player") or "target", macro = at.macro }
    end
    return t
  end
  function perfil.guia()
    local g = {}
    for _, ac in ipairs(cfg.acciones) do g[#g + 1] = { ac.gid or ac.id, ac.texto } end
    for _, at in ipairs(ataques) do
      if at.siempre then g[#g + 1] = { at.id, "Sin heridos: " .. at.texto } end
    end
    if A.db.modo == "LEVEO" then
      for _, at in ipairs(ataques) do
        if not at.siempre then g[#g + 1] = { at.id, "Sin heridos: " .. at.texto } end
      end
    end
    return g
  end
  -- Tablas reutilizadas (sin crear basura 10 veces por segundo)
  local orden, vidas = {}, {}
  local function porVida(p, q) return vidas[p] < vidas[q] end
  function perfil.decidir(bloq)
    for k in pairs(orden) do orden[k] = nil end
    for u, x in ipairs(U) do
      if UnitExists(x) and not UnitIsDeadOrGhost(x) and UnitIsConnected(x) and UnitIsVisible(x) then
        orden[#orden + 1] = u
        vidas[u] = P.vida(x)
      end
    end
    table.sort(orden, porVida)
    for a, ac in ipairs(cfg.acciones) do
      local h = hechizo(ac)
      if h and not (ac.casteo and P.movil()) and listo(h) and not bloq(h) then
        for _, u in ipairs(orden) do
          local x = U[u]
          if (not ac.solo or x == ac.solo) and IsSpellInRange(h, x) ~= 0 and ac.si(x) then
            if UnitIsUnit("focus", x) then return 5 + a end -- el foco ya esta puesto
            return 5 + a, u
          end
        end
      end
    end
    -- nadie necesita cura: primero lo que va siempre (buffs propios, arma),
    -- y al levear ataca con lo que sepa
    local pelea, movil = P.pelea(), P.movil()
    local function prueba(at)
      local h = N(at.id)
      if not h or bloq(h) or (at.casteo and movil) or not (at.libre or pelea) then return false end
      local ok = at.simple and A.sabe(h) or (not at.simple and listo(h))
      return ok and (not at.mana or A.hayMana()) and (not at.eq or at.eq())
        and (at.buff or at.sinRango or IsSpellInRange(h, "target") == 1)
        and (not at.buff or not UnitBuff("player", h))
        and (not at.dot or not P.mio(h))
        and (not at.si or at.si(h)) and true or false
    end
    for k, at in ipairs(ataques) do
      if at.siempre and prueba(at) then return 5 + nAcc + k end
    end
    if A.db.modo ~= "LEVEO" then return end
    for k, at in ipairs(ataques) do
      if not at.siempre and prueba(at) then return 5 + nAcc + k end
    end
  end
  return perfil
end
