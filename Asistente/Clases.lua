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
-- Rama de leveo elegida (por nombre; si no hay, la del rol de antes o la DPS propia)
function A.opcionLeveo()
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

-- Utilidades comunes
function A.nombre(id) return (GetSpellInfo(id)) end
function A.sabe(h) return h and GetSpellInfo(h) ~= nil end
function A.listo(h)
  return A.sabe(h) and IsUsableSpell(h) and GetSpellCooldown(h) == 0
end
function A.mana() return UnitPower("player", 0) / math.max(UnitPowerMax("player", 0), 1) end
function A.hayMana() return A.mana() * 100 >= A.db.reserva end
function A.vida(u) return UnitHealth(u) / UnitHealthMax(u) end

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
