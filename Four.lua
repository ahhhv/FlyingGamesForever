-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Four in a Row: drop discs into a 7x6 board and get four in a line before the
-- computer does. Three levels: the computer looks 2, 4 or 7 moves ahead
-- (negamax with alpha-beta), thinking a little every frame so the game never
-- stutters.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local COLS, ROWS = 7, 6
local CELL, DISC = 42, 34
local BX = (ns.AREA_W - COLS * CELL) / 2
local HOVER_Y = -48            -- top of the row where the disc waits
local BY = -92                 -- top of the board
local ORDER = { 4, 3, 5, 2, 6, 1, 7 }
local LEVELS = {
	{ name = "Easy", depth = 2, slip = 0.3 },
	{ name = "Normal", depth = 4, slip = 0 },
	{ name = "Hard", depth = 7, slip = 0 },
}
local NODES_PER_FRAME = 600
local THINK_MIN = 0.45

local YOU, CPU = 1, 2
local COLOR = { ns.C.amber, ns.C.pink }

local G = { name = "Four in a Row", desc = "Line up four discs before the computer does.",
	help = "Click a column or Left/Right and Space   1/2/3: level   T: who starts" }

local frame, hud, lvlBtns, startBtn, holes, discs, ghost, falling, rings, msg, msg2, shade
local grid, heights, turn, state, levelNo, cpuStarts, col, wins, losses
local drop, thinker, thinkT, choice, winLine

--------------------------------------------------------------------------------
-- board logic (shared by the game and the computer)
--------------------------------------------------------------------------------

local function Idx(c, r) return (r - 1) * COLS + c end

-- four in a line through the disc just played at (c, r)?
local DIRS = { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 1, -1 } }
local function LineAt(g, c, r)
	local who = g[Idx(c, r)]
	for _, d in ipairs(DIRS) do
		local line = { { c, r } }
		for s = -1, 1, 2 do
			local x, y = c + d[1] * s, r + d[2] * s
			while x >= 1 and x <= COLS and y >= 1 and y <= ROWS and g[Idx(x, y)] == who do
				line[#line + 1] = { x, y }
				x, y = x + d[1] * s, y + d[2] * s
			end
		end
		if #line >= 4 then return line end
	end
end

-- every window of four cells, for the computer's judgement of a position
local WINDOWS = {}
for r = 1, ROWS do
	for c = 1, COLS do
		for _, d in ipairs(DIRS) do
			local ec, er = c + d[1] * 3, r + d[2] * 3
			if ec >= 1 and ec <= COLS and er >= 1 and er <= ROWS then
				local w = {}
				for k = 0, 3 do w[#w + 1] = Idx(c + d[1] * k, r + d[2] * k) end
				WINDOWS[#WINDOWS + 1] = w
			end
		end
	end
end

local function Evaluate(g, me)
	local other = 3 - me
	local score = 0
	for r = 1, ROWS do
		local v = g[Idx(4, r)]
		if v == me then score = score + 3 elseif v == other then score = score - 3 end
	end
	for _, w in ipairs(WINDOWS) do
		local mine, theirs = 0, 0
		for k = 1, 4 do
			local v = g[w[k]]
			if v == me then mine = mine + 1 elseif v == other then theirs = theirs + 1 end
		end
		if theirs == 0 then
			if mine == 3 then score = score + 5 elseif mine == 2 then score = score + 2 end
		elseif mine == 0 then
			if theirs == 3 then score = score - 4 elseif theirs == 2 then score = score - 1 end
		end
	end
	return score
end

local WIN = 100000
local nodes

local function Negamax(g, h, depth, alpha, beta, me)
	nodes = nodes + 1
	if nodes % NODES_PER_FRAME == 0 then coroutine.yield() end
	if depth == 0 then return Evaluate(g, me) end
	local best, any = -math.huge, false
	for _, c in ipairs(ORDER) do
		if h[c] < ROWS then
			any = true
			local r = h[c] + 1
			g[Idx(c, r)] = me h[c] = r
			local score
			if LineAt(g, c, r) then score = WIN + depth
			else score = -Negamax(g, h, depth - 1, -beta, -alpha, 3 - me) end
			g[Idx(c, r)] = nil h[c] = r - 1
			if score > best then best = score end
			if best > alpha then alpha = best end
			if alpha >= beta then break end
		end
	end
	if not any then return 0 end
	return best
end

-- the computer's move (runs as a coroutine; returns a column)
local function Think(level)
	local g, h = {}, {}
	for k, v in pairs(grid) do g[k] = v end
	for c = 1, COLS do h[c] = heights[c] end
	nodes = 0
	local moves = {}
	for _, c in ipairs(ORDER) do if h[c] < ROWS then moves[#moves + 1] = c end end
	-- always take a win; the easy level sometimes plays any column
	for _, c in ipairs(moves) do
		local r = h[c] + 1
		g[Idx(c, r)] = CPU
		local won = LineAt(g, c, r)
		g[Idx(c, r)] = nil
		if won then return c end
	end
	if math.random() < level.slip then return moves[math.random(#moves)] end
	local best, bestScore = {}, -math.huge
	for _, c in ipairs(moves) do
		local r = h[c] + 1
		g[Idx(c, r)] = CPU h[c] = r
		local score = -Negamax(g, h, level.depth - 1, -math.huge, math.huge, YOU)
		g[Idx(c, r)] = nil h[c] = r - 1
		if score > bestScore then best, bestScore = { c }, score
		elseif score == bestScore then best[#best + 1] = c end
	end
	return best[math.random(#best)]
end

--------------------------------------------------------------------------------
-- game
--------------------------------------------------------------------------------

local function CellXY(c, r)
	return BX + (c - 1) * CELL + CELL / 2, BY - (ROWS - r) * CELL - CELL / 2
end

local function Message()
	local show = state == "won" or state == "lost" or state == "draw"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "won" then msg:SetText(L["You win!"])
	elseif state == "lost" then msg:SetText(L["The computer wins"])
	elseif state == "draw" then msg:SetText(L["A draw"]) end
	msg2:SetText(L["Space or click: play again"])
end

local function Paint()
	for c = 1, COLS do
		for r = 1, ROWS do
			local d = discs[Idx(c, r)]
			local v = grid[Idx(c, r)]
			if v then
				local k = COLOR[v]
				d:SetVertexColor(k[1], k[2], k[3], 1)
				d:Show()
			else
				d:Hide()
			end
		end
	end
	for i, ring in ipairs(rings) do
		local p = winLine and winLine[i]
		if p then
			local x, y = CellXY(p[1], p[2])
			ring:ClearAllPoints()
			ring:SetPoint("CENTER", frame, "TOPLEFT", x, y)
			ring:Show()
		else
			ring:Hide()
		end
	end
	local who = turn == YOU and L["Your turn"] or L["Thinking..."]
	if state ~= "play" then who = "" end
	hud:SetText(string.format("%s %d - %d %s   %s", L["You"], wins, losses, L["CPU"], who))
	startBtn.label:SetText(cpuStarts and L["CPU starts"] or L["You start"])
	for i, b in ipairs(lvlBtns) do b.label:SetTextColor(i == levelNo and 1 or 0.6, i == levelNo and 0.75 or 0.6, i == levelNo and 0.2 or 0.7) end
end

local function StartThinking()
	thinker = coroutine.create(Think)
	thinkT, choice = 0, nil
end

local function NewGame()
	grid, heights = {}, {}
	for c = 1, COLS do heights[c] = 0 end
	state, drop, thinker, winLine = "play", nil, nil, nil
	col = col or 4
	turn = cpuStarts and CPU or YOU
	falling:Hide()
	if turn == CPU then StartThinking() end
	Message()
	Paint()
end

local function Drop(c, who)
	if heights[c] >= ROWS then return false end
	local r = heights[c] + 1
	heights[c] = r                                  -- taken now, shown on landing
	local x, y = CellXY(c, r)
	drop = { c = c, r = r, who = who, x = x, y = HOVER_Y - DISC / 2, ty = y, v = 0 }
	local k = COLOR[who]
	falling:SetVertexColor(k[1], k[2], k[3], 1)
	falling:Show()
	return true
end

local function Landed()
	local d = drop
	drop = nil
	falling:Hide()
	grid[Idx(d.c, d.r)] = d.who
	ns.Sound("Pop")
	local line = LineAt(grid, d.c, d.r)
	if line then
		winLine = line
		if d.who == YOU then state = "won" wins = wins + 1 ns.Sound("Win")
		else state = "lost" losses = losses + 1 end
		Message()
	else
		local full = true
		for c = 1, COLS do if heights[c] < ROWS then full = false end end
		if full then state = "draw" Message()
		else
			turn = 3 - d.who
			if turn == CPU then StartThinking() end
		end
	end
	Paint()
end

local function PlayerDrop(c)
	if state ~= "play" or turn ~= YOU or drop then return end
	if Drop(c, YOU) then turn = 0 Paint() end
end

local function SetLevel(i)
	levelNo = i
	NewGame()
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()
	wins, losses, levelNo, cpuStarts = 0, 0, 2, false

	hud = ns.Text(frame, 11, ns.C.amber)
	hud:SetPoint("TOPLEFT", 10, -8)

	lvlBtns = {}
	for i, l in ipairs(LEVELS) do
		local b = ns.Button(frame, L[l.name], 58, 18, function() SetLevel(i) end, ns.C.dim)
		b:SetPoint("TOPLEFT", frame, "TOPLEFT", 10 + (i - 1) * 62, -24)
		lvlBtns[i] = b
	end
	startBtn = ns.Button(frame, "", 110, 18, function() cpuStarts = not cpuStarts NewGame() end, ns.C.cyan)
	startBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -24)

	-- the board: a blue panel with holes; discs sit in the holes
	local board = CreateFrame("Frame", nil, frame)
	board:SetPoint("TOPLEFT", BX - 6, BY + 6)
	board:SetSize(COLS * CELL + 12, ROWS * CELL + 12)
	local panel = ns.Rect(board, { 0.12, 0.22, 0.62 }, "BACKGROUND")
	panel:SetAllPoints()
	local rim = ns.Rect(board, { 0.25, 0.40, 0.90 }, "BACKGROUND", 1)
	rim:SetPoint("TOPLEFT") rim:SetPoint("TOPRIGHT") rim:SetHeight(3)
	holes, discs = {}, {}
	for c = 1, COLS do
		for r = 1, ROWS do
			local x, y = CellXY(c, r)
			local h = ns.Disc(board, DISC, { 0.03, 0.03, 0.08 }, "BORDER")
			h:SetPoint("CENTER", frame, "TOPLEFT", x, y)
			holes[Idx(c, r)] = h
			local d = ns.Disc(board, DISC - 4, ns.C.white, "ARTWORK")
			d:SetPoint("CENTER", frame, "TOPLEFT", x, y)
			d:Hide()
			discs[Idx(c, r)] = d
		end
	end
	rings = {}
	for i = 1, 7 do
		local ring = ns.Disc(board, DISC - 16, ns.C.white, "OVERLAY")
		ring:Hide()
		rings[i] = ring
	end

	-- the disc waiting above the board, and the one falling
	ghost = ns.Disc(frame, DISC - 4, COLOR[YOU], "ARTWORK")
	falling = ns.Disc(frame, DISC - 4, ns.C.white, "ARTWORK")
	falling:Hide()

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 20)
	shade = ns.Rect(over, { 0, 0, 0, 0.8 }, "BACKGROUND")
	shade:SetPoint("LEFT", 0, -10) shade:SetPoint("RIGHT", 0, -10) shade:SetHeight(60)
	msg = ns.Text(over, 16, ns.C.amber)
	msg:SetPoint("TOP", shade, "TOP", 0, -10)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start() NewGame() end
function G.Stop() thinker = nil end
function G.Restart() NewGame() end
function G.IsOver() return state ~= "play" end

function G.Update(dt)
	-- the column under the mouse
	local mx, my = ns.Cursor(frame)
	if mx and my and my > -HOVER_Y - 10 then
		local c = math.floor((mx - BX) / CELL) + 1
		if c >= 1 and c <= COLS then col = c end
	end
	local gx = BX + (col - 1) * CELL + CELL / 2
	ghost:ClearAllPoints()
	ghost:SetPoint("CENTER", frame, "TOPLEFT", gx, HOVER_Y - DISC / 2)
	ghost:SetShown(state == "play" and turn == YOU and not drop)

	if drop then
		drop.v = drop.v + 1400 * dt
		drop.y = drop.y - drop.v * dt
		if drop.y <= drop.ty then
			drop.y = drop.ty
			falling:ClearAllPoints()
			falling:SetPoint("CENTER", frame, "TOPLEFT", drop.x, drop.y)
			Landed()
		else
			falling:ClearAllPoints()
			falling:SetPoint("CENTER", frame, "TOPLEFT", drop.x, drop.y)
		end
		return
	end

	if thinker and state == "play" then
		thinkT = thinkT + dt
		if not choice then
			local ok, result = coroutine.resume(thinker, LEVELS[levelNo])
			if not ok then thinker = nil error(result) end
			if coroutine.status(thinker) == "dead" then choice = result end
		end
		if choice and thinkT >= THINK_MIN then
			local c = choice
			thinker, choice = nil, nil
			turn = 0
			Drop(c, CPU)
		end
	end
end

function G.KeyDown(key)
	local n = tonumber(key)
	if n and LEVELS[n] then SetLevel(n) return true end
	if key == "T" then cpuStarts = not cpuStarts NewGame() return true end
	if state ~= "play" then
		if key == "SPACE" or key == "ENTER" or key == "CLICK" then NewGame() return true end
		return key == "LEFT" or key == "RIGHT" or key == "DOWN"
	end
	if key == "LEFT" or key == "A" then col = math.max(1, (col or 4) - 1) return true end
	if key == "RIGHT" or key == "D" then col = math.min(COLS, (col or 4) + 1) return true end
	if key == "SPACE" or key == "DOWN" or key == "ENTER" or key == "S" then PlayerDrop(col) return true end
	if key == "CLICK" then
		local mx = ns.Cursor(frame)
		if mx then
			local c = math.floor((mx - BX) / CELL) + 1
			if c >= 1 and c <= COLS then col = c PlayerDrop(c) end
		end
		return true
	end
	return false
end

function G.KeyUp() end

ns.RegisterGame("four", G)
