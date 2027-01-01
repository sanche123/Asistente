local _, A = ...
local N, sabe, P = A.nombre, A.sabe, A.p

-- Hechizo con tiempo de lanzamiento: no se pide mientras te mueves
local function cast(F, k, id, texto, extra, op)
  local r = F.golpe(k, id, texto, extra, op)
  r.casteo = true
  return r
end
-- Varita: relleno cuando no queda mana o no hay nada mejor
local function varita(F)
  local r = F.h("varita", 5019, "Varita (solo si la llevas equipada)", function(x)
    return A.varitaEquipada() and P.rango(x) and not IsAutoRepeatSpell(x.h) end, { simple = true })
  A.sinBloqueo[r.h or ""] = true
end
local function sinNinguna(...)
  for _, id in ipairs({ ... }) do if UnitBuff("player", N(id)) then return false end end
  return true
end

------------------------------------------------------------ SACERDOTE (Sombra)
do
  A.cargando = "PRIEST"
  local F = A.fabrica{ gcd = { 585, 589 }, varita = true }
  local h = F.h
  h("sombra", 15473, "Forma de las sombras", function(r) return not P.tengo(r.h) end, { libre = true })
  F.buff("fuego", 588, "Fuego interior")
  F.buff("entereza", 1243, "Palabra de poder: entereza", nil, { unidad = "player" })
  h("escudo", 17, "Escudo bajo 50% de vida", function(r)
    return P.vida("player") < 0.5 and P.pelea() and not P.tengo(r.h) and not UnitDebuff("player", N(6788)) end,
    { libre = true, unidad = "player" })
  F.dot("dolor", 589, "Palabra de las sombras: dolor")
  cast(F, "toque", 34914, "Toque vampirico", function(r) return not P.mio(r.h) end)
  F.dot("plaga", 2944, "Plaga devoradora")
  cast(F, "explosion", 8092, "Explosion mental")
  F.golpe("muerte", 32379, "Palabra de las sombras: muerte", function() return P.vida("target") < 0.25 and P.vida("player") > 0.4 end)
  cast(F, "tortura", 15407, "Tortura mental")
  cast(F, "castigo", 585, "Punicion")
  cast(F, "abrirmb", 8092, "Explosion mental para abrir", function() return not UnitAffectingCombat("target") end)
  cast(F, "abrir", 585, "Punicion para abrir (enemigo aun sin pelear)", function() return not UnitAffectingCombat("target") end)
  F.golpe("silencio", 15487, "Silencio al que lanza", function() return P.casteando() end)
  h("grito", 8122, "Grito psiquico si te rodean", function() return P.pelea() and P.pj() and A.aMele() end)
  h("dispersion", 47585, "Dispersion con poco mana o vida", function()
    return P.pelea() and (A.mana() < 0.2 or P.vida("player") < 0.3) end, { libre = true })
  h("sombraente", 34433, "Ente de las sombras (cooldowns)", function(r) return P.fuerte() and P.rango({ h = N(589) }) end)
  h("sombraLv", 34433, "Ente de las sombras bajo 50% de mana", function()
    return P.pelea() and A.mana() < 0.5 and P.rango({ h = N(589) }) end)
  F.buff("abrazo", 15286, "Abrazo vampirico")
  local function sinSombra() return not P.tengo(N(15473)) end
  cast(F, "abrasar", 48045, "AOE: Abrasamiento mental", function() return A.aoe() end)
  h("aoeNova", 15237, "AOE: Nova sagrada (sin forma de las sombras, enemigos a 10 m)", function()
    return A.aoe() and sinSombra() and P.pelea() and CheckInteractDistance("target", 3) end)
  F.aoe = A.listaAoe("abrasar aoeNova", "explosion,muerte,sombraLv,sombraente,tortura,castigo,varita")
  F.talentos = "abrazo:escudo,dolor toque:plaga,explosion,dolor tortura:castigo,varita "
    .. "silencio:dolor dispersion:dolor"
  varita(F)
  F.detener()
  F.curarme("curarme", 2061, "Destello de luz propio bajo 35% (sin forma de las sombras)", 0.35, sinSombra, { casteo = true })
  F.curarme("curarmeb", 2050, "Sanacion inferior propia bajo 35% (niveles bajos)", 0.35,
    function() return sinSombra() and not sabe(N(2061)) end, { casteo = true })
  local MODOS = {
    PVE = { "", "", "detener sombra fuego entereza abrazo escudo dolor toque plaga explosion muerte dispersion sombraente tortura castigo varita" },
    PVP = { "", "", "detener sombra fuego entereza abrazo escudo silencio grito dolor toque plaga explosion muerte dispersion tortura castigo varita" },
  }
  -- Forma de las sombras (nivel 40) despues de la cura propia: con ella ya no se lanza la cura
  local perfil = F.perfil(MODOS, "detener curarme curarmeb sombra fuego entereza abrazo escudo dispersion abrirmb abrir silencio dolor toque plaga explosion muerte sombraLv tortura castigo varita")
  A.perfiles.PRIEST[3] = perfil
  A.leveo.PRIEST = { rama = "Sombra", spec = 3, talentos = { {15336,3}, {15307,2}, {15328,3}, {15309,2}, {58381,1}, {15310,1}, {15317,2}, {15273,1}, {15332,3}, {17323,2}, {15286,1}, {27840,2}, {15313,2}, {63627,3}, {33371,2}, {15473,1}, {15316,2}, {15338,2}, {33193,3}, {47570,2}, {34914,1}, {47582,3}, {64044,1}, {51167,5}, {47585,1}, {52803,5}, {14771,3}, {14767,2}, {14777,3}, {15448,2}, {15487,1}, {33224,4} } }
end

------------------------------------------------------------ CHAMAN
do
  A.cargando = "SHAMAN"
  local F = A.fabrica{ mele = { 17364, 60103 }, gcd = { 403, 324 } }
  local h = F.h
  F.buff("escudoray", 324, "Escudo de rayos")
  F.dot("flameo", 8050, "Choque de llamas")
  cast(F, "lava", 51505, "Explosion de lava")
  cast(F, "rayo", 403, "Descarga de relampago")
  cast(F, "cadena", 421, "Relampago en cadena")
  F.golpe("terrestre", 8042, "Choque de tierra", function() return P.casteando() or P.mio(N(8050)) end)
  F.golpe("tormenta", 17364, "Golpe de tormenta")
  F.golpe("lavalash", 60103, "Latigazo de lava")
  F.golpe("trueno", 51490, "Tormenta (cooldowns)", function() return P.fuerte() end)
  h("rabia", 30823, "Rabia chamanica bajo 40% de mana", function() return P.pelea() and A.mana() < 0.4 end, { libre = true })
  h("espiritu", 51533, "Espiritus feroces (cooldowns)", function() return P.fuerte() and F.mele() end)
  F.golpe("cortar", 57994, "Cizalla de viento al que lanza", function() return P.casteando() end)
  h("maestria", 16166, "Maestria elemental (cooldowns)", function() return P.fuerte() end, { libre = false })
  F.ataque()
  -- AOE: Totem de magma a tus pies (si el de fuego no es ya el de magma), Nova de fuego (sale
  -- del totem de fuego), Relampago en cadena (instantaneo con 5 Voragine)
  local function totemFuego() local hay, nombre = GetTotemInfo(1); return hay and nombre or nil end
  F.h("magma", 8190, "AOE: Totem de magma (enemigos a 10 m)", function(r)
    local t = totemFuego()
    return A.aoe() and P.pelea() and CheckInteractDistance("target", 3)
      and not (t and t:find(r.h, 1, true)) end, { libre = true })
  h("novaF", 1535, "AOE: Nova de fuego (con totem de fuego)", function()
    return A.aoe() and totemFuego() and CheckInteractDistance("target", 3) end)
  F.golpe("aoeTrueno", 51490, "AOE: Tormenta", function() return A.aoe() and CheckInteractDistance("target", 3) end)
  cast(F, "aoeCadena", 421, "AOE: Relampago en cadena", function()
    return A.aoe() and (not F.cerca() or P.stacks(N(53817)) >= 5) end)
  F.aoe = A.listaAoe("magma novaF aoeTrueno aoeCadena", "flameo,lava,tormenta,lavalash,terrestre,cadena,rayoM,rayo,atacar")
  F.talentos = "maestria:flameo,lava,rayo rabia:flameo,tormenta espiritu:flameo,tormenta "
    .. "trueno:terrestre,cadena,rayo,rayoM tormenta:lavalash,terrestre,rayoM,rayo "
    .. "lavalash:terrestre,rayoM,rayo"
  -- Enemigo encima (unos 10 m): ahi no se para el autoataque, porque sin mana (o si te alcanza)
  -- el chaman tiene que pegar con el arma. De lejos solo se para si puede lanzar la Descarga.
  local function encima() return P.obj() and A.aMele({ 17364, 60103 }) end
  F.detener(function() return IsUsableSpell(N(403)) and not encima() end)
  -- Mejora: la descarga solo de lejos o con 5 cargas de Arma vorágine
  cast(F, "rayoM", 403, "Descarga de relampago (de lejos o con 5 Vorágine)", function()
    return not F.cerca() or P.stacks(N(53817)) >= 5 end)
  -- Totem abrasador (nivel 10) en cuanto empieza la pelea, si no hay totem de fuego. Se pone a
  -- tus pies y solo alcanza 20 m: el enemigo tiene que estar al alcance del Choque (20 m),
  -- no de la Descarga (30 m), o el totem se queda sin poder atacar.
  local function a20()
    for _, id in ipairs({ 8042, 8050 }) do
      local n = N(id)
      local r = n and sabe(n) and IsSpellInRange(n, "target")
      if r == 0 or r == 1 then return r == 1 end
    end
    return CheckInteractDistance("target", 4) and true or false
  end
  F.h("abrasador", 3599, "Totem abrasador (enemigo a 20 m)", function()
    local hay = GetTotemInfo and GetTotemInfo(1)
    return P.pelea() and not hay and a20() end, { libre = true })
  F.curarme("curarme", 331, "Ola de curacion propia bajo 35%", 0.35, nil, { casteo = true })
  -- Encantamientos de arma: Muerdepiedras (nivel 1), Lengua de fuego (10), Viento furioso (30)
  local ARMA = { [8017] = "Arma muerdepiedras", [8024] = "Arma lengua de fuego", [8232] = "Arma viento furioso" }
  local armaMej = F.arma("mej", { 8232, 8024, 8017 }, { 8024, 8017 }, ARMA)   -- izquierda: lengua de fuego
  local armaEle = F.arma("ele", { 8024, 8017 }, nil, ARMA)

  local MODOS = {
    PVE = { "detener " .. armaEle .. " escudoray abrasador flameo maestria lava terrestre cadena rayo atacar",
            armaMej .. " escudoray flameo espiritu rabia tormenta lavalash terrestre rayoM atacar",
            "" },
    PVP = { "detener " .. armaEle .. " escudoray cortar flameo lava terrestre cadena rayo atacar",
            armaMej .. " escudoray cortar flameo espiritu rabia tormenta terrestre lavalash rayoM atacar",
            "" },
  }
  local perfil = F.perfil(MODOS, "curarme detener " .. armaMej .. " escudoray abrasador cortar rabia espiritu flameo tormenta lavalash terrestre rayoM atacar", "curarme cortar")

  -- Sanador: Vida terrestre (nivel 30, lo da el entrenador), si no Lengua de fuego o Muerdepiedras
  local armaSana = { 51730, 8024, 8017 }
  local function armaS(id, texto)
    return { id = id, texto = texto, siempre = true, libre = true, sinRango = true, unidad = "player",
      si = function() return A.armaQueToca(armaSana) == id end }
  end
  local sana = A.sanadores{ acciones = {
    { id = 61295, texto = "Ola de marea bajo 80%", si = function(x) return P.vida(x) < 0.8 end },
    { id = 8004, texto = "Ola de curacion menor bajo 45%", casteo = true, si = function(x) return P.vida(x) < 0.45 end },
    { id = 331, texto = "Ola de curacion bajo 70%", casteo = true, si = function(x) return P.vida(x) < 0.7 end },
    { id = 1064, texto = "Sanacion en cadena si varios estan heridos", casteo = true, si = function(x)
        if P.vida(x) > 0.8 then return false end
        local n = 0
        for _, u in ipairs({ "player", "party1", "party2", "party3", "party4" }) do
          if UnitExists(u) and not UnitIsDeadOrGhost(u) and P.vida(u) < 0.8 then n = n + 1 end
        end
        return n >= 3 end },
    { id = function() return sabe(N(51886)) and N(51886) or N(526) end, gid = 526, texto = "Limpiar veneno, enfermedad o maldicion",
      si = function(x) return A.tipoDebuff(x, { Poison = true, Disease = true, Curse = true }) end },
  }, ataques = {
    armaS(51730, "Arma: vida terrestre"),
    armaS(8024, "Arma: lengua de fuego (sin vida terrestre)"),
    armaS(8017, "Arma: muerdepiedras (niveles bajos)"),
    { id = 57960, texto = "Escudo de agua", buff = true, libre = true, siempre = true },
    A.detenerSanador(function() return IsUsableSpell(N(403)) and not CheckInteractDistance("target", 3) end),
    { id = 324, texto = "Escudo de rayos (si no tienes el de agua)", buff = true, libre = true,
      si = function() return not sabe(N(57960)) end },
    { id = 8050, texto = "Choque de llamas", dot = true, mana = true },
    { id = 8042, texto = "Choque de tierra", mana = true },
    { id = 403, texto = "Descarga de relampago", casteo = true, mana = true },
    A.atacarSanador(function() return P.obj() and A.aMele() end),
  } }
  A.perfiles.SHAMAN = { perfil, perfil, sana }
  A.leveoRol.SHAMAN = { SANADOR = { rama = "Restauracion", spec = 3, talentos = { {16182,5}, {16179,5}, {16176,3}, {16180,3}, {16194,5}, {16187,3}, {29206,3}, {16188,1}, {30864,3}, {16178,5}, {16190,1}, {51886,1}, {30872,2}, {30867,3}, {974,1}, {51560,2}, {51556,3}, {51562,5}, {61295,1}, {29187,3}, {55198,1}, {16184,2}, {17485,5}, {16261,3}, {16255,2} } } }
  A.leveo.SHAMAN = { rama = "Mejora", spec = 2, talentos = { {17485,5}, {16255,5}, {16261,3}, {16266,3}, {16256,5}, {16262,2}, {16268,1}, {51883,3}, {30802,3}, {29082,3}, {17364,1}, {30798,1}, {30816,3}, {51525,3}, {60103,1}, {51521,2}, {30823,1}, {30812,3}, {51528,5}, {51533,1}, {29192,2}, {16039,5}, {16035,5}, {16038,3}, {30160,2} } }
end

------------------------------------------------------------ MAGO
do
  A.cargando = "MAGE"
  local F = A.fabrica{ gcd = { 116, 133, 5143 }, varita = true }
  local h = F.h
  local armaduras = { 30482, 6117, 7301 }
  local function sinArmadura() return sinNinguna(30482, 6117, 7301, 168) end
  F.buff("molten", 30482, "Armadura de magma", sinArmadura)
  F.buff("mageA", 6117, "Armadura de mago", function() return sinArmadura() and not sabe(N(30482)) end)
  F.buff("hielo", 7301, "Armadura de escarcha", function() return sinArmadura() and not sabe(N(30482)) and not sabe(N(6117)) end)
  F.buff("brillo", 1459, "Intelecto arcano", nil, { unidad = "player" })
  cast(F, "bomba", 44457, "Bomba viva", function(r) return not P.mio(r.h) end)
  cast(F, "bola", 133, "Bola de fuego")
  cast(F, "scorch", 2948, "Chamusquina")
  h("piro", 11366, "Piroexplosion con Racha caliente", function(r) return P.rango(r) and P.tengo(N(48108)) end)
  F.golpe("explosion", 2136, "Explosion de fuego")
  F.golpe("remate", 2136, "Explosion de fuego para rematar (bajo 25%)", function() return P.vida("target") < 0.25 end)
  cast(F, "rayoescarcha", 116, "Descarga de escarcha")
  cast(F, "arcano", 30451, "Explosion arcana")
  h("misiles", 5143, "Misiles (con su proc)", function(r) return P.rango(r) and P.tengo(N(44401)) end)
  F.golpe("barrera", 44425, "Barrera arcana", function() return P.stacks(N(36032)) >= 3 end)
  F.golpe("lanza", 30455, "Lanza de hielo (con Dedos de escarcha)", function() return P.tengo(N(44544)) end)
  F.golpe("congelar", 44572, "Congelacion profunda", function() return P.tengo(N(44544)) end)
  F.golpe("contra", 2139, "Contrahechizo al que lanza", function() return P.casteando() end)
  -- Enemigo congelado (Nova de escarcha o Congelacion del elemental): la Lanza de hielo hace triple dano
  local function congelado() return UnitDebuff("target", N(122) or "") or UnitDebuff("target", N(33395) or "") end
  h("nova", 122, "Nova de escarcha si te alcanzan", function()
    return P.pelea() and CheckInteractDistance("target", 3) and not congelado() end)
  h("cono", 120, "Cono de frio si te alcanzan", function() return P.pelea() and CheckInteractDistance("target", 3) end)
  F.golpe("lanzaC", 30455, "Lanza de hielo al enemigo congelado", function() return congelado() end)
  h("barrerah", 11426, "Barrera de hielo en pelea", function(r) return P.pelea() and not P.tengo(r.h) end, { libre = true })
  h("elemental", 31687, "Invocar elemental de agua", function()
    return P.pelea() and (not UnitExists("pet") or UnitIsDead("pet")) end, { libre = true })
  h("venas", 12472, "Venas heladas (cooldowns)", function() return P.fuerte() end, { libre = false })
  h("poder", 12042, "Poder arcano (cooldowns)", function() return P.fuerte() end)
  h("combustion", 11129, "Combustion (cooldowns)", function() return P.fuerte() end)
  h("imagen", 55342, "Imagen espejo (cooldowns)", function() return P.fuerte() end)
  h("bloque", 45438, "Bloque de hielo bajo 20%", function() return P.vida("player") < 0.2 and P.pelea() end, { libre = true })
  h("evoca", 12051, "Evocacion con poco mana", function() return A.mana() < 0.15 and P.pelea() end, { libre = true })
  varita(F)

  F.detener()
  local function cerca() return P.pelea() and CheckInteractDistance("target", 3) end
  h("aoeNova", 122, "AOE: Nova de escarcha", function() return A.aoe() and cerca() and not congelado() end)
  h("aliento", 31661, "AOE: Aliento de dragon", function() return A.aoe() and cerca() end)
  h("ondaE", 11113, "AOE: Ola explosiva", function() return A.aoe() and cerca() end)
  h("aoeCono", 120, "AOE: Cono de frio", function() return A.aoe() and cerca() end)
  F.golpe("aoeBomba", 44457, "AOE: Bomba viva", function(r) return A.aoe() and not P.mio(r.h) end)
  h("explosionA", 1449, "AOE: Deflagracion arcana (enemigos a 10 m)", function()
    return A.aoe() and cerca() and A.mana() > 0.1 end)
  local DANO = "piro,bomba,congelar,lanzaC,lanza,remate,arcano,misiles,barrera,bola,rayoescarcha,scorch,explosion"
  F.talentos = "barrerah:" .. DANO .. " elemental:" .. DANO .. " poder:" .. DANO .. " combustion:" .. DANO
    .. " venas:" .. DANO .. " piro:bomba,bola,rayoescarcha,arcano,misiles,explosion"
    .. " bomba:bola,rayoescarcha,arcano,misiles,explosion congelar:lanza,rayoescarcha,bola,arcano"
    .. " barrera:misiles,bola,rayoescarcha"
  F.aoe = A.listaAoe("aoeNova aliento ondaE aoeCono aoeBomba explosionA", DANO .. ",varita")
  local BASE = "detener molten mageA hielo brillo bloque evoca contra "
  local MODOS = {
    PVE = { BASE .. "poder imagen bomba arcano misiles barrera varita",
            BASE .. "combustion imagen bomba piro bola scorch varita",
            BASE .. "elemental venas imagen congelar lanza rayoescarcha varita" },
    PVP = { BASE .. "nova poder arcano misiles barrera varita",
            BASE .. "nova combustion bomba piro explosion bola varita",
            BASE .. "nova cono venas congelar lanza rayoescarcha varita" },
  }
  local perfil = F.perfil(MODOS, BASE .. "barrerah elemental venas nova lanzaC lanza congelar remate rayoescarcha bola varita", "remate")
  A.perfiles.MAGE = { perfil, perfil, perfil }
  A.leveo.MAGE = { rama = "Escarcha", spec = 3, talentos = { {11070,5}, {11207,3}, {29438,2}, {11151,3}, {12472,1}, {11071,1}, {11170,3}, {11160,3}, {11958,1}, {31667,3}, {11180,3}, {55091,2}, {11426,1}, {31674,5}, {31682,2}, {44543,2}, {31687,1}, {44546,3}, {44557,1}, {44566,5}, {44572,1}, {11222,3}, {11237,2}, {11213,5}, {11242,3}, {11210,2}, {18462,3}, {29447,2} } }
end

------------------------------------------------------------ BRUJO
do
  A.cargando = "WARLOCK"
  local F = A.fabrica{ gcd = { 686, 172 }, varita = true }
  local h = F.h
  local function sinMascota() return not UnitExists("pet") or UnitIsDead("pet") end
  F.buff("armadura", 28176, "Armadura vil")
  F.buff("armadura2", 706, "Armadura demoniaca", function() return not sabe(N(28176)) end)
  F.buff("piel", 687, "Piel de demonio (antes del nivel 20)", function() return not sabe(N(706)) and not sabe(N(28176)) end)
  h("imp", 688, "Invocar diablillo", function() return sinMascota() and not sabe(N(697)) end, { libre = true })
  h("vacio", 697, "Invocar abisario", function() return sinMascota() and not sabe(N(30146)) end, { libre = true })
  h("guardian", 30146, "Invocar guardian vil", function() return sinMascota() end, { libre = true })
  h("tap", 1454, "Drenar vida si falta mana", function()
    return A.mana() < 0.35 and P.vida("player") > 0.5 end, { libre = true })
  F.dot("corrupcion", 172, "Corrupcion")
  F.dot("agonia", 980, "Maldicion de agonia")
  F.dot("elementos", 1490, "Maldicion de los elementos")
  F.dot("lenguas", 1714, "Maldicion de lenguas", function() return P.casteando() or P.pj() end)
  cast(F, "inestable", 30108, "Afliccion inestable", function(r) return not P.mio(r.h) end)
  cast(F, "haunt", 48181, "Atormentar")
  cast(F, "inmolar", 348, "Inmolar", function(r) return not P.mio(r.h) end)
  cast(F, "conflagrar", 17962, "Conflagrar", function() return P.mio(N(348)) end)
  cast(F, "caos", 50796, "Descarga de caos")
  cast(F, "incinerar", 29722, "Incinerar")
  cast(F, "sombra", 686, "Descarga de las sombras")
  cast(F, "alma", 6353, "Fuego de alma", function() return P.vida("target") < 0.35 end)
  cast(F, "drenaralma", 1120, "Drenar alma bajo 25%", function() return P.vida("target") < 0.25 end, {})
  F.golpe("espiral", 6789, "Espiral de muerte bajo 40%", function() return P.vida("player") < 0.4 end)
  cast(F, "drenarvida", 689, "Drenar vida bajo 50%", function() return P.vida("player") < 0.5 end)
  F.golpe("miedo", 5782, "Miedo al jugador cercano", function() return P.pj() and CheckInteractDistance("target", 3) == 1 end)
  h("metamorfosis", 47241, "Metamorfosis (cooldowns)", function() return P.fuerte() end, { libre = false })
  h("empoderar", 47193, "Empoderamiento demoniaco", function() return P.pelea() and UnitExists("pet") end)
  varita(F)

  F.detener()
  cast(F, "semilla", 27243, "AOE: Semilla de corrupcion", function(r) return A.aoe() and not P.mio(r.h) end)
  F.aoe = A.listaAoe("semilla", "corrupcion,agonia,elementos,lenguas,inmolar,inestable,haunt,conflagrar,caos,incinerar,sombra,drenaralma,varita")
  local DOT = "corrupcion,agonia,elementos,inmolar,sombra,incinerar"
  F.talentos = "metamorfosis:" .. DOT .. " empoderar:" .. DOT .. " inestable:inmolar,drenaralma,sombra,incinerar "
    .. "haunt:inmolar,drenaralma,sombra,incinerar conflagrar:caos,incinerar,sombra caos:incinerar,sombra"
  local BASE = "detener armadura armadura2 piel imp vacio guardian tap "
  local MODOS = {
    PVE = { BASE .. "elementos corrupcion agonia inestable haunt drenaralma sombra varita",
            BASE .. "metamorfosis empoderar elementos corrupcion agonia inmolar alma sombra varita",
            BASE .. "elementos corrupcion inmolar conflagrar caos incinerar varita" },
    PVP = { BASE .. "espiral miedo lenguas corrupcion agonia inestable haunt sombra varita",
            BASE .. "espiral miedo metamorfosis empoderar lenguas corrupcion inmolar sombra varita",
            BASE .. "espiral miedo lenguas corrupcion inmolar conflagrar caos incinerar varita" },
  }
  local perfil = F.perfil(MODOS, BASE .. "espiral drenarvida corrupcion agonia inestable haunt inmolar drenaralma sombra varita")
  A.perfiles.WARLOCK = { perfil, perfil, perfil }
  A.leveo.WARLOCK = { rama = "Afliccion", spec = 1, talentos = { {17810,5}, {18827,2}, {18174,3}, {18182,2}, {17804,2}, {18213,1}, {18288,1}, {17783,3}, {18094,2}, {32381,3}, {63108,1}, {32385,5}, {18271,5}, {30060,5}, {32477,3}, {47198,3}, {30108,1}, {58435,1}, {47201,5}, {48181,1}, {18694,3}, {18697,3}, {18731,3}, {47230,1}, {19028,1}, {47230,1}, {30143,3}, {18218,2} } }
end

------------------------------------------------------------ DRUIDA
do
  A.cargando = "DRUID"
  local F = A.fabrica{ mele = { 5221, 1082, 33878, 6807 }, gcd = { 5176, 8921 } }
  local h = F.h
  local function gato() return P.forma(N(768)) end
  local function oso() return P.forma(N(5487)) or P.forma(N(9634)) end
  local function enFeral() return gato() or oso() end
  local function g(extra) return function(r) return gato() and P.rango(r) and (not extra or extra(r)) end end
  local function o(extra) return function(r) return oso() and P.rango(r) and (not extra or extra(r)) end end

  F.buff("marca", 1126, "Marca de lo salvaje", nil, { unidad = "player" })
  F.buff("espinas", 467, "Espinas (fuera de las formas)", function() return not enFeral() end, { unidad = "player" })
  F.forma("lechuza", 24858, "Forma de lechuza lunar")
  F.forma("gatoF", 768, "Forma felina", function() return not enFeral() end)
  F.forma("osoF", 5487, "Forma de oso", function() return not enFeral() and not sabe(N(9634)) end)
  F.forma("osoFT", 9634, "Forma de oso temible", function() return not enFeral() end)
  -- Balance
  cast(F, "luna", 8921, "Fuego lunar")
  F.dot("enjambre", 5570, "Enjambre de insectos")
  cast(F, "ira", 5176, "Colera")
  cast(F, "fuego", 2912, "Fuego estelar")
  h("lluvia", 48505, "Lluvia de estrellas (cooldowns)", function() return P.fuerte() end)
  F.golpe("ff", 770, "Fuego feerico", function(r) return not P.mio(r.h) end)
  h("tifon", 61384, "Tifon si te alcanzan", function() return P.pelea() and CheckInteractDistance("target", 3) == 1 end)
  -- Gato
  h("rugido", 52610, "Rugido salvaje (mantener)", function(r) return gato() and not P.tengo(r.h) and P.puntos() >= 1 end, { libre = false })
  h("furia", 5217, "Furia del tigre", function(r) return gato() and F.mele() end)
  h("berserk", 50334, "Berserker (cooldowns)", function() return gato() and P.fuerte() and F.mele() end)
  h("mangle", 33876, "Triturar (gato)", g(function() return P.puntos() < 5 end))
  h("rastrillo", 1822, "Rastrillar", g(function(r) return not P.mio(r.h) and P.puntos() < 5 end))
  h("garra", 1082, "Garra", g(function() return P.puntos() < 5 and not sabe(N(33876)) end))
  h("rajar", 1079, "Desgarrar con 5 puntos", g(function(r) return P.puntos() >= 5 and not P.mio(r.h) end))
  -- Al levear el Desgarrar solo merece la pena contra enemigos duros (los normales mueren antes)
  h("rajarLv", 1079, "Desgarrar con 5 puntos (enemigo duro)", g(function(r)
    return P.puntos() >= 5 and P.fuerte() and not P.mio(r.h) end))
  h("mordisco", 22568, "Mordisco feroz con 5 puntos (o 2+ si muere)", g(function()
    return P.puntos() >= 5 or (P.puntos() >= 2 and P.vida("target") < 0.3) end))
  h("lisiar", 49802, "Mutilar al jugador", g(function() return P.pj() and P.puntos() >= 4 end))
  -- Oso
  h("mangleO", 33878, "Triturar (oso)", o())
  h("lacerar", 33745, "Lacerar", o())
  -- Rugido y Vapuleo salen de ti (sin objetivo): no se puede mirar su alcance, hay que estar pegado
  h("rugidoO", 99, "Rugido desmoralizador (pegado al enemigo)", function(r)
    return oso() and F.pegado() and not P.mio(r.h) end)
  h("barrido", 779, "Vapuleo con 2+ enemigos (pegado)", function()
    return oso() and F.pegado() and A.cuantosMele() >= 2 end)
  h("enfurecer", 5229, "Enfurecer si falta ira", function()
    return oso() and P.pelea() and UnitPower("player", 1) < 20 end, { libre = true })
  h("cargaO", 16979, "Carga feral (oso) a distancia", o(function() return P.pelea() and not F.cerca() end))
  h("barridoG", 62078, "AOE: Vapuleo (felino)", function() return A.aoe() and gato() and F.pegado() end)
  h("aoeBarrido", 779, "AOE: Vapuleo (oso)", function() return A.aoe() and oso() and F.pegado() end)
  h("aoeRugido", 99, "AOE: Rugido desmoralizador", function(r) return A.aoe() and oso() and F.pegado() and not P.mio(r.h) end)
  h("lluviaA", 48505, "AOE: Lluvia de estrellas", function() return A.aoe() and not enFeral() and P.pelea() end)
  h("tifonA", 61384, "AOE: Tifon (enemigos cerca)", function()
    return A.aoe() and not enFeral() and P.pelea() and CheckInteractDistance("target", 3) end)
  F.aoe = A.listaAoe("barridoG aoeBarrido aoeRugido lluviaA tifonA",
    "rajarLv,rajar,mordisco,rastrillo,mangle,garra,mangleO,lacerar,barrido,rugidoO,maul,ff,enjambre,luna,fuego,ira,atacar")
  h("fff", 16857, "Fuego feerico (feral)", function(r) return enFeral() and P.rango(r) and not P.mio(r.h) end)
  h("maul", 6807, "Vapulear", o(function() return UnitPower("player", 1) >= 30 end))
  h("gruni", 6795, "Gruñido", function(r) return oso() and P.rango(r) and UnitExists("targettarget")
    and not UnitIsUnit("targettarget", "player") end)
  h("golpearO", 5211, "Azote al que lanza", o(function() return P.casteando() end))
  h("regeneracion", 22842, "Regeneracion frenetica bajo 40%", function() return oso() and P.vida("player") < 0.4 end, { libre = true })
  h("cortezaO", 22812, "Piel de corteza bajo 60%", function() return enFeral() and P.vida("player") < 0.6 and P.pelea() end, { libre = true })
  F.ataque()

  F.forma("osoT", 5487, "Forma de oso (tanque)", function() return not oso() and not sabe(N(9634)) end)
  F.forma("osoTT", 9634, "Forma de oso temible (tanque)", function() return not oso() end)
  cast(F, "iraT", 5176, "Colera mientras no tengas forma de oso", function() return not sabe(N(5487)) end)
  F.golpe("lunaT", 8921, "Fuego lunar mientras no tengas forma de oso", function(r) return not sabe(N(5487)) and not P.mio(r.h) end)
  -- Antes de aprender forma felina (nivel 20) el druida DPS pega a distancia
  cast(F, "iraD", 5176, "Colera mientras no tengas forma felina", function() return not sabe(N(768)) end)
  F.golpe("lunaD", 8921, "Fuego lunar mientras no tengas forma felina", function(r) return not sabe(N(768)) and not P.mio(r.h) end)
  -- Solo fuera de las formas feral (gato y oso pelean cuerpo a cuerpo)
  F.detener(function() return not enFeral() end)
  F.curarme("rejuv", 774, "Rejuvenecimiento propio bajo 50% (sin forma feral)", 0.5,
    function(r) return not enFeral() and not P.tengo(r.h) end)
  F.curarme("toquec", 5185, "Toque de sanacion propio bajo 35% (sin forma feral)", 0.35,
    function() return not enFeral() end, { casteo = true })
  local BASE = "marca "
  local MODOS = {
    PVE = { BASE .. "detener lechuza ff enjambre luna lluvia fuego ira",
            BASE .. "gatoF furia berserk rugido rajar mordisco rastrillo mangle garra osoF osoFT cortezaO regeneracion mangleO lacerar rugidoO barrido maul gruni atacar",
            "" },
    PVP = { BASE .. "detener lechuza tifon ff enjambre luna lluvia fuego ira",
            BASE .. "gatoF furia berserk lisiar rugido rajar mordisco rastrillo mangle garra osoF osoFT cortezaO regeneracion golpearO mangleO lacerar atacar",
            "" },
  }
  local perfil = F.perfil(MODOS, {
    DPS = "rejuv toquec " .. BASE .. "espinas detener lunaD iraD gatoF cortezaO fff furia berserk rugido rajarLv mordisco rastrillo mangle garra atacar",
    TANQUE = "rejuv toquec " .. BASE .. "espinas detener osoT osoTT cortezaO regeneracion enfurecer cargaO gruni fff mangleO barrido rugidoO lacerar maul lunaT iraT atacar",
  }, "rejuv toquec")

  local sana = A.sanadores{ acciones = {
    { id = 18562, texto = "Alivio rapido bajo 55%", si = function(x) return P.vida(x) < 0.55 and (UnitBuff(x, N(774)) or UnitBuff(x, N(8936))) end },
    { id = 774, texto = "Rejuvenecimiento bajo 85%", si = function(x) return P.vida(x) < 0.85 and not UnitBuff(x, N(774)) end },
    { id = 33763, texto = "Flor de vida en el herido", si = function(x) return P.vida(x) < 0.9 and not UnitBuff(x, N(33763)) end },
    { id = 8936, texto = "Recrecimiento bajo 50%", casteo = true, si = function(x) return P.vida(x) < 0.5 and not UnitBuff(x, N(8936)) end },
    { id = 50464, texto = "Nutrir bajo 70%", casteo = true, si = function(x) return P.vida(x) < 0.7 end },
    { id = function() return sabe(N(2782)) and N(2782) or N(2893) end, gid = 2782, texto = "Limpiar maldicion o veneno",
      si = function(x) return A.tipoDebuff(x, { Curse = true, Poison = true }) end },
  }, ataques = {
    A.detenerSanador(),
    { id = 1126, texto = "Marca de lo salvaje", buff = true, libre = true, siempre = true },
    { id = 8921, texto = "Fuego lunar", dot = true, mana = true },
    { id = 5176, texto = "Colera", casteo = true, mana = true },
  } }
  A.perfiles.DRUID = { perfil, perfil, sana }
  A.leveo.DRUID = { rama = "Feral (gato)", spec = 2, talentos = { {16934,5}, {16947,3}, {16998,2}, {16942,3}, {17002,2}, {16966,2}, {16972,3}, {37116,2}, {48409,2}, {16940,1}, {17003,5}, {17007,1}, {34297,2}, {33853,3}, {33859,3}, {16940,1}, {33917,1}, {48532,3}, {48492,3}, {48432,5}, {50334,1}, {63503,1}, {17056,5}, {17069,5}, {16864,1}, {16833,3}, {48411,2}, {17050,1} } }
  A.leveoRol.DRUID = {
    TANQUE = { rama = "Feral (oso)", spec = 2, talentos = { {16934,5}, {16929,3}, {16947,2}, {16942,3}, {16998,2}, {16972,3}, {37116,2}, {61336,1}, {17002,2}, {48409,2}, {57878,3}, {17003,5}, {33853,3}, {17007,1}, {34297,2}, {57873,3}, {48483,3}, {33917,1}, {48532,3}, {48492,3}, {48432,5}, {50334,1}, {33851,3}, {17056,5}, {17069,5} } },
    SANADOR = { rama = "Restauracion", spec = 3, talentos = { {17063,3}, {17050,2}, {17069,5}, {17106,3}, {16864,1}, {17118,3}, {17111,3}, {17104,5}, {17116,1}, {17074,5}, {24968,2}, {34151,3}, {18562,1}, {33881,3}, {33886,5}, {48496,3}, {48539,3}, {65139,1}, {48535,3}, {51179,5}, {48438,1}, {57810,5}, {16845,3}, {35363,2} } },
  }
end
