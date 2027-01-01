local _, A = ...
A.sinBloqueo = {}
A.leveo = {}
A.errores = {}
A.leveoRol = {}   -- A.leveoRol[CLASE][ROL] = plan de leveo (SANADOR o TANQUE)
-- Roles que se pueden elegir al levear (DPS siempre existe)
A.roles = {
  PRIEST = { "DPS", "SANADOR" }, SHAMAN = { "DPS", "SANADOR" },
  DRUID = { "DPS", "TANQUE", "SANADOR" }, PALADIN = { "DPS", "TANQUE", "SANADOR" },
  WARRIOR = { "DPS", "TANQUE" },
}

-- Registra un identificador que no funciona (sin repetir lineas)
function A.fallo(clase, id, texto)
  local c = clase or "?"
  A.errores[c] = A.errores[c] or {}
  local l = c .. ": ID " .. tostring(id) .. " no es valido (" .. tostring(texto) .. ")"
  for _, x in ipairs(A.errores[c]) do if x == l then return end end
  table.insert(A.errores[c], l)
end

function A.reporte(todas)
  local n = 0
  for clase, lista in pairs(A.errores) do
    if todas or clase == select(2, UnitClass("player")) then
      for _, l in ipairs(lista) do
        n = n + 1
        DEFAULT_CHAT_FRAME:AddMessage("|cffff4040Asistente error:|r " .. l)
      end
    end
  end
  return n
end

-- Primer talento del plan que todavia no tiene los puntos indicados
function A.siguienteTalento(planDado)
  local clase = select(2, UnitClass("player"))
  local plan = planDado or A.planLeveo()
  if not plan or #plan.talentos == 0 then return end
  local rangos, maximos, pos, total = {}, {}, {}, 0
  for t = 1, 3 do
    for i = 1, GetNumTalents(t) do
      local nombre, _, _, _, rango, maximo = GetTalentInfo(t, i)
      if nombre then rangos[nombre] = rango; maximos[nombre] = maximo; pos[nombre] = { t, i }; total = total + 1 end
    end
  end
  if total == 0 then return end -- los talentos aun no cargaron
  local meta = {}
  for _, p in ipairs(plan.talentos) do
    local nombre = GetSpellInfo(p[1])
    if not nombre then
      A.fallo(clase, p[1], "talento del plan de leveo")
    elseif not rangos[nombre] then
      A.fallo(clase, p[1], "talento '" .. nombre .. "' no existe en tu arbol")
    else
      meta[nombre] = math.min((meta[nombre] or 0) + p[2], maximos[nombre])
      if rangos[nombre] < meta[nombre] then return nombre, pos[nombre][1], pos[nombre][2] end
    end
  end
end
A.perfiles = {} -- A.perfiles[CLASE][especialidad] = perfil

-- Las especialidades van en el orden de las pestanas de talentos
A.clases = {
  { "WARRIOR", "Guerrero", { "Armas (DPS)", "Furia (DPS)", "Proteccion (Tanque)" } },
  { "PALADIN", "Paladin", { "Sagrado (Sanador)", "Proteccion (Tanque)", "Reprension (DPS)" } },
  { "HUNTER", "Cazador", { "Bestias (DPS)", "Punteria (DPS)", "Supervivencia (DPS)" } },
  { "ROGUE", "Picaro", { "Asesinato (DPS)", "Combate (DPS)", "Sutileza (DPS)" } },
  { "PRIEST", "Sacerdote", { "Disciplina (Sanador)", "Sagrado (Sanador)", "Sombra (DPS)" } },
  { "DEATHKNIGHT", "Caballero de la Muerte", { "Sangre", "Escarcha", "Profano" } },
  { "SHAMAN", "Chaman", { "Elemental (DPS)", "Mejora (DPS)", "Restauracion (Sanador)" } },
  { "MAGE", "Mago", { "Arcano (DPS)", "Fuego (DPS)", "Escarcha (DPS)" } },
  { "WARLOCK", "Brujo", { "Afliccion (DPS)", "Demonologia (DPS)", "Destruccion (DPS)" } },
  { "DRUID", "Druida", { "Equilibrio (DPS)", "Feral (Tanque/DPS)", "Restauracion (Sanador)" } },
}

-- Ramas de leveo de una clase: { rama, spec, rol, plan, propia }. "propia" = la rama tiene
-- lista de leveo hecha a mano; las demas levean con su lista PVE. Ordenadas por especialidad.
local opciones = {}
function A.opcionesLeveo(clase)
  clase = clase or select(2, UnitClass("player"))
  if opciones[clase] then return opciones[clase] end
  local t = {}
  local function anadir(p, rol, propia)
    if p then t[#t + 1] = { rama = p.rama, spec = p.spec or 1, rol = rol, plan = p, propia = propia } end
  end
  anadir(A.leveo[clase], "DPS", true)
  for rol, p in pairs(A.leveoRol[clase] or {}) do anadir(p, rol, true) end
  for _, p in ipairs(A.leveoExtra and A.leveoExtra[clase] or {}) do anadir(p, p.rol or "DPS", false) end
  table.sort(t, function(x, y)
    if x.spec ~= y.spec then return x.spec < y.spec end
    return x.rama < y.rama
  end)
  opciones[clase] = t
  return t
end
-- Rama de leveo segun tus talentos: la pestana con mas puntos; si esa pestana tiene varias
-- ramas (druida: Feral gato y oso) la que mas se parece a los talentos puestos. Sin puntos
-- (antes del 10) no hay: se usa la elegida a mano o la DPS propia. Se recalcula al cambiar
-- los talentos (CHARACTER_POINTS_CHANGED, PLAYER_TALENT_UPDATE).
local ramaTal, ramaTalLista
function A.ramaPorTalentos()
  if ramaTalLista then return ramaTal end
  local puntos, total = {}, 0
  for t = 1, 3 do
    local _, _, p = GetTalentTabInfo(t)
    puntos[t] = p or 0; total = total + puntos[t]
  end
  if total == 0 then return nil end -- sin puntos o talentos aun sin cargar: no se guarda
  local mejor = 1
  for t = 2, 3 do if puntos[t] > puntos[mejor] then mejor = t end end
  local cand = {}
  for _, o in ipairs(A.opcionesLeveo()) do if o.spec == mejor then cand[#cand + 1] = o end end
  local elegida = cand[1]
  if #cand > 1 then
    local rangos = {}
    for t = 1, 3 do
      for i = 1, GetNumTalents(t) do
        local n, _, _, _, r = GetTalentInfo(t, i)
        if n then rangos[n] = r end
      end
    end
    -- Nota = puntos tuyos que el plan tambien pone, menos los que tienes y el plan no usa
    -- (los planes de una misma pestana comparten casi todo: lo que decide es lo distinto)
    local nota = nil
    for _, o in ipairs(cand) do
      local plan = {}
      for _, p in ipairs(o.plan.talentos or {}) do
        local n = GetSpellInfo(p[1])
        if n then plan[n] = (plan[n] or 0) + p[2] end
      end
      local s = 0
      for n, r in pairs(rangos) do
        if r > 0 then s = s + (plan[n] and math.min(r, plan[n]) or -r) end
      end
      -- a igualdad, la DPS (la que menos riesgo tiene si te equivocas)
      if not nota or s > nota or (s == nota and o.rol == "DPS") then elegida, nota = o, s end
    end
  end
  ramaTal, ramaTalLista = elegida, true
  return elegida
end
local vigila = CreateFrame("Frame")
vigila:RegisterEvent("CHARACTER_POINTS_CHANGED")
vigila:RegisterEvent("PLAYER_TALENT_UPDATE")
vigila:RegisterEvent("PLAYER_ENTERING_WORLD")
vigila:SetScript("OnEvent", function()
  local antes = ramaTal
  ramaTal, ramaTalLista = nil, false
  if not (A.db and A.db.ramaAuto) then return end
  local ahora = A.ramaPorTalentos()
  if ahora and antes and ahora ~= antes then
    A.msg("tus talentos son de " .. ahora.rama .. ": la rotacion de leveo cambia a esa rama.")
  end
  if A.programarConfig then A.programarConfig(0.5) end
end)

-- Rama de leveo en uso: por talentos (si esta activado y ya tienes puntos), si no la elegida
-- (por nombre), la del rol de antes o la DPS propia
function A.opcionLeveo()
  if A.db and A.db.ramaAuto then
    local o = A.ramaPorTalentos()
    if o then return o end
  end
  local t = A.opcionesLeveo()
  local sel = A.db and A.db.leveoSel
  for _, o in ipairs(t) do if o.rama == sel then return o end end
  local rolViejo = A.db and A.db.rol
  for _, o in ipairs(t) do if o.propia and o.rol == rolViejo then return o end end
  for _, o in ipairs(t) do if o.propia and o.rol == "DPS" then return o end end
  return t[1]
end
-- Rol de la rama de leveo elegida (DPS, SANADOR o TANQUE)
function A.rol()
  local o = A.opcionLeveo()
  return o and o.rol or "DPS"
end
function A.planLeveo()
  local o = A.opcionLeveo()
  return o and o.plan
end
-- Todos los planes de la clase (para validar sus identificadores)
function A.planes(clase)
  local t = {}
  for _, o in ipairs(A.opcionesLeveo(clase)) do t[#t + 1] = o.plan end
  return t
end

-- Avisos de chat sin repetirse (equipo que falta)
local avisado = {}
function A.avisar(clave, texto)
  if (avisado[clave] or 0) > GetTime() then return end
  avisado[clave] = GetTime() + 60
  DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Asistente:|r |cffffd100" .. texto .. "|r")
end
-- Varita equipada (sacerdote, mago, brujo)
function A.varitaEquipada()
  local ok
  if HasWandEquipped then ok = HasWandEquipped() else ok = GetInventoryItemLink("player", 18) ~= nil end
  if not ok and A.activo and A.activo() then A.avisar("varita", "no tienes varita equipada: no se usara.") end
  return ok and true or false
end
-- Arco, arma de fuego o ballesta con municion (cazador)
function A.armaDistancia()
  local ok = GetInventoryItemLink("player", 18) ~= nil
  if not ok then
    if A.activo and A.activo() then A.avisar("arma", "no tienes arma a distancia equipada: solo se usaran ataques cuerpo a cuerpo.") end
    return false
  end
  if (GetInventoryItemCount("player", 0) or 0) <= 0 then
    if A.activo and A.activo() then A.avisar("municion", "te quedaste sin municion.") end
    return false
  end
  return true
end

-- Habilidades de talento de CUALQUIER rama: cada "clave:ancla1,ancla2" se mete en la lista (si
-- no esta) delante de la primera entrada de la lista que sea una de sus anclas; sin ancla, delante de la ultima entrada (el
-- relleno). Como solo tienen tecla las habilidades que conoces, una rotacion lleva todos los
-- talentos que pueda tener la clase y usa los que hayas elegido, sean de la rama que sean.
function A.conTalentos(texto, extras)
  if not extras or extras == "" then return texto end
  local t, esta = {}, {}
  for k in texto:gmatch("%a+") do t[#t + 1] = k; esta[k] = true end
  for tok in extras:gmatch("%S+") do
    local k, antes, anclas = tok:match("^(%a+):?(<?)([%a,]*)$")
    if k and not esta[k] then
      -- delante de la PRIMERA entrada de la lista que sea ancla (la de mas prioridad)
      local pos, es = nil, {}
      for a in anclas:gmatch("%a+") do es[a] = true end
      for i, x in ipairs(t) do if es[x] then pos = i break end end
      table.insert(t, pos or math.max(#t, 1), k)
      esta[k] = true
    end
  end
  return table.concat(t, " ")
end

-- Lista de AOE para A.conTalentos: todas las claves delante de la primera ancla que haya, en
-- este orden (el orden es la prioridad con el AOE activado)
function A.listaAoe(claves, anclas)
  local t = {}
  for k in claves:gmatch("%a+") do t[#t + 1] = k .. ":<" .. anclas end
  return table.concat(t, " ")
end

-- Registro de combate en cualquier formato: 3.3.5 (timestamp, evento, origen, nombre, marcas,
-- destino, nombre...), con "hideCaster" delante del origen (4.1) o con marcas de banda (4.2+).
-- Devuelve evento, GUID y nombre de origen, GUID y nombre de destino.
function A.registro(...)
  local _, ev, a, b, c, d, e, f, g = ...
  if type(a) == "boolean" then a, b, c, d, e, f, g = b, c, d, e, f, g, select(10, ...) end
  -- a = origen, b = nombre, c = marcas; con marcas de banda: d = marcas de banda, e = destino
  if type(d) == "number" and type(e) == "string" then return ev, a, b, e, f end
  return ev, a, b, d, e
end

-- Utilidades comunes
function A.nombre(id) return (GetSpellInfo(id)) end
function A.sabe(h) return h and GetSpellInfo(h) ~= nil end
function A.listo(h)
  return A.sabe(h) and IsUsableSpell(h) and GetSpellCooldown(h) == 0
end
function A.mana() return UnitPower("player", 0) / math.max(UnitPowerMax("player", 0), 1) end
function A.hayMana() return A.mana() * 100 >= A.db.reserva end
function A.vida(u) return UnitHealth(u) / math.max(UnitHealthMax(u), 1) end

-- Asistir al foco (solo ramas DPS) -----------------------------------------
-- Rol de la rotacion en uso: al levear, el de la rama; en PVE/PVP, el de la especialidad
function A.rolRotacion()
  if A.db.modo == "LEVEO" then return A.rol() end
  for _, c in ipairs(A.clases) do
    if c[1] == A.clase() then
      local nombre = c[3][A.indice()] or ""
      if nombre:find("Sanador") then return "SANADOR" end
      if nombre:find("%(Tanque%)") then return "TANQUE" end
    end
  end
  return "DPS"
end
function A.enLeveo() return A.db and A.db.modo == "LEVEO" end
-- La rotacion en uso puede asistir (para crear su boton; fuera de combate). Solo al levear.
function A.puedeAsistir() return A.enLeveo() and A.rolRotacion() == "DPS" end
-- Ahora mismo hace de DPS (el druida feral en forma de oso hace de tanque)
function A.esDPS()
  if not A.puedeAsistir() then return false end
  if A.clase() == "DRUID" then
    for _, id in ipairs({ 5487, 9634 }) do
      local n = A.nombre(id)
      for i = 1, GetNumShapeshiftForms() do
        local _, nombre, activo = GetShapeshiftFormInfo(i)
        if nombre == n and activo then return false end
      end
    end
  end
  return true
end
-- "En el rango de tu ataque": el enemigo esta al alcance de alguno de estos hechizos
-- (el primero que sepas de cada lista); si no sabes ninguno, la distancia de duelo
-- (unos 10 m) para cuerpo a cuerpo o la de seguir (unos 28 m) para distancia.
local RANGO = {
  WARRIOR = { mele = true, 78, 772 },
  PALADIN = { mele = true, 35395, 53408, 20271 },
  ROGUE = { mele = true, 1752, 2098 },
  DEATHKNIGHT = { mele = true, 45462, 49998, 55050 },
  HUNTER = { 75, 3044, 2973 },
  PRIEST = { 589, 585, 8092 },
  MAGE = { 133, 116, 30451, 5143 },
  WARLOCK = { 686, 172, 348 },
  SHAMAN = { porSpec = true, { 403, 8042 }, { mele = true, 17364, 60103 } },
  DRUID = { porSpec = true, { 5176, 8921 }, { mele = true, 33876, 1082, 5221 } },
}
-- Guerrero: Carga lista y a tiro (sin mirar la postura: la rotacion pasa a batalla para usarla).
-- Con ella, la caza deja que la rotacion cargue en vez de correr hasta el enemigo.
function A.cargaPosible()
  if A.clase() ~= "WARRIOR" then return false end
  local n = A.nombre(100)
  return n and A.sabe(n) and GetSpellCooldown(n) == 0 and IsSpellInRange(n, "target") == 1 or false
end
function A.enRangoAsistir(u)
  local t = RANGO[A.clase()]
  if not t then return false end
  if t.porSpec then t = t[A.indice()] or t[1] end
  local alguno = false
  for _, id in ipairs(t) do
    local n = A.nombre(id)
    local r = n and A.sabe(n) and IsSpellInRange(n, u)
    if r == 1 then return true end
    if r == 0 then alguno = true end
  end
  if alguno then return false end
  return CheckInteractDistance(u, t.mele and 3 or 4) and true or false
end
