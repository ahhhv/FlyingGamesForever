-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Crates: push every crate onto a goal. Levels: Microban by David W. Skinner
-- (CratesLevels.lua). Solved levels are remembered and you can pick any level
-- up to the first one you haven't solved.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local AW, AH = ns.AREA_W, 318      -- room for the board (the HUD sits above)
local MAX_TILE = 28
local PER_PAGE, COLS = 40, 8

local G = { name = "Crates", desc = "Push every crate onto a goal.",
	help = "Arrows: move   Z: undo   L: levels" }

local COL = {
	wall = { 0.32, 0.34, 0.48 }, wallHi = { 0.46, 0.48, 0.64 },
	floor = { 0.10, 0.10, 0.16 }, goal = { 1.00, 0.75, 0.20 },
	crate = { 0.72, 0.46, 0.22 }, crateLine = { 0.48, 0.28, 0.12 },
	done = { 0.30, 0.85, 0.45 }, doneLine = { 0.15, 0.55, 0.25 },
}

local frame, board, hud, tiles, crateTex, player, msg, msg2, shade
local picker, pickBtns, pageText, page
local state, levelNo, walls, floor, goals, crates, px, py, w, h, ts, ox, oy, moves, pushes, history

local function Save()
	FlyingGamesForeverDB.crates = FlyingGamesForeverDB.crates or { done = {} }
	return FlyingGamesForeverDB.crates
end

local function Unlocked(n)
	local s = Save()
	if s.done[n] then return true end
	-- every level up to the first unsolved one
	for i = 1, n - 1 do if not s.done[i] then return false end end
	return true
end

local function FirstUnsolved()
	local s = Save()
	for i = 1, #ns.CRATE_LEVELS do if not s.done[i] then return i end end
	return 1
end

local function K(x, y) return y * 64 + x end

local function Load(n)
	levelNo = n
	local rows = ns.CRATE_LEVELS[n]
	walls, goals, crates, floor = {}, {}, {}, {}
	w, h = 0, #rows
	for y, row in ipairs(rows) do
		w = math.max(w, #row)
		for x = 1, #row do
			local c = row:sub(x, x)
			local k = K(x, y)
			if c == "#" then walls[k] = true end
			if c == "." or c == "*" or c == "+" then goals[k] = true end
			if c == "$" or c == "*" then crates[k] = true end
			if c == "@" or c == "+" then px, py = x, y end
		end
	end
	-- the floor is what the player can reach (the rest of the spaces are outside)
	local stack = { { px, py } }
	floor[K(px, py)] = true
	while #stack > 0 do
		local p = table.remove(stack)
		for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
			local nx, ny = p[1] + d[1], p[2] + d[2]
			local k = K(nx, ny)
			if nx >= 1 and ny >= 1 and nx <= w and ny <= h and not walls[k] and not floor[k] then
				floor[k] = true
				stack[#stack + 1] = { nx, ny }
			end
		end
	end
	ts = math.min(MAX_TILE, math.floor(AW / w), math.floor(AH / h))
	ox = math.floor((AW - w * ts) / 2)
	oy = -30 - math.floor((AH - h * ts) / 2)
	moves, pushes, history = 0, 0, {}
end

local function Solved()
	for k in pairs(crates) do if not goals[k] then return false end end
	return true
end

local function Message()
	local show = state == "won" or state == "ready"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "won" then
		msg:SetText(L["Level solved!"])
		msg2:SetText(levelNo < #ns.CRATE_LEVELS and L["Space: next level"] or L["You've solved them all!"])
	elseif state == "ready" then
		msg:SetText(L["Crates"]) msg2:SetText(L["Space to start"])
	end
end

local function Box(t, c, line)
	t:SetColorTexture(c[1], c[2], c[3], 1)
	t.l1:SetColorTexture(line[1], line[2], line[3], 1)
	t.l2:SetColorTexture(line[1], line[2], line[3], 1)
end

local function Render()
	local used = 0
	for y = 1, h do
		for x = 1, w do
			local k = K(x, y)
			if walls[k] or floor[k] then
				used = used + 1
				local t = tiles[used]
				if not t then
					t = ns.Rect(board, ns.C.white, "BACKGROUND")
					t.hi = ns.Rect(board, ns.C.white, "BACKGROUND", 1)
					t.goal = ns.Disc(board, 8, COL.goal, "BORDER")
					tiles[used] = t
				end
				t:SetSize(ts, ts)
				t:SetPoint("TOPLEFT", board, "TOPLEFT", ox + (x - 1) * ts, oy - (y - 1) * ts)
				if walls[k] then
					t:SetColorTexture(COL.wall[1], COL.wall[2], COL.wall[3], 1)
					t.hi:SetColorTexture(COL.wallHi[1], COL.wallHi[2], COL.wallHi[3], 1)
					t.hi:SetPoint("TOPLEFT", t, "TOPLEFT")
					t.hi:SetSize(ts, math.max(2, math.floor(ts / 6)))
					t.hi:Show()
					t.goal:Hide()
				else
					t:SetColorTexture(COL.floor[1], COL.floor[2], COL.floor[3], 1)
					t.hi:Hide()
					t.goal:SetSize(ts * 0.4, ts * 0.4)
					t.goal:SetPoint("CENTER", t, "CENTER")
					t.goal:SetShown(goals[k] and true or false)
				end
				t:Show()
			end
		end
	end
	for i = used + 1, #tiles do tiles[i]:Hide() tiles[i].hi:Hide() tiles[i].goal:Hide() end

	local n = 0
	for k in pairs(crates) do
		n = n + 1
		local t = crateTex[n]
		if not t then
			t = ns.Rect(board, ns.C.white, "ARTWORK")
			t.l1 = ns.Rect(board, ns.C.white, "ARTWORK", 1)
			t.l2 = ns.Rect(board, ns.C.white, "ARTWORK", 1)
			crateTex[n] = t
		end
		local x, y = k % 64, math.floor(k / 64)
		local s = ts - 4
		t:SetSize(s, s)
		t:SetPoint("TOPLEFT", board, "TOPLEFT", ox + (x - 1) * ts + 2, oy - (y - 1) * ts - 2)
		if goals[k] then Box(t, COL.done, COL.doneLine) else Box(t, COL.crate, COL.crateLine) end
		-- planks: a frame line top and bottom
		t.l1:SetPoint("TOPLEFT", t, "TOPLEFT") t.l1:SetSize(s, 2)
		t.l2:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT") t.l2:SetSize(s, 2)
		t:Show() t.l1:Show() t.l2:Show()
	end
	for i = n + 1, #crateTex do crateTex[i]:Hide() crateTex[i].l1:Hide() crateTex[i].l2:Hide() end

	player:SetSize(ts - 4, ts - 4)
	player:SetPoint("TOPLEFT", board, "TOPLEFT", ox + (px - 1) * ts + 2, oy - (py - 1) * ts - 2)
	player.eyes:SetSize(math.max(4, ts * 0.45), math.max(2, ts * 0.12))

	hud:SetText(string.format("%s %d/%d     %s %d     %s %d", L["Level"], levelNo, #ns.CRATE_LEVELS,
		L["Moves"], moves, L["Pushes"], pushes))
end

local function Try(dx, dy)
	local nx, ny = px + dx, py + dy
	local k = K(nx, ny)
	if walls[k] then return end
	if crates[k] then
		local bk = K(nx + dx, ny + dy)
		if walls[bk] or crates[bk] then return end
		history[#history + 1] = { px, py, k, bk }
		crates[k], crates[bk] = nil, true
		pushes = pushes + 1
	else
		history[#history + 1] = { px, py }
	end
	px, py = nx, ny
	moves = moves + 1
	if Solved() then
		Save().done[levelNo] = true
		state = "won"
		Message()
	end
end

local function Undo()
	local u = table.remove(history)
	if not u then return end
	px, py = u[1], u[2]
	if u[3] then crates[u[4]], crates[u[3]] = nil, true pushes = pushes - 1 end
	moves = moves - 1
end

local function Play(n)
	Load(n)
	picker:Hide()
	board:Show()
	state = "play"
	Message()
	Render()
end

-- level picker
local function ShowPage()
	local total = #ns.CRATE_LEVELS
	local pages = math.ceil(total / PER_PAGE)
	page = math.max(1, math.min(pages, page))
	for i, b in ipairs(pickBtns) do
		local n = (page - 1) * PER_PAGE + i
		if n <= total then
			b.n = n
			b.label:SetText(n)
			local open = Unlocked(n)
			local done = Save().done[n]
			local c = done and COL.done or (open and ns.C.amber or ns.C.dim)
			b.label:SetTextColor(c[1], c[2], c[3])
			if b.SetBackdropBorderColor then b:SetBackdropBorderColor(c[1], c[2], c[3], 1) end
			b:SetEnabled(open)
			b:Show()
		else
			b:Hide()
		end
	end
	pageText:SetText(string.format("%d / %d", page, pages))
end

local function ShowPicker()
	state = "pick"
	board:Hide()
	Message()
	page = math.ceil(FirstUnsolved() / PER_PAGE)
	ShowPage()
	picker:Show()
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	board = CreateFrame("Frame", nil, frame)
	board:SetAllPoints()
	tiles, crateTex = {}, {}

	player = CreateFrame("Frame", nil, board)
	player:SetFrameLevel(board:GetFrameLevel() + 3)
	local body = ns.Disc(player, 10, ns.C.cyan, "ARTWORK")
	body:SetAllPoints()
	player.eyes = ns.Rect(player, { 0.05, 0.05, 0.1 }, "ARTWORK", 1)
	player.eyes:SetPoint("CENTER", 0, 2)

	hud = ns.Text(board, 11, ns.C.amber)
	hud:SetPoint("TOPLEFT", 10, -10)

	-- picker
	picker = CreateFrame("Frame", nil, frame)
	picker:SetAllPoints()
	picker:Hide()
	local title = ns.Text(picker, 14, ns.C.amber)
	title:SetPoint("TOP", 0, -10)
	title:SetText(L["Pick a level"])
	pickBtns = {}
	local bw, bh, gap = 40, 26, 4
	local x0 = (AW - (COLS * bw + (COLS - 1) * gap)) / 2
	for i = 1, PER_PAGE do
		local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
		local b = ns.Button(picker, "", bw, bh, nil, ns.C.amber)
		b:SetPoint("TOPLEFT", x0 + col * (bw + gap), -36 - row * (bh + gap))
		b:SetScript("OnClick", function(self) Play(self.n) end)
		pickBtns[i] = b
	end
	local prev = ns.Button(picker, "<", 30, 22, function() page = page - 1 ShowPage() end)
	prev:SetPoint("TOP", -70, -200)
	local nxt = ns.Button(picker, ">", 30, 22, function() page = page + 1 ShowPage() end)
	nxt:SetPoint("TOP", 70, -200)
	pageText = ns.Text(picker, 12, ns.C.white)
	pageText:SetPoint("TOP", 0, -205)
	local credit = ns.Text(picker, 9, ns.C.dim)
	credit:SetPoint("BOTTOM", 0, 14)
	credit:SetText(L["Levels: Microban, by David W. Skinner"])

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(board:GetFrameLevel() + 8)
	shade = ns.Rect(over, { 0, 0, 0, 0.75 }, "BACKGROUND")
	shade:SetPoint("LEFT", 0, -10) shade:SetPoint("RIGHT", 0, -10) shade:SetHeight(64)
	msg = ns.Text(over, 16, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -12)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start()
	Load(FirstUnsolved())
	board:Show()
	picker:Hide()
	state = "ready"
	Render()
	Message()
end

function G.Stop() state = "ready" end
function G.Restart()
	if state == "pick" then return end
	Load(levelNo)
	state = "play"
	Render()
	Message()
end

function G.Update()
	if state == "play" or state == "won" or state == "ready" then Render() end
end

local DIRS = { UP = { 0, -1 }, DOWN = { 0, 1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }
local ALIAS = { W = "UP", S = "DOWN", A = "LEFT", D = "RIGHT", BACKSPACE = "Z" }

function G.KeyDown(key)
	key = ALIAS[key] or key
	if key == "L" then ShowPicker() return true end
	if state == "pick" then
		if key == "LEFT" then page = page - 1 ShowPage() return true end
		if key == "RIGHT" then page = page + 1 ShowPage() return true end
		return DIRS[key] ~= nil or key == "SPACE"
	end
	if state == "ready" then
		if key == "SPACE" or key == "ENTER" or DIRS[key] then state = "play" Message() end
		if DIRS[key] then Try(DIRS[key][1], DIRS[key][2]) end
		return key == "SPACE" or key == "ENTER" or DIRS[key] ~= nil
	end
	if state == "won" then
		if key == "SPACE" or key == "ENTER" or key == "N" then
			if levelNo < #ns.CRATE_LEVELS then Play(levelNo + 1) end
		end
		if key == "Z" then Undo() state = "play" Message() end
		return true
	end
	local d = DIRS[key]
	if d then Try(d[1], d[2]) return true end
	if key == "Z" then Undo() return true end
	return false
end

function G.KeyUp() end

ns.RegisterGame("crates", G)
