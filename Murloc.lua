-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Murloc: help a murloc home. Cross the road and the river to fill the five
-- pools. Each level is a different zone: Elwynn Forest, the Barrens (kodo
-- stampedes), the Burning Steppes (a lava river, rocks that sink) and
-- Winterspring (ice floes that crack). Baby murlocs ride the logs: pick one up
-- and take it home for a bonus. The quicker you get home, the more points.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local COLS, ROWS, CELL = 13, 13, 26
local W, H = COLS * CELL, ROWS * CELL
local CX, CY = (ns.AREA_W - W) / 2, -20
local POOLS = { 1, 4, 6, 8, 11 }       -- columns of the five pools on the top row
local START_ROW = 12
local TIME = 32
local MARGIN = 3 * CELL

local G = { name = "Murloc", desc = "Cross the road and the river to the pools.",
	help = "Arrows or WASD: hop   P: pause" }

-- lanes: row, kind, direction, speed (px/s), length in cells, how many
local LANES = {
	{ row = 1, kind = "log", dir = 1, speed = 38, len = 4, n = 3 },
	{ row = 2, kind = "turtle", dir = -1, speed = 52, len = 2, n = 4, dive = true },
	{ row = 3, kind = "log", dir = 1, speed = 66, len = 6, n = 2 },
	{ row = 4, kind = "log", dir = 1, speed = 46, len = 3, n = 3 },
	{ row = 5, kind = "turtle", dir = -1, speed = 42, len = 3, n = 3, dive = true },
	{ row = 7, kind = "kodo", dir = -1, speed = 42, len = 2, n = 3 },
	{ row = 8, kind = "cart", dir = 1, speed = 78, len = 1, n = 3 },
	{ row = 9, kind = "raptor", dir = -1, speed = 96, len = 1, n = 2 },
	{ row = 10, kind = "wagon", dir = 1, speed = 38, len = 2, n = 3 },
	{ row = 11, kind = "cart", dir = -1, speed = 34, len = 1, n = 4 },
}
local KIND_COLOR = {
	log = { 0.55, 0.34, 0.18 }, turtle = { 0.25, 0.70, 0.35 },
	kodo = { 0.55, 0.50, 0.45 }, cart = { 0.75, 0.50, 0.25 }, raptor = { 1.00, 0.55, 0.20 }, wagon = { 0.65, 0.30, 0.30 },
}

-- zones: ground colours, and the colour of each kind of thing in it
local ZONES = {
	{ name = "Elwynn Forest", grass = { 0.12, 0.35, 0.15 }, water = { 0.08, 0.20, 0.45 }, pool = { 0.10, 0.25, 0.55 },
		bank = { 0.45, 0.38, 0.22 }, road = { 0.16, 0.16, 0.18 }, dash = { 0.55, 0.55, 0.40 }, speed = 1,
		kinds = { log = { 0.55, 0.34, 0.18 }, turtle = { 0.25, 0.70, 0.35 }, kodo = { 0.55, 0.50, 0.45 }, cart = { 0.75, 0.50, 0.25 },
			raptor = { 1.00, 0.55, 0.20 }, wagon = { 0.65, 0.30, 0.30 } } },
	{ name = "The Barrens", grass = { 0.55, 0.45, 0.25 }, water = { 0.10, 0.36, 0.40 }, pool = { 0.12, 0.45, 0.50 },
		bank = { 0.62, 0.50, 0.30 }, road = { 0.42, 0.33, 0.20 }, dash = { 0.62, 0.52, 0.34 }, speed = 1.1, stampede = 1.6,
		kinds = { log = { 0.50, 0.36, 0.20 }, turtle = { 0.35, 0.60, 0.30 }, kodo = { 0.62, 0.58, 0.52 }, cart = { 0.70, 0.40, 0.20 },
			raptor = { 0.95, 0.45, 0.15 }, wagon = { 0.55, 0.40, 0.25 } } },
	{ name = "Burning Steppes", grass = { 0.18, 0.09, 0.07 }, water = { 0.60, 0.16, 0.04 }, pool = { 0.10, 0.25, 0.55 },
		bank = { 0.25, 0.18, 0.16 }, road = { 0.11, 0.09, 0.09 }, dash = { 0.55, 0.25, 0.10 }, speed = 1.15,
		kinds = { log = { 0.22, 0.20, 0.22 }, turtle = { 0.38, 0.30, 0.28 }, kodo = { 1.00, 0.55, 0.12 }, cart = { 0.40, 0.40, 0.46 },
			raptor = { 0.95, 0.30, 0.10 }, wagon = { 0.30, 0.28, 0.32 } } },
	{ name = "Winterspring", grass = { 0.82, 0.88, 0.94 }, water = { 0.30, 0.50, 0.72 }, pool = { 0.20, 0.40, 0.70 },
		bank = { 0.72, 0.78, 0.86 }, road = { 0.55, 0.60, 0.66 }, dash = { 0.85, 0.88, 0.92 }, speed = 1.2,
		kinds = { log = { 0.86, 0.94, 1.00 }, turtle = { 0.70, 0.84, 0.96 }, kodo = { 0.94, 0.94, 0.96 }, cart = { 0.55, 0.40, 0.30 },
			raptor = { 0.62, 0.62, 0.82 }, wagon = { 0.45, 0.35, 0.30 } } },
}

local frame, canvas, laneTex, murloc, homeTex, hud, timeBar, msg, msg2, shade, babyTex, carryTex, popup, popupT
local strips, poolRects, dashes
local state, level, lives, score, mx, row, best, timeLeft, filled, deadT, hopT, clock, baby, carrying

local function Zone() return ZONES[(level - 1) % #ZONES + 1] end

local function SpeedK() return (1 + (level - 1) * 0.12) * Zone().speed end
local function LaneSpeed(lane)
	local z = Zone()
	return lane.speed * SpeedK() * ((lane.kind == "kodo" and z.stampede) or 1)
end

local function Popup(text) popup:SetText(text) popupT = 1.6 end

-- paint the scenery and the things in it in the zone's colours
local function ApplyZone()
	local z = Zone()
	for r, t in pairs(strips) do
		local c = r == 0 and z.grass or (r <= 5 and z.water or ((r == 6 or r == 12) and z.bank or z.road))
		t:SetColorTexture(c[1], c[2], c[3], 1)
	end
	for _, p in ipairs(poolRects) do p:SetColorTexture(z.pool[1], z.pool[2], z.pool[3], 1) end
	for _, d in ipairs(dashes) do d:SetColorTexture(z.dash[1], z.dash[2], z.dash[3], 1) end
	for _, lane in ipairs(LANES) do
		local c = z.kinds[lane.kind]
		for _, f in ipairs(laneTex[lane.row]) do
			for _, t in ipairs(f.paint) do t:SetVertexColor(c[1], c[2], c[3], 1) end
		end
	end
end

-- a baby murloc waiting on one of the logs
local function PlaceBaby()
	baby = nil
	if carrying or math.random() > 0.6 then return end
	local logs = {}
	for _, lane in ipairs(LANES) do if lane.kind == "log" then logs[#logs + 1] = lane end end
	local lane = logs[math.random(#logs)]
	baby = { lane = lane, obj = lane.objs[math.random(#lane.objs)], off = math.random(0, lane.len - 1) }
end

local function Message()
	local show = state ~= "play"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then msg:SetText(L["Murloc"]) msg2:SetText(L["Space to start"])
	elseif state == "next" then msg:SetText(string.format(L["Level %d"], level) .. ": " .. L[Zone().name]) msg2:SetText(L["Space to start"])
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "dead" then msg:SetText(L["Mrglglgl!"]) msg2:SetText("")
	elseif state == "over" then msg:SetText(L["Game over"]) msg2:SetText(L["Space to play again"]) end
end

local function SetupLanes()
	for _, lane in ipairs(LANES) do
		lane.objs = lane.objs or {}
		local loop = W + 2 * MARGIN
		lane.loop = loop
		for i = 1, lane.n do
			local o = lane.objs[i] or {}
			o.x = -MARGIN + (i - 1) * loop / lane.n + math.random(0, CELL)
			o.phase = math.random() * 6
			lane.objs[i] = o
		end
	end
end

local function ResetMurloc()
	mx, row, best, timeLeft, hopT = W / 2, START_ROW, START_ROW, TIME, 0
end

local function NewGame()
	level, lives, score = 1, 3, 0
	filled, carrying = {}, false
	SetupLanes()
	ResetMurloc()
	ApplyZone()
	PlaceBaby()
	state = "next"
	Message()
end

-- turtles that dive: up, sinking, under, rising (6 s cycle)
local function DiveState(lane, o)
	if not (lane.dive and level >= 2 and o == lane.objs[1]) then return 1, false end
	local t = (clock + o.phase) % 6
	if t < 3.8 then return 1, false
	elseif t < 4.6 then return 0.5, false
	elseif t < 5.6 then return 0.15, true
	else return 0.5, false end
end

local function Die()
	carrying = false
	lives = lives - 1
	state, deadT = "dead", 1.2
	Message()
end

local function LaneAt(r)
	for _, lane in ipairs(LANES) do if lane.row == r then return lane end end
end

local function Hop(dx, dy)
	local nr = row + dy
	if nr < 0 or nr > START_ROW then return end
	local nx = mx + dx * CELL
	if nx < CELL / 2 or nx > W - CELL / 2 then return end
	mx, row = nx, nr
	hopT = 0.12
	if row < best then best = row score = score + 10 end
	if row == 0 then
		for i, c in ipairs(POOLS) do
			local px = c * CELL + CELL / 2
			if math.abs(mx - px) < CELL * 0.6 and not filled[i] then
				filled[i] = true
				-- the quicker, the better
				score = score + 50 + math.floor(timeLeft) * 5
				if carrying then
					carrying = false
					score = score + 200
					Popup(L["Baby murloc saved! +200"])
					ns.Sound("PowerUp")
				else
					ns.Sound("Pop")
				end
				local all = true
				for j = 1, #POOLS do if not filled[j] then all = false end end
				if all then
					level = level + 1
					score = score + 1000
					filled = {}
					SetupLanes()
					ResetMurloc()
					ApplyZone()
					PlaceBaby()
					state = "next"
					Message()
				else
					ResetMurloc()
					if not baby then PlaceBaby() end
				end
				return
			end
		end
		Die()
	end
end

local function Render()
	for _, lane in ipairs(LANES) do
		for i, o in ipairs(lane.objs) do
			local t = laneTex[lane.row][i]
			local a = DiveState(lane, o)
			t:SetPoint("TOPLEFT", canvas, "TOPLEFT", o.x, -(lane.row * CELL + 4))
			t:SetAlpha(a)
			if lane.kind ~= "log" and lane.kind ~= "turtle" then
				t.front:ClearAllPoints()
				t.front:SetPoint(lane.dir > 0 and "RIGHT" or "LEFT", t, lane.dir > 0 and "RIGHT" or "LEFT", 0, 0)
			end
		end
	end
	for i, ht in ipairs(homeTex) do ht:SetShown(filled[i] and true or false) end
	if baby then
		babyTex:ClearAllPoints()
		babyTex:SetPoint("CENTER", canvas, "TOPLEFT", baby.obj.x + baby.off * CELL + CELL / 2, -(baby.lane.row * CELL + CELL / 2))
		babyTex:Show()
	else
		babyTex:Hide()
	end
	carryTex:SetShown(carrying and true or false)
	if popupT and popupT > 0 then popup:Show() else popup:Hide() end

	local hop = hopT > 0 and (1 + hopT * 2) or 1
	murloc:SetScale(hop)
	murloc:SetPoint("CENTER", canvas, "TOPLEFT", mx / hop, -(row * CELL + CELL / 2) / hop)
	murloc:SetShown(state ~= "dead" or math.floor(clock * 10) % 2 == 0)

	timeBar:SetWidth(math.max(1, 120 * timeLeft / TIME))
	local r = timeLeft < 10 and 1 or 0.3
	timeBar:SetColorTexture(r, timeLeft < 10 and 0.3 or 0.9, 0.35, 1)
	hud:SetText(string.format("%s %d     %s %d     %s %d", L["Score"], score, L["Lives"], math.max(lives, 0), L["Level"], level))
end

local function Strip(r, color, layer)
	local t = ns.Rect(canvas, color, layer or "BACKGROUND")
	t:SetPoint("TOPLEFT", 0, -r * CELL)
	t:SetSize(W, CELL)
	strips[r] = t
	return t
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	border:SetPoint("TOPLEFT", CX - 3, CY + 3)
	border:SetSize(W + 6, H + 6)
	ns.Box(border, ns.C.bg, ns.C.cyan, 2)

	canvas = CreateFrame("Frame", nil, frame)
	canvas:SetPoint("TOPLEFT", CX, CY)
	canvas:SetSize(W, H)
	canvas:SetFrameLevel(border:GetFrameLevel() + 2)
	if canvas.SetClipsChildren then canvas:SetClipsChildren(true) end

	-- scenery: reeds and pools, river, bank, road, start
	strips, poolRects, dashes = {}, {}, {}
	level = 1
	Strip(0, { 0.12, 0.35, 0.15 })
	for _, c in ipairs(POOLS) do
		local p = ns.Rect(canvas, { 0.10, 0.25, 0.55 }, "BACKGROUND", 1)
		p:SetSize(CELL, CELL - 4)
		p:SetPoint("TOPLEFT", c * CELL, -4)
		poolRects[#poolRects + 1] = p
	end
	for r = 1, 5 do Strip(r, { 0.08, 0.20, 0.45 }) end
	Strip(6, { 0.45, 0.38, 0.22 })
	for r = 7, 11 do
		Strip(r, { 0.16, 0.16, 0.18 })
		if r < 11 then
			for x = 0, COLS - 1 do
				local d = ns.Rect(canvas, { 0.55, 0.55, 0.40 }, "BACKGROUND", 1)
				d:SetSize(10, 2)
				d:SetPoint("TOPLEFT", x * CELL + 8, -((r + 1) * CELL - 1))
				dashes[#dashes + 1] = d
			end
		end
	end
	Strip(12, { 0.45, 0.38, 0.22 })

	-- moving things
	laneTex = {}
	for _, lane in ipairs(LANES) do
		laneTex[lane.row] = {}
		local col = KIND_COLOR[lane.kind]
		for i = 1, lane.n do
			local wpx = lane.len * CELL - 4
			local f = CreateFrame("Frame", nil, canvas)
			f:SetSize(wpx, CELL - 8)
			f:SetFrameLevel(canvas:GetFrameLevel() + 1)
			f.paint = {}
			if lane.kind == "turtle" then
				for k = 1, lane.len do
					local d = ns.Disc(f, CELL - 6, col, "ARTWORK")
					f.paint[#f.paint + 1] = d
					d:SetPoint("LEFT", (k - 1) * CELL, 0)
					local shell = ns.Disc(f, CELL - 14, { 0, 0, 0, 0.3 }, "ARTWORK", 1)
					shell:SetPoint("CENTER", d, "CENTER")
				end
			elseif lane.kind == "log" then
				local body = f:CreateTexture(nil, "ARTWORK") body:SetColorTexture(1, 1, 1, 1) body:SetAllPoints()
				f.paint[#f.paint + 1] = body
				local hi = ns.Rect(f, { 1, 1, 1, 0.25 }, "ARTWORK", 1)
				hi:SetPoint("TOPLEFT", 0, -3) hi:SetPoint("TOPRIGHT", 0, -3) hi:SetHeight(2)
				local e1 = ns.Rect(f, { 1, 1, 1, 0.3 }, "ARTWORK", 1) e1:SetSize(4, CELL - 8) e1:SetPoint("LEFT")
				local e2 = ns.Rect(f, { 1, 1, 1, 0.3 }, "ARTWORK", 1) e2:SetSize(4, CELL - 8) e2:SetPoint("RIGHT")
			else
				local body = f:CreateTexture(nil, "ARTWORK") body:SetColorTexture(1, 1, 1, 1) body:SetAllPoints()
				f.paint[#f.paint + 1] = body
				local w1 = ns.Rect(f, { 0.05, 0.05, 0.08 }, "ARTWORK", 1) w1:SetSize(6, 4) w1:SetPoint("BOTTOMLEFT", 3, -2)
				local w2 = ns.Rect(f, { 0.05, 0.05, 0.08 }, "ARTWORK", 1) w2:SetSize(6, 4) w2:SetPoint("BOTTOMRIGHT", -3, -2)
				-- the front: a head (kodo, raptor) or a driver seat (cart, wagon)
				f.front = ns.Rect(f, { 1, 1, 1, 0.35 }, "ARTWORK", 2)
				f.front:SetSize(lane.kind == "raptor" and 10 or 8, CELL - 12)
				if lane.kind == "kodo" then
					local horn = ns.Rect(f, { 0.95, 0.92, 0.80 }, "ARTWORK", 3)
					horn:SetSize(3, 3)
					horn:SetPoint("TOP", f.front, "TOP", 0, 2)
				end
			end
			laneTex[lane.row][i] = f
		end
	end

	-- murlocs already home
	homeTex = {}
	for i, c in ipairs(POOLS) do
		local m = ns.Disc(canvas, 16, { 0.30, 0.80, 0.45 }, "ARTWORK", 2)
		m:SetPoint("CENTER", canvas, "TOPLEFT", c * CELL + CELL / 2, -CELL / 2)
		homeTex[i] = m
	end

	-- a baby murloc on a log, and the one you carry
	babyTex = ns.Disc(canvas, 12, { 0.55, 0.95, 0.7 }, "ARTWORK", 4)
	babyTex:Hide()

	-- the murloc: green body, lighter belly, red fin, big eyes, open mouth
	murloc = CreateFrame("Frame", nil, canvas)
	murloc:SetSize(22, 22)
	murloc:SetFrameLevel(canvas:GetFrameLevel() + 5)
	local body = ns.Disc(murloc, 20, { 0.30, 0.80, 0.45 }, "ARTWORK")
	body:SetPoint("CENTER", 0, -1)
	local belly = ns.Disc(murloc, 10, { 0.75, 0.95, 0.65 }, "ARTWORK", 1)
	belly:SetPoint("CENTER", 0, -5)
	local fin = ns.Rect(murloc, { 1.00, 0.35, 0.30 }, "ARTWORK", 1)
	fin:SetSize(10, 4) fin:SetPoint("TOP", 0, 0)
	for _, sx in ipairs({ -4, 4 }) do
		local e = ns.Rect(murloc, { 1, 1, 1 }, "ARTWORK", 2) e:SetSize(5, 5) e:SetPoint("CENTER", sx, 3)
		local p = ns.Rect(murloc, { 0, 0, 0 }, "ARTWORK", 3) p:SetSize(2, 2) p:SetPoint("CENTER", e, "CENTER", 0, 0)
	end
	local mouth = ns.Rect(murloc, { 0.35, 0.05, 0.10 }, "ARTWORK", 2)
	mouth:SetSize(8, 3) mouth:SetPoint("CENTER", 0, -3)
	carryTex = ns.Disc(murloc, 10, { 0.55, 0.95, 0.7 }, "ARTWORK", 4)
	carryTex:SetPoint("CENTER", 8, 8)
	carryTex:Hide()
	popup = ns.Text(canvas, 12, ns.C.white)
	popup:SetPoint("CENTER", canvas, "TOPLEFT", W / 2, -6.5 * CELL)

	hud = ns.Text(frame, 11, ns.C.amber)
	hud:SetPoint("TOPLEFT", CX, -4)
	local tb = ns.Rect(frame, { 0.15, 0.15, 0.2 }, "ARTWORK")
	tb:SetSize(120, 6) tb:SetPoint("TOPRIGHT", frame, "TOPLEFT", CX + W, -8)
	timeBar = ns.Rect(frame, ns.C.white, "ARTWORK", 1)
	timeBar:SetHeight(6) timeBar:SetPoint("TOPLEFT", tb, "TOPLEFT")

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(canvas:GetFrameLevel() + 10)
	shade = ns.Rect(over, { 0, 0, 0, 0.7 }, "BACKGROUND")
	shade:SetPoint("TOPLEFT", CX, CY - 6 * CELL + 5)
	shade:SetSize(W, 64)
	msg = ns.Text(over, 16, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -12)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start()
	level, lives, score, clock = 1, 3, 0, 0
	filled, carrying, baby = {}, false, nil
	SetupLanes()
	ResetMurloc()
	ApplyZone()
	state = "ready"
	Render()
	Message()
end

function G.Pause()
	if state == "play" then state = "pause" Message() end
end

function G.Stop() state = "ready" end
function G.Restart() NewGame() end
function G.IsOver() return state == "ready" or state == "over" end

function G.Update(dt)
	clock = clock + dt
	if popupT and popupT > 0 then popupT = popupT - dt end
	if hopT > 0 then hopT = math.max(0, hopT - dt) end
	if state == "dead" then
		deadT = deadT - dt
		if deadT <= 0 then
			if lives <= 0 then state = "over" else ResetMurloc() state = "play" end
			Message()
		end
	end
	if state == "play" or state == "dead" or state == "ready" then
		-- traffic and river keep moving
		for _, lane in ipairs(LANES) do
			for _, o in ipairs(lane.objs) do
				o.x = o.x + lane.dir * LaneSpeed(lane) * dt
				if o.x > W + MARGIN then o.x = o.x - lane.loop end
				if o.x + lane.len * CELL < -MARGIN then o.x = o.x + lane.loop end
			end
		end
	end
	if state ~= "play" then Render() return end

	timeLeft = timeLeft - dt
	if timeLeft <= 0 then Die() Render() return end

	local lane = LaneAt(row)
	if lane and row <= 5 then
		-- river: ride something or sink
		local ride
		for _, o in ipairs(lane.objs) do
			local _, under = DiveState(lane, o)
			if not under and mx >= o.x - 2 and mx <= o.x + lane.len * CELL - 2 then ride = o break end
		end
		if not ride then Die() Render() return end
		-- climb onto the baby's spot to pick it up
		if baby and baby.lane == lane and ride == baby.obj and not carrying
			and math.abs(mx - (ride.x + baby.off * CELL + CELL / 2)) < CELL * 0.7 then
			carrying, baby = true, nil
			Popup(L["Baby murloc! Take it home"])
			ns.Sound("Pop")
		end
		mx = mx + lane.dir * LaneSpeed(lane) * dt
		if mx < 4 or mx > W - 4 then Die() Render() return end
	elseif lane then
		-- road: don't get run over
		for _, o in ipairs(lane.objs) do
			if mx + 8 > o.x and mx - 8 < o.x + lane.len * CELL - 4 then Die() Render() return end
		end
	end
	Render()
end

local DIRS = { UP = { 0, -1 }, DOWN = { 0, 1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }
local ALIAS = { W = "UP", S = "DOWN", A = "LEFT", D = "RIGHT" }

function G.KeyDown(key)
	key = ALIAS[key] or key
	local d = DIRS[key]
	if d then
		if state == "next" then state = "play" Message() end
		if state == "play" then Hop(d[1], d[2]) end
		return true
	end
	if key == "SPACE" or key == "ENTER" then
		if state == "ready" or state == "over" then NewGame()
		elseif state == "next" or state == "pause" then state = "play" Message() end
		return true
	end
	if key == "P" then
		if state == "play" then state = "pause" Message()
		elseif state == "pause" then state = "play" Message() end
		return true
	end
	return false
end

function G.KeyUp() end

ns.RegisterGame("murloc", G)
