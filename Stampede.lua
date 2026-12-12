-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Stampede: a kodo runs through the Barrens down three lanes. Change lanes,
-- jump the low things, slide under the high ones and keep out of the way of
-- wagons and rock spires. Coins and power-ups along the way; it keeps getting
-- faster. Seen from behind, in an 80s arcade "road into the distance" view:
-- the ground is drawn as thin strips that get narrower towards the horizon,
-- and every object is scaled by how far away it is.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local MEDIA = "Interface\\AddOns\\FlyingGamesForever\\Media\\Stampede\\"
local W, H = ns.AREA_W, ns.AREA_H
local CX = W / 2
local HORIZON = 118          -- screen y of the horizon (from the top)
local CAM = 6                -- how far behind the kodo the "camera" is
local F = 212 * CAM          -- y = HORIZON + F / depth   (depth = z + CAM)
local LANE_PX = 100 * CAM    -- a lane is 100 pixels wide where the kodo is
local ZP = 0                 -- where the kodo runs
local Z_FAR = 45             -- where things appear
local ROAD = 1.55            -- road half-width, in lanes
local STRIP = 3              -- ground strip height, in pixels

local SPEED0, SPEED_UP, SPEED_MAX = 9, 0.14, 24
local GRAVITY, JUMP_V = 11, 4.4       -- about 0.8 s in the air, 0.88 high
local SLIDE_TIME = 0.75
local LANE_SPEED = 10                  -- lanes per second
local POWER_TIME = { magnet = 10, shield = 0, double = 12, boost = 5 }
local POWER_EVERY = 260                -- distance between power-ups (roughly)

-- what things are: texture rect in Things.tga (256x128), size in lanes, how
-- they're beaten ("low": jump, "high": slide, "block": change lane)
local KINDS = {
	log    = { tc = { 0, 64, 0, 32 },   w = 0.9,  h = 0.45, hit = "low" },
	rock   = { tc = { 64, 128, 0, 32 }, w = 0.9,  h = 0.45, hit = "low" },
	gate   = { tc = { 128, 192, 0, 64 }, w = 1.0, h = 1.0,  hit = "high" },
	wagon  = { tc = { 192, 256, 0, 64 }, w = 0.98, h = 0.98, hit = "block" },
	spire  = { tc = { 0, 64, 64, 128 }, w = 0.95, h = 0.95, hit = "block" },
	coin   = { tc = { 64, 96, 64, 96 }, w = 0.26, h = 0.26 },
	magnet = { tc = { 128, 160, 64, 96 }, w = 0.36, h = 0.36, power = true },
	shield = { tc = { 160, 192, 64, 96 }, w = 0.36, h = 0.36, power = true },
	double = { tc = { 192, 224, 64, 96 }, w = 0.36, h = 0.36, power = true },
	boost  = { tc = { 224, 256, 64, 96 }, w = 0.36, h = 0.36, power = true },
}
local LOW, HIGH, BLOCK = { "log", "rock" }, { "gate" }, { "wagon", "spire" }
local POWERS = { "magnet", "shield", "double", "boost" }

local G = { name = "Stampede", desc = "Run with a kodo through the Barrens: dodge, jump and slide.",
	help = "Left/Right: change lane   Up or Space: jump   Down: slide" }

local frame, world, sky, strips, pool, kodo, shadow, hud, hud2, powIcons, msg, msg2, shade, flash
local things, x, lane, hgt, vh, slideT, speed, dist, nextRow, nextPower
local score, coins, state, powers, invul, animT, frameNo, newBest

local function DB()
	FlyingGamesForeverDB.stampede = FlyingGamesForeverDB.stampede or { best = 0, coins = 0 }
	return FlyingGamesForeverDB.stampede
end

local function Rand(list) return list[math.random(#list)] end

--------------------------------------------------------------------------------
-- objects
--------------------------------------------------------------------------------

local function GetTex()
	local t = table.remove(pool)
	if not t then
		t = world:CreateTexture(nil, "ARTWORK")
		t:SetTexture(MEDIA .. "Things", nil, nil, "NEAREST")
	end
	t:Show()
	return t
end

local function Add(kind, ln, z, up)
	local k = KINDS[kind]
	local tex = GetTex()
	tex:SetTexCoord(k.tc[1] / 256, k.tc[2] / 256, k.tc[3] / 128, k.tc[4] / 128)
	tex:SetVertexColor(1, 1, 1, 1)
	things[#things + 1] = { kind = kind, k = k, lane = ln, x = ln, z = z, up = up or 0, tex = tex }
end

local function Remove(i)
	local o = table.remove(things, i)
	o.tex:Hide()
	pool[#pool + 1] = o.tex
end

-- a row of obstacles, plus coins and sometimes a power-up behind it
local function SpawnRow(z)
	local level = math.min(1, dist / 1500)       -- 0 at the start, 1 later on
	local r = math.random()
	local count = (r < 0.55 - 0.35 * level) and 1 or ((r < 0.9 - 0.2 * level) and 2 or 3)
	local lanes = { -1, 0, 1 }
	for i = 3, 2, -1 do local j = math.random(i) lanes[i], lanes[j] = lanes[j], lanes[i] end
	local blocks, kinds = 0, {}
	for i = 1, count do
		local pick = math.random()
		local list
		if pick < 0.4 then list = LOW elseif pick < 0.65 then list = HIGH else list = BLOCK end
		-- never all three lanes closed by blocks
		if list == BLOCK and (blocks == 2 or (count == 3 and blocks == 1 and i == 3)) then list = LOW end
		if list == BLOCK then blocks = blocks + 1 end
		local kind = Rand(list)
		kinds[lanes[i]] = kind
		Add(kind, lanes[i], z)
	end
	-- coins: a line along a free lane, or an arc over a low obstacle
	local free = {}
	for _, l in ipairs({ -1, 0, 1 }) do if not kinds[l] then free[#free + 1] = l end end
	if #free > 0 and math.random() < 0.65 then
		local l = Rand(free)
		for c = 0, 5 do Add("coin", l, z + 1.6 + c * 1.1, 0.25) end
	else
		for l, kind in pairs(kinds) do
			if KINDS[kind].hit == "low" and math.random() < 0.6 then
				for c = -2, 2 do Add("coin", l, z + c * 0.9, 0.95 - 0.12 * c * c) end
				break
			end
		end
	end
	if dist >= nextPower and #free > 0 then
		Add(Rand(POWERS), Rand(free), z + 0.8, 0.35)
		nextPower = dist + POWER_EVERY * (0.7 + 0.6 * math.random())
	end
	-- the gap to the next row: enough time to react, more after two blocks
	local gap = math.max(7, speed * 0.8) * (blocks == 2 and 1.35 or 1) * (1.15 - 0.25 * level)
	return gap
end

--------------------------------------------------------------------------------
-- drawing
--------------------------------------------------------------------------------

local function Project(wx, z, up)
	local d = z + CAM
	return CX + wx * LANE_PX / d, HORIZON + F / d - up * LANE_PX / d
end

local SAND = { { 0.80, 0.60, 0.36 }, { 0.74, 0.54, 0.31 } }
local DIRT = { { 0.58, 0.40, 0.24 }, { 0.53, 0.36, 0.21 } }
local HAZE = { 0.96, 0.78, 0.52 }

local function BuildGround()
	strips = {}
	local y = HORIZON
	while y < H do
		local mid = y + STRIP / 2
		local depth = F / (mid - HORIZON)
		local z = depth - CAM
		local s = { z = z }
		local hw = math.min(W, ROAD * LANE_PX / depth)
		s.sand = ns.Rect(frame, SAND[1], "BACKGROUND", 1)
		s.sand:SetPoint("TOPLEFT", 0, -y) s.sand:SetSize(W, STRIP)
		s.road = ns.Rect(frame, DIRT[1], "BACKGROUND", 2)
		s.road:SetPoint("TOP", frame, "TOPLEFT", CX, -y) s.road:SetSize(math.max(1, 2 * hw), STRIP)
		local lw = math.max(1, math.floor(6 * CAM / depth + 0.5))
		s.lines = {}
		for i, off in ipairs({ -0.5, 0.5, -ROAD, ROAD }) do
			local t = ns.Rect(frame, { 0.42, 0.28, 0.16 }, "BACKGROUND", 3)
			t:SetPoint("TOP", frame, "TOPLEFT", CX + off * LANE_PX / depth, -y)
			t:SetSize(i > 2 and lw + 1 or lw, STRIP)
			s.lines[i] = t
		end
		-- far away the ground fades into the haze
		s.fog = math.max(0, math.min(1, (z - 20) / 40))
		strips[#strips + 1] = s
		y = y + STRIP
	end
end

local function Mix(c, f) return c[1] + (HAZE[1] - c[1]) * f, c[2] + (HAZE[2] - c[2]) * f, c[3] + (HAZE[3] - c[3]) * f end

local function PaintGround()
	for _, s in ipairs(strips) do
		local band = math.floor((s.z + dist) / 1.4) % 2 + 1
		s.sand:SetColorTexture(Mix(SAND[band], s.fog))
		s.road:SetColorTexture(Mix(DIRT[band], s.fog))
		local dash = band == 1
		s.lines[1]:SetShown(dash) s.lines[2]:SetShown(dash)
	end
	-- the sky slides a little when the kodo changes lane
	local u = 0.1 + x * 0.03
	sky:SetTexCoord(u, u + 0.78, 0, 118 / 128)
end

local function PaintThings()
	for _, o in ipairs(things) do
		local k = o.k
		local sx, sy = Project(o.x, o.z, o.up)
		local wpx, hpx = k.w * LANE_PX / (o.z + CAM), k.h * LANE_PX / (o.z + CAM)
		o.tex:ClearAllPoints()
		o.tex:SetPoint("BOTTOM", frame, "TOPLEFT", sx, -sy)
		o.tex:SetSize(math.max(1, wpx), math.max(1, hpx))
		-- nearer things over farther ones
		local sub = 7 - math.floor(o.z / 2.9)
		o.tex:SetDrawLayer("ARTWORK", math.max(-8, math.min(7, sub)))
		local fade = math.max(0, math.min(1, (Z_FAR - o.z) / 7))
		o.tex:SetVertexColor(1, 1, 1, fade)
	end
end

local function PaintKodo()
	local sx, sy = Project(x, ZP, hgt)
	local f = frameNo
	if slideT > 0 then f = 3 elseif hgt > 0.02 then f = 2 end
	kodo:SetTexCoord(f * 0.25, (f + 1) * 0.25, 0, 1)
	kodo:ClearAllPoints()
	kodo:SetPoint("BOTTOM", frame, "TOPLEFT", sx, -(sy + 6))
	local blink = invul > 0 and powers.boost <= 0 and math.floor(invul * 12) % 2 == 0
	kodo:SetAlpha(blink and 0.35 or 1)
	if powers.boost > 0 then kodo:SetVertexColor(0.7, 1, 0.7) elseif powers.shield > 0 then kodo:SetVertexColor(0.75, 0.85, 1) else kodo:SetVertexColor(1, 1, 1) end
	local gx, gy = Project(x, ZP, 0)
	local s = math.max(0.4, 1 - hgt)
	shadow:ClearAllPoints()
	shadow:SetPoint("CENTER", frame, "TOPLEFT", gx, -(gy + 2))
	shadow:SetSize(70 * s, 16 * s)
end

local function PaintHud()
	local mult = powers.double > 0 and 2 or 1
	hud:SetText(string.format("%s %d%s", L["Score"], math.floor(score), mult > 1 and "  x2" or ""))
	hud2:SetText(string.format("%s %d   %s %d", L["Coins"], coins, L["Best"], DB().best))
	local n = 0
	for i, p in ipairs(POWERS) do
		local ic = powIcons[i]
		local left = powers[p]
		local on = (p == "shield" and left > 0) or (p ~= "shield" and left > 0)
		ic:SetShown(on)
		if on then
			ic:ClearAllPoints()
			ic:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8 - n * 30, -6)
			ic.bar:SetWidth(p == "shield" and 24 or math.max(1, 24 * left / POWER_TIME[p]))
			n = n + 1
		end
	end
end

local function Message()
	local show = state ~= "run"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then
		msg:SetText(L["Stampede"])
		msg2:SetText(string.format(L["Space: run   Best: %d"], DB().best))
	elseif state == "over" then
		msg:SetText(newBest and L["New record!"] or L["Crash!"])
		msg2:SetText(string.format(L["%d points, %d coins   Space: run again"], math.floor(score), coins))
	end
end

--------------------------------------------------------------------------------
-- running
--------------------------------------------------------------------------------

local function Reset()
	for i = #things, 1, -1 do Remove(i) end
	x, lane, hgt, vh, slideT = 0, 0, 0, 0, 0
	speed, dist, score, coins = SPEED0, 0, 0, 0
	nextRow, nextPower = 6, POWER_EVERY * 0.5
	powers = { magnet = 0, shield = 0, double = 0, boost = 0 }
	invul, animT, frameNo, newBest = 0, 0, 0, false
	flash:Hide()
	PaintGround() PaintThings() PaintKodo() PaintHud()
end

local function Run()
	Reset()
	state = "run"
	Message()
end

local function Crash()
	state = "over"
	ns.Sound("Boom")
	flash:Show()
	local db = DB()
	db.coins = db.coins + coins
	if math.floor(score) > db.best then db.best = math.floor(score) newBest = true end
	Message()
	PaintHud()
end

local function Collect(o)
	if o.kind == "coin" then
		coins = coins + 1
		score = score + 10 * (powers.double > 0 and 2 or 1)
		ns.Sound("Pop")
	else
		ns.Sound("PowerUp")
		if o.kind == "shield" then powers.shield = 1 else powers[o.kind] = POWER_TIME[o.kind] end
	end
end

local function Jump()
	if state ~= "run" or hgt > 0.02 then return end
	slideT = 0
	vh = JUMP_V
end

local function Slide()
	if state ~= "run" then return end
	if hgt > 0.02 then vh = math.min(vh, -9) end   -- in the air: drop fast, then slide
	slideT = SLIDE_TIME
end

local function Hit()
	if powers.boost > 0 or invul > 0 then return end
	if powers.shield > 0 then
		powers.shield = 0
		invul = 1.2
		ns.Sound("Shoot")
		return
	end
	Crash()
end

local function Step(dt)
	-- speed and distance
	speed = math.min(SPEED_MAX, speed + SPEED_UP * dt)
	local v = speed * (powers.boost > 0 and 1.7 or 1)
	local dz = v * dt
	dist = dist + dz
	score = score + dz * (powers.double > 0 and 2 or 1)
	for p, left in pairs(powers) do
		if p ~= "shield" and left > 0 then
			powers[p] = math.max(0, left - dt)
			if p == "boost" and powers[p] == 0 then invul = 1 end
		end
	end
	invul = math.max(0, invul - dt)

	-- the kodo
	if x < lane then x = math.min(lane, x + LANE_SPEED * dt) elseif x > lane then x = math.max(lane, x - LANE_SPEED * dt) end
	if hgt > 0 or vh > 0 then
		vh = vh - GRAVITY * dt
		hgt = hgt + vh * dt
		if hgt <= 0 then hgt, vh = 0, 0 end
	end
	if slideT > 0 and hgt <= 0 then slideT = math.max(0, slideT - dt) end
	animT = animT + dt * v / 9
	if animT > 0.13 then animT = 0 frameNo = 1 - frameNo end

	-- the world comes closer
	nextRow = nextRow - dz
	if nextRow <= 0 then nextRow = SpawnRow(Z_FAR) end
	for i = #things, 1, -1 do
		local o = things[i]
		o.z = o.z - dz
		local k = o.k
		local near = math.abs(o.z - ZP) < 0.3
		local inLane = math.abs(x - o.x) < 0.62
		if k.hit then
			if near and inLane then
				local safe = (k.hit == "low" and hgt >= k.h - 0.05)
					or (k.hit == "high" and slideT > 0)
				if not safe then
					Hit()
					if state ~= "run" then return end
				end
			end
		else
			-- coins and power-ups; the magnet pulls coins in from every lane
			if o.kind == "coin" and powers.magnet > 0 and o.z < ZP + 6 and o.z > ZP - 0.2 then
				o.x = o.x + (x - o.x) * math.min(1, dt * 8)
				o.up = o.up + (hgt + 0.3 - o.up) * math.min(1, dt * 8)
				inLane = math.abs(x - o.x) < 0.62
			end
			if near and inLane and math.abs((hgt + 0.3) - o.up) < 0.7 then
				Collect(o)
				Remove(i)
				o = nil
			end
		end
		if o and o.z < ZP - 0.35 then Remove(i) end
	end
end

--------------------------------------------------------------------------------

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()
	if frame.SetClipsChildren then frame:SetClipsChildren(true) end

	sky = frame:CreateTexture(nil, "BACKGROUND", nil, 0)
	sky:SetTexture(MEDIA .. "Sky", nil, nil, "NEAREST")
	sky:SetPoint("TOPLEFT", 0, 0)
	sky:SetSize(W, HORIZON)
	things, pool = {}, {}
	x, dist = 0, 0
	BuildGround()

	world = CreateFrame("Frame", nil, frame)
	world:SetAllPoints()
	local top = CreateFrame("Frame", nil, frame)
	top:SetAllPoints()
	top:SetFrameLevel(world:GetFrameLevel() + 5)

	shadow = top:CreateTexture(nil, "BACKGROUND")
	shadow:SetTexture(ns.CIRCLE)
	shadow:SetVertexColor(0, 0, 0, 0.35)
	kodo = top:CreateTexture(nil, "ARTWORK")
	kodo:SetTexture(MEDIA .. "Kodo", nil, nil, "NEAREST")
	kodo:SetSize(84, 84)

	hud = ns.Text(top, 12, ns.C.amber)
	hud:SetPoint("TOPLEFT", 8, -6)
	hud2 = ns.Text(top, 10, ns.C.white)
	hud2:SetPoint("TOPLEFT", 8, -22)
	powIcons = {}
	for i, p in ipairs(POWERS) do
		local k = KINDS[p]
		local ic = CreateFrame("Frame", nil, top)
		ic:SetSize(24, 30)
		local t = ic:CreateTexture(nil, "ARTWORK")
		t:SetTexture(MEDIA .. "Things", nil, nil, "NEAREST")
		t:SetTexCoord(k.tc[1] / 256, k.tc[2] / 256, k.tc[3] / 128, k.tc[4] / 128)
		t:SetSize(24, 24) t:SetPoint("TOP")
		ic.bar = ns.Rect(ic, ns.C.amber, "ARTWORK")
		ic.bar:SetPoint("BOTTOMLEFT") ic.bar:SetHeight(3)
		ic:Hide()
		powIcons[i] = ic
	end

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(top:GetFrameLevel() + 10)
	flash = ns.Rect(over, { 1, 0.2, 0.1, 0.25 }, "BACKGROUND")
	flash:SetAllPoints()
	flash:Hide()
	shade = ns.Rect(over, { 0, 0, 0, 0.75 }, "BORDER")
	shade:SetPoint("LEFT", 0, 10) shade:SetPoint("RIGHT", 0, 10) shade:SetHeight(60)
	msg = ns.Text(over, 18, ns.C.amber)
	msg:SetPoint("TOP", shade, "TOP", 0, -10)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start()
	Reset()
	state = "ready"
	Message()
end

function G.Stop() state = "ready" end
function G.Restart() Run() end
function G.IsOver() return state ~= "run" end

function G.Update(dt)
	if state == "run" then
		Step(dt)
		PaintGround() PaintThings() PaintKodo() PaintHud()
	end
end

function G.KeyDown(key)
	if state ~= "run" then
		if key == "SPACE" or key == "ENTER" or key == "CLICK" or key == "UP" or key == "W" then Run() return true end
		return key == "LEFT" or key == "RIGHT" or key == "DOWN" or key == "A" or key == "D" or key == "S"
	end
	if key == "LEFT" or key == "A" then lane = math.max(-1, lane - 1) return true end
	if key == "RIGHT" or key == "D" then lane = math.min(1, lane + 1) return true end
	if key == "UP" or key == "W" or key == "SPACE" then Jump() return true end
	if key == "DOWN" or key == "S" then Slide() return true end
	return false
end

function G.KeyUp() end

ns.RegisterGame("stampede", G)
