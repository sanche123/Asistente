local _, A = ...
-- Talentos automaticos: al subir de nivel pone los puntos libres siguiendo el plan de leveo.
-- Opcion "Talentos automaticos" en /asis (apagada por defecto). Solo fuera de combate.

local f, proximo, intento, fallos = CreateFrame("Frame"), 0, nil, 0
for _, e in ipairs({ "PLAYER_LEVEL_UP", "CHARACTER_POINTS_CHANGED", "PLAYER_ENTERING_WORLD",
  "PLAYER_REGEN_ENABLED", "PLAYER_TALENT_UPDATE" }) do f:RegisterEvent(e) end
f:Hide() -- el OnUpdate solo corre cuando hay algo que revisar
f:SetScript("OnEvent", function(self)
  if A.db and A.db.autoTalentos then proximo = GetTime() + 1; self:Show() end
end)

function A.ponerTalentos() proximo = GetTime() + 0.2; f:Show() end

f:SetScript("OnUpdate", function()
  if GetTime() < proximo then return end
  f:Hide()
  if not (A.db and A.db.autoTalentos) or InCombatLockdown() then return end
  if (GetUnspentTalentPoints() or 0) <= 0 then intento, fallos = nil, 0 return end
  local nombre, arbol, i = A.siguienteTalento()
  if not nombre then return end -- plan completo o talentos sin cargar
  local _, _, _, _, rango, maximo, _, puede = GetTalentInfo(arbol, i)
  -- Si el punto anterior no entro, no insistir para siempre
  local clave = nombre .. rango
  if clave == intento then fallos = fallos + 1 else intento, fallos = clave, 0 end
  if fallos >= 3 then
    A.msg("|cffff4040no pude poner " .. nombre .. ". Revisa tus talentos o desactiva la opcion.|r")
    return
  end
  if not puede then
    A.msg("|cffff4040" .. nombre .. " necesita otro talento antes. Revisa tus talentos.|r")
    return
  end
  LearnTalent(arbol, i)
  A.msg("talento puesto: |cffffd100" .. nombre .. " " .. (rango + 1) .. "/" .. maximo .. "|r")
  proximo = GetTime() + 0.8 -- el siguiente punto libre
  f:Show()
end)
