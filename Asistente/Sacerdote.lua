local _, A = ...
local N, sabe, P = A.nombre, A.sabe, A.p
A.cargando = "PRIEST"

local function primero(...)
  for _, id in ipairs({ ... }) do
    if sabe(N(id)) then return N(id) end
  end
end

-- Sacerdote sanador. El orden de las filas es el orden de prioridad.
local sana = A.sanadores{
  acciones = {
    { id = 17, texto = "Escudo por debajo del 35% en combate", si = function(x)
        return P.vida(x) < 0.35 and UnitAffectingCombat(x) and not UnitDebuff(x, N(6788)) and not UnitBuff(x, N(17)) end },
    { id = function() return primero(2061, 2054, 2050) end, gid = 2061, casteo = true,
      texto = "Cura fuerte: bajo 35%, o bajo 50% con mana",
      si = function(x) return P.vida(x) < 0.35 or (P.vida(x) < 0.50 and A.hayMana()) end },
    { id = function() return primero(2054, 2050) end, gid = 2050, casteo = true,
      texto = "Cura barata por debajo del 75%", si = function(x) return P.vida(x) < 0.75 end },
    { id = 527, texto = "Disipar efectos magicos", si = function(x) return A.tipoDebuff(x, { Magic = true }) end },
    { id = 528, texto = "Curar enfermedades", si = function(x) return A.tipoDebuff(x, { Disease = true }) end },
    { id = 139, texto = "Renovar por debajo del 90% (usa reserva)", si = function(x)
        return A.hayMana() and P.vida(x) < 0.90 and not UnitBuff(x, N(139)) end },
  },
  -- Levando, cuando nadie necesita cura (usa solo lo que ya aprendiste)
  ataques = {
    A.detenerSanador(),
    { id = 588, texto = "Fuego interior", buff = true, libre = true, siempre = true },
    { id = 1243, texto = "Palabra de poder: entereza", buff = true, libre = true, siempre = true },
    { id = 585, texto = "Punicion para abrir (enemigo aun sin pelear)", casteo = true,
      si = function() return not UnitAffectingCombat("target") end },
    { id = 589, texto = "Palabra de las sombras: dolor", dot = true, mana = true },
    { id = 14914, texto = "Fuego sagrado", casteo = true, mana = true, dot = true },
    { id = 2944, texto = "Plaga devoradora", dot = true, mana = true },
    { id = 8092, texto = "Explosion mental", casteo = true, mana = true },
    { id = 585, texto = "Punicion", casteo = true, mana = true },
    { id = 5019, texto = "Varita (solo si la llevas equipada)", simple = true, eq = A.varitaEquipada,
      si = function(h) return not IsAutoRepeatSpell(h) end },
  },
}
A.sinBloqueo[N(5019) or ""] = true
A.perfiles.PRIEST = { sana, sana } -- Sombra se anade en Lanzadores.lua

for _, id in ipairs({ 2061, 2054, 2050, 6788 }) do
  if not GetSpellInfo(id) then A.fallo("PRIEST", id, "sacerdote sanador") end
end

-- Leveo como sanador (Sagrado), segun Icy Veins
A.leveoRol.PRIEST = { SANADOR = { rama = "Sagrado", spec = 2, talentos = {
  {15336,3},{15011,5},{18535,5},{19236,1},{15012,2},{15020,2},{15017,2},{27790,2},{17191,1},{15031,5},
  {33154,2},{20711,1},{52803,5},{14771,3},{14767,2},{14777,3},{14751,1},{14748,1},{14781,3},{14769,2},
  {18555,5},{33190,2},{34910,3},{10060,1},{45244,3},{63574,1},{47537,3},{57472,2} } } }
