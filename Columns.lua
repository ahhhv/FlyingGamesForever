-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Columns: columns of three gems fall into a 6x13 well. Move them, cycle the
-- order of the gems, and line up three or more of a kind across, down or on a
-- diagonal. Gems that fall into new lines make chains worth more. Now and then
-- a magic column falls: it clears every gem of the colour it lands on.
-- Faster every 35 gems; best score saved.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local COLS, ROWS, CELL = 6, 13, 24
local BX, BY = 48, -26
local KINDS = 6
local GEMS = { "gem_round", "gem_hex", "gem_tri", "gem_square", "gem_diamond", "gem_drop" }
local LEVEL_EVERY = 35
local FLASH_TIME = 0.32
local MAGIC_CHANCE = 0.04

local G = { name = "Columns", desc = "Line up falling gems three in a row, any way.",
	help = "Left/Right: move   Up/Space: cycle gems   Down: drop faster   P: pause" }

local frame, cellT, nextT, scoreText, levelText, gemsText, bestText, msg, msg2, shade, popup, popupT
local grid, piece, nextGems, nextMagic, state, score, level, cleared, fallT, flashT, marked, chain, clock
local held = {}

local function DB()
	FlyingGamesForeverDB.columns = FlyingGamesForeverDB.columns or { best = 0 }
	return FlyingGamesForeverDB.columns
end

local function RandomGems()
	return { math.random(KINDS), math.random(KINDS), math.random(KINDS) }
end

local function Interval() return math.max(0.08, 0.8 - (level - 1) * 0.07) end

local function Popup(text) popup:SetText(text) popupT = 1.4 end

local function Spawn()
	piece = { x = math.ceil(COLS / 2), y = -1, gems = nextGems, magic = nextMagic }   -- y = row of the bottom gem
	nextMagic = level >= 2 and math.random() < MAGIC_CHANCE
	nextGems = RandomGems()
	fallT = 0
	-- no room for the new column: game over
	if grid[1][piece.x] ~= 0 then
		state = "over"
		if score > DB().best then DB().best = score Popup(L["New record!"]) end
		ns.Sound("Boom")
	end
end

local function Free(x, y)
	if x < 1 or x > COLS or y > ROWS then return false end
	if y < 1 then return true end
	return grid[y][x] == 0
end

local function CanMove(dx, dy)
	for i = 0, 2 do
		if not Free(piece.x + dx, piece.y + dy - i) then return false end
	end
	return true
end

-- every gem that's part of three or more in a row
local function FindLines()
	local hits, any = {}, false
	for y = 1, ROWS do hits[y] = {} end
	for y = 1, ROWS do for x = 1, COLS do
		local k = grid[y][x]
		if k ~= 0 then
			for _, d in ipairs({ { 1, 0 }, { 0, 1 }, { 1, 1 }, { 1, -1 } }) do
				local n = 1
				while true do
					local xx, yy = x + d[1] * n, y + d[2] * n
					if xx < 1 or xx > COLS or yy < 1 or yy > ROWS or grid[yy][xx] ~= k then break end
					n = n + 1
				end
				if n >= 3 then
					for i = 0, n - 1 do hits[y + d[2] * i][x + d[1] * i] = true end
					any = true
				end
			end
		end
	end end
	return any and hits or nil
end

local function Gravity()
	for x = 1, COLS do
		local w = ROWS
		for y = ROWS, 1, -1 do
			if grid[y][x] ~= 0 then
				local k = grid[y][x]
				grid[y][x] = 0
				grid[w][x] = k
				w = w - 1
			end
		end
	end
end

local function StartClearing(hits)
	marked = hits
	flashT = FLASH_TIME
	state = "flash"
end

local function Lock()
	if piece.magic then
		-- the magic column clears every gem of the colour under it
		local below = piece.y + 1 <= ROWS and grid[piece.y + 1][piece.x] or 0
		piece = nil
		if below ~= 0 then
			local hits = {}
			for y = 1, ROWS do hits[y] = {} for x = 1, COLS do if grid[y][x] == below then hits[y][x] = true end end end
			chain = 1
			Popup(L["Magic gem!"])
			ns.Sound("PowerUp")
			StartClearing(hits)
		else
			Spawn()
		end
		return
	end
	for i = 0, 2 do
		local y = piece.y - i
		if y < 1 then
			state = "over"
			if score > DB().best then DB().best = score Popup(L["New record!"]) end
			ns.Sound("Boom")
			return
		end
		grid[y][piece.x] = piece.gems[3 - i]          -- gems[1] is the top one
	end
	piece = nil
	ns.Sound("Shoot")
	chain = 1
	local hits = FindLines()
	if hits then StartClearing(hits) else Spawn() end
end

local function FinishClearing()
	local n = 0
	for y = 1, ROWS do for x = 1, COLS do
		if marked[y][x] then grid[y][x] = 0 n = n + 1 end
	end end
	score = score + n * 10 * level * chain
	if chain > 1 then Popup(string.format(L["Chain x%d!"], chain)) end
	ns.Sound("Pop")
	local before = math.floor(cleared / LEVEL_EVERY)
	cleared = cleared + n
	if math.floor(cleared / LEVEL_EVERY) > before then
		level = level + 1
		Popup(string.format(L["Level %d"], level))
	end
	marked = nil
	Gravity()
	local hits = FindLines()
	if hits then
		chain = chain + 1
		StartClearing(hits)
	else
		state = "play"
		Spawn()
	end
end

local function Step()
	if CanMove(0, 1) then piece.y = piece.y + 1 return true end
	Lock()
	return false
end

local function Cycle()
	if not piece or piece.magic then return end
	local g = piece.gems
	piece.gems = { g[3], g[1], g[2] }
end

local function Message()
	local show = state == "ready" or state == "pause" or state == "over"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then msg:SetText(L["Columns"]) msg2:SetText(string.format(L["Best: %d   Space to start"], DB().best))
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "over" then msg:SetText(L["Game over"]) msg2:SetText(string.format(L["%d points   Space: play again"], score)) end
end

local function SetGem(t, kind, alpha)
	if kind == 0 then t:Hide() return end
	ns.PuzzleSprite(t, GEMS[kind])
	t:SetVertexColor(1, 1, 1, alpha or 1)
	t:Show()
end

local function Render()
	local magicKind = math.floor(clock * 10) % KINDS + 1
	for y = 1, ROWS do for x = 1, COLS do
		local k = grid[y][x]
		local a = 1
		if marked and marked[y][x] then a = math.floor(clock * 16) % 2 == 0 and 0.25 or 1 end
		SetGem(cellT[y][x], k, a)
	end end
	if piece then
		for i = 0, 2 do
			local y = piece.y - i
			if y >= 1 then SetGem(cellT[y][piece.x], piece.magic and magicKind or piece.gems[3 - i]) end
		end
	end
	for i = 1, 3 do SetGem(nextT[i], nextMagic and magicKind or nextGems[i]) end
	scoreText:SetText(L["Score"] .. ": " .. score)
	levelText:SetText(string.format(L["Level %d"], level))
	gemsText:SetText(string.format(L["Gems: %d"], cleared))
	bestText:SetText(string.format(L["Best: %d"], DB().best))
	if popupT and popupT > 0 then popup:Show() else popup:Hide() end
	Message()
end

local function NewGame()
	grid = {}
	for y = 1, ROWS do grid[y] = {} for x = 1, COLS do grid[y][x] = 0 end end
	score, level, cleared, chain, marked = 0, 1, 0, 1, nil
	nextGems, nextMagic = RandomGems(), false
	state = "play"
	held = {}
	Spawn()
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()
	local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	border:SetPoint("TOPLEFT", BX - 3, BY + 3)
	border:SetSize(COLS * CELL + 6, ROWS * CELL + 6)
	ns.Box(border, ns.C.bg, ns.C.cyan, 2)
	local board = CreateFrame("Frame", nil, frame)
	board:SetAllPoints()
	board:SetFrameLevel(border:GetFrameLevel() + 2)
	cellT = {}
	for y = 1, ROWS do
		cellT[y] = {}
		for x = 1, COLS do
			local bg = board:CreateTexture(nil, "BACKGROUND")
			bg:SetSize(CELL, CELL)
			bg:SetPoint("TOPLEFT", BX + (x - 1) * CELL, BY - (y - 1) * CELL)
			ns.PuzzleSprite(bg, "wall")
			local t = board:CreateTexture(nil, "ARTWORK")
			t:SetSize(CELL - 2, CELL - 2)
			t:SetPoint("TOPLEFT", BX + (x - 1) * CELL + 1, BY - (y - 1) * CELL - 1)
			t:Hide()
			cellT[y][x] = t
		end
	end
	local side = BX + COLS * CELL + 24
	local nl = ns.Text(board, 11, ns.C.dim)
	nl:SetPoint("TOPLEFT", side, BY)
	nl:SetText(L["Next"])
	nextT = {}
	for i = 1, 3 do
		local t = board:CreateTexture(nil, "ARTWORK")
		t:SetSize(CELL, CELL)
		t:SetPoint("TOPLEFT", side + 4, BY - 18 - (i - 1) * CELL)
		nextT[i] = t
	end
	scoreText = ns.Text(board, 12, ns.C.amber)
	scoreText:SetPoint("TOPLEFT", side, BY - 110)
	levelText = ns.Text(board, 11, ns.C.white)
	levelText:SetPoint("TOPLEFT", side, BY - 132)
	gemsText = ns.Text(board, 11, ns.C.white)
	gemsText:SetPoint("TOPLEFT", side, BY - 150)
	bestText = ns.Text(board, 11, ns.C.cyan)
	bestText:SetPoint("TOPLEFT", side, BY - 172)
	popup = ns.Text(board, 13, ns.C.pink)
	popup:SetPoint("TOPLEFT", side, BY - 210)

	shade = ns.Rect(board, { 0, 0, 0, 0.75 }, "OVERLAY", -1)
	shade:SetPoint("TOPLEFT", BX - 30, BY - 120) shade:SetSize(COLS * CELL + 60, 72)
	msg = ns.Text(board, 15, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -12)
	msg2 = ns.Text(board, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start()
	grid = {}
	for y = 1, ROWS do grid[y] = {} for x = 1, COLS do grid[y][x] = 0 end end
	score, level, cleared, clock = 0, 1, 0, 0
	nextGems, nextMagic, piece, marked = RandomGems(), false, nil, nil
	state = "ready"
	Render()
end

function G.Pause() held = {} if state == "play" then state = "pause" end Render() end
function G.Stop() held = {} state = "ready" end
function G.Restart() NewGame() Render() end
function G.IsOver() return state == "ready" or state == "over" end

function G.Update(dt)
	clock = (clock or 0) + dt
	if popupT and popupT > 0 then popupT = popupT - dt end
	if state == "flash" then
		flashT = flashT - dt
		if flashT <= 0 then FinishClearing() end
	elseif state == "play" and piece then
		-- held keys repeat
		for key, h in pairs(held) do
			h.t = h.t + dt
			if h.t > 0.17 then
				h.rep = h.rep + dt
				while h.rep > 0.06 do
					h.rep = h.rep - 0.06
					if key == "LEFT" and CanMove(-1, 0) then piece.x = piece.x - 1
					elseif key == "RIGHT" and CanMove(1, 0) then piece.x = piece.x + 1 end
				end
			end
		end
		local interval = held.DOWN and 0.04 or Interval()
		fallT = fallT + dt
		while piece and fallT >= interval and state == "play" do
			fallT = fallT - interval
			if Step() and held.DOWN then score = score + 1 end
		end
	end
	Render()
end

local ALIAS = { A = "LEFT", D = "RIGHT", S = "DOWN", W = "UP" }

function G.KeyDown(key)
	key = ALIAS[key] or key
	if state == "ready" or state == "over" then
		if key == "SPACE" or key == "ENTER" then NewGame() Render() return true end
		return key == "LEFT" or key == "RIGHT" or key == "DOWN" or key == "UP"
	end
	if key == "P" then
		if state == "play" then state = "pause" elseif state == "pause" then state = "play" end
		Render()
		return true
	end
	if state ~= "play" or not piece then return key == "LEFT" or key == "RIGHT" or key == "DOWN" or key == "UP" or key == "SPACE" end
	if key == "LEFT" then if CanMove(-1, 0) then piece.x = piece.x - 1 end held.LEFT = { t = 0, rep = 0 } return true end
	if key == "RIGHT" then if CanMove(1, 0) then piece.x = piece.x + 1 end held.RIGHT = { t = 0, rep = 0 } return true end
	if key == "DOWN" then held.DOWN = { t = 0, rep = 0 } return true end
	if key == "UP" or key == "SPACE" then Cycle() return true end
	return false
end

function G.KeyUp(key)
	key = ALIAS[key] or key
	held[key] = nil
end

ns.RegisterGame("columns", G)
