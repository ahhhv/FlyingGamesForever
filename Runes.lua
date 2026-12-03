-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Runes: watch the four elemental runes light up and repeat the sequence.
-- One more rune every round, and faster as you go.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local PAD = 92
local CXp, CYp = ns.AREA_W / 2, -172   -- centre of the diamond
local GAP = 104                          -- distance from the centre to each rune

local G = { name = "Runes", desc = "Repeat the sequence of elemental runes.",
	help = "Arrows, WASD or click the runes   P: pause" }

-- position, key, colour, sound
local RUNES = {
	{ id = "air", name = "Air", key = "UP", dx = 0, dy = 1, color = { 0.80, 0.95, 1.00 }, sound = "RuneAir" },
	{ id = "earth", name = "Earth", key = "LEFT", dx = -1, dy = 0, color = { 0.80, 0.58, 0.25 }, sound = "RuneEarth" },
	{ id = "fire", name = "Fire", key = "RIGHT", dx = 1, dy = 0, color = { 1.00, 0.38, 0.15 }, sound = "RuneFire" },
	{ id = "water", name = "Water", key = "DOWN", dx = 0, dy = -1, color = { 0.25, 0.55, 1.00 }, sound = "RuneWater" },
}

local frame, pads, centre, roundText, stateText, msg, msg2, shade
local state, seq, pos, timer, lit, litT, round

local function OnTime() return math.max(0.24, 0.55 - (round - 1) * 0.025) end

local function Light(i, t)
	lit, litT = i, t
	ns.Sound(RUNES[i].sound)
end

local function Message()
	local show = state == "ready" or state == "over" or state == "pause"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then msg:SetText(L["Runes"]) msg2:SetText(L["Space or click to start"])
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText(L["Space to go on"])
	elseif state == "over" then
		msg:SetText(string.format(L["You reached round %d"], round))
		msg2:SetText(L["Space or click to play again"])
	end
end

local function StartShow()
	state, pos, timer = "show", 0, 0.6
	lit = nil
end

local function NextRound()
	round = #seq + 1
	seq[#seq + 1] = math.random(#RUNES)
	StartShow()
end

local function NewGame()
	seq, round = {}, 0
	NextRound()
	Message()
end

local function Press(i)
	if state ~= "input" then return end
	Light(i, 0.25)
	pos = pos + 1
	if seq[pos] ~= i then
		state, lit = "over", nil
		ns.Sound("RuneWrong")
		Message()
		return
	end
	if pos == #seq then
		state, timer = "good", 0.9
		C_Timer.After(0.3, function() if state == "good" then ns.Sound("RuneRound") end end)
	end
end

local function Render(t)
	for i, p in ipairs(pads) do
		local c = RUNES[i].color
		local on = lit == i or (state == "over" and math.floor(t * 4) % 2 == 0 and seq[pos] == i)
		local k = on and 1 or 0.28
		p.bg:SetColorTexture(c[1] * k * 0.6, c[2] * k * 0.6, c[3] * k * 0.6, 1)
		for _, g in ipairs(p.glyph) do g:SetVertexColor(c[1] * (on and 1 or 0.55), c[2] * (on and 1 or 0.55), c[3] * (on and 1 or 0.55), 1) end
		p.glow:SetShown(on)
	end
	roundText:SetText(round > 0 and string.format(L["Round %d"], round) or "")
	if state == "show" then stateText:SetText(L["Watch..."])
	elseif state == "input" then stateText:SetText(L["Your turn"])
	elseif state == "good" then stateText:SetText(L["Well done!"])
	else stateText:SetText("") end
end

-- a rune's symbol, in pixels
local function Glyph(p, id, c)
	local list = {}
	local function R(w, h, x, y)
		local t = p:CreateTexture(nil, "ARTWORK", nil, 2)
		t:SetTexture("Interface\\Buttons\\WHITE8x8")
		t:SetSize(w, h)
		t:SetPoint("CENTER", x, y)
		list[#list + 1] = t
	end
	if id == "air" then          -- three gusts
		R(40, 5, -2, 12) R(28, 5, 6, 0) R(40, 5, -2, -12)
		R(5, 5, 20, 17) R(5, 5, 22, -7)
	elseif id == "fire" then     -- a flame
		R(30, 8, 0, -14) R(24, 8, 0, -6) R(16, 8, 2, 2) R(10, 8, -2, 10) R(4, 6, 1, 17)
	elseif id == "water" then    -- a drop
		R(4, 6, 0, 18) R(10, 6, 0, 12) R(16, 6, 0, 6) R(22, 8, 0, -1) R(24, 8, 0, -9) R(16, 5, 0, -15)
	else                         -- earth: a stone with a crack
		R(36, 30, 0, -2) R(28, 4, 0, 15)
		local crack = p:CreateTexture(nil, "ARTWORK", nil, 3)
		crack:SetColorTexture(0.1, 0.07, 0.03, 1)
		crack:SetSize(3, 18) crack:SetPoint("CENTER", -4, -2)
	end
	return list
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	pads = {}
	for i, r in ipairs(RUNES) do
		local b = CreateFrame("Button", nil, frame, "BackdropTemplate")
		b:SetSize(PAD, PAD)
		b:SetPoint("CENTER", frame, "TOPLEFT", CXp + r.dx * GAP, CYp + r.dy * GAP)
		ns.Box(b, ns.C.bg, r.color, 2)
		b.bg = ns.Rect(b, ns.C.white, "BACKGROUND", 1)
		b.bg:SetPoint("TOPLEFT", 2, -2) b.bg:SetPoint("BOTTOMRIGHT", -2, 2)
		b.glow = ns.Rect(b, { r.color[1], r.color[2], r.color[3], 0.25 }, "ARTWORK", 1)
		b.glow:SetPoint("TOPLEFT", -6, 6) b.glow:SetPoint("BOTTOMRIGHT", 6, -6)
		b.glyph = Glyph(b, r.id, r.color)
		local label = ns.Text(b, 9, ns.C.dim)
		label:SetPoint("BOTTOM", 0, 5)
		label:SetText(L[r.name])
		b:SetScript("OnMouseDown", function()
			if state == "ready" or state == "over" then NewGame() else Press(i) end
		end)
		pads[i] = b
	end

	centre = CreateFrame("Frame", nil, frame)
	centre:SetSize(96, 60)
	centre:SetPoint("CENTER", frame, "TOPLEFT", CXp, CYp)
	roundText = ns.Text(centre, 14, ns.C.amber)
	roundText:SetPoint("TOP", 0, -8)
	stateText = ns.Text(centre, 10, ns.C.white)
	stateText:SetPoint("TOP", roundText, "BOTTOM", 0, -6)

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 10)
	shade = ns.Rect(over, { 0, 0, 0, 0.75 }, "BACKGROUND")
	shade:SetPoint("LEFT", 0, 8) shade:SetPoint("RIGHT", 0, 8) shade:SetHeight(64)
	msg = ns.Text(over, 16, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -12)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

local clock = 0

function G.Start()
	seq, round, pos, lit = {}, 0, 0, nil
	state = "ready"
	Render(0)
	Message()
end

function G.Pause()
	if state == "show" or state == "input" or state == "good" then
		state, lit = "pause", nil
		Message()
	end
end

function G.Stop()
	state, lit = "ready", nil
end

function G.Update(dt)
	clock = clock + dt
	if litT and litT > 0 then
		litT = litT - dt
		if litT <= 0 then lit = nil end
	end
	if state == "show" then
		timer = timer - dt
		if timer <= 0 then
			if lit then
				-- gap between runes
				lit, timer = nil, OnTime() * 0.4
			else
				pos = pos + 1
				if pos > #seq then
					state, pos = "input", 0
				else
					Light(seq[pos], OnTime())
					timer = OnTime()
				end
			end
		end
	elseif state == "good" then
		timer = timer - dt
		if timer <= 0 then NextRound() end
	end
	Render(clock)
end

function G.KeyDown(key)
	local alias = { W = "UP", A = "LEFT", D = "RIGHT", S = "DOWN" }
	key = alias[key] or key
	for i, r in ipairs(RUNES) do
		if key == r.key then Press(i) return true end
	end
	if key == "SPACE" or key == "ENTER" or key == "CLICK" then
		if state == "ready" or state == "over" then NewGame() Message()
		elseif state == "pause" then StartShow() Message() end
		return key ~= "CLICK"
	end
	if key == "P" then
		if state == "pause" then StartShow() Message() else G.Pause() end
		return true
	end
	return false
end

function G.KeyUp() end

ns.RegisterGame("runes", G)
