-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Maze: eat every dot while four ghosts chase you; the big dots turn them
-- blue and you can eat them for a while. The classic maze, faster each level.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local MAZE = {
	"############################",
	"#............##............#",
	"#.####.#####.##.#####.####.#",
	"#o####.#####.##.#####.####o#",
	"#.####.#####.##.#####.####.#",
	"#..........................#",
	"#.####.##.########.##.####.#",
	"#.####.##.########.##.####.#",
	"#......##....##....##......#",
	"######.#####_##_#####.######",
	"_____#.#####_##_#####.#_____",
	"_____#.##__________##.#_____",
	"_____#.##_###--###_##.#_____",
	"######.##_#______#_##.######",
	"______.___#______#___.______",
	"######.##_#______#_##.######",
	"_____#.##_########_##.#_____",
	"_____#.##__________##.#_____",
	"_____#.##_########_##.#_____",
	"######.##_########_##.######",
	"#............##............#",
	"#.####.#####.##.#####.####.#",
	"#.####.#####.##.#####.####.#",
	"#o..##.......__.......##..o#",
	"###.##.##.########.##.##.###",
	"###.##.##.########.##.##.###",
	"#......##....##....##......#",
	"#.##########.##.##########.#",
	"#.##########.##.##########.#",
	"#..........................#",
	"############################",
}
local MW, MH, TS = 28, 31, 11
local CX, CY = (ns.AREA_W - MW * TS) / 2, -18
local TUNNEL_ROW = 14
local HOUSE_EXIT = { 13, 11 }   -- tile right above the ghost house door
local HOUSE_IN = { 13, 14 }
local PAC_START = { 13, 23 }
local SCHEDULE = { 7, 20, 7, 20, 5, 20, 5 } -- scatter, chase, ... then chase for good

local G = { name = "Maze", desc = "Eat every dot and dodge the ghosts.",
	help = "Arrows or WASD: move   P: pause" }

local GHOSTS = {
	{ name = "red",    color = { 1.00, 0.20, 0.20 }, corner = { 25, 0 },  release = 0 },
	{ name = "pink",   color = { 1.00, 0.60, 0.85 }, corner = { 2, 0 },   release = 1 },
	{ name = "cyan",   color = { 0.30, 1.00, 1.00 }, corner = { 27, 30 }, release = 4 },
	{ name = "orange", color = { 1.00, 0.65, 0.25 }, corner = { 0, 30 },  release = 7 },
}
local BLUE = { 0.20, 0.30, 1.00 }

local DIRS = { UP = { 0, -1 }, LEFT = { -1, 0 }, DOWN = { 0, 1 }, RIGHT = { 1, 0 } }
local ORDER = { "UP", "LEFT", "DOWN", "RIGHT" } -- tie-break order of the original
local OPP = { UP = "DOWN", DOWN = "UP", LEFT = "RIGHT", RIGHT = "LEFT" }

local frame, canvas, dotTex, pac, ghostTex, hud, msg, msg2, shade
local cells, dots, dotsLeft
local state, level, lives, score, pacman, ghosts, modeIdx, modeT, frightT, eatCombo, deadT, wanted, clock

local function Cell(x, y)
	if y < 0 or y >= MH then return "#" end
	x = x % MW
	return cells[y][x]
end

local function PacFree(x, y)
	local c = Cell(x, y)
	return c ~= "#" and c ~= "-"
end

local function GhostFree(x, y, g)
	local c = Cell(x, y)
	if c == "#" then return false end
	if c == "-" then return g.mode == "eyes" end
	return true
end

local function NewMover(x, y, dir, speed)
	return { tx = x, ty = y, nx = x, ny = y, p = 0, moving = false, dir = dir, speed = speed }
end

local function PosOf(e)
	if not e.moving then return e.tx, e.ty end
	local nx = e.nx
	-- through the tunnel: draw it leaving one side
	return e.tx + (nx - e.tx) * e.p, e.ty + (e.ny - e.ty) * e.p
end

local function TileOf(e)
	local x, y = e.tx, e.ty
	if e.moving and e.p >= 0.5 then x, y = e.nx, e.ny end
	return x % MW, y
end

local function Reverse(e)
	e.dir = OPP[e.dir]
	if e.moving then
		e.tx, e.nx = e.nx, e.tx
		e.ty, e.ny = e.ny, e.ty
		e.p = 1 - e.p
	end
end

local function Message()
	local show = state ~= "play"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then msg:SetText(L["Maze"]) msg2:SetText(L["Space to start"])
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "next" then msg:SetText(string.format(L["Level %d"], level)) msg2:SetText(L["Space to start"])
	elseif state == "dead" then msg:SetText(L["Caught!"]) msg2:SetText("")
	elseif state == "over" then msg:SetText(L["Game over"]) msg2:SetText(L["Space to play again"]) end
end

local function SpeedK() return math.min(1.25, 1 + (level - 1) * 0.05) end

local function ResetActors()
	pacman = NewMover(PAC_START[1], PAC_START[2], "LEFT", 7 * SpeedK())
	wanted = "LEFT"
	ghosts = {}
	for i, def in ipairs(GHOSTS) do
		local g
		if i == 1 then
			g = NewMover(HOUSE_EXIT[1], HOUSE_EXIT[2], "LEFT", 0)
			g.mode = "active"
		else
			g = NewMover(HOUSE_IN[1] + (i - 3) * 2, HOUSE_IN[2], "UP", 0)
			g.mode = "house"
			g.wait = math.max(0, def.release * (1 - (level - 1) * 0.15))
		end
		g.def = def
		ghosts[i] = g
	end
	modeIdx, modeT, frightT, eatCombo = 1, SCHEDULE[1], 0, 0
end

local function ResetDots()
	dots, dotsLeft = {}, 0
	for y = 0, MH - 1 do
		dots[y] = {}
		for x = 0, MW - 1 do
			local c = cells[y][x]
			if c == "." or c == "o" then dots[y][x] = c dotsLeft = dotsLeft + 1 end
		end
	end
end

local function NewGame()
	level, lives, score = 1, 3, 0
	ResetDots()
	ResetActors()
	state = "next"
	Message()
end

local function Scatter() return modeIdx <= #SCHEDULE and modeIdx % 2 == 1 end

local function Target(g)
	if g.mode == "eyes" then return HOUSE_EXIT[1], HOUSE_EXIT[2] end
	if Scatter() then return g.def.corner[1], g.def.corner[2] end
	local px, py = TileOf(pacman)
	local d = DIRS[pacman.dir]
	local name = g.def.name
	if name == "pink" then
		return px + d[1] * 4, py + d[2] * 4
	elseif name == "cyan" then
		local bx, by = TileOf(ghosts[1])
		local ax, ay = px + d[1] * 2, py + d[2] * 2
		return ax * 2 - bx, ay * 2 - by
	elseif name == "orange" then
		local gx, gy = TileOf(g)
		if (gx - px) ^ 2 + (gy - py) ^ 2 < 64 then return g.def.corner[1], g.def.corner[2] end
	end
	return px, py
end

local function GhostSpeed(g)
	local base = 6.6 * SpeedK()
	if g.mode == "eyes" then return 15 end
	if g.mode == "house" then return 0 end
	local x, y = TileOf(g)
	if y == TUNNEL_ROW and (x < 6 or x > 21) then return 3.5 end
	if g.fright then return 4 end
	return base
end

local function ChooseGhost(g)
	local opts = {}
	for _, name in ipairs(ORDER) do
		local d = DIRS[name]
		if name ~= OPP[g.dir] and GhostFree(g.tx + d[1], g.ty + d[2], g) then opts[#opts + 1] = name end
	end
	if #opts == 0 then
		local back = OPP[g.dir]
		local d = DIRS[back]
		if GhostFree(g.tx + d[1], g.ty + d[2], g) then return back end
		return nil
	end
	if g.fright and g.mode == "active" then return opts[math.random(#opts)] end
	local tx, ty = Target(g)
	local best, bd
	for _, name in ipairs(opts) do
		local d = DIRS[name]
		local dist = (g.tx + d[1] - tx) ^ 2 + (g.ty + d[2] - ty) ^ 2
		if not bd or dist < bd then best, bd = name, dist end
	end
	return best
end

local function Step(e, dt, choose, free)
	local left = dt
	for _ = 1, 3 do
		if not e.moving then
			local dir = choose(e)
			if not dir then return end
			local d = DIRS[dir]
			if not free(e.tx + d[1], e.ty + d[2], e) then return end
			e.dir = dir
			e.nx, e.ny, e.p, e.moving = e.tx + d[1], e.ty + d[2], 0, true
		end
		if e.speed <= 0 then return end
		e.p = e.p + e.speed * left
		if e.p < 1 then return end
		left = (e.p - 1) / e.speed
		e.tx, e.ty, e.p, e.moving = e.nx % MW, e.ny, 0, false
		if e.onTile then e.onTile(e) end
	end
end

local function ChoosePac(e)
	local d = DIRS[wanted]
	if PacFree(e.tx + d[1], e.ty + d[2]) then return wanted end
	d = DIRS[e.dir]
	if PacFree(e.tx + d[1], e.ty + d[2]) then return e.dir end
	return nil
end

local function EatAt(x, y)
	local dt = dots[y] and dots[y][x]
	if not dt then return end
	dots[y][x] = nil
	dotsLeft = dotsLeft - 1
	if dt == "o" then
		score = score + 50
		frightT = math.max(1.5, 6 - (level - 1) * 0.6)
		eatCombo = 0
		for _, g in ipairs(ghosts) do
			if g.mode == "active" then g.fright = true Reverse(g) end
		end
	else
		score = score + 10
	end
end

local function Render(t)
	for y = 0, MH - 1 do
		for x = 0, MW - 1 do
			local d = dotTex[y][x]
			if d then
				local v = dots and dots[y][x]
				if v == "o" then
					local s = 8 + math.sin(t * 8) * 1.5
					d:SetSize(s, s)
				end
				d:SetShown(v ~= nil)
			end
		end
	end
	-- pac: a yellow disc with a mouth that opens and closes towards where it goes
	local px, py = PosOf(pacman)
	pac:SetPoint("CENTER", canvas, "TOPLEFT", px * TS + TS / 2, -(py * TS + TS / 2))
	local open = (pacman.moving and state == "play") and (math.abs(math.sin(t * 14)) * 5 + 1) or 3
	local d = DIRS[pacman.dir]
	if d[1] ~= 0 then pac.mouth:SetSize(7, open) else pac.mouth:SetSize(open, 7) end
	pac.mouth:SetPoint("CENTER", pac, "CENTER", d[1] * 4, -d[2] * 4)
	pac:SetShown(state ~= "dead" or math.floor(t * 8) % 2 == 0)

	for i, gt in ipairs(ghostTex) do
		local g = ghosts[i]
		local x, y = PosOf(g)
		gt:SetPoint("CENTER", canvas, "TOPLEFT", x * TS + TS / 2, -(y * TS + TS / 2))
		local col = g.def.color
		local body = g.mode ~= "eyes"
		if g.fright and g.mode == "active" then
			col = BLUE
			if frightT < 1.8 and math.floor(t * 6) % 2 == 0 then col = { 0.95, 0.95, 0.95 } end
		end
		gt.head:SetVertexColor(col[1], col[2], col[3], 1)
		gt.skirt:SetColorTexture(col[1], col[2], col[3], 1)
		gt.head:SetShown(body) gt.skirt:SetShown(body)
		local scared = g.fright and g.mode == "active"
		gt.eyeL:SetShown(not scared) gt.eyeR:SetShown(not scared)
		gt.pupL:SetShown(not scared) gt.pupR:SetShown(not scared)
		gt.face:SetShown(scared)
		local gd = DIRS[g.dir] or DIRS.LEFT
		gt.pupL:SetPoint("CENTER", gt.eyeL, "CENTER", gd[1], -gd[2])
		gt.pupR:SetPoint("CENTER", gt.eyeR, "CENTER", gd[1], -gd[2])
	end
	hud:SetText(string.format("%s %d     %s %d     %s %d", L["Score"], score, L["Lives"], math.max(lives, 0), L["Level"], level))
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	cells = {}
	for y = 0, MH - 1 do
		cells[y] = {}
		local row = MAZE[y + 1]
		for x = 0, MW - 1 do cells[y][x] = row:sub(x + 1, x + 1) end
	end

	canvas = CreateFrame("Frame", nil, frame)
	canvas:SetPoint("TOPLEFT", CX, CY)
	canvas:SetSize(MW * TS, MH * TS)
	if canvas.SetClipsChildren then canvas:SetClipsChildren(true) end
	local bg = ns.Rect(canvas, { 0.01, 0.01, 0.04 }, "BACKGROUND")
	bg:SetAllPoints()

	-- walls: a dark fill with a bright edge on every side that faces the corridor
	local function IsWall(x, y)
		if y < 0 or y >= MH or x < 0 or x >= MW then return false end
		return cells[y][x] == "#"
	end
	local function Open(x, y)
		if y < 0 or y >= MH or x < 0 or x >= MW then return false end
		return cells[y][x] ~= "#"
	end
	for y = 0, MH - 1 do
		for x = 0, MW - 1 do
			if IsWall(x, y) then
				local f = ns.Rect(canvas, { 0.06, 0.08, 0.30 }, "BACKGROUND", 1)
				f:SetSize(TS, TS)
				f:SetPoint("TOPLEFT", x * TS, -y * TS)
				local edges = {
					{ 0, -1, "TOPLEFT", TS, 2, 0, 0 }, { 0, 1, "BOTTOMLEFT", TS, 2, 0, 0 },
					{ -1, 0, "TOPLEFT", 2, TS, 0, 0 }, { 1, 0, "TOPRIGHT", 2, TS, 0, 0 },
				}
				for _, e in ipairs(edges) do
					if Open(x + e[1], y + e[2]) and not ((x + e[1] < 0 or x + e[1] >= MW)) then
						local l = ns.Rect(canvas, { 0.25, 0.45, 1.00 }, "BACKGROUND", 2)
						l:SetSize(e[4], e[5])
						l:SetPoint(e[3], f, e[3], 0, 0)
					end
				end
			elseif cells[y][x] == "-" then
				local door = ns.Rect(canvas, { 1, 0.6, 0.85 }, "BACKGROUND", 2)
				door:SetSize(TS, 2)
				door:SetPoint("TOPLEFT", x * TS, -y * TS - TS / 2)
			end
		end
	end

	dotTex = {}
	for y = 0, MH - 1 do
		dotTex[y] = {}
		for x = 0, MW - 1 do
			local c = cells[y][x]
			local t
			if c == "." then
				t = ns.Rect(canvas, { 1, 0.85, 0.70 }, "ARTWORK")
				t:SetSize(2, 2)
			elseif c == "o" then
				t = ns.Disc(canvas, 8, { 1, 0.85, 0.70 }, "ARTWORK")
			end
			if t then
				t:SetPoint("CENTER", canvas, "TOPLEFT", x * TS + TS / 2, -(y * TS + TS / 2))
				dotTex[y][x] = t
			end
		end
	end

	pac = ns.Disc(canvas, 13, { 1, 0.9, 0.15 }, "ARTWORK", 2)
	pac.mouth = ns.Rect(canvas, { 0.01, 0.01, 0.04 }, "ARTWORK", 3)

	ghostTex = {}
	for i = 1, #GHOSTS do
		local g = CreateFrame("Frame", nil, canvas)
		g:SetSize(13, 13)
		g:SetFrameLevel(canvas:GetFrameLevel() + 2 + i)
		g.head = ns.Disc(g, 13, ns.C.white, "ARTWORK")
		g.head:SetPoint("TOP", 0, 0)
		g.skirt = ns.Rect(g, ns.C.white, "ARTWORK")
		g.skirt:SetSize(13, 6)
		g.skirt:SetPoint("BOTTOM", 0, 0)
		g.eyeL = ns.Rect(g, { 1, 1, 1 }, "ARTWORK", 1) g.eyeL:SetSize(4, 4) g.eyeL:SetPoint("CENTER", -3, 1)
		g.eyeR = ns.Rect(g, { 1, 1, 1 }, "ARTWORK", 1) g.eyeR:SetSize(4, 4) g.eyeR:SetPoint("CENTER", 3, 1)
		g.pupL = ns.Rect(g, { 0.1, 0.2, 0.9 }, "ARTWORK", 2) g.pupL:SetSize(2, 2)
		g.pupR = ns.Rect(g, { 0.1, 0.2, 0.9 }, "ARTWORK", 2) g.pupR:SetSize(2, 2)
		g.face = ns.Rect(g, { 1, 0.85, 0.7 }, "ARTWORK", 1) g.face:SetSize(7, 2) g.face:SetPoint("CENTER", 0, -2)
		ghostTex[i] = g
	end

	hud = ns.Text(frame, 11, ns.C.amber)
	hud:SetPoint("TOPLEFT", CX, -3)

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(canvas:GetFrameLevel() + 10)
	shade = ns.Rect(over, { 0, 0, 0, 0.7 }, "BACKGROUND")
	shade:SetPoint("TOPLEFT", CX, CY - 17 * TS + 10)
	shade:SetSize(MW * TS, 60)
	msg = ns.Text(over, 16, ns.C.amber)
	msg:SetPoint("TOP", shade, "TOP", 0, -10)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start()
	level, lives, score, clock = 1, 3, 0, 0
	ResetDots()
	ResetActors()
	state = "ready"
	Render(0)
	Message()
end

function G.Pause()
	if state == "play" then state = "pause" Message() end
end

function G.Stop() state = "ready" end

local function LeaveHouse(g)
	g.tx, g.ty, g.nx, g.ny, g.p, g.moving = HOUSE_EXIT[1], HOUSE_EXIT[2], HOUSE_EXIT[1], HOUSE_EXIT[2], 0, false
	g.mode, g.dir, g.fright = "active", "LEFT", false
end

function G.Update(dt)
	clock = (clock or 0) + dt
	if state == "dead" then
		deadT = deadT - dt
		if deadT <= 0 then
			if lives <= 0 then state = "over" else ResetActors() state = "play" end
			Message()
		end
		Render(clock)
		return
	end
	if state ~= "play" then Render(clock) return end

	-- scatter / chase schedule (stopped while the ghosts are blue)
	if frightT > 0 then
		frightT = frightT - dt
		if frightT <= 0 then for _, g in ipairs(ghosts) do g.fright = false end end
	elseif modeIdx <= #SCHEDULE then
		modeT = modeT - dt
		if modeT <= 0 then
			modeIdx = modeIdx + 1
			modeT = SCHEDULE[modeIdx] or 0
			for _, g in ipairs(ghosts) do if g.mode == "active" then Reverse(g) end end
		end
	end

	-- pac
	if pacman.moving and wanted == OPP[pacman.dir] then Reverse(pacman) end
	Step(pacman, dt, ChoosePac, function(x, y) return PacFree(x, y) end)
	local px, py = TileOf(pacman)
	EatAt(px, py)
	if dotsLeft <= 0 then
		level = level + 1
		score = score + 1000
		ResetDots()
		ResetActors()
		state = "next"
		Message()
		Render(clock)
		return
	end

	-- ghosts
	for _, g in ipairs(ghosts) do
		if g.mode == "house" then
			g.wait = g.wait - dt
			if g.wait <= 0 then LeaveHouse(g) end
		else
			g.speed = GhostSpeed(g)
			Step(g, dt, ChooseGhost, GhostFree)
			if g.mode == "eyes" and not g.moving and g.tx == HOUSE_EXIT[1] and g.ty == HOUSE_EXIT[2] then
				g.mode, g.wait = "house", 1
				g.tx, g.ty, g.nx, g.ny = HOUSE_IN[1], HOUSE_IN[2], HOUSE_IN[1], HOUSE_IN[2]
			end
		end
	end

	-- collisions
	local ax, ay = PosOf(pacman)
	for _, g in ipairs(ghosts) do
		if g.mode == "active" then
			local gx, gy = PosOf(g)
			if math.abs(gx - ax) < 0.6 and math.abs(gy - ay) < 0.6 then
				if g.fright then
					eatCombo = eatCombo + 1
					score = score + 100 * 2 ^ eatCombo
					g.mode, g.fright = "eyes", false
				else
					lives = lives - 1
					state, deadT = "dead", 1.6
					Message()
					break
				end
			end
		end
	end
	Render(clock)
end

local ALIAS = { W = "UP", S = "DOWN", A = "LEFT", D = "RIGHT" }

function G.KeyDown(key)
	key = ALIAS[key] or key
	if DIRS[key] then
		wanted = key
		if state == "next" then state = "play" Message() end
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

ns.RegisterGame("maze", G)
