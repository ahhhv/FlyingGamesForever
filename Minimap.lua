-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- The minimap button: click to open or close the games at any time, drag it
-- around the edge of the minimap. Its angle is saved in FlyingGamesForeverDB.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local button
local DEFAULT_ANGLE = 200 -- degrees, lower left

local function Radius()
	local w = Minimap and Minimap:GetWidth() or 140
	return w / 2 + 10
end

local function Place()
	local a = math.rad(FlyingGamesForeverDB.minimapAngle or DEFAULT_ANGLE)
	local r = Radius()
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function Drag()
	local mx, my = Minimap:GetCenter()
	local cx, cy = GetCursorPosition()
	local s = Minimap:GetEffectiveScale()
	if not (mx and cx and s) then return end
	local ang = math.deg((math.atan2 or math.atan)(cy / s - my, cx / s - mx))
	FlyingGamesForeverDB.minimapAngle = math.floor(ang % 360 + 0.5)
	Place()
end

function ns.UpdateMinimapButton()
	if not button then return end
	button:SetShown(ns.Opt("minimap"))
end

function ns.SetUpMinimapButton()
	if button or not Minimap then return end
	button = CreateFrame("Button", "FlyingGamesForeverMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local icon = button:CreateTexture(nil, "BACKGROUND")
	icon:SetTexture("Interface\\AddOns\\FlyingGamesForever\\Media\\Icon")
	icon:SetSize(20, 20)
	icon:SetPoint("TOPLEFT", 6, -5)
	if icon.SetMask then
		pcall(icon.SetMask, icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
	end

	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")

	button:SetScript("OnClick", function(_, mouse)
		if mouse == "RightButton" then ns.OpenSettings() else ns.Toggle() end
	end)
	button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", Drag) end)
	button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("Flying Games Forever")
		GameTooltip:AddLine(L["Click: play"], 1, 1, 1)
		GameTooltip:AddLine(L["Right-click: settings"], 1, 1, 1)
		GameTooltip:AddLine(L["Drag: move this button"], 1, 1, 1)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)

	Place()
	ns.UpdateMinimapButton()
end
