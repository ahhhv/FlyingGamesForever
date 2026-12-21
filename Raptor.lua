-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Raptor: an endless runner in pixel art, in the style of the little dinosaur
-- game browsers show when there's no connection, through the Barrens at sunset.
-- Run as a raptor, a kodo or a murloc (they only look different). Jump the cacti
-- and rocks, duck or drop with Down, pick up coins. It keeps getting faster; the
-- best score is saved.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local TEX = "Interface\\AddOns\\FlyingGamesForever\\Media\\Raptor\\Sprites"
local SKY = "Interface\\AddOns\\FlyingGamesForever\\Media\\Raptor\\Sky"
local W, H = ns.AREA_W, ns.AREA_H
local PX = 3                         -- screen pixels per art pixel
local GROUND = 280                   -- y of the ground line, from the top
local RX = 34                        -- raptor's left edge

local SPEED0, SPEED_UP, SPEED_MAX = 250, 3, 450   -- pixels per second
local FLYERS_FROM = 310                          -- bats start once you're this fast
local CALM_EVERY = { 6, 8 }                      -- obstacles between calm stretches
local GRAVITY, JUMP_V, DROP_V = 2600, 760, -900   -- every jump is the same height
local POINTS_PER_PX = 0.05
local COIN_POINTS = 10

-- sprites in Sprites.tga (256x64): x, y, w, h in art pixels; one row per runner
local SPR = {
	cactusS = { 0, 48, 6, 10 }, cactusL = { 7, 48, 8, 14 }, rockS = { 16, 48, 9, 4 }, rockL = { 26, 48, 13, 6 },
	coin = { 40, 48, 7, 7 }, cloud = { 48, 48, 16, 5 }, restart = { 65, 48, 9, 8 },
	bat1 = { 75, 48, 12, 6 }, bat2 = { 88, 48, 12, 6 },
}
local RUNNERS = { "raptor", "kodo", "murloc" }
local RUNNER_NAMES = { raptor = "Raptor", kodo = "Kodo", murloc = "Murloc" }
for row, who in ipairs(RUNNERS) do
	local y = (row - 1) * 16
	SPR[who .. "_stand"] = { 0, y, 24, 16 }
	SPR[who .. "_run1"] = { 25, y, 24, 16 }
	SPR[who .. "_run2"] = { 50, y, 24, 16 }
	SPR[who .. "_dead"] = { 75, y, 24, 16 }
	SPR[who .. "_duck1"] = { 100, y, 31, 10 }
	SPR[who .. "_duck2"] = { 132, y, 31, 10 }
end
-- the raptor's hit boxes, in art pixels from its top-left: x1, y1, x2, y2
local BOX_RUN = { { 14, 0, 23, 4 }, { 8, 4, 19, 11 }, { 7, 11, 15, 16 } }
local BOX_DUCK = { { 22, 0, 31, 4 }, { 6, 2, 24, 7 }, { 7, 6, 17, 10 } }

local SAND = { 0.85, 0.66, 0.42 }
local SAND_EDGE = { 0.62, 0.40, 0.22 }
local PEBBLE = { 0.66, 0.47, 0.28 }

local G = { name = "Raptor", desc = "Jump the cacti and rocks for as long as you can.",
	help = "Space or Up: jump   Down: duck / drop   1/2/3: runner" }

local calmIn
local frame, raptor, hud, coinText, coinIcon, over1, overIcon, startText, pool, pickBtns
local obstacles, coinsL, pebbles, clouds
local y, vy, ducking, speed, dist, nextGap, score, coins, state, animT, frameNo, flashT, lastHundred, newBest

local function DB()
	FlyingGamesForeverDB.raptor = FlyingGamesForeverDB.raptor or { best = 0 }
	FlyingGamesForeverDB.raptor.runner = FlyingGamesForeverDB.raptor.runner or "raptor"
	return FlyingGamesForeverDB.raptor
end

local function SetSprite(t, name)
	local s = SPR[name]
	t:SetTexCoord(s[1] / 256, (s[1] + s[3]) / 256, s[2] / 64, (s[2] + s[4]) / 64)
	t:SetSize(s[3] * PX, s[4] * PX)
end

local function NewTex(layer)
	local t = table.remove(pool)
	if not t then
		t = frame:CreateTexture(nil, layer or "ARTWORK")
		t:SetTexture(TEX, nil, nil, "NEAREST")
	end
	t:Show()
	return t
end

local function Free(t) t:Hide() pool[#pool + 1] = t end

-- place a texture: x from the left, up from the ground line (its bottom edge)
local function Place(t, x, up)
	t:ClearAllPoints()
	t:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", math.floor(x + 0.5), -GROUND + math.floor(up + 0.5))
end

--------------------------------------------------------------------------------
-- spawning
--------------------------------------------------------------------------------

local function AddCoin(x, up)
	local t = NewTex()
	SetSprite(t, "coin")
	coinsL[#coinsL + 1] = { x = x, up = up, w = 7 * PX, h = 7 * PX, tex = t }
end

local function AddBat()
	-- a bat: low (jump it), at head height (duck under it) or high (just keep running)
	local lifts = { 6, 36, 72 }
	local lift = lifts[math.random(3)]
	local t = NewTex()
	SetSprite(t, "bat1")
	local o = { x = W + 10, w = 12 * PX, h = 6 * PX, lift = lift, bat = true, parts = { { tex = t, dx = 0 } }, inset = 3 }
	obstacles[#obstacles + 1] = o
end

local function AddObstacle()
	if speed >= FLYERS_FROM and math.random() < 0.25 then AddBat() return end
	local roll = math.random()
	local kind, n
	if roll < 0.45 then
		kind = "cactusS"
		n = speed > 380 and math.random(3) or math.random(2)
	elseif roll < 0.75 then
		kind = "cactusL"
		n = speed > 460 and math.random(2) or 1
	elseif roll < 0.88 then
		kind, n = "rockS", math.random(2)
	else
		kind, n = "rockL", 1
	end
	local s = SPR[kind]
	local w, h = s[3] * PX, s[4] * PX
	local x = W + 10
	local o = { x = x, w = w * n + (n - 1) * PX, h = h, parts = {} }
	for i = 1, n do
		local t = NewTex()
		SetSprite(t, kind)
		o.parts[i] = { tex = t, dx = (i - 1) * (w + PX) }
	end
	-- cacti hit a little inside their outline; rocks are solid
	o.inset = (kind == "cactusS" or kind == "cactusL") and 4 or 2
	obstacles[#obstacles + 1] = o
	-- coins: an arc over it, or a line on the ground after it
	local r = math.random()
	if r < 0.35 then
		local cx = x + o.w / 2 - 9
		for k = -2, 2 do AddCoin(cx + k * 26, h + 34 - math.abs(k) * 14) end
	elseif r < 0.6 then
		local gap = nextGap
		for k = 0, 3 do AddCoin(x + o.w + gap * 0.3 + k * 26, 6) end
	end
end

--------------------------------------------------------------------------------
-- drawing
--------------------------------------------------------------------------------

local function PaintRaptor()
	local name
	if state == "over" then name = "dead"
	elseif state == "ready" then name = "stand"
	elseif y > 0 then name = "stand"
	elseif ducking then name = frameNo == 0 and "duck1" or "duck2"
	else name = frameNo == 0 and "run1" or "run2" end
	SetSprite(raptor, DB().runner .. "_" .. name)
	Place(raptor, RX, y)
end

local function Digits(n) return string.format("%05d", math.min(99999, math.floor(n))) end

local function PaintHud()
	local shown = (flashT > 0 and math.floor(flashT * 8) % 2 == 0) and "" or Digits(score)
	hud:SetText(string.format("HI %s  %s", Digits(DB().best), shown))
	coinText:SetText("x " .. coins)
end

local function Message()
	over1:SetShown(state == "over")
	overIcon:SetShown(state == "over")
	startText:SetShown(state == "ready")
	local db = DB()
	for i, b in ipairs(pickBtns) do
		b:SetShown(state ~= "run")
		local on = RUNNERS[i] == db.runner
		b.label:SetTextColor(on and 1 or 0.6, on and 0.75 or 0.6, on and 0.2 or 0.7)
	end
	if newBest and state == "over" then over1:SetText(L["New record!"]) else over1:SetText(L["Game over!"]) end
end

--------------------------------------------------------------------------------
-- game
--------------------------------------------------------------------------------

local function Clear()
	for _, o in ipairs(obstacles) do for _, p in ipairs(o.parts) do Free(p.tex) end end
	for _, c in ipairs(coinsL) do Free(c.tex) end
	obstacles, coinsL = {}, {}
end

local function Reset()
	Clear()
	y, vy, ducking = 0, 0, false
	speed, dist, score, coins = SPEED0, 0, 0, 0
	nextGap = 160
	animT, frameNo, flashT, lastHundred, newBest = 0, 0, 0, 0, false
end

local function Run()
	Reset()
	state = "run"
	Message()
	PaintRaptor()
	PaintHud()
end

local function Crash()
	state = "over"
	ns.Sound("Boom")
	local db = DB()
	if math.floor(score) > db.best then db.best = math.floor(score) newBest = true end
	Message()
	PaintRaptor()
	PaintHud()
end

local function Hits(a1, a2, b1, b2) return a1 < b2 and b1 < a2 end

local function Collides(o)
	local boxes = ducking and y <= 0 and BOX_DUCK or BOX_RUN
	local artH = ducking and y <= 0 and 10 or 16
	local lift = o.lift or 0
	local ol, or_, ob, ot = o.x + o.inset, o.x + o.w - o.inset, lift + (o.bat and o.inset or 0), lift + o.h - o.inset
	for _, b in ipairs(boxes) do
		local l, r = RX + b[1] * PX, RX + b[3] * PX
		local top, bottom = y + (artH - b[2]) * PX, y + (artH - b[4]) * PX
		if Hits(l, r, ol, or_) and Hits(bottom, top, ob, ot) then return true end
	end
	return false
end

local function Jump()
	if state ~= "run" or y > 0 then return end
	vy = JUMP_V
	y = 0.01
	ducking = false
end

local function Step(dt)
	speed = math.min(SPEED_MAX, speed + SPEED_UP * dt)
	local dx = speed * dt
	dist = dist + dx
	score = score + dx * POINTS_PER_PX
	if math.floor(score / 100) > lastHundred then
		lastHundred = math.floor(score / 100)
		flashT = 1
		ns.Sound("PowerUp")
	end
	flashT = math.max(0, flashT - dt)

	-- the raptor
	if y > 0 or vy > 0 then
		vy = vy - GRAVITY * dt
		y = y + vy * dt
		if y <= 0 then y, vy = 0, 0 end
	end
	animT = animT + dt * speed / 280
	if animT > 0.1 then animT = 0 frameNo = 1 - frameNo end

	-- obstacles and coins move left
	for i = #obstacles, 1, -1 do
		local o = obstacles[i]
		o.x = o.x - dx - (o.bat and 40 * dt or 0)     -- bats fly towards you
		if Collides(o) then Crash() return end
		if o.x + o.w < -10 then
			for _, p in ipairs(o.parts) do Free(p.tex) end
			table.remove(obstacles, i)
		end
	end
	local rl, rr, rb, rt = RX + 8 * PX, RX + 23 * PX, y, y + (ducking and 10 or 16) * PX
	for i = #coinsL, 1, -1 do
		local c = coinsL[i]
		c.x = c.x - dx
		if Hits(rl, rr, c.x, c.x + c.w) and Hits(rb, rt, c.up, c.up + c.h) then
			coins = coins + 1
			score = score + COIN_POINTS
			ns.Sound("Pop")
			Free(c.tex)
			table.remove(coinsL, i)
		elseif c.x + c.w < -10 then
			Free(c.tex)
			table.remove(coinsL, i)
		end
	end
	local last = obstacles[#obstacles]
	if not last or last.x + last.w < W - nextGap then
		-- enough room to land and jump again, and every few obstacles a calm stretch
		nextGap = speed * (0.8 + math.random() * 0.8) + 40
		calmIn = (calmIn or CALM_EVERY[1]) - 1
		if calmIn <= 0 then
			calmIn = math.random(CALM_EVERY[1], CALM_EVERY[2])
			nextGap = nextGap * 2.2
		end
		AddObstacle()
	end

	-- scenery
	for _, p in ipairs(pebbles) do
		p.x = p.x - dx
		if p.x < -8 then p.x = p.x + W + 16 end
	end
	for _, c in ipairs(clouds) do
		c.x = c.x - dt * speed * 0.1
		if c.x < -50 then c.x = W + math.random(0, 80) c.up = math.random(110, 210) end
	end
end

local function Paint()
	local flap = math.floor(dist / 40) % 2 == 0
	for _, o in ipairs(obstacles) do
		for _, p in ipairs(o.parts) do
			if o.bat then SetSprite(p.tex, flap and "bat1" or "bat2") end
			Place(p.tex, o.x + p.dx, o.lift or 0)
		end
	end
	for _, c in ipairs(coinsL) do Place(c.tex, c.x, c.up) end
	for _, p in ipairs(pebbles) do Place(p.tex, p.x, -p.down) end
	for _, c in ipairs(clouds) do Place(c.tex, c.x, c.up) end
	PaintRaptor()
	PaintHud()
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()
	if frame.SetClipsChildren then frame:SetClipsChildren(true) end
	pool, obstacles, coinsL = {}, {}, {}

	-- the Barrens at sunset above the ground, sand below
	local sky = frame:CreateTexture(nil, "BACKGROUND")
	sky:SetTexture(SKY, nil, nil, "NEAREST")
	sky:SetTexCoord(0, 190 / 256, 0, 140 / 256)
	sky:SetPoint("TOPLEFT", 0, 0)
	sky:SetSize(W, GROUND)
	-- a light haze low over the horizon, so cacti, rocks and bats stand out
	local haze = ns.Rect(frame, { 0.97, 0.86, 0.66, 0.55 }, "BACKGROUND", 1)
	haze:SetPoint("TOPLEFT", 0, -(GROUND - 95)) haze:SetSize(W, 95)
	local sand = ns.Rect(frame, SAND, "BACKGROUND", 1)
	sand:SetPoint("TOPLEFT", 0, -GROUND) sand:SetSize(W, H - GROUND)
	local line = ns.Rect(frame, SAND_EDGE, "BORDER")
	line:SetPoint("TOPLEFT", 0, -GROUND) line:SetSize(W, 3)

	pebbles = {}
	for i = 1, 14 do
		local t = ns.Rect(frame, PEBBLE, "BORDER")
		t:SetSize(math.random(1, 3) * PX, PX)
		pebbles[i] = { tex = t, x = math.random(0, W), down = math.random(3, 8) * 2 + 2 }
	end
	clouds = {}
	for i = 1, 3 do
		local t = frame:CreateTexture(nil, "BORDER")
		t:SetTexture(TEX, nil, nil, "NEAREST")
		SetSprite(t, "cloud")
		clouds[i] = { tex = t, x = i * 130 - 40, up = math.random(110, 210) }
	end

	raptor = frame:CreateTexture(nil, "OVERLAY")
	raptor:SetTexture(TEX, nil, nil, "NEAREST")

	hud = ns.Text(frame, 14, ns.C.white)
	hud:SetPoint("TOPRIGHT", -10, -10)
	coinIcon = frame:CreateTexture(nil, "OVERLAY")
	coinIcon:SetTexture(TEX, nil, nil, "NEAREST")
	SetSprite(coinIcon, "coin")
	coinIcon:SetSize(12, 12)
	coinIcon:SetPoint("TOPLEFT", 10, -11)
	coinText = ns.Text(frame, 12, ns.C.amber)
	coinText:SetPoint("LEFT", coinIcon, "RIGHT", 4, 0)

	over1 = ns.Text(frame, 16, ns.C.white)
	over1:SetPoint("CENTER", frame, "TOPLEFT", W / 2, -100)
	overIcon = frame:CreateTexture(nil, "OVERLAY")
	overIcon:SetTexture(TEX, nil, nil, "NEAREST")
	SetSprite(overIcon, "restart")
	overIcon:SetPoint("TOP", over1, "BOTTOM", 0, -14)
	startText = ns.Text(frame, 12, ns.C.white)
	startText:SetPoint("CENTER", frame, "TOPLEFT", W / 2, -120)
	startText:SetText(L["Press Space to run"])

	-- who runs: buttons on the start and game-over screens (also 1/2/3)
	pickBtns = {}
	for i, who in ipairs(RUNNERS) do
		local b = ns.Button(frame, L[RUNNER_NAMES[who]], 80, 20, function() G.Pick(i) end, ns.C.dim)
		b:SetPoint("TOP", frame, "TOPLEFT", W / 2 + (i - 2) * 90, -GROUND - 30)
		pickBtns[i] = b
	end
	return frame
end

function G.Pick(i)
	if state == "run" or not RUNNERS[i] then return end
	DB().runner = RUNNERS[i]
	Message()
	PaintRaptor()
end

function G.Start()
	Reset()
	state = "ready"
	Message()
	Paint()
end

function G.Stop() state = "ready" end
function G.Restart() Run() end
function G.IsOver() return state ~= "run" end

function G.Update(dt)
	if state == "run" then
		Step(dt)
		Paint()
	end
end

function G.KeyDown(key)
	local jumpKey = key == "SPACE" or key == "UP" or key == "W" or key == "CLICK"
	if state ~= "run" then
		local n = tonumber(key)
		if n and RUNNERS[n] then G.Pick(n) return true end
		if key == "LEFT" or key == "RIGHT" then
			local cur = 1
			for i, who in ipairs(RUNNERS) do if who == DB().runner then cur = i end end
			G.Pick((cur + (key == "LEFT" and -2 or 0)) % #RUNNERS + 1)
			return true
		end
		if jumpKey or key == "ENTER" then Run() return true end
		return key == "DOWN" or key == "S"
	end
	if jumpKey then Jump() return true end
	if key == "DOWN" or key == "S" then
		if y > 0 then vy = math.min(vy, DROP_V) end
		ducking = true
		return true
	end
	return false
end

function G.KeyUp(key)
	if key == "DOWN" or key == "S" then ducking = false end
end

ns.RegisterGame("raptor", G)
