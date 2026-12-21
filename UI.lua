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
--   Pause()                          optional: put the game on hold (combat)
--   Update(dt)                       every frame while shown
--   Restart()                        optional: R (after asking); default Stop() + Start()
--   IsOver() -> bool                 optional: true when R needn't ask (game finished)
--   KeyDown(key) -> handled          KeyUp(key)
--
-- Opened two ways: offered on take-off ("flight": closes on landing) or from
-- the minimap button ("button": any time, stays open when you land).
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local WHITE = "Interface\\Buttons\\WHITE8x8"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
ns.CIRCLE = "Interface\\AddOns\\FlyingGamesForever\\Media\\Circle"

-- the puzzle sprites (Media/Puzzles/Atlas.tga, 16x16 cells): gems, orbs, stone, mines, crates…
ns.PUZZLES = "Interface\\AddOns\\FlyingGamesForever\\Media\\Puzzles\\Atlas"
local PZ = {
	gem_round = { 0, 0 }, gem_hex = { 16, 0 }, gem_tri = { 32, 0 }, gem_square = { 48, 0 }, gem_diamond = { 64, 0 },
	gem_drop = { 80, 0 }, gem_star = { 96, 0 }, orb_fire = { 112, 0 }, orb_frost = { 128, 0 }, orb_holy = { 144, 0 },
	orb_nature = { 160, 0 }, orb_arcane = { 176, 0 }, orb_shadow = { 192, 0 }, stone = { 0, 16 }, wall = { 16, 16 },
	mine = { 32, 16 }, flag = { 48, 16 }, plate = { 64, 16 }, crystal = { 80, 16 }, floor = { 96, 16 }, bwall = { 112, 16 },
	crate = { 128, 16 }, crate_done = { 144, 16 }, goal = { 160, 16 },
}
-- show one of the puzzle sprites on texture t (which keeps its size and anchors)
function ns.PuzzleSprite(t, name)
	local p = PZ[name]
	if t.pzFile ~= true then t:SetTexture(ns.PUZZLES, nil, nil, "NEAREST") t.pzFile = true end
	t:SetTexCoord(p[1] / 256, (p[1] + 16) / 256, p[2] / 32, (p[2] + 16) / 32)
end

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

-- a coloured disc (Media/Circle.tga tinted)
function ns.Disc(parent, size, color, layer, sub)
	local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
	t:SetTexture(ns.CIRCLE)
	t:SetSize(size, size)
	local c = color or ns.C.white
	t:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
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
		if self.onEnter then self.onEnter() end
	end)
	b:SetScript("OnLeave", function(self)
		local c = ns.C.panel
		if self.SetBackdropColor then self:SetBackdropColor(c[1], c[2], c[3], 0.97) end
		self.label:SetTextColor(edge[1], edge[2], edge[3])
		if self.onLeave then self.onLeave() end
	end)
	b:SetScript("OnClick", onClick)
	return b
end

-- a short sound from Media/Sounds, unless sounds are off in the settings
function ns.Sound(name)
	if not ns.Opt("sound") or not PlaySoundFile then return end
	PlaySoundFile("Interface\\AddOns\\FlyingGamesForever\\Media\\Sounds\\" .. name .. ".ogg", "SFX")
end

-- cursor position inside a frame (pixels from its left/top), or nil when outside
function ns.Cursor(frame)
	if not (frame.IsMouseOver and frame:IsMouseOver() and GetCursorPosition) then return nil end
	local cx, cy = GetCursorPosition()
	local s = frame:GetEffectiveScale()
	local l, t = frame:GetLeft(), frame:GetTop()
	if not (cx and cy and s and l and t) then return nil end
	return cx / s - l, t - cy / s
end

--------------------------------------------------------------------------------
-- window
--------------------------------------------------------------------------------

local AREA_W, AREA_H = 380, 360
ns.AREA_W, ns.AREA_H = AREA_W, AREA_H

local win, menu, area, footer, helpText, questionText, subText, descText, ask
local MIN_SCALE, MAX_SCALE = 0.6, 2.5
local current      -- the game being played, or nil on the menu
local openedBy     -- "flight" or "button"
local suspended    -- hidden by combat with a game on hold
local landCheck = 0

local function SavePos()
	local p, _, rp, x, y = win:GetPoint()
	FlyingGamesForeverDB.pos = { p, rp, x, y }
end

function ns.ResetPosition()
	if FlyingGamesForeverDB then FlyingGamesForeverDB.pos = nil end
	if win then win:ClearAllPoints() win:SetPoint("CENTER", UIParent, "CENTER", 0, 60) end
end

local function CanSetKeys()
	return win.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown())
end

local function HideAsk()
	if ask then ask:Hide() end
end

local function StopGame()
	HideAsk()
	if current then
		current.Stop()
		current.frame:Hide()
		current = nil
	end
end

local function ShowFooter(g)
	helpText:SetText(L[g.help] .. "\n" .. L["R: restart   Esc: back to the menu"])
	footer:Show()
end

local function StartGame(id)
	local g = ns.games[id]
	if not g then return end
	StopGame()
	menu:Hide()
	if not g.frame then g.frame = g.Create(area) end
	g.frame:Show()
	current = g
	ShowFooter(g)
	g.Start()
end

-- restart the game in play: asks first unless the game is already over
local function DoRestart()
	HideAsk()
	if not current then return end
	if current.Restart then current.Restart() else current.Stop() current.Start() end
end

local function AskRestart()
	if not current then return end
	if current.IsOver and current.IsOver() then DoRestart() return end
	ask:Show()
end

-- window size: the whole window is scaled, keeping its top-left corner in place
function ns.ApplyScale(s)
	s = math.floor(math.max(MIN_SCALE, math.min(MAX_SCALE, s or 1)) * 100 + 0.5) / 100
	if FlyingGamesForeverDB then ns.SetOpt("scale", s) end
	if not win then return end
	local old = win:GetScale()
	local l, t = win:GetLeft(), win:GetTop()
	win:SetScale(s)
	if l and t and old and old > 0 then
		win:ClearAllPoints()
		win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * old / s, t * old / s)
		SavePos()
	end
end

local function Build()
	win = CreateFrame("Frame", "FlyingGamesForeverFrame", UIParent, "BackdropTemplate")
	win:SetSize(AREA_W + 24, AREA_H + 86)
	win:SetFrameStrata("HIGH")
	win:SetClampedToScreen(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win:EnableKeyboard(true)
	win:Hide()
	Box(win, ns.C.bg, ns.C.cyan, 2)
	win:SetScale(ns.Opt("scale"))

	-- Ctrl + mouse wheel: bigger / smaller
	if win.EnableMouseWheel then
		win:EnableMouseWheel(true)
		win:SetScript("OnMouseWheel", function(_, delta)
			if IsControlKeyDown and IsControlKeyDown() then ns.ApplyScale((win:GetScale() or 1) + delta * 0.1) end
		end)
	end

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
	-- clicks reach the game as "CLICK"; the right button as "RCLICK", or as a
	-- plain "CLICK" for games that don't use it
	local rightAsLeft
	area:SetScript("OnMouseDown", function(_, button)
		if not current or ask:IsShown() then return end
		if button == "RightButton" then
			rightAsLeft = not current.KeyDown("RCLICK")
			if rightAsLeft then current.KeyDown("CLICK") end
		else
			current.KeyDown("CLICK")
		end
	end)
	area:SetScript("OnMouseUp", function(_, button)
		if not current or not current.KeyUp then return end
		if button == "RightButton" and not rightAsLeft then current.KeyUp("RCLICK") else current.KeyUp("CLICK") end
	end)

	-- footer (only while playing)
	footer = CreateFrame("Frame", nil, win)
	footer:SetPoint("BOTTOMLEFT", 12, 8)
	footer:SetPoint("BOTTOMRIGHT", -24, 8)
	footer:SetHeight(34)
	footer:Hide()
	local back = ns.Button(footer, L["Menu"], 64, 20, function() ns.ShowMenu() end)
	back:SetPoint("LEFT")
	helpText = ns.Text(footer, 10, ns.C.dim)
	helpText:SetPoint("LEFT", back, "RIGHT", 10, 0)
	helpText:SetPoint("RIGHT")
	helpText:SetJustifyH("LEFT")
	helpText:SetHeight(34)
	helpText:SetSpacing(2)

	-- size grip in the bottom-right corner: drag to scale the window
	local grip = CreateFrame("Button", nil, win)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -3, 3)
	grip:SetFrameLevel(win:GetFrameLevel() + 20)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	local drag
	grip:SetScript("OnMouseDown", function()
		local cx, cy = GetCursorPosition()
		local u = UIParent:GetEffectiveScale()
		drag = { x = cx / u, y = cy / u, s = win:GetScale() or 1 }
	end)
	grip:SetScript("OnMouseUp", function() drag = nil end)
	grip:SetScript("OnHide", function() drag = nil end)
	grip:SetScript("OnUpdate", function()
		if not drag then return end
		local cx, cy = GetCursorPosition()
		local u = UIParent:GetEffectiveScale()
		local w, h = win:GetWidth(), win:GetHeight()
		-- how far the corner was pulled, right and down, in window units
		local grow = ((cx / u - drag.x) / w + (drag.y - cy / u) / h) / 2
		ns.ApplyScale(drag.s * (1 + grow))
	end)

	-- "restart?" box over the game; the game waits while it's shown
	ask = CreateFrame("Frame", nil, win, "BackdropTemplate")
	ask:SetSize(250, 96)
	ask:SetPoint("CENTER", area, "CENTER")
	ask:SetFrameLevel(win:GetFrameLevel() + 200)
	ask:EnableMouse(true)
	Box(ask, ns.C.bg, ns.C.amber, 2)
	ask:Hide()
	local askText = ns.Text(ask, 14, ns.C.amber)
	askText:SetPoint("TOP", 0, -14)
	askText:SetText(L["Restart the game?"])
	local yes = ns.Button(ask, L["Yes"], 80, 22, DoRestart, ns.C.cyan)
	yes:SetPoint("TOPRIGHT", ask, "TOP", -6, -40)
	local no = ns.Button(ask, L["No"], 80, 22, HideAsk, ns.C.pink)
	no:SetPoint("TOPLEFT", ask, "TOP", 6, -40)
	local askHint = ns.Text(ask, 10, ns.C.dim)
	askHint:SetPoint("BOTTOM", 0, 10)
	askHint:SetText(L["Enter: yes   Esc: no"])

	-- menu: a grid of games, the hovered one described underneath
	menu = CreateFrame("Frame", nil, area)
	menu:SetAllPoints()
	questionText = ns.Text(menu, 16, ns.C.amber)
	questionText:SetPoint("TOP", 0, -10)
	subText = ns.Text(menu, 11, ns.C.dim)
	subText:SetPoint("TOP", questionText, "BOTTOM", 0, -8)

	local colors = { ns.C.cyan, ns.C.amber, ns.C.pink }
	local NCOL, BW, BH, GAPX, GAPY, TOPY = 3, 118, 32, 7, 8, -62
	local rows = math.ceil(#ns.gameOrder / NCOL)
	-- more than six rows: slimmer buttons so the menu still fits
	if rows > 6 then BH, GAPY = 28, 6 end
	for i, id in ipairs(ns.gameOrder) do
		local g = ns.games[id]
		local col = colors[(i - 1) % #colors + 1]
		local b = ns.Button(menu, L[g.name], BW, BH, function() StartGame(id) end, col)
		local c = (i - 1) % NCOL
		local cx = (c - (NCOL - 1) / 2) * (BW + GAPX)
		local ry = TOPY - math.floor((i - 1) / NCOL) * (BH + GAPY)
		b:SetPoint("TOP", cx, ry)
		b.label:SetFont(FONT, 13, "OUTLINE, MONOCHROME")
		b.onEnter = function() descText:SetText(L[g.desc]) end
		b.onLeave = function() descText:SetText("") end
	end
	local bottom = TOPY - rows * (BH + GAPY)
	descText = ns.Text(menu, 10, ns.C.white)
	descText:SetPoint("TOP", 0, bottom - 4)
	local no = ns.Button(menu, L["Close"], 140, 22, function() ns.CloseWindow() end, ns.C.dim)
	no:SetPoint("TOP", 0, bottom - 22)
	menu.no = no

	-- keys. On the ground every key stays here while a game is open (so you don't
	-- walk off or open the chat); in flight only the keys the game uses.
	win:SetScript("OnKeyDown", function(_, key)
		local handled = false
		if ask:IsShown() then
			handled = true
			if key == "ENTER" or key == "Y" or key == "S" or key == "R" then DoRestart()
			elseif key == "ESCAPE" or key == "N" then HideAsk() end
		elseif key == "R" and current then
			handled = true
			AskRestart()
		elseif key == "ESCAPE" then
			handled = true
			if current then ns.ShowMenu() else ns.CloseWindow() end
		elseif current then
			handled = current.KeyDown(key) and true or false
			if not ns.Flying() then handled = true end
		end
		if CanSetKeys() then win:SetPropagateKeyboardInput(not handled) end
	end)
	win:SetScript("OnKeyUp", function(_, key)
		if current and current.KeyUp then current.KeyUp(key) end
	end)

	win:SetScript("OnUpdate", function(_, elapsed)
		-- safety net in case the landing event is missed
		if openedBy == "flight" then
			landCheck = landCheck + elapsed
			if landCheck > 1 then
				landCheck = 0
				if not ns.Flying() then ns.CloseWindow() return end
			end
		end
		if current and not ask:IsShown() then current.Update(math.min(elapsed, 0.05)) end
	end)
	win:SetScript("OnHide", function()
		if not suspended then StopGame() end
	end)
end

local function MenuTexts()
	if openedBy == "flight" then
		questionText:SetText(L["You're flying! Fancy a game?"])
		subText:SetText(L["Pick one. It closes on its own when you land."])
		menu.no.label:SetText(L["No thanks"])
	else
		questionText:SetText(L["Fancy a game?"])
		subText:SetText(L["Pick one."])
		menu.no.label:SetText(L["Close"])
	end
end

-- source: "flight" (offered on take-off), "button" (minimap / settings) or nil (back to the menu)
function ns.ShowMenu(source)
	if InCombatLockdown and InCombatLockdown() then
		ns.Print(L["Not during combat."])
		return
	end
	if not win then Build() end
	if source then openedBy = source end
	-- coming back after combat: the game on hold is still there
	if suspended and current and source == "button" then
		suspended = false
		landCheck = 0
		win:Show()
		return
	end
	suspended = false
	StopGame()
	footer:Hide()
	MenuTexts()
	menu:Show()
	landCheck = 0
	win:Show()
end

function ns.IsOpen() return win and win:IsShown() end
function ns.OpenedBy() return openedBy end

function ns.CloseWindow()
	suspended = false
	if win then win:Hide() end
	StopGame()
end

-- combat: put the game on hold and hide; the minimap button brings it back
function ns.SuspendForCombat()
	if not (win and win:IsShown()) then return end
	if current then
		if current.Pause then current.Pause() end
		suspended = true
		win:Hide()
		ns.Print(L["Game paused for combat. Open it again from the minimap button."])
	else
		win:Hide()
	end
end
