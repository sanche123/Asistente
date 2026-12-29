local _, A = ...
local N, sabe, P = A.nombre, A.sabe, A.p

------------------------------------------------------------ GUERRERO
do
  A.cargando = "WARRIOR"
  local F = A.fabrica{ mele = { 78, 772, 7384 }, gcd = { 6673 } }
  local h, rabia = F.h, function() return UnitPower("player", 1) end
  F.forma("batalla", 2457, "Postura de batalla")
  F.forma("berserker", 2458, "Postura rabiosa")
  F.forma("defensiva", 71, "Postura defensiva")
  -- Grito de batalla y Grito de orden no pueden estar los dos (uno quita el otro): con los dos
  -- en la lista se pasaba la pelea alternandolos. El primero de la lista manda. Tampoco se
  -- lanzan si un aura igual o mejor de otro los tapa (daria error y se reintentaria).
  local function hay(...)
    for _, id in ipairs({ ... }) do if UnitBuff("player", N(id) or "") then return true end end
  end
  F.buff("grito", 6673, "Grito de batalla", function() return not hay(469, 19740, 25782) end)
  F.buff("comandante", 469, "Grito de orden", function() return not hay(6673, 6307) end)
  h("sangre", 2687, "Sangre sedienta si falta rabia", function() return rabia() < 20 and P.pelea() end, { libre = true })
  h("victoria", 34428, "Carga victoriosa", function() return F.mele() end)
  F.dot("rend", 772, "Hender")
  F.golpe("mortal", 12294, "Golpe mortal")
  F.golpe("sobrepoder", 7384, "Sobrepoder")
  F.golpe("ejecutar", 5308, "Ejecutar bajo 20%", function() return P.vida("target") < 0.2 end)
  h("embate", 1464, "Embate (con su proc)", function(r) return P.rango(r) and P.tengo(N(46916)) end)
  h("torbellino", 1680, "Torbellino (pegado al enemigo)", function() return F.pegado() end)
  F.golpe("sanguinaria", 23881, "Sed de sangre")
  -- Golpe heroico y Hendidura van en el siguiente golpe: nunca los dos a la vez
  local function enCola() return IsCurrentSpell(N(78) or "") or IsCurrentSpell(N(845) or "") end
  h("golpe", 78, "Golpe heroico (gasta rabia; con AOE, Hendidura)", function()
    return F.mele() and rabia() >= 50 and not enCola() and not (A.aoe() and sabe(N(845))) end)
  -- AOE (activado a mano): sin contar enemigos, pegado a ellos
  h("aoeBarrido", 12328, "AOE: Golpes de barrido", function() return A.aoe() and F.pegado() end)
  h("aoeFilo", 46924, "AOE: Filotormenta", function() return A.aoe() and F.pegado() end)
  h("aoeOnda", 46968, "AOE: Ola de choque", function() return A.aoe() and F.pegado() end)
  h("aoeTrueno", 6343, "AOE: Atronar", function() return A.aoe() and F.pegado() end)
  h("aoeTorbellino", 1680, "AOE: Torbellino", function() return A.aoe() and F.pegado() end)
  h("aoeHendidura", 845, "AOE: Hendidura", function() return A.aoe() and F.mele() and rabia() >= 20 and not enCola() end)
  F.aoe = A.listaAoe("aoeBarrido aoeFilo aoeOnda aoeTrueno aoeTorbellino aoeHendidura",
    "rendlv,rend,mortal,sanguinaria,sobrepoder,choque,revancha,devastar,torbellino,embate,trueno,truenolv,hendidura,golpe,atacar")
  h("hendidura", 845, "Hendidura con 2+ enemigos pegandote", function()
    return F.mele() and rabia() >= 40 and A.cuantosMele() >= 2 and not enCola() end)
  h("trueno", 6343, "Atronar (pegado al enemigo)", function(r) return F.pegado() and not P.mio(r.h) end)
  F.golpe("choque", 23922, "Choque de escudo")
  F.golpe("revancha", 6572, "Revancha")
  F.golpe("devastar", 20243, "Devastar")
  h("desmoralizador", 1160, "Grito desmoralizador (pegado al enemigo)", function(r) return F.pegado() and not P.mio(r.h) end)
  h("onda", 46968, "Ola de choque (pegado al enemigo, mirandolo)", function() return F.pegado() end)
  F.golpe("conmocion", 12809, "Golpe conmocionador")
  h("barrido", 12328, "Golpes de barrido con 2+ enemigos pegandote", function()
    return F.pegado() and A.cuantosMele() >= 2 end)
  h("filo", 46924, "Filotormenta con 3+ enemigos (o cooldowns)", function()
    return F.pegado() and (A.cuantosMele() >= 3 or P.fuerte()) end)
  h("rabiaB", 18499, "Rabia rabiosa si falta rabia", function()
    return P.pelea() and F.mele() and rabia() < 30 end)
  h("ultima", 12975, "Ultima resistencia bajo 25%", function()
    return P.pelea() and P.vida("player") < 0.25 end, { libre = true })
  -- Talentos de las 3 ramas: se usan los que tengas, elijas la rama que elijas
  F.talentos = "ultima:carga,sangre mortal:ejecutar,rendlv,rend,sobrepoder,torbellino,embate,trueno,truenolv,hendidura,golpe sanguinaria:rendlv,rend,mortal,sobrepoder,torbellino,embate,trueno,truenolv,hendidura,golpe "
    .. "barrido:mortal,sanguinaria,ejecutar,sobrepoder,torbellino,embate,trueno,truenolv,hendidura,golpe filo:mortal,sanguinaria,ejecutar,sobrepoder,torbellino,embate,trueno,truenolv,hendidura,golpe "
    .. "deseo:ejecutar,mortal,sanguinaria,sobrepoder,torbellino,embate,trueno,truenolv,hendidura,golpe onda:sobrepoder,torbellino,embate,trueno,truenolv,hendidura,golpe conmocion:sobrepoder,torbellino,embate,trueno,truenolv,hendidura,golpe"
  h("bloqueo", 2565, "Bloqueo de escudo bajo 70%", function() return F.mele() and P.vida("player") < 0.7 end)
  h("provocar", 355, "Provocar", function(r)
    return P.rango(r) and UnitExists("targettarget") and not UnitIsUnit("targettarget", "player") end)
  h("deseo", 12292, "Deseo de muerte (cooldowns)", function() return P.fuerte() and F.mele() end)
  h("imprudencia", 1719, "Imprudencia (cooldowns)", function() return P.fuerte() and F.mele() end)
  F.golpe("hamstring", 1715, "Desjarretar jugadores", function(r) return P.pj() and not P.mio(r.h) end)
  F.golpe("pummel", 6552, "Zurrar al que lanza", function() return P.casteando() end)
  F.golpe("bashe", 72, "Golpe de escudo al que lanza", function() return P.casteando() end)
  h("interceptar", 20252, "Interceptar a distancia", function(r) return P.pelea() and P.rango(r) and not F.mele() end)
  F.ataque()
  F.golpe("lanzar", 57755, "Lanzamiento heroico", function() return not F.cerca() end)
  F.golpe("carga", 100, "Carga para abrir", function() return not UnitAffectingCombat("player") and not F.cerca() end)

  -- LEVEO -----------------------------------------------------------------
  -- Carga lista: fuera de combate, enemigo aprobado a su distancia (8-25 m) y sin enfriamiento
  local function cargaLista()
    local c = N(100)
    return c and sabe(c) and not UnitAffectingCombat("player") and P.pelea()
      and GetSpellCooldown(c) == 0 and IsSpellInRange(c, "target") == 1
  end
  -- Baile de posturas para abrir con Carga (solo en batalla): fuera de combate y con la Carga
  -- lista, Postura de batalla; en pelea, la de la rama (sin ira que perder fuera de combate).
  F.forma("batallacarga", 2457, "Postura de batalla para cargar", function() return cargaLista() end)
  F.forma("berserkerlv", 2458, "Postura rabiosa (en pelea)", function() return not cargaLista() end)
  F.forma("defensivalv", 71, "Postura defensiva (en pelea)", function() return not cargaLista() end)
  -- Furia antes del 30 (sin Postura rabiosa): se queda en batalla
  F.forma("batallafuria", 2457, "Postura de batalla (sin rabiosa)", function() return not sabe(N(2458)) end)
  F.dot("rendlv", 772, "Hender (enemigo con mas de 30%)", function() return P.vida("target") > 0.3 end)
  -- Atronar al levear: pegado al enemigo y con 2+ enemigos pegandote cuerpo a cuerpo
  h("truenolv", 6343, "Atronar pegado al enemigo con 2+ enemigos encima", function(r)
    return F.pegado() and not P.mio(r.h) and A.cuantosMele() >= 2 end)

  local MODOS = {
    PVE = { "batalla carga grito sangre barrido filo rend mortal ejecutar sobrepoder torbellino embate hendidura golpe atacar",
            "berserker grito sangre rabiaB deseo imprudencia ejecutar sanguinaria torbellino embate hendidura golpe atacar",
            "defensiva comandante grito sangre provocar choque revancha onda conmocion devastar trueno desmoralizador hendidura golpe bloqueo atacar" },
    PVP = { "batalla grito pummel hamstring interceptar lanzar rend mortal ejecutar sobrepoder golpe atacar",
            "berserker grito pummel hamstring interceptar lanzar ejecutar sanguinaria torbellino golpe imprudencia atacar",
            "defensiva comandante bashe hamstring interceptar choque revancha devastar golpe bloqueo atacar" },
  }
  local perfil = F.perfil(MODOS, {
    DPS = "batalla carga grito sangre victoria ejecutar barrido filo rendlv mortal sobrepoder truenolv hendidura golpe atacar",
    TANQUE = "batallacarga carga defensivalv comandante grito sangre victoria provocar bloqueo choque revancha onda conmocion trueno desmoralizador devastar rendlv hendidura golpe atacar",
  }, "carga victoria", {
    -- Furia: Carga en batalla y luego rabiosa; antes del 30, en batalla con Hender y Abrumar
    [2] = "batallacarga batallafuria carga berserkerlv grito sangre rabiaB victoria deseo imprudencia interceptar ejecutar sanguinaria torbellino embate rendlv sobrepoder truenolv hendidura golpe atacar",
  })
  A.perfiles.WARRIOR = { perfil, perfil, perfil }
  A.leveoRol.WARRIOR = { TANQUE = { rama = "Proteccion", spec = 3, talentos = { {12287,3}, {12298,5}, {50685,3}, {12797,2}, {29598,2}, {12301,2}, {12297,5}, {12809,1}, {12312,2}, {16538,5}, {29593,2}, {29787,3}, {29140,3}, {12311,2}, {20243,1}, {57499,1}, {47294,3}, {46951,3}, {46945,2}, {58872,2}, {46968,1}, {50720,1}, {12975,1}, {12299,2}, {12282,3}, {12286,2}, {12295,3}, {12285,2}, {16462,1}, {61216,3} } } }
  A.leveo.WARRIOR = { rama = "Armas", spec = 1, talentos = { {12286,2}, {12282,3}, {12285,2}, {16462,3}, {12290,2}, {12296,1}, {16493,2}, {56636,3}, {12163,3}, {12328,1}, {12834,3}, {20504,2}, {46854,2}, {12700,1}, {12862,2}, {12294,1}, {46865,2}, {46859,2}, {12700,4}, {29623,1}, {29836,2}, {29723,3}, {46867,5}, {46924,1}, {29834,2}, {61216,3}, {12320,5}, {12287,3}, {12301,2}, {50685,3} } }
end

------------------------------------------------------------ PALADIN
do
  A.cargando = "PALADIN"
  local F = A.fabrica{ mele = { 35395, 53385 }, gcd = { 21084 } }
  local h = F.h
  local fid = UnitFactionGroup("player") == "Alliance" and 31801 or 53736
  F.buff("venganza", fid, "Sello de venganza o corrupcion")
  F.buff("comando", 20375, "Sello de mando", function() return not sabe(N(fid)) end)
  F.buff("rectitud", 21084, "Sello de rectitud", function() return not sabe(N(fid)) and not sabe(N(20375)) end)
  F.buff("furia", 25780, "Furia justa (tanque)")
  F.forma("auraret", 7294, "Aura de represion")
  F.forma("auradev", 465, "Aura de devocion")
  F.forma("auradevb", 465, "Aura de devocion (sin aura de represion)", function() return not sabe(N(7294)) end)
  F.curarme("curarme", 19750, "Destello de luz propio bajo 35%", 0.35, nil, { casteo = true })
  F.curarme("curarmeb", 635, "Luz sagrada propia bajo 35% (niveles bajos)", 0.35,
    function() return not sabe(N(19750)) end, { casteo = true })
  F.buff("poderio", 19740, "Bendicion de poderio", nil, { unidad = "player" })
  F.buff("reyes", 20217, "Bendicion de reyes", nil, { unidad = "player" })
  F.golpe("juicio", 20271, "Juicio")
  F.golpe("cruzado", 35395, "Golpe del cruzado")
  h("tormenta", 53385, "Tormenta divina (pegado al enemigo)", function() return F.pegado() end)
  h("consagracion", 26573, "Consagracion (pegado al enemigo)", function() return F.pegado() and A.mana() > 0.4 end)
  F.golpe("sabiduria", 53408, "Sentencia de sabiduria con poco mana", function() return A.mana() < 0.5 end)
  h("suplica", 54428, "Suplica divina bajo 60% de mana", function(r)
    return P.pelea() and A.mana() < 0.6 and not P.tengo(r.h) end, { unidad = "player" })
  h("manos", 633, "Imposicion de manos propia bajo 15%", function()
    return P.pelea() and P.vida("player") < 0.15 end, { libre = true, unidad = "player" })
  F.golpe("choqueS", 20473, "Choque sagrado (ofensivo)", function() return A.mana() > 0.3 end)
  h("aoeConsagracion", 26573, "AOE: Consagracion", function() return A.aoe() and F.pegado() and A.mana() > 0.15 end)
  h("aoeTormenta", 53385, "AOE: Tormenta divina", function() return A.aoe() and F.pegado() end)
  F.golpe("aoeHonrado", 53595, "AOE: Martillo del honrado", function() return A.aoe() end)
  F.golpe("aoeVengador", 31935, "AOE: Escudo del vengador", function() return A.aoe() end)
  F.aoe = A.listaAoe("aoeConsagracion aoeTormenta aoeHonrado aoeVengador",
    "sabiduria,juicio,cruzado,tormenta,exorcismo,choqueS,consagracion,escudorect,escudosag,vengador,honrado,ira,atacar")
  F.talentos = "cruzado:juicio,exorcismo,consagracion,ira tormenta:exorcismo,consagracion,ira "
    .. "choqueS:exorcismo,consagracion,ira vengador:juicio,cruzado escudosag:consagracion,ira "
    .. "honrado:consagracion,ira furiav:juicio,cruzado"
  F.golpe("martilloLv", 853, "Martillo de justicia al que lanza", function() return P.casteando() end)
  F.golpe("exorcismo", 879, "Exorcismo (con su proc)", function() return P.tengo(N(59578)) end)
  F.golpe("ira", 24275, "Martillo de ira bajo 20%", function() return P.vida("target") < 0.2 end)
  h("furiav", 31884, "Ira vengadora (cooldowns)", function() return P.fuerte() and F.mele() end)
  F.golpe("martillo", 853, "Martillo de justicia al que lanza", function() return P.pj() and P.casteando() end)
  F.golpe("escudorect", 53600, "Escudo de rectitud")
  h("escudosag", 20925, "Escudo sagrado", function(r) return F.mele() and not P.tengo(r.h) end)
  F.golpe("vengador", 31935, "Escudo del vengador")
  F.golpe("honrado", 53595, "Martillo del honrado")
  F.ataque()
  h("divino", 642, "Escudo divino bajo 20%", function() return P.vida("player") < 0.2 and P.pelea() end, { libre = true, unidad = "player" })

  local MODOS = {
    PVE = { "", "auradev furia reyes venganza comando rectitud juicio escudosag escudorect honrado vengador consagracion atacar",
            "auraret poderio venganza comando rectitud furiav juicio ira tormenta cruzado exorcismo consagracion atacar" },
    PVP = { "", "auradev furia reyes venganza comando rectitud martillo juicio escudosag escudorect vengador divino atacar",
            "auraret poderio venganza comando rectitud furiav martillo juicio ira tormenta cruzado exorcismo divino atacar" },
  }
  local perfil = F.perfil(MODOS, {
    DPS = "manos curarme curarmeb auraret auradevb poderio venganza comando rectitud suplica furiav martilloLv sabiduria juicio cruzado tormenta exorcismo consagracion ira atacar",
    TANQUE = "manos auradev furia reyes venganza comando rectitud suplica martilloLv sabiduria juicio escudosag escudorect vengador honrado consagracion ira atacar",
  })

  local debs = { Magic = true, Poison = true, Disease = true }
  local sana = A.sanadores{ acciones = {
    { id = 633, texto = "Imposicion de manos bajo 12%", si = function(x) return P.vida(x) < 0.12 and UnitAffectingCombat(x) end },
    { id = 20473, texto = "Choque sagrado bajo 70%", si = function(x) return P.vida(x) < 0.7 end },
    { id = 19750, texto = "Destello de luz bajo 50%", casteo = true, si = function(x) return P.vida(x) < 0.5 end },
    { id = 635, texto = "Luz sagrada bajo 75%", casteo = true, si = function(x) return P.vida(x) < 0.75 end },
    { id = function() return sabe(N(4987)) and N(4987) or N(1152) end, gid = 4987, texto = "Limpiar veneno, enfermedad y magia",
      si = function(x) return A.tipoDebuff(x, debs) end },
    { id = 54428, texto = "Suplica divina con poco mana", solo = "player", si = function() return A.mana() < 0.5 end },
  }, ataques = {
    { id = 21084, texto = "Sello de rectitud", buff = true, libre = true,
      si = function() return not sabe(N(20375)) and not sabe(N(fid)) end },
    { id = 20375, texto = "Sello de mando", buff = true, libre = true, si = function() return not sabe(N(fid)) end },
    { id = fid, texto = "Sello de venganza o corrupcion", buff = true, libre = true },
    { id = 20271, texto = "Juicio" },
    { id = 24275, texto = "Martillo de ira bajo 20%", si = function() return P.vida("target") < 0.2 end },
    { id = 26573, texto = "Consagracion (pegado al enemigo)", sinRango = true, si = function() return F.pegado() and A.mana() > 0.4 end },
    { id = 6603, texto = "Atacar con el arma", simple = true, sinRango = true, macro = "/startattack",
      si = function(h) return F.mele() and not IsCurrentSpell(h) end },
  } }
  A.sinBloqueo[N(6603) or ""] = true
  A.perfiles.PALADIN = { sana, perfil, perfil }
  A.leveoRol.PALADIN = {
    SANADOR = { rama = "Sagrado", spec = 1, talentos = {
      {20332,5},{20261,5},{20239,3},{20235,2},{20215,5},{20216,1},{20245,2},{20361,2},{25829,5},{20473,1},
      {31836,3},{20361,1},{31841,5},{31842,1},{54155,5},{53557,2},{53576,2},{53563,1},{20266,5},{20175,2},
      {53519,3},{20147,5},{20470,3},{20488,2} } },
    TANQUE = { rama = "Proteccion", spec = 2, talentos = {
      {20266,5},{53519,3},{20100,2},{64205,1},{20470,3},{20147,5},{20488,1},{20911,1},{20182,5},{20198,3},
      {31849,1},{20925,1},{33776,1},{31852,3},{31860,3},{20135,2},{31935,1},{20135,1},{53585,2},{53592,3},
      {31849,1},{53711,2},{53595,1},{53711,1},{20488,1},{20105,5},{25957,2},{20337,3},{20375,1},{26023,2},
      {20121,2},{31868,3} } },
  }
  A.leveo.PALADIN = { rama = "Reprension", spec = 3, talentos = { {20101,5}, {25956,2}, {20335,3}, {20375,1}, {26022,2}, {20117,5}, {31866,3}, {20111,3}, {31869,1}, {20049,3}, {31871,2}, {31876,3}, {53486,2}, {20066,1}, {31879,3}, {53375,2}, {35395,1}, {32043,3}, {53501,3}, {53380,3}, {53385,1}, {53379,3}, {20042,2}, {63646,5}, {20224,5}, {20060,4} } }
end

------------------------------------------------------------ PICARO
do
  A.cargando = "ROGUE"
  local F = A.fabrica{ mele = { 1752, 2098 }, gcd = { 1752 } }
  local h, pc = F.h, P.puntos
  F.golpe("siniestro", 1752, "Golpe siniestro", function() return pc() < 5 end)
  F.golpe("mutilar", 1329, "Mutilar", function() return pc() < 5 end)
  F.golpe("hemorragia", 16511, "Hemorragia", function() return pc() < 5 end)
  F.golpe("punalada", 53, "Punalada por la espalda", function() return pc() < 5 end)
  h("tajar", 5171, "Tajar y rajar (mantener)", function(r) return pc() >= 1 and not P.tengo(r.h) end)
  F.dot("desgarrar", 1943, "Desgarrar con 4+ puntos", function() return pc() >= 4 end)
  F.golpe("envenenar", 32645, "Envenenar con 4+ puntos", function() return pc() >= 4 end)
  F.golpe("eviscerar", 2098, "Eviscerar con 5 puntos (o 2+ si muere)", function()
    return pc() >= 5 or (pc() >= 2 and P.vida("target") < 0.3) end)
  F.golpe("patada", 1766, "Patada al que lanza", function() return P.casteando() end)
  F.golpe("rinon", 408, "Golpe en rinon (jugadores)", function() return P.pj() and pc() >= 4 end)
  F.golpe("gouge", 1776, "Agujero si baja la vida", function() return P.pj() and P.vida("player") < 0.5 end)
  h("evasion", 5277, "Evasion bajo 35%", function() return P.vida("player") < 0.35 and P.pelea() end, { libre = true })
  h("sprint", 2983, "Sprint hacia jugadores", function() return P.pelea() and P.pj() and not F.cerca() end, { libre = true })
  h("paso", 36554, "Paso de las sombras", function(r) return P.pelea() and P.pj() and not F.cerca() and P.rango(r) end)
  h("flurry", 13877, "Rafaga de cuchillas (cooldowns o 2+ enemigos)", function()
    return F.mele() and (P.fuerte() or A.cuantosMele() >= 2) end)
  F.golpe("riposte", 14251, "Riposte (tras parar)")
  h("adrenalina", 13750, "Estimular adrenalina (cooldowns)", function() return P.fuerte() and F.mele() end)
  F.ataque()
  -- Venenos (nivel 20): instantaneo en la derecha, mortal en la izquierda; se usan de las bolsas
  local INST = { 43231, 43230, 21927, 8928, 8927, 8926, 6950, 6949, 6947 }
  local MORT = { 43233, 43232, 22054, 22053, 20844, 8985, 8984, 2893, 2892 }
  local function enBolsa(a, b)
    for _, l in ipairs({ a, b }) do
      for _, id in ipairs(l) do if (GetItemCount(id) or 0) > 0 then return id end end
    end
  end
  local function veneno(k, mano, a, b, texto)
    local r = h(k, 2842, texto, function(r)
      return r.item and (GetItemCount(r.item) or 0) > 0 and not UnitAffectingCombat("player")
        and A.manoSinEncantar(mano) end, { simple = true, libre = true })
    r.macro = function()
      r.item = enBolsa(a, b)
      return r.item and ("/use item:" .. r.item .. "\n/use " .. (15 + mano)) or ""
    end
    A.sinBloqueo[r.h or ""] = true
  end
  veneno("venenoa", 1, INST, MORT, "Veneno en la mano derecha (instantaneo)")
  veneno("venenob", 2, MORT, INST, "Veneno en la mano izquierda (mortal)")
  h("matanza", 51690, "Racha asesina (cooldowns)", function() return P.fuerte() and F.mele() end)
  h("aoeFlurry", 13877, "AOE: Rafaga de cuchillas", function() return A.aoe() and F.mele() end)
  h("abanico", 51723, "AOE: Abanico de cuchillos", function() return A.aoe() and F.pegado() end)
  F.aoe = A.listaAoe("aoeFlurry abanico",
    "desgarrar,envenenar,eviscerar,riposte,mutilar,hemorragia,siniestro,punalada,atacar")
  F.talentos = "flurry:tajar adrenalina:tajar matanza:tajar paso:tajar riposte:siniestro,hemorragia,mutilar "
    .. "mutilar:siniestro,hemorragia,punalada hemorragia:siniestro,punalada"

  local MODOS = {
    PVE = { "venenoa venenob evasion patada tajar desgarrar envenenar mutilar atacar",
            "venenoa venenob evasion patada flurry adrenalina matanza tajar desgarrar eviscerar siniestro atacar",
            "venenoa venenob evasion patada tajar desgarrar eviscerar hemorragia punalada atacar" },
    PVP = { "venenoa venenob evasion patada gouge rinon paso tajar desgarrar envenenar mutilar sprint atacar",
            "venenoa venenob evasion patada gouge rinon paso adrenalina tajar eviscerar siniestro sprint atacar",
            "venenoa venenob evasion patada gouge rinon paso tajar eviscerar hemorragia punalada sprint atacar" },
  }
  local perfil = F.perfil(MODOS, "venenoa venenob evasion patada flurry adrenalina matanza tajar eviscerar riposte siniestro atacar")
  A.perfiles.ROGUE = { perfil, perfil, perfil }
  A.leveo.ROGUE = { rama = "Combate", spec = 2, talentos = { {13732,2}, {13715,5}, {13705,5}, {14165,2}, {13706,1}, {13712,3}, {13706,4}, {18427,5}, {13877,1}, {13960,5}, {30919,2}, {31124,2}, {13750,1}, {31122,3}, {35541,5}, {32601,1}, {51682,2}, {51685,5}, {51690,1}, {14138,5}, {14156,3}, {14144,2}, {14128,5}, {13733,1} } }
end

------------------------------------------------------------ CABALLERO DE LA MUERTE
do
  A.cargando = "DEATHKNIGHT"
  local F = A.fabrica{ mele = { 45462, 45902, 49998 }, gcd = { 45477 } }
  local h, rp = F.h, function() return UnitPower("player", 6) end
  F.forma("sangre", 48266, "Presencia de sangre")
  F.forma("hielo", 48263, "Presencia de escarcha")
  F.forma("profano", 48265, "Presencia profana")
  F.buff("cuerno", 57330, "Cuerno del invierno")
  F.dot("toque", 45477, "Toque de hielo (Fiebre de escarcha)", nil, { aura = 55095 })
  F.dot("plaga", 45462, "Golpe de plaga (Peste de sangre)", nil, { aura = 55078 })
  F.golpe("golpesangre", 45902, "Golpe de sangre")
  F.golpe("corazon", 55050, "Golpe al corazon")
  F.golpe("muerte", 49998, "Golpe de muerte bajo 75%", function() return P.vida("player") < 0.75 end)
  F.golpe("azote", 55090, "Golpe de azote")
  F.golpe("aniquilar", 49020, "Aniquilar")
  F.golpe("golpescarcha", 49143, "Golpe de escarcha (poder runico)", function() return rp() >= 40 end)
  F.golpe("aullido", 49184, "Aullido helado (con Rima)", function() return P.tengo(N(59052)) end)
  F.golpe("espiral", 47541, "Espiral de muerte (poder runico)", function() return rp() >= 60 end)
  h("hervor", 48721, "Hervor de sangre (pegado al enemigo)", function() return F.pegado() end)
  local function enfermo() return P.mio(N(55095)) and P.mio(N(55078)) end
  F.golpe("pestilencia", 50842, "Pestilencia con 2+ enemigos y las dos enfermedades", function()
    return enfermo() and A.cuantosMele() >= 2 end)
  h("hervorLv", 48721, "Hervor de sangre con 2+ enemigos encima", function()
    return F.pegado() and A.cuantosMele() >= 2 and enfermo() end)
  F.golpe("runico", 56815, "Golpe runico")
  F.golpe("aoePestilencia", 50842, "AOE: Pestilencia (con las dos enfermedades)", function()
    return A.aoe() and enfermo() end)
  F.golpe("aoeAullido", 49184, "AOE: Aullido helado", function() return A.aoe() end)
  h("aoeHervor", 48721, "AOE: Hervor de sangre", function() return A.aoe() and F.pegado() end)
  F.aoe = A.listaAoe("aoePestilencia aoeAullido aoeHervor",
    "muerte,corazon,azote,aniquilar,aullido,golpescarcha,runico,golpesangre,espiral,hervor,atacar")
  F.talentos = "huesos:toque,plaga vampirica:toque,plaga armadura:toque,plaga gargola:toque,plaga "
    .. "corazon:golpescarcha,golpesangre,espiral azote:golpescarcha,golpesangre,espiral "
    .. "aniquilar:golpescarcha,golpesangre,espiral aullido:golpescarcha,golpesangre,espiral "
    .. "golpescarcha:golpesangre,espiral"
  h("huesos", 49222, "Escudo de huesos", function(r) return P.pelea() and not P.tengo(r.h) end, { libre = true })
  h("vampirica", 55233, "Sangre vampirica bajo 45%", function() return P.vida("player") < 0.45 and P.pelea() end, { libre = true })
  h("fortaleza", 48792, "Fortaleza helada bajo 30%", function() return P.vida("player") < 0.3 and P.pelea() end, { libre = true })
  F.golpe("mindfreeze", 47528, "Congelar mente al que lanza", function() return P.casteando() end)
  F.golpe("estrangular", 47476, "Estrangular al que lanza", function() return P.pj() and P.casteando() end)
  F.golpe("agarre", 49576, "Agarre de la muerte a distancia", function() return P.pelea() and not F.cerca() end)
  F.golpe("cadenas", 45524, "Cadenas de hielo (jugadores)", function(r) return P.pj() and not F.cerca() and not P.mio(r.h) end)
  F.golpe("gargola", 49206, "Invocar gargola (cooldowns)", function() return P.fuerte() end)
  F.ataque()
  h("armadura", 51271, "Armadura inquebrantable (cooldowns)", function() return P.fuerte() and F.mele() end)

  local MODOS = {
    PVE = { "sangre cuerno huesos toque plaga muerte corazon runico hervor vampirica fortaleza atacar",
            "hielo cuerno toque plaga aniquilar aullido golpescarcha golpesangre espiral armadura fortaleza atacar",
            "profano cuerno toque plaga azote golpesangre espiral gargola fortaleza atacar" },
    PVP = { "sangre cuerno agarre cadenas mindfreeze estrangular toque plaga muerte corazon vampirica fortaleza atacar",
            "hielo cuerno agarre cadenas mindfreeze estrangular toque plaga aniquilar aullido golpescarcha espiral fortaleza atacar",
            "profano cuerno agarre cadenas mindfreeze estrangular toque plaga azote golpesangre espiral fortaleza atacar" },
  }
  local perfil = F.perfil(MODOS, "hielo cuerno fortaleza vampirica agarre mindfreeze toque plaga pestilencia hervorLv muerte aniquilar aullido runico golpescarcha golpesangre espiral atacar", "agarre mindfreeze pestilencia")
  A.perfiles.DEATHKNIGHT = { perfil, perfil, perfil }
  A.leveo.DEATHKNIGHT = { rama = "Escarcha", spec = 2, talentos = { {49175,3}, {49455,2}, {49140,5}, {50880,5}, {51468,3}, {51123,5}, {49149,2}, {49226,3}, {49024,2}, {49188,3}, {55610,1}, {49796,1}, {49471,3}, {54639,3}, {51271,1}, {49143,1}, {65661,3}, {49202,5}, {49184,1}, {48997,3}, {48979,2}, {48978,5}, {55107,2}, {49004,3}, {48987,4} } }
end
