-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Wyrm: a black dragon whelp grows as it eats. Endless: every few apples the
-- zone changes (Elwynn, Duskwood, the Barrens, Winterspring, the Burning
-- Steppes), with its own obstacles and, later, a pair of portals. Now and then
-- a special treat appears for a few seconds: a golden apple, a ghost pepper
-- (speed burst) or a shrinking potion. On Normal and Hard a red whelp turns up
-- in later zones and competes for the food.
-- Easy: you go through the edges and come out the other side, fewer obstacles.
-- Best score saved for each difficulty.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local N, CELL = 20, 16
local BX, BY = (ns.AREA_W - N * CELL) / 2, -30
local ITEMS = "Interface\\AddOns\\FlyingGamesForever\\Media\\Wyrm\\Items"
local SPR = { apple = 0, golden = 9, pepper = 18, potion = 27, portal = 36, tree = 45, grave = 54, cactus = 63, ice = 72, lava = 81 }
local APPLES_PER_ZONE = 8
local TREAT_CHANCE, TREAT_TIME = 0.3, 6

local DIFFS = {
	{ name = "Easy", wrap = true, step = 0.16, min = 0.085, down = 0.0025, obstacles = 0.5, rivalFrom = nil },
	{ name = "Normal", wrap = false, step = 0.14, min = 0.06, down = 0.003, obstacles = 1, rivalFrom = 3 },
	{ name = "Hard", wrap = false, step = 0.12, min = 0.05, down = 0.0035, obstacles = 1, rivalFrom = 2 },
}

-- zones: name, two ground colours, obstacle sprite, obstacle layout (x, y pairs)
local ZONES = {
	{ name = "Elwynn Forest", a = { 0.22, 0.42, 0.18 }, b = { 0.25, 0.46, 0.2 }, obs = "tree",
		cells = { 4, 4, 5, 4, 14, 4, 15, 4, 4, 15, 5, 15, 14, 15, 15, 15 } },
	{ name = "Duskwood", a = { 0.1, 0.14, 0.16 }, b = { 0.12, 0.17, 0.19 }, obs = "grave", portals = true,
		cells = { 3, 6, 3, 7, 3, 12, 3, 13, 16, 6, 16, 7, 16, 12, 16, 13, 9, 3, 10, 3, 9, 16, 10, 16 } },
	{ name = "The Barrens", a = { 0.72, 0.58, 0.34 }, b = { 0.68, 0.54, 0.31 }, obs = "cactus", portals = true,
		cells = { 5, 5, 6, 6, 13, 5, 14, 6, 5, 14, 6, 13, 13, 14, 14, 13, 9, 9, 10, 10, 2, 10, 17, 9 } },
	{ name = "Winterspring", a = { 0.72, 0.82, 0.9 }, b = { 0.66, 0.77, 0.86 }, obs = "ice", portals = true,
		cells = { 6, 3, 7, 3, 8, 3, 11, 16, 12, 16, 13, 16, 3, 9, 3, 10, 16, 9, 16, 10, 9, 8, 10, 11 } },
	{ name = "Burning Steppes", a = { 0.22, 0.1, 0.08 }, b = { 0.26, 0.12, 0.09 }, obs = "lava", portals = true,
		cells = { 4, 4, 5, 5, 15, 4, 14, 5, 4, 15, 5, 14, 15, 15, 14, 14, 9, 6, 10, 6, 9, 13, 10, 13, 2, 9, 17, 10 } },
}

local G = { name = "Wyrm", desc = "Grow a dragon whelp through the zones of Azeroth.",
	help = "Arrows or WASD: turn   P: pause   1/2/3: difficulty (title)" }

local ME = { head = { 0.62, 0.45, 0.85 }, a = { 0.42, 0.29, 0.6 }, b = { 0.34, 0.23, 0.5 } }
local RIVAL = { head = { 1, 0.45, 0.35 }, a = { 0.8, 0.25, 0.2 }, b = { 0.65, 0.18, 0.15 } }

local frame, bgT, itemT, bodyT, eyes, rivalEyes, scoreText, zoneText, msg, msg2, shade, popup, popupT
local state, snake, dir, queue, food, treat, step, timer, score, eaten, zone, obstacles, portals
local rival, rivalT, rivalWait, burstT

local DIRS = { UP = { 0, -1 }, DOWN = { 0, 1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }
local ALIAS = { W = "UP", S = "DOWN", A = "LEFT", D = "RIGHT" }
local OPPOSITE = { UP = "DOWN", DOWN = "UP", LEFT = "RIGHT", RIGHT = "LEFT" }

local function DB()
	local db = FlyingGamesForeverDB.snake or {}
	FlyingGamesForeverDB.snake = db
	db.diff = db.diff or 2
	db.best = db.best or { 0, 0, 0 }
	return db
end
local function Diff() return DIFFS[DB().diff] end
local function Zone() return ZONES[(zone - 1) % #ZONES + 1] end
local function Key(x, y) return y * N + x end

local function Popup(text) popup:SetText(text) popupT = 2 end

-- what's in a cell: "wall" (obstacle), "me", "rival", "portal" or nil
local function Blocked(x, y)
	local k = Key(x, y)
	if obstacles[k] then return "wall" end
	for _, p in ipairs(snake) do if p[1] == x and p[2] == y then return "me" end end
	if rival then for _, p in ipairs(rival.body) do if p[1] == x and p[2] == y then return "rival" end end end
	return nil
end

local function FreeCell()
	local free = {}
	for y = 0, N - 1 do for x = 0, N - 1 do
		local k = Key(x, y)
		if not Blocked(x, y) and not (portals and (portals[1].k == k or portals[2].k == k))
			and not (food and food[1] == x and food[2] == y) and not (treat and treat.x == x and treat.y == y) then
			free[#free + 1] = { x, y }
		end
	end end
	if #free == 0 then return nil end
	return free[math.random(#free)]
end

local function PlaceFood() food = FreeCell() end

-- a new zone: new ground, obstacles (never on or right in front of the whelp) and portals
local function EnterZone()
	local z = Zone()
	obstacles = {}
	local head = snake[1]
	local d = DIRS[dir]
	local near = {}
	for s = 0, 4 do near[Key((head[1] + d[1] * s) % N, (head[2] + d[2] * s) % N)] = true end
	local take = Diff().obstacles
	for i = 1, #z.cells, 2 do
		if take >= 1 or ((i - 1) / 2) % 2 == 0 then
			local x, y = z.cells[i], z.cells[i + 1]
			local k = Key(x, y)
			if not near[k] and not Blocked(x, y) then obstacles[k] = true end
		end
	end
	portals = nil
	if z.portals then
		-- two portals, far enough apart to be worth it
		local a = FreeCell()
		for _ = 1, 30 do
			local b = FreeCell()
			if a and b and math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) >= 10 then
				portals = { { x = a[1], y = a[2], k = Key(a[1], a[2]) }, { x = b[1], y = b[2], k = Key(b[1], b[2]) } }
				break
			end
		end
	end
	if food and obstacles[Key(food[1], food[2])] then PlaceFood() end
	if Diff().rivalFrom and zone >= Diff().rivalFrom and not rival then rivalWait = 2 end
end

local function Message()
	local show = state ~= "play"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then
		msg:SetText(L["Wyrm"])
		msg2:SetText(string.format(L["Difficulty: %s   (1/2/3)"], L[Diff().name]) .. "\n"
			.. string.format(L["Best: %d   Space to start"], DB().best[DB().diff]))
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "over" then
		msg:SetText(L["Game over"])
		msg2:SetText(string.format(L["%d points   Space: play again"], score))
	end
end

local function SetSprite(t, name)
	local x = SPR[name]
	t:SetTexCoord(x / 128, (x + 8) / 128, 0, 0.5)
	t:Show()
end

local function PlaceEyes(list, body, d, color)
	local head = body[1]
	local cx, cy = BX + head[1] * CELL + CELL / 2, BY - head[2] * CELL - CELL / 2
	local fx, fy = d[1] * 3, -d[2] * 3
	local sx, sy = -d[2] * 3, -d[1] * 3      -- sideways
	for i, s in ipairs({ 1, -1 }) do
		list[i]:ClearAllPoints()
		list[i]:SetPoint("CENTER", frame, "TOPLEFT", cx + fx + sx * s, cy + fy + sy * s)
		list[i]:SetColorTexture(color[1], color[2], color[3], 1)
		list[i]:Show()
	end
end

local function Render()
	local z = Zone()
	for y = 0, N - 1 do for x = 0, N - 1 do
		local c = (x + y) % 2 == 0 and z.a or z.b
		bgT[y][x]:SetColorTexture(c[1], c[2], c[3], 1)
		local k = Key(x, y)
		local it = itemT[y][x]
		if obstacles[k] then SetSprite(it, z.obs)
		elseif portals and (portals[1].k == k or portals[2].k == k) then SetSprite(it, "portal")
		elseif food and food[1] == x and food[2] == y then SetSprite(it, "apple")
		elseif treat and treat.x == x and treat.y == y then
			SetSprite(it, treat.kind)
			it:SetAlpha((treat.t < 2 and math.floor(treat.t * 6) % 2 == 0) and 0.35 or 1)
		else it:Hide() end
		if not (treat and treat.x == x and treat.y == y) then it:SetAlpha(1) end
		bodyT[y][x]:Hide()
	end end
	for i, p in ipairs(snake) do
		local c = i == 1 and ME.head or (i % 2 == 0 and ME.a or ME.b)
		local t = bodyT[p[2]][p[1]]
		t:SetColorTexture(c[1], c[2], c[3], 1)
		t:Show()
	end
	PlaceEyes(eyes, snake, DIRS[dir], { 1, 0.2, 0.2 })
	if rival then
		for i, p in ipairs(rival.body) do
			local c = i == 1 and RIVAL.head or (i % 2 == 0 and RIVAL.a or RIVAL.b)
			local t = bodyT[p[2]][p[1]]
			t:SetColorTexture(c[1], c[2], c[3], 1)
			t:Show()
		end
		PlaceEyes(rivalEyes, rival.body, DIRS[rival.dir], { 1, 0.95, 0.3 })
	else
		rivalEyes[1]:Hide() rivalEyes[2]:Hide()
	end
	scoreText:SetText(L["Score"] .. ": " .. score .. ((burstT and burstT > 0) and ("   " .. L["Ghost pepper!"]) or ""))
	zoneText:SetText(L[z.name])
end

local function Reset()
	local m = math.floor(N / 2)
	snake = { { m, m }, { m - 1, m }, { m - 2, m } }
	dir, queue = "RIGHT", {}
	step, timer, score, eaten, zone = Diff().step, 0, 0, 0, 1
	food, treat, rival, rivalWait, burstT = nil, nil, nil, nil, 0
	obstacles = {}
	EnterZone()
	PlaceFood()
end

local function GameOver()
	state = "over"
	ns.Sound("Boom")
	local db = DB()
	if score > db.best[db.diff] then db.best[db.diff] = score Popup(L["New record!"]) end
	Message()
end

-- one step forward from (x, y) in direction d, with edges wrapping on Easy and portals
local function Ahead(x, y, d, wrap)
	local nx, ny = x + d[1], y + d[2]
	if wrap then nx, ny = nx % N, ny % N end
	if portals then
		local k = Key(nx, ny)
		if portals[1].k == k then nx, ny = portals[2].x, portals[2].y
		elseif portals[2].k == k then nx, ny = portals[1].x, portals[1].y end
	end
	return nx, ny
end

local function Outside(x, y) return x < 0 or y < 0 or x >= N or y >= N end

--------------------------------------------------------------------------------
-- the red whelp: heads for the food along the shortest free path
--------------------------------------------------------------------------------

local function SpawnRival()
	local spot
	for _ = 1, 40 do
		local c = FreeCell()
		if c and math.abs(c[1] - snake[1][1]) + math.abs(c[2] - snake[1][2]) > 8 then spot = c break end
	end
	if not spot then return end
	rival = { body = { { spot[1], spot[2] } }, dir = "LEFT", grow = 3 }
	rivalT = 0
	Popup(L["A red whelp wants your food!"])
end

local function RivalMove()
	local head = rival.body[1]
	local target = food
	local best
	if target then
		-- breadth-first search to the food
		local prev, seen = {}, { [Key(head[1], head[2])] = true }
		local q, qi = { { head[1], head[2] } }, 1
		while qi <= #q and not best do
			local c = q[qi]
			qi = qi + 1
			for name, d in pairs(DIRS) do
				local nx, ny = c[1] + d[1], c[2] + d[2]
				if not Outside(nx, ny) then
					local k = Key(nx, ny)
					if not seen[k] and not Blocked(nx, ny) and not (portals and (portals[1].k == k or portals[2].k == k)) then
						seen[k] = true
						prev[k] = { c, name }
						if nx == target[1] and ny == target[2] then best = k break end
						q[#q + 1] = { nx, ny }
					end
				end
			end
		end
		if best then
			-- walk back to the first step
			local k = best
			while true do
				local p = prev[k]
				if p[1][1] == head[1] and p[1][2] == head[2] then rival.dir = p[2] break end
				k = Key(p[1][1], p[1][2])
			end
		end
	end
	if not best then
		-- no way to the food: any free square will do
		local options = {}
		for name, d in pairs(DIRS) do
			local nx, ny = head[1] + d[1], head[2] + d[2]
			if not Outside(nx, ny) and not Blocked(nx, ny) then options[#options + 1] = name end
		end
		if #options == 0 then
			-- trapped: it gives up for a while
			rival, rivalWait = nil, 6
			return
		end
		rival.dir = options[math.random(#options)]
	end
	local d = DIRS[rival.dir]
	local nx, ny = head[1] + d[1], head[2] + d[2]
	-- ran into the player's whelp: the red one is beaten
	for _, p in ipairs(snake) do
		if p[1] == nx and p[2] == ny then
			score = score + 100
			Popup(L["You beat the red whelp! +100"])
			ns.Sound("PowerUp")
			rival, rivalWait = nil, 8
			return
		end
	end
	table.insert(rival.body, 1, { nx, ny })
	if food and nx == food[1] and ny == food[2] then
		rival.grow = rival.grow + 1
		ns.Sound("Pop")
		PlaceFood()
	end
	if rival.grow > 0 then rival.grow = rival.grow - 1 else table.remove(rival.body) end
end

--------------------------------------------------------------------------------

local function Eat(kind)
	ns.Sound(kind == "apple" and "Pop" or "PowerUp")
	if kind == "apple" then
		score = score + 10
		eaten = eaten + 1
		step = math.max(Diff().min, step - Diff().down)
		return 1
	elseif kind == "golden" then
		score = score + 50
		Popup(L["Golden apple! +50"])
		return 1
	elseif kind == "pepper" then
		score = score + 20
		burstT = 4
		Popup(L["Ghost pepper!"])
		return 0
	else
		score = score + 10
		Popup(L["Shrinking potion!"])
		for _ = 1, 3 do if #snake > 3 then table.remove(snake) end end
		return 0
	end
end

local function Tick()
	if #queue > 0 then dir = table.remove(queue, 1) end
	local d = DIRS[dir]
	local head = snake[1]
	local wrap = Diff().wrap
	local nx, ny = Ahead(head[1], head[2], d, wrap)
	if Outside(nx, ny) then GameOver() return end
	local eats = food and nx == food[1] and ny == food[2]
	local what = Blocked(nx, ny)
	local tail = snake[#snake]
	-- moving into your own tail is fine: it moves away this step
	if what == "me" and not eats and tail[1] == nx and tail[2] == ny then what = nil end
	if what then GameOver() return end
	local grow = 0
	if eats then
		grow = Eat("apple")
		PlaceFood()
		if math.random() < TREAT_CHANCE and not treat then
			local c = FreeCell()
			local kinds = { "golden", "pepper", "potion" }
			if c then treat = { kind = kinds[math.random(3)], x = c[1], y = c[2], t = TREAT_TIME } end
		end
	elseif treat and nx == treat.x and ny == treat.y then
		grow = Eat(treat.kind)
		treat = nil
	end
	table.insert(snake, 1, { nx, ny })
	if grow == 0 then table.remove(snake) end
	-- a new zone every few apples
	if eats and eaten % APPLES_PER_ZONE == 0 then
		zone = zone + 1
		EnterZone()
		Popup(L[Zone().name])
		ns.Sound("PowerUp")
	end
	if not food then PlaceFood() end
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	border:SetPoint("TOPLEFT", BX - 3, BY + 3)
	border:SetSize(N * CELL + 6, N * CELL + 6)
	ns.Box(border, ns.C.bg, ns.C.cyan, 2)

	local board = CreateFrame("Frame", nil, frame)
	board:SetAllPoints()
	board:SetFrameLevel(border:GetFrameLevel() + 2)

	bgT, itemT, bodyT = {}, {}, {}
	for y = 0, N - 1 do
		bgT[y], itemT[y], bodyT[y] = {}, {}, {}
		for x = 0, N - 1 do
			local t = board:CreateTexture(nil, "BACKGROUND")
			t:SetSize(CELL, CELL)
			t:SetPoint("TOPLEFT", BX + x * CELL, BY - y * CELL)
			bgT[y][x] = t
			local it = board:CreateTexture(nil, "ARTWORK")
			it:SetTexture(ITEMS, nil, nil, "NEAREST")
			it:SetSize(CELL, CELL)
			it:SetPoint("TOPLEFT", BX + x * CELL, BY - y * CELL)
			it:Hide()
			itemT[y][x] = it
			local b = board:CreateTexture(nil, "ARTWORK", nil, 1)
			b:SetSize(CELL - 2, CELL - 2)
			b:SetPoint("TOPLEFT", BX + x * CELL + 1, BY - y * CELL - 1)
			b:Hide()
			bodyT[y][x] = b
		end
	end
	eyes, rivalEyes = {}, {}
	for i = 1, 2 do
		eyes[i] = board:CreateTexture(nil, "OVERLAY")
		eyes[i]:SetSize(3, 3)
		rivalEyes[i] = board:CreateTexture(nil, "OVERLAY")
		rivalEyes[i]:SetSize(3, 3)
	end

	scoreText = ns.Text(frame, 12, ns.C.amber)
	scoreText:SetPoint("TOPLEFT", BX, -8)
	zoneText = ns.Text(frame, 11, ns.C.cyan)
	zoneText:SetPoint("TOPRIGHT", -BX, -9)
	popup = ns.Text(board, 13, ns.C.white)
	popup:SetPoint("TOP", frame, "TOP", 0, -48)

	shade = ns.Rect(board, { 0, 0, 0, 0.7 }, "OVERLAY", -1)
	shade:SetPoint("TOPLEFT", BX, BY - N * CELL / 2 + 38)
	shade:SetSize(N * CELL, 76)
	msg = ns.Text(board, 16, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -12)
	msg2 = ns.Text(board, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start()
	state = "ready"
	Reset()
	Render()
	Message()
end

function G.Pause()
	if state == "play" then state = "pause" Message() end
end

function G.Stop() state = "ready" end
function G.Restart() Reset() state = "play" Message() Render() end
function G.IsOver() return state == "ready" or state == "over" end

function G.Update(dt)
	if popupT and popupT > 0 then popupT = popupT - dt end
	popup:SetShown(popupT and popupT > 0)
	if state ~= "play" then return end
	burstT = math.max(0, (burstT or 0) - dt)
	if treat then
		treat.t = treat.t - dt
		if treat.t <= 0 then treat = nil end
	end
	if rivalWait then
		rivalWait = rivalWait - dt
		if rivalWait <= 0 then rivalWait = nil SpawnRival() end
	end
	local s = burstT > 0 and step * 0.6 or step
	timer = timer + dt
	while timer >= s and state == "play" do
		timer = timer - s
		Tick()
	end
	if rival and state == "play" then
		rivalT = rivalT + dt
		local rs = step * (DB().diff == 3 and 1.05 or 1.3)
		while rival and rivalT >= rs do
			rivalT = rivalT - rs
			RivalMove()
			-- did it run into the player's head? then the player crashed
			if rival and rival.body[1][1] == snake[1][1] and rival.body[1][2] == snake[1][2] then GameOver() break end
		end
	end
	Render()
end

function G.KeyDown(key)
	key = ALIAS[key] or key
	if DIRS[key] then
		if state == "play" then
			-- compare with the last queued turn so two quick turns can't reverse the whelp
			local last = queue[#queue] or dir
			if key ~= last and key ~= OPPOSITE[last] and #queue < 3 then queue[#queue + 1] = key end
		end
		return true
	end
	local n = tonumber(key)
	if n and DIFFS[n] and state == "ready" then DB().diff = n Reset() Render() Message() return true end
	if key == "SPACE" or key == "ENTER" then
		if state == "ready" or state == "over" then Reset() state = "play" Message() Render()
		elseif state == "pause" then state = "play" Message() end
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

ns.RegisterGame("snake", G)
