local _, A = ...
-- Boton junto al minimapa: clic izquierdo abre /asis, clic derecho activa/pausa,
-- arrastrar lo mueve alrededor del mapa. /asis boton lo oculta o lo muestra.

local b = CreateFrame("Button", "AsistenteBotonMapa", Minimap)
b:SetWidth(31); b:SetHeight(31)
b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
b:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
b:RegisterForDrag("LeftButton")
b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local icono = b:CreateTexture(nil, "BACKGROUND")
icono:SetWidth(20); icono:SetHeight(20)
icono:SetPoint("TOPLEFT", 7, -5)
icono:SetTexture("Interface\\Icons\\INV_Gizmo_02")
local borde = b:CreateTexture(nil, "OVERLAY")
borde:SetWidth(53); borde:SetHeight(53)
borde:SetPoint("TOPLEFT")
borde:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

local function colocar()
  local ang = math.rad(A.db and A.db.mapaAngulo or 200)
  b:ClearAllPoints()
  b:SetPoint("CENTER", Minimap, "CENTER", 80 * math.cos(ang), 80 * math.sin(ang))
end
-- Gris en pausa, a color activo; tinte naranja con el AOE activado
function A.refrescarBotonMapa()
  icono:SetDesaturated(not (A.activo and A.activo()))
  if A.aoe and A.aoe() then icono:SetVertexColor(1, 0.55, 0.1) else icono:SetVertexColor(1, 1, 1) end
end

b:SetScript("OnDragStart", function(self)
  self:SetScript("OnUpdate", function()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local esc = Minimap:GetEffectiveScale()
    A.db.mapaAngulo = math.deg(math.atan2(cy / esc - my, cx / esc - mx))
    colocar()
  end)
end)
b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
b:SetScript("OnClick", function(_, boton)
  if boton == "RightButton" then A.alternar()
  elseif boton == "MiddleButton" then A.alternarAoe()
  else SlashCmdList.ASISTENTE("") end
end)
b:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:AddLine("Asistente")
  GameTooltip:AddLine((A.activo and A.activo()) and "|cff00ff00ACTIVO|r" or "|cffff4040EN PAUSA|r")
  GameTooltip:AddLine("Clic izquierdo: abrir la ventana", 1, 1, 1)
  GameTooltip:AddLine((A.aoe and A.aoe()) and "|cffff9900AOE activado|r" or "AOE desactivado")
  GameTooltip:AddLine("Clic derecho: activar o pausar", 1, 1, 1)
  GameTooltip:AddLine("Clic central (rueda): AOE si o no", 1, 1, 1)
  GameTooltip:AddLine("Arrastrar: mover", 1, 1, 1)
  GameTooltip:Show()
end)
b:SetScript("OnLeave", function() GameTooltip:Hide() end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  colocar()
  A.refrescarBotonMapa()
  if A.db.mapaOculto then b:Hide() end
end)

function A.alternarBotonMapa()
  A.db.mapaOculto = not A.db.mapaOculto
  if A.db.mapaOculto then b:Hide() else b:Show() end
  A.msg("boton del minimapa " .. (A.db.mapaOculto and "oculto (/asis boton para verlo)" or "visible"))
end
