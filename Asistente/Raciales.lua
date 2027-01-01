local _, A = ...
local N, sabe, P = A.nombre, A.sabe, A.p
-- Habilidades raciales (Horda y Alianza). Se usan solo cuando lo merece la situacion.
-- Opcion "Raciales" en /asis. Las pasivas (Dureza, Regeneracion, Tierra natal...) no hacen falta.

local function primero(...)
  for _, id in ipairs({ ... }) do if sabe(N(id)) then return N(id) end end
end
-- Pelea que lo merece: jugador, elite/raro/jefe, 2+ niveles por encima,
-- o vas perdiendo (tu bajo 50% y el enemigo sobre 40%)
function A.vale()
  if not P.obj() then return false end
  if UnitIsPlayer("target") or UnitClassification("target") ~= "normal" then return true end
  if (UnitLevel("target") or 0) < 0 or (UnitLevel("target") or 0) >= UnitLevel("player") + 2 then return true end
  return P.vida("player") < 0.5 and P.vida("target") > 0.4
end
-- Lanza algo que se puede cortar (y no es inmune a la interrupcion)
local function corte()
  local n, _, _, _, _, _, _, _, inmune = UnitCastingInfo("target")
  if not n then n, _, _, _, _, _, inmune = UnitChannelInfo("target") end
  return n and not inmune
end
local function cerca(perfil) -- unos 8 m como mucho
  if perfil and perfil.mele then return perfil.mele() end
  return A.aMele() -- sanadores: alcance real de "Atacar" (la distancia de duelo son 10 m)
end
local function recurso()
  local c = A.clase()
  if c == "ROGUE" then return UnitPower("player", 3) / 100 end
  if c == "DEATHKNIGHT" then return 1 - UnitPower("player", 6) / math.max(UnitPowerMax("player", 6), 1) end
  if c == "WARRIOR" then return 1 end
  return A.mana()
end

-- Cada racial: hechizo (nombre), texto, unidad y condicion
local R = {
  Orc = { {
    h = function() return primero(20572, 33697, 33702) end,
    texto = "Furia sangrienta: pelea dura (jugador, elite, nivel alto o vas perdiendo)",
    si = function() return P.pelea() and A.vale() end } },
  Troll = { {
    h = function() return N(26297) end,
    texto = "Rabiar: pelea dura (jugador, elite, nivel alto o vas perdiendo)",
    si = function() return P.pelea() and A.vale() end } },
  Tauren = { {
    h = function() return N(20549) end,
    texto = "Pisoton de guerra: cuerpo a cuerpo, para cortar un hechizo o si tu vida baja del 35%",
    si = function(perfil)
      return P.pelea() and cerca(perfil) and (corte() or P.vida("player") < 0.35) end } },
  Scourge = { {
    h = function() return N(7744) end,
    texto = "Voluntad de los Renegados: si te asustan, hechizan o duermen",
    si = function() return UnitAffectingCombat("player") and HasFullControl and not HasFullControl() end } },
  BloodElf = { {
    h = function() return primero(28730, 25046, 50613) end,
    texto = "Torrente arcano: silenciar un hechizo a 8 m o recuperar mana/energia/poder runico",
    si = function(perfil)
      if not P.pelea() then return false end
      if corte() and cerca(perfil) then return true end
      return recurso() < 0.4
    end } },
  -- Alianza
  Human = { {
    h = function() return N(59752) end,
    texto = "Cada hombre por si mismo: si te asustan, aturden o hechizan",
    si = function() return UnitAffectingCombat("player") and HasFullControl and not HasFullControl() end } },
  Dwarf = { {
    h = function() return N(20594) end,
    texto = "Forma de piedra: vida bajo 40% o veneno, enfermedad o sangrado encima",
    si = function()
      return UnitAffectingCombat("player") and (P.vida("player") < 0.4
        or A.tipoDebuff("player", { Poison = true, Disease = true })) end } },
  Draenei = { {
    h = function() return primero(28880, 59542, 59543, 59544, 59545, 59547, 59548) end,
    texto = "Ofrenda de los naaru: tu vida bajo 50% en combate",
    si = function(_, r) return UnitAffectingCombat("player") and P.vida("player") < 0.5
      and not UnitBuff("player", r and r.h or "") end } },
}

-- Raciales de tu raza que sabes, en el formato de los botones
function A.raciales()
  if not (A.db and A.db.raciales) then return {} end
  local t = {}
  for _, r in ipairs(R[select(2, UnitRace("player"))] or {}) do
    local h = r.h()
    if h then
      local e = { h = h, texto = r.texto, unidad = "player" }
      e.si = function(perfil) return r.si(perfil, e) end
      t[#t + 1] = e
    end
  end
  return t
end
function A.textosRaciales()
  local t = {}
  for _, r in ipairs(R[select(2, UnitRace("player"))] or {}) do t[#t + 1] = r.texto end
  return t
end
