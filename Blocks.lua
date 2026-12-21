-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Blocks: the falling-pieces puzzle. 10x20 board, 7-piece bag, ghost piece,
-- held-key repeat, levels every 10 lines.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local COLS, ROWS, CELL = 10, 20, 16
local BOARD_X, BOARD_Y = 36, -20

-- carved stone blocks, tinted: frost, sandstone, amethyst, moss, red clay, slate, ochre
local COLORS = {
	{ 0.55, 0.85, 0.95 }, -- I
	{ 1.00, 0.85, 0.45 }, -- O
	{ 0.78, 0.55, 1.00 }, -- T
	{ 0.55, 0.90, 0.50 }, -- S
	{ 1.00, 0.50, 0.45 }, -- Z
	{ 0.50, 0.65, 1.00 }, -- J
	{ 1.00, 0.65, 0.35 }, -- L
}
local EMPTY = { 0.10, 0.10, 0.16 }

-- n = size of the rotation box; cells are {x, y} with y going down
local PIECES = {
	{ n = 4, { 0, 1 }, { 1, 1 }, { 2, 1 }, { 3, 1 } },
	{ n = 2, { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } },
	{ n = 3, { 1, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } },
	{ n = 3, { 1, 0 }, { 2, 0 }, { 0, 1 }, { 1, 1 } },
	{ n = 3, { 0, 0 }, { 1, 0 }, { 1, 1 }, { 2, 1 } },
	{ n = 3, { 0, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } },
	{ n = 3, { 2, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } },
}
local LINE_POINTS = { 100, 300, 500, 800 }

local G = { name = "Blocks", desc = "Fit the falling pieces and clear lines.",
	help = "Left/Right: move\nUp: rotate\nDown: drop faster\nSpace: drop\nP: pause" }
-- the footer has one line; the long help shows beside the board
local SIDE_HELP = G.help
G.help = "P: pause"

local frame, cells, preview, scoreText, linesText, levelText, msg, msg2
local grid, bag
local state -- "ready", "play", "pause", "over"
local piece -- { kind, cells = {{x,y}...}, n, x, y }
local nextKind
local score, lines, level
local fallTimer
local held = {} -- key -> { t = time held, rep = repeat timer }

local function NewGrid()
	grid = {}
	for r = 1, ROWS do
		grid[r] = {}
		for c = 1, COLS do grid[r][c] = 0 end
	end
end

local function NextFromBag()
	if not bag or #bag == 0 then
		bag = { 1, 2, 3, 4, 5, 6, 7 }
		for i = #bag, 2, -1 do
			local j = math.random(i)
			bag[i], bag[j] = bag[j], bag[i]
		end
	end
	return table.remove(bag)
end

local function CopyCells(kind)
	local p, out = PIECES[kind], {}
	for i = 1, 4 do out[i] = { p[i][1], p[i][2] } end
	return out
end

local function Fits(pcells, px, py)
	for i = 1, 4 do
		local c, r = px + pcells[i][1] + 1, py + pcells[i][2] + 1
		if c < 1 or c > COLS or r > ROWS then return false end
		if r >= 1 and grid[r][c] ~= 0 then return false end
	end
	return true
end

local function Rotated(pcells, n)
	local out = {}
	for i = 1, 4 do out[i] = { n - 1 - pcells[i][2], pcells[i][1] } end
	return out
end

local function GravityInterval()
	return math.max(0.07, 0.8 - (level - 1) * 0.07)
end

local function Spawn()
	local kind = nextKind or NextFromBag()
	nextKind = NextFromBag()
	local n = PIECES[kind].n
	piece = { kind = kind, cells = CopyCells(kind), n = n, x = math.floor((COLS - n) / 2), y = 0 }
	if kind == 1 then piece.y = -1 end
	fallTimer = 0
	if not Fits(piece.cells, piece.x, piece.y) then
		state = "over"
		piece = nil
	end
end

local function Lock()
	for i = 1, 4 do
		local c, r = piece.x + piece.cells[i][1] + 1, piece.y + piece.cells[i][2] + 1
		if r < 1 then state = "over" piece = nil return end
		grid[r][c] = piece.kind
	end
	-- clear full rows
	local cleared, r = 0, ROWS
	while r >= 1 do
		local full = true
		for c = 1, COLS do if grid[r][c] == 0 then full = false break end end
		if full then
			table.remove(grid, r)
			local row = {}
			for c = 1, COLS do row[c] = 0 end
			table.insert(grid, 1, row)
			cleared = cleared + 1
		else
			r = r - 1
		end
	end
	if cleared > 0 then
		score = score + LINE_POINTS[cleared] * level
		lines = lines + cleared
		level = math.floor(lines / 10) + 1
	end
	Spawn()
end

local function Move(dx, dy)
	if piece and Fits(piece.cells, piece.x + dx, piece.y + dy) then
		piece.x, piece.y = piece.x + dx, piece.y + dy
		return true
	end
	return false
end

local function Rotate()
	if not piece or piece.n == 2 then return end
	local rc = Rotated(piece.cells, piece.n)
	for _, kick in ipairs({ 0, -1, 1, -2, 2 }) do
		if Fits(rc, piece.x + kick, piece.y) then
			piece.cells, piece.x = rc, piece.x + kick
			return
		end
	end
end

local function Drop()
	if not piece then return end
	local d = 0
	while Move(0, 1) do d = d + 1 end
	score = score + d * 2
	Lock()
end

local function GhostY()
	local y = piece.y
	while Fits(piece.cells, piece.x, y + 1) do y = y + 1 end
	return y
end

local function SetCell(t, col, a)
	if col == EMPTY then
		ns.PuzzleSprite(t, "wall")
		t:SetVertexColor(1, 1, 1, 1)
	else
		ns.PuzzleSprite(t, "stone")
		t:SetVertexColor(col[1], col[2], col[3], a or 1)
	end
end

local function Render()
	for r = 1, ROWS do
		for c = 1, COLS do
			local k = grid[r][c]
			SetCell(cells[r][c], k == 0 and EMPTY or COLORS[k])
		end
	end
	if piece then
		local gy = GhostY()
		local col = COLORS[piece.kind]
		for i = 1, 4 do
			local c, r = piece.x + piece.cells[i][1] + 1, gy + piece.cells[i][2] + 1
			if r >= 1 then SetCell(cells[r][c], col, 0.35) end
		end
		for i = 1, 4 do
			local c, r = piece.x + piece.cells[i][1] + 1, piece.y + piece.cells[i][2] + 1
			if r >= 1 then SetCell(cells[r][c], col) end
		end
	end
	-- next piece
	for y = 1, 4 do for x = 1, 4 do preview[y][x]:Hide() end end
	if nextKind then
		local p = PIECES[nextKind]
		for i = 1, 4 do
			local t = preview[p[i][2] + 1][p[i][1] + 1]
			SetCell(t, COLORS[nextKind])
			t:Show()
		end
	end
	scoreText:SetText(score)
	linesText:SetText(lines)
	levelText:SetText(level)

	if state == "ready" then
		msg:SetText(L["Blocks"]) msg2:SetText(L["Space to start"])
	elseif state == "pause" then
		msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "over" then
		msg:SetText(L["Game over"]) msg2:SetText(L["Space to play again"])
	else
		msg:SetText("") msg2:SetText("")
	end
end

local function NewGame()
	NewGrid()
	bag, nextKind = nil, nil
	score, lines, level = 0, 0, 1
	held = {}
	state = "play"
	Spawn()
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	border:SetPoint("TOPLEFT", BOARD_X - 3, BOARD_Y + 3)
	border:SetSize(COLS * CELL + 6, ROWS * CELL + 6)
	ns.Box(border, ns.C.bg, ns.C.cyan, 2)

	-- the cells live in a frame above the border's backdrop, or the backdrop would cover them
	local board = CreateFrame("Frame", nil, frame)
	board:SetAllPoints()
	board:SetFrameLevel(border:GetFrameLevel() + 2)

	cells = {}
	for r = 1, ROWS do
		cells[r] = {}
		for c = 1, COLS do
			local t = board:CreateTexture(nil, "ARTWORK")
			t:SetSize(CELL - 1, CELL - 1)
			t:SetPoint("TOPLEFT", BOARD_X + (c - 1) * CELL, BOARD_Y - (r - 1) * CELL)
			cells[r][c] = t
		end
	end

	local sx = BOARD_X + COLS * CELL + 22
	local function Label(text, y)
		local l = ns.Text(frame, 11, ns.C.dim)
		l:SetPoint("TOPLEFT", sx, y)
		l:SetText(L[text])
		local v = ns.Text(frame, 16, ns.C.amber)
		v:SetPoint("TOPLEFT", sx, y - 14)
		return v
	end

	local nl = ns.Text(frame, 11, ns.C.dim)
	nl:SetPoint("TOPLEFT", sx, BOARD_Y)
	nl:SetText(L["Next"])
	preview = {}
	for y = 1, 4 do
		preview[y] = {}
		for x = 1, 4 do
			local t = frame:CreateTexture(nil, "ARTWORK")
			t:SetSize(13, 13)
			t:SetPoint("TOPLEFT", sx + (x - 1) * 14, BOARD_Y - 18 - (y - 1) * 14)
			preview[y][x] = t
		end
	end

	scoreText = Label("Score", BOARD_Y - 90)
	linesText = Label("Lines", BOARD_Y - 130)
	levelText = Label("Level", BOARD_Y - 170)

	local help = ns.Text(frame, 10, ns.C.dim)
	help:SetPoint("TOPLEFT", sx, BOARD_Y - 220)
	help:SetJustifyH("LEFT")
	help:SetSpacing(3)
	help:SetText(L[SIDE_HELP])

	-- message over the board
	local shade = ns.Rect(board, { 0, 0, 0, 0.6 }, "OVERLAY", -1)
	shade:SetPoint("TOPLEFT", BOARD_X, BOARD_Y - 120)
	shade:SetSize(COLS * CELL, 70)
	msg = ns.Text(board, 16, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -14)
	msg2 = ns.Text(board, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -10)
	frame.shade = shade

	NewGrid()
	score, lines, level = 0, 0, 1
	return frame
end

function G.Start()
	state = "ready"
	piece, nextKind = nil, nil
	NewGrid()
	score, lines, level = 0, 0, 1
	held = {}
	Render()
	frame.shade:Show()
end

function G.Pause()
	if state == "play" then state = "pause" held = {} end
end

function G.Stop()
	held = {}
	state = "ready"
end

local REPEAT_DELAY, REPEAT_RATE = 0.17, 0.05

function G.Update(dt)
	if state == "play" then
		-- held left/right repeat
		for key, h in pairs(held) do
			if key == "LEFT" or key == "RIGHT" then
				h.t = h.t + dt
				if h.t >= REPEAT_DELAY then
					h.rep = h.rep + dt
					while h.rep >= REPEAT_RATE do
						h.rep = h.rep - REPEAT_RATE
						Move(key == "LEFT" and -1 or 1, 0)
					end
				end
			end
		end
		fallTimer = fallTimer + dt
		local interval = held.DOWN and 0.04 or GravityInterval()
		while piece and fallTimer >= interval do
			fallTimer = fallTimer - interval
			if Move(0, 1) then
				if held.DOWN then score = score + 1 end
			else
				Lock()
			end
		end
	end
	frame.shade:SetShown(state ~= "play")
	Render()
end

local ALIAS = { A = "LEFT", D = "RIGHT", W = "UP", S = "DOWN" }

function G.KeyDown(key)
	key = ALIAS[key] or key
	if state ~= "play" then
		if key == "SPACE" or key == "ENTER" then
			if state == "pause" then state = "play" else NewGame() end
			return true
		end
		if key == "P" and state == "pause" then state = "play" return true end
		return key == "LEFT" or key == "RIGHT" or key == "UP" or key == "DOWN" or key == "P"
	end
	if key == "LEFT" then Move(-1, 0) held.LEFT = { t = 0, rep = 0 } held.RIGHT = nil
	elseif key == "RIGHT" then Move(1, 0) held.RIGHT = { t = 0, rep = 0 } held.LEFT = nil
	elseif key == "UP" then Rotate()
	elseif key == "DOWN" then held.DOWN = { t = 0, rep = 0 } fallTimer = 0.04
	elseif key == "SPACE" then Drop()
	elseif key == "P" then state = "pause" held = {}
	else return false end
	return true
end

function G.KeyUp(key)
	key = ALIAS[key] or key
	held[key] = nil
end

ns.RegisterGame("blocks", G)
