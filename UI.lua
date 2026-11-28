-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- The window: a retro arcade cabinet with a game menu and one game area.
-- Each game module (ns.RegisterGame) gets the area and is given the keys.
--
-- A game module has:
--   name, desc, help                 texts (locale keys)
--   Create(area)                     builds its frames inside the area once
--   Start()  Stop()                  shown / hidden
--   Update(dt)                       every frame while shown
--   KeyDown(key) -> handled          KeyUp(key)
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local WHITE = "Interface\\Buttons\\WHITE8x8"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

-- shared retro palette
ns.C = {
	bg      = { 0.03, 0.03, 0.06 },
	panel   = { 0.07, 0.07, 0.12 },
	cyan    = { 0.20, 0.90, 0.90 },
	amber   = { 1.00, 0.75, 0.20 },
	pink    = { 1.00, 0.35, 0.65 },
	dim     = { 0.45, 0.45, 0.55 },
	white   = { 0.95, 0.95, 0.95 },
}

-- pixel-looking text
function ns.Text(parent, size, color, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	fs:SetFont(FONT, size or 12, "OUTLINE, MONOCHROME")
	local c = color or ns.C.white
	fs:SetTextColor(c[1], c[2], c[3])
	return fs
end

-- a solid rectangle
function ns.Rect(parent, color, layer, sub)
	local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
	local c = color or ns.C.white
	t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
	return t
end

local function Box(frame, bg, edge, size)
	if not frame.SetBackdrop then return end
	frame:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = size or 2 })
	frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 0.97)
	frame:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
end
ns.Box = Box

function ns.Button(parent, text, w, h, onClick, color)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(w, h)
	local edge = color or ns.C.cyan
	Box(b, ns.C.panel, edge)
	b.label = ns.Text(b, 12, edge)
	b.label:SetPoint("CENTER")
	b.label:SetText(text)
	b:SetScript("OnEnter", function(self)
		if self.SetBackdropColor then self:SetBackdropColor(edge[1] * 0.25, edge[2] * 0.25, edge[3] * 0.25, 1) end
		self.label:SetTextColor(1, 1, 1)
	end)
	b:SetScript("OnLeave", function(self)
		local c = ns.C.panel
		if self.SetBackdropColor then self:SetBackdropColor(c[1], c[2], c[3], 0.97) end
		self.label:SetTextColor(edge[1], edge[2], edge[3])
	end)
	b:SetScript("OnClick", onClick)
	return b
end

--------------------------------------------------------------------------------
-- window
--------------------------------------------------------------------------------

local AREA_W, AREA_H = 380, 360
ns.AREA_W, ns.AREA_H = AREA_W, AREA_H

local win, menu, area, footer, helpText
local current -- the game being played, or nil on the menu
local landCheck = 0

local function SavePos()
	local p, _, rp, x, y = win:GetPoint()
	FlyingGamesForeverDB.pos = { p, rp, x, y }
end

function ns.ResetPosition()
	if FlyingGamesForeverDB then FlyingGamesForeverDB.pos = nil end
	if win then win:ClearAllPoints() win:SetPoint("CENTER", UIParent, "CENTER", 0, 60) end
end

local function SetPropagate(on)
	if win.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then
		win:SetPropagateKeyboardInput(on)
	end
end

local function StopGame()
	if current then
		current.Stop()
		current.frame:Hide()
		current = nil
	end
end

local function StartGame(id)
	local g = ns.games[id]
	if not g then return end
	StopGame()
	menu:Hide()
	if not g.frame then g.frame = g.Create(area) end
	g.frame:Show()
	current = g
	helpText:SetText(L[g.help] .. "\n" .. L["Esc: back to the menu"])
	footer:Show()
	g.Start()
end

local function Build()
	win = CreateFrame("Frame", "FlyingGamesForeverFrame", UIParent, "BackdropTemplate")
	win:SetSize(AREA_W + 24, AREA_H + 76)
	win:SetFrameStrata("HIGH")
	win:SetClampedToScreen(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win:EnableKeyboard(true)
	win:Hide()
	Box(win, ns.C.bg, ns.C.cyan, 2)

	local pos = FlyingGamesForeverDB and FlyingGamesForeverDB.pos
	if pos then win:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else win:SetPoint("CENTER", UIParent, "CENTER", 0, 60) end

	-- title bar (drag to move)
	local bar = CreateFrame("Frame", nil, win)
	bar:SetPoint("TOPLEFT", 2, -2)
	bar:SetPoint("TOPRIGHT", -2, -2)
	bar:SetHeight(26)
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function() win:StartMoving() end)
	bar:SetScript("OnDragStop", function() win:StopMovingOrSizing() SavePos() end)
	local barBg = ns.Rect(bar, ns.C.panel, "BACKGROUND")
	barBg:SetAllPoints()
	local stripe = ns.Rect(bar, ns.C.pink, "ARTWORK")
	stripe:SetPoint("BOTTOMLEFT") stripe:SetPoint("BOTTOMRIGHT") stripe:SetHeight(2)

	local title = ns.Text(bar, 13, ns.C.amber)
	title:SetPoint("LEFT", 10, 1)
	title:SetText("FLYING GAMES FOREVER")

	local close = ns.Button(bar, "X", 20, 18, function() ns.CloseWindow() end, ns.C.pink)
	close:SetPoint("RIGHT", -4, 1)

	-- game area
	area = CreateFrame("Frame", nil, win)
	area:SetSize(AREA_W, AREA_H)
	area:SetPoint("TOP", 0, -38)
	if area.SetClipsChildren then area:SetClipsChildren(true) end
	area:EnableMouse(true)
	area:SetScript("OnMouseDown", function()
		if current then current.KeyDown("CLICK") end
	end)

	-- footer (only while playing)
	footer = CreateFrame("Frame", nil, win)
	footer:SetPoint("BOTTOMLEFT", 12, 8)
	footer:SetPoint("BOTTOMRIGHT", -12, 8)
	footer:SetHeight(24)
	footer:Hide()
	local back = ns.Button(footer, L["Menu"], 64, 20, function() ns.ShowMenu() end)
	back:SetPoint("LEFT")
	helpText = ns.Text(footer, 10, ns.C.dim)
	helpText:SetPoint("LEFT", back, "RIGHT", 10, 0)
	helpText:SetPoint("RIGHT")
	helpText:SetJustifyH("LEFT")
	helpText:SetHeight(24)
	helpText:SetSpacing(2)

	-- menu
	menu = CreateFrame("Frame", nil, area)
	menu:SetAllPoints()
	local q = ns.Text(menu, 16, ns.C.amber)
	q:SetPoint("TOP", 0, -30)
	q:SetText(L["You're flying! Fancy a game?"])
	local sub = ns.Text(menu, 11, ns.C.dim)
	sub:SetPoint("TOP", q, "BOTTOM", 0, -8)
	sub:SetText(L["Pick one. It closes on its own when you land."])

	-- two columns of games
	local colors = { ns.C.cyan, ns.C.amber, ns.C.pink }
	local BW, BH, GAPX, GAPY, TOPY = 176, 54, 10, 10, -84
	local rows = math.ceil(#ns.gameOrder / 2)
	for i, id in ipairs(ns.gameOrder) do
		local g = ns.games[id]
		local col = colors[(i - 1) % #colors + 1]
		local b = ns.Button(menu, "", BW, BH, function() StartGame(id) end, col)
		local cx = ((i - 1) % 2 == 0) and -(BW + GAPX) / 2 or (BW + GAPX) / 2
		local ry = TOPY - math.floor((i - 1) / 2) * (BH + GAPY)
		b:SetPoint("TOP", cx, ry)
		b.label:SetFont(FONT, 15, "OUTLINE, MONOCHROME")
		b.label:ClearAllPoints()
		b.label:SetPoint("TOP", 0, -9)
		b.label:SetText(L[g.name])
		local d = ns.Text(b, 9, ns.C.dim)
		d:SetPoint("TOPLEFT", 6, -28)
		d:SetPoint("BOTTOMRIGHT", -6, 4)
		d:SetText(L[g.desc])
	end
	local no = ns.Button(menu, L["No thanks"], 140, 24, function() ns.CloseWindow() end, ns.C.dim)
	no:SetPoint("TOP", 0, TOPY - rows * (BH + GAPY) - 8)

	-- keys: only the ones a game uses are kept, the rest reach the game as usual
	win:SetScript("OnKeyDown", function(_, key)
		local handled = false
		if key == "ESCAPE" then
			handled = true
			if current then ns.ShowMenu() else ns.CloseWindow() end
		elseif current then
			handled = current.KeyDown(key) and true or false
		end
		SetPropagate(not handled)
	end)
	win:SetScript("OnKeyUp", function(_, key)
		if current and current.KeyUp then current.KeyUp(key) end
	end)

	win:SetScript("OnUpdate", function(_, elapsed)
		-- safety net in case the landing event is missed
		landCheck = landCheck + elapsed
		if landCheck > 1 then
			landCheck = 0
			if not ns.Flying() then ns.CloseWindow() return end
		end
		if current then current.Update(math.min(elapsed, 0.05)) end
	end)
	win:SetScript("OnHide", function() StopGame() end)
end

function ns.ShowMenu()
	if not win then Build() end
	StopGame()
	footer:Hide()
	menu:Show()
	landCheck = 0
	win:Show()
end

function ns.CloseWindow()
	if win then win:Hide() end
end
