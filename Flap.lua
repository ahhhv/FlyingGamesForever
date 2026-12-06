-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Flap: keep the gryphon in the air and through the gaps between the towers.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local W, H = 300, 340
local GROUND = 24          -- ground strip height
local BIRD, BIRD_X = 18, 70
local GRAVITY, FLAP_V, MAX_FALL = 1000, -320, 520
local PIPE_W, GAP, SPEED, SPACING = 46, 112, 135, 175
-- difficulty: every LEVEL_EVERY towers the gap narrows and the speed rises, up to a limit;
-- from MOVING_FROM towers on, some towers move up and down
local LEVEL_EVERY, MIN_GAP, GAP_STEP, MAX_SPEED, SPEED_STEP = 5, 84, 5, 205, 9
local MOVING_FROM = 8
local NPIPES = 3

local G = { name = "Flap", desc = "Keep the gryphon flying between the towers.",
	help = "Space, Up or click: flap   P: pause" }

local frame, canvas, bird, pipes, scoreText, msg, msg2, shade, stars
local state, y, vy, score, t, overTime

local function SkyH() return H - GROUND end

local function Level() return math.floor((score or 0) / LEVEL_EVERY) end
local function Gap() return math.max(MIN_GAP, GAP - Level() * GAP_STEP) end
local function Speed() return math.min(MAX_SPEED, SPEED + Level() * SPEED_STEP) end

local function PlacePipe(p, x)
	p.x = x
	p.gap = Gap()
	p.scored = false
	-- a moving tower swings around its centre, kept inside the sky
	local chance = (score or 0) >= MOVING_FROM and math.min(0.65, 0.3 + ((score or 0) - MOVING_FROM) * 0.02) or 0
	if math.random() < chance then
		p.amp = math.random(16, 34)
		p.freq = 1.1 + math.random() * 1.0
		p.phase = math.random() * 6.28
	else
		p.amp = 0
	end
	local margin = 40 + p.amp
	p.base = math.random(margin, SkyH() - p.gap - margin)
	p.gapY = p.base
end

local function DrawPipe(p)
	p.top:SetPoint("TOPLEFT", canvas, "TOPLEFT", p.x, 0)
	p.top:SetSize(PIPE_W, math.max(1, p.gapY))
	p.topLip:SetPoint("TOPLEFT", canvas, "TOPLEFT", p.x - 4, -(p.gapY - 12))
	local bh = SkyH() - (p.gapY + p.gap)
	p.bot:SetPoint("TOPLEFT", canvas, "TOPLEFT", p.x, -(p.gapY + p.gap))
	p.bot:SetSize(PIPE_W, math.max(1, bh))
	p.botLip:SetPoint("TOPLEFT", canvas, "TOPLEFT", p.x - 4, -(p.gapY + p.gap))
end

local function DrawBird()
	bird:SetPoint("TOPLEFT", canvas, "TOPLEFT", BIRD_X, -y)
	-- tilt the wing with the speed: up when rising, down when falling
	bird.wing:SetPoint("TOPLEFT", bird, "TOPLEFT", 2, vy < 0 and -4 or -10)
end

local function Reset()
	y, vy, score, t = SkyH() / 2 - BIRD / 2, 0, 0, 0
	for i, p in ipairs(pipes) do PlacePipe(p, W + 60 + (i - 1) * SPACING) DrawPipe(p) end
	scoreText:SetText("0")
	DrawBird()
end

local function Message()
	shade:SetShown(state ~= "play")
	if state == "ready" then msg:SetText(L["Flap"]) msg2:SetText(L["Space or click to flap"])
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "over" then msg:SetText(L["Game over"]) msg2:SetText(L["Space to play again"])
	end
	msg:SetShown(state ~= "play")
	msg2:SetShown(state ~= "play")
end

local function Die()
	state = "over"
	overTime = 0
	Message()
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	border:SetSize(W + 6, H + 6)
	border:SetPoint("CENTER")
	ns.Box(border, { 0.04, 0.05, 0.14 }, ns.C.amber, 2)

	canvas = CreateFrame("Frame", nil, border)
	canvas:SetSize(W, H)
	canvas:SetPoint("CENTER")
	if canvas.SetClipsChildren then canvas:SetClipsChildren(true) end

	-- a few stars
	stars = {}
	for i = 1, 22 do
		local s = ns.Rect(canvas, { 0.6, 0.6, 0.8, 0.5 }, "BACKGROUND", 1)
		s:SetSize(2, 2)
		s:SetPoint("TOPLEFT", math.random(0, W - 2), -math.random(0, SkyH() - 60))
		stars[i] = s
	end

	pipes = {}
	for i = 1, NPIPES do
		local p = {}
		p.top = ns.Rect(canvas, { 0.25, 0.75, 0.30 }, "ARTWORK")
		p.bot = ns.Rect(canvas, { 0.25, 0.75, 0.30 }, "ARTWORK")
		p.topLip = ns.Rect(canvas, { 0.15, 0.55, 0.20 }, "ARTWORK", 1)
		p.topLip:SetSize(PIPE_W + 8, 12)
		p.botLip = ns.Rect(canvas, { 0.15, 0.55, 0.20 }, "ARTWORK", 1)
		p.botLip:SetSize(PIPE_W + 8, 12)
		pipes[i] = p
	end

	local ground = ns.Rect(canvas, { 0.35, 0.22, 0.12 }, "ARTWORK", 2)
	ground:SetPoint("BOTTOMLEFT") ground:SetPoint("BOTTOMRIGHT") ground:SetHeight(GROUND)
	local grass = ns.Rect(canvas, { 0.45, 0.80, 0.30 }, "ARTWORK", 3)
	grass:SetPoint("BOTTOMLEFT", 0, GROUND - 4) grass:SetPoint("BOTTOMRIGHT", 0, GROUND - 4) grass:SetHeight(4)

	-- the gryphon, in pixels: body, wing, head, eye, beak
	bird = CreateFrame("Frame", nil, canvas)
	bird:SetSize(BIRD, BIRD)
	bird:SetFrameLevel(canvas:GetFrameLevel() + 5)
	local body = ns.Rect(bird, { 1.0, 0.80, 0.25 }, "ARTWORK")
	body:SetAllPoints()
	bird.wing = ns.Rect(bird, { 0.85, 0.55, 0.15 }, "ARTWORK", 1)
	bird.wing:SetSize(9, 6)
	local head = ns.Rect(bird, { 1, 1, 1 }, "ARTWORK", 1)
	head:SetSize(8, 8) head:SetPoint("TOPRIGHT", 0, 0)
	local eye = ns.Rect(bird, { 0, 0, 0 }, "ARTWORK", 2)
	eye:SetSize(3, 3) eye:SetPoint("TOPRIGHT", -2, -2)
	local beak = ns.Rect(bird, { 1, 0.45, 0.10 }, "ARTWORK", 2)
	beak:SetSize(6, 4) beak:SetPoint("TOPLEFT", bird, "TOPRIGHT", -1, -8)

	local over = CreateFrame("Frame", nil, canvas)
	over:SetAllPoints()
	over:SetFrameLevel(canvas:GetFrameLevel() + 10)
	shade = ns.Rect(over, { 0, 0, 0, 0.55 }, "BACKGROUND")
	shade:SetPoint("LEFT") shade:SetPoint("RIGHT") shade:SetHeight(70)
	msg = ns.Text(over, 16, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -14)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -10)
	scoreText = ns.Text(over, 28, ns.C.white)
	scoreText:SetPoint("TOP", 0, -14)
	return frame
end

function G.Start()
	state = "ready"
	Reset()
	Message()
end

function G.Pause()
	if state == "play" then state = "pause" Message() end
end

function G.Stop()
	state = "ready"
end

function G.Update(dt)
	t = t + dt
	if state == "ready" then
		-- hover gently
		y = SkyH() / 2 - BIRD / 2 + math.sin(t * 4) * 6
		vy = math.cos(t * 4) * -1
		DrawBird()
		return
	end
	if state == "pause" then return end
	if state == "over" then
		overTime = overTime + dt
		-- let it fall to the ground
		if y < SkyH() - BIRD then
			vy = math.min(vy + GRAVITY * dt, MAX_FALL)
			y = math.min(y + vy * dt, SkyH() - BIRD)
			DrawBird()
		end
		return
	end

	vy = math.min(vy + GRAVITY * dt, MAX_FALL)
	y = y + vy * dt
	if y < 0 then y, vy = 0, 0 end
	if y >= SkyH() - BIRD then
		y = SkyH() - BIRD
		DrawBird()
		Die()
		return
	end

	local rightmost = -math.huge
	for _, p in ipairs(pipes) do rightmost = math.max(rightmost, p.x) end
	for _, p in ipairs(pipes) do
		p.x = p.x - Speed() * dt
		if p.amp > 0 then p.gapY = p.base + math.sin(t * p.freq + p.phase) * p.amp end
		if p.x < -PIPE_W - 8 then
			PlacePipe(p, rightmost + SPACING)
			rightmost = p.x
		end
		-- collision (a little forgiving)
		local m = 2
		if BIRD_X + BIRD - m > p.x and BIRD_X + m < p.x + PIPE_W then
			if y + m < p.gapY or y + BIRD - m > p.gapY + p.gap then
				DrawPipe(p)
				DrawBird()
				Die()
				return
			end
		end
		if not p.scored and p.x + PIPE_W < BIRD_X then
			p.scored = true
			score = score + 1
			scoreText:SetText(score)
		end
		DrawPipe(p)
	end
	DrawBird()
end

local function Flap()
	vy = FLAP_V
end

function G.KeyDown(key)
	local flap = key == "SPACE" or key == "UP" or key == "W" or key == "CLICK"
	if state == "ready" and flap then
		state = "play" Message() Flap() return true
	elseif state == "play" then
		if flap then Flap() return true end
		if key == "P" then state = "pause" Message() return true end
	elseif state == "pause" then
		if key == "P" or flap then state = "play" Message() return true end
	elseif state == "over" then
		if flap and overTime > 0.5 then
			Reset() state = "play" Message() Flap()
		end
		if flap then return true end
	end
	return key == "P"
end

function G.KeyUp() end

ns.RegisterGame("flap", G)
