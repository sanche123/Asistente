local _, A = ...
local N, sabe, listo, vida = A.nombre, A.sabe, A.listo, A.vida

-- Hechizos que no necesitan arco ni municion
local SIN_ARCO = {}
for _, id in ipairs({ 1130, 1495, 2973, 2974 }) do SIN_ARCO[N(id) or ""] = true end
local function enRango(h)
  if not SIN_ARCO[h] and not A.armaDistancia() then return false end
  return IsSpellInRange(h, "target") == 1
end
local function mio(h) return UnitDebuff("target", h, nil, "PLAYER") end
local function pj() return UnitIsPlayer("target") end
local function casteando() return UnitCastingInfo("target") or UnitChannelInfo("target") end
local function fuerte() return A.db.cds and (pj() or UnitClassification("target") ~= "normal") end

local ultimoMele = 0
local function mele()
  if UnitExists("target") and UnitCanAttack("player", "target")
    and not UnitIsDeadOrGhost("target") and enRango(N(2973)) then
    ultimoMele = GetTime()
    return true
  end
  return false
end

-- Catalogo: clave = { id, texto, condicion, opciones }. El orden fija la tecla.
local CAT, orden = {}, {}
local function h(k, id, texto, si, op)
  local r = op or {}
  r.id, r.h, r.texto, r.si = id, N(id), texto, si
  if not r.h then A.fallo("HUNTER", id, texto) end
  table.insert(orden, r); r.i = #orden; CAT[k] = r
end
local function propio(r) return not UnitBuff("player", r.h) end
local function meleReciente() return mele() or GetTime() - ultimoMele < 1.5 end
local leveo = function() return A.enLeveo() end

-- Golpes recibidos: el mono solo cuando de verdad te estan pegando
local ultimoGolpe = 0
local golpes = CreateFrame("Frame")
golpes:RegisterEvent("UNIT_COMBAT")
golpes:SetScript("OnEvent", function(_, _, unidad, accion)
  if unidad == "player" and accion ~= "HEAL" and accion ~= "ENERGIZE" then ultimoGolpe = GetTime() end
end)
local function meGolpean(s) return GetTime() - ultimoGolpe < (s or 4) end
-- Enemigo pegado a ti y pegandote (o al menos apuntandote y acabas de recibir un golpe)
local function necesitoMono()
  return mele() and UnitAffectingCombat("player") and meGolpean(4)
end
-- Pelea en curso (se calcula en decidir): los aspectos de combate solo en pelea; el guepardo fuera
local enPelea = false
local function combate() return enPelea or UnitAffectingCombat("player") end

-- Aspectos. LEVEO: halcon/vibora solo en pelea, mono solo si te golpean, guepardo fuera.
-- PVE/PVP: como antes (mono con el enemigo a melee).
h("halcon", 13165, "Aspecto del halcon", function(r)
  local dh, vib = N(61846), N(34074)
  local cuando = leveo() and (combate() and not necesitoMono()) or (not leveo() and not meleReciente())
  return cuando and propio(r) and not sabe(dh) and (not UnitBuff("player", vib) or A.mana() > 0.6) end, { libre = true })
h("dracohalcon", 61846, "Aspecto de dracohalcon", function(r)
  return (not leveo() or combate()) and propio(r) and (not UnitBuff("player", N(34074)) or A.mana() > 0.6) end, { libre = true })
h("mono", 13163, "Aspecto del mono (leveo: si te golpean a melee)", function(r)
  local cuando = leveo() and necesitoMono() or (not leveo() and mele() and UnitAffectingCombat("player"))
  return cuando and propio(r) and not sabe(N(61846))
    and (not UnitBuff("player", N(34074)) or A.mana() > 0.6) end, { libre = true })
-- LEVEO fuera de combate: Vibora con el mana al 50% o menos y se queda hasta el 90%
-- (asi no cambia de aspecto cada segundo con el guepardo). En pelea: bajo 15% como antes.
local function viboraFuera()
  if not leveo() or combate() then return false end
  local m = A.mana()
  return m <= 0.5 or (UnitBuff("player", N(34074) or "") and m < 0.9) and true or false
end
h("vibora", 34074, "Aspecto de la vibora (poco mana; leveo: fuera de combate al 50%)", function(r)
  if not propio(r) then return false end
  if viboraFuera() then return true end
  return (not leveo() or combate()) and A.mana() < 0.15 end, { libre = true })
h("guepardo", 5118, "Aspecto del guepardo fuera de combate (salvo vibora por mana)", function(r)
  return not combate() and not UnitAffectingCombat("pet") and propio(r) and not viboraFuera()
    and not UnitBuff("player", N(13159) or "") end, { libre = true })
h("sanar", 136, "Sanar mascota bajo 50%", function(r)
  return UnitExists("pet") and not UnitIsDead("pet") and vida("pet") < 0.5
    and not UnitBuff("pet", r.h) and IsSpellInRange(r.h, "pet") == 1 end, { unidad = "pet", libre = true })
-- Mascota que no esta: un solo boton prueba "Llamar a mascota" y, si esta muerta (falla sin
-- tiempo global), "Revivir mascota". Solo fuera de combate, quieto y si tienes una domesticada.
local function tieneMascota()
  if not GetStablePetInfo then return true end
  local ok, icono = pcall(GetStablePetInfo, 0)
  return not ok or icono ~= nil
end
h("mascota", 883, "Llamar o revivir a la mascota (fuera de combate)", function()
  return not UnitExists("pet") and not UnitAffectingCombat("player") and GetUnitSpeed("player") == 0
    and tieneMascota() end, { libre = true })
h("auto", 75, "Disparo automatico y mascota", function(r)
  return not IsAutoRepeatSpell(r.h) and enRango(r.h) end)
-- Jefe: clasificacion "worldboss" o nivel "??" (calavera, como los jefes de mazmorra)
local function jefe()
  return UnitClassification("target") == "worldboss" or (UnitLevel("target") or 0) < 0
end
local function elite()
  local c = UnitClassification("target")
  return c == "elite" or c == "rareelite"
end
h("marca", 1130, "Marca (leveo: elite 95%+ o jefe, a distancia)", function(r)
  if not enRango(r.h) or UnitDebuff("target", r.h) then return false end
  if leveo() then
    return not mele() and A.mana() > 0.05 and (jefe() or (elite() and vida("target") >= 0.95))
  end
  return not meleReciente() and A.hayMana() and vida("target") > 0.5 -- PVE/PVP: como antes
end)
h("desvio", 34477, "Redireccion a la mascota", function()
  return not mele() and UnitExists("pet") and not UnitIsDead("pet") and not UnitInParty("player") and not pj() end, { unidad = "pet" })
h("mortal", 53351, "Disparo mortal (bajo 20%)", function(r) return vida("target") < 0.2 and enRango(r.h) end)
h("matar", 34026, "Matar", function() return UnitExists("pet") and not UnitIsDead("pet") end)
-- El enemigo usa mana (los guerreros y bestias no tienen)
local function usaMana()
  return UnitPowerType("target") == 0 and (UnitPowerMax("target", 0) or 0) > 0
end
-- Solo una picadura tuya por enemigo: la de vibora no se pisa con la de serpiente
h("viperinaLv", 3034, "Picadura de vibora: tu mana bajo 50% y el enemigo usa mana", function(r)
  return A.mana() < 0.5 and usaMana() and (UnitPower("target", 0) or 0) > 0
    and enRango(r.h) and not mio(r.h) end)
h("serpiente", 1978, "Picadura de serpiente", function(r)
  if leveo() and mio(N(3034) or "") then return false end
  return A.hayMana() and vida("target") > 0.3 and enRango(r.h) and not mio(r.h) end)
h("explosivo", 53301, "Disparo explosivo", function(r) return enRango(r.h) and not mio(r.h) end)
h("negra", 3674, "Flecha negra", function(r) return A.hayMana() and enRango(r.h) and not mio(r.h) end)
h("quimera", 53209, "Disparo de quimera", function(r) return enRango(r.h) end)
h("certero", 19434, "Disparo de punteria", function(r) return A.hayMana() and enRango(r.h) end)
h("multi", 2643, "AOE: Multidisparo", function(r)
  return A.aoe() and A.hayMana() and enRango(r.h) end)
-- AOE: Trampa explosiva a tus pies cuando los tienes encima
h("trampaE", 13813, "AOE: Trampa explosiva (enemigos a melee)", function()
  return A.aoe() and combate() and mele() end, { libre = true })
h("arcano", 3044, "Disparo arcano", function(r) return A.hayMana() and enRango(r.h) end)
h("firme", 56641, "Disparo firme (relleno)", function(r)
  return enRango(r.h) and GetUnitSpeed("player") == 0 end, { repetir = true })
h("silencio", 34490, "Silenciar si esta lanzando", function(r) return casteando() and enRango(r.h) end)
h("dispersar", 19503, "Dispersar a quien lanza hechizos", function(r) return pj() and casteando() and enRango(r.h) end)
h("intimidar", 19577, "Intimidacion", function() return UnitExists("pet") and (casteando() or vida("player") < 0.5) end)
h("colera", 19574, "Colera de las bestias (cooldowns)", function() return fuerte() and UnitExists("pet") end)
h("rapido", 3045, "Fuego rapido (leveo: elite dorado o jefe)", function(r)
  if mele() or not propio(r) then return false end
  if leveo() then return A.db.cds and (elite() or jefe()) end
  return fuerte() end)
h("conmocion", 5116, "Disparo de conmocion al jugador", function(r) return pj() and enRango(r.h) and not UnitDebuff("target", r.h) end)
h("alas", 2974, "Cortar alas a melee", function(r) return pj() and enRango(r.h) and not UnitDebuff("target", r.h) end)
h("viperina", 3034, "Picadura de vibora si usa mana", function(r)
  return pj() and UnitPowerType("target") == 0 and enRango(r.h) and not mio(r.h) end)
h("atacar", 6603, "A melee: atacar con el arma", function(r)
  return mele() and not IsCurrentSpell(r.h) end)
h("mangosta", 1495, "A melee: Mordedura de mangosta", function(r) return enRango(r.h) end)
h("raptor", 2973, "A melee: Golpe de raptor", function(r) return enRango(r.h) and not IsCurrentSpell(r.h) end)

CAT.atacar.macro = "/petattack\n/startattack"
CAT.mascota.macro = "/cast " .. (CAT.mascota.h or "") .. (N(982) and ("\n/cast " .. N(982)) or "")
CAT.auto.macro = "/petattack\n/cast !" .. CAT.auto.h
A.sinBloqueo[CAT.firme.h or ""] = true

local BASE = "halcon dracohalcon mono vibora sanar auto "
-- Leveo: guepardo delante y la marca antes del disparo automatico
local LEVEO = "mascota guepardo halcon dracohalcon mono vibora sanar marca auto mortal matar viperinaLv serpiente intimidar colera rapido certero arcano firme atacar mangosta raptor"
local MODOS = {
  PVE = {
    BASE .. "marca colera rapido mortal matar serpiente arcano firme atacar mangosta raptor",
    BASE .. "marca rapido mortal matar serpiente quimera certero silencio arcano firme atacar mangosta raptor",
    BASE .. "marca rapido mortal matar explosivo negra serpiente certero firme atacar mangosta raptor",
  },
  PVP = {
    BASE .. "marca intimidar colera alas conmocion mortal matar viperina serpiente arcano firme atacar mangosta raptor",
    BASE .. "marca silencio dispersar alas conmocion mortal quimera certero matar serpiente arcano rapido firme atacar mangosta raptor",
    BASE .. "marca dispersar alas conmocion mortal explosivo negra matar viperina serpiente certero firme atacar mangosta raptor",
  },
}

local function lista(s)
  local t = {}
  local texto = MODOS[A.db.modo] and MODOS[A.db.modo][s]
  if A.db.modo == "LEVEO" then
    -- Leveo con Bestias: su lista propia; con otra rama, la lista PVE de esa rama
    -- (las otras ramas: guepardo delante y la marca antes del disparo automatico)
    texto = (A.opcionLeveo().propia and s == 1) and LEVEO
      or ("guepardo " .. MODOS.PVE[s]:gsub("sanar auto marca", "sanar marca auto"):gsub("serpiente", "viperinaLv serpiente"))
  end
  -- Talentos de cualquier rama (solo ocupan tecla si los tienes)
  texto = A.conTalentos(texto, "intimidar:mortal colera:mortal silencio:mortal explosivo:matar,serpiente "
    .. "negra:matar,serpiente quimera:certero,arcano,firme certero:multi,arcano,firme")
  -- AOE: Multidisparo y trampa delante de los disparos de un objetivo
  texto = A.conTalentos(texto, A.listaAoe("trampaE multi",
    "matar,viperinaLv,serpiente,explosivo,negra,quimera,certero,arcano,firme,atacar"))
  for k in texto:gmatch("%a+") do
    local r = CAT[k]
    local dh = sabe(N(61846))
    local sobra = (k == "guepardo" and not A.db.guepardo)  -- guepardo opcional
      or (k == "halcon" and dh) or (k == "dracohalcon" and not dh) -- uno de los dos aspectos
    if not sobra and r.h and sabe(r.h) then table.insert(t, r) end
  end
  return t
end

local perfil = {}
local activa
perfil.mele = mele
function perfil.botones() -- solo la lista en uso
  activa = lista(A.indice())
  return activa
end
function perfil.guia(s)
  local g = {}
  for _, r in ipairs(lista(s)) do table.insert(g, { r.id, r.texto }) end
  return g
end
-- Sin cortar en el tiempo global: Orden de matar, Fuego rapido, Colera bestial... no lo usan
function perfil.decidir(bloqueado, s)
  local hayObj = UnitExists("target") and UnitCanAttack("player", "target")
    and not UnitIsDeadOrGhost("target") and not UnitIsFriend("player", "target")
  -- LEVEO: solo contra el enemigo que elegiste (click derecho / disparo automatico) o el del foco
  -- PVE/PVP: como antes (combate, mascota peleando o disparo automatico)
  local pelea = hayObj and (leveo() and A.p.pelea() or (not leveo()
    and (UnitAffectingCombat("player") or UnitAffectingCombat("pet") or IsAutoRepeatSpell(N(75)))))
  enPelea = pelea and true or false
  for j, r in ipairs(activa or lista(s)) do
    local simple = r.id == 75 or r.id == 6603 -- ataques basicos, sin cooldown ni coste
    local puede = simple and sabe(r.h) or (not simple and listo(r.h))
    if puede and not bloqueado(r.h) and (r.libre or pelea) and r:si() then return j end
  end
end

A.perfiles.HUNTER = { perfil, perfil, perfil }

-- Talentos para levear (Bestias): { id del talento, puntos }, en orden
A.leveo = A.leveo or {}
A.leveo.HUNTER = { rama = "Bestias", spec = 1, talentos = {
  {19556,5},{19575,2},{35030,2},{19587,1},{53265,1},{19620,5},{19602,4},{19577,1},{19592,2},{19602,1},
  {20895,1},{19625,4},{34454,1},{19574,1},{34454,1},{34460,3},{34470,5},{34692,1},{53253,2},{53264,2},
  {56318,5},{53270,1},{19431,5},{19490,5},{19434,1},{34949,2},{34954,2},{20895,1},{53622,3},{53264,1} } }
