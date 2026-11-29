-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Snake: eat, grow, don't hit the walls or yourself. Faster with every bite.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local N, CELL = 20, 16
local BX, BY = (ns.AREA_W - N * CELL) / 2, -30
local START_STEP, MIN_STEP, STEP_DOWN = 0.14, 0.055, 0.003

local G = { name = "Snake", desc = "Eat, grow and don't bite yourself.",
	help = "Arrows or WASD: turn   P: pause" }

local EMPTY = { 0.10, 0.10, 0.16 }
local HEAD = { 0.55, 1.00, 0.45 }
local BODY = { 0.25, 0.80, 0.35 }
local FOOD = { 1.00, 0.35, 0.40 }

local frame, cells, scoreText, msg, msg2, shade
local state, snake, dir, queue, food, step, timer, score, occupied

local DIRS = { UP = { 0, -1 }, DOWN = { 0, 1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }
local ALIAS = { W = "UP", S = "DOWN", A = "LEFT", D = "RIGHT" }

local function Key(x, y) return y * N + x end

local function PlaceFood()
	local free = {}
	for y = 0, N - 1 do for x = 0, N - 1 do
		if not occupied[Key(x, y)] then free[#free + 1] = { x, y } end
	end end
	food = free[math.random(#free)]
end

local function Message()
	local show = state ~= "play"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then msg:SetText(L["Snake"]) msg2:SetText(L["Space to start"])
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "over" then msg:SetText(L["Game over"]) msg2:SetText(L["Space to play again"]) end
end

local function Render()
	for y = 0, N - 1 do for x = 0, N - 1 do
		local c = EMPTY
		cells[y][x]:SetColorTexture(c[1], c[2], c[3], 1)
	end end
	if food then cells[food[2]][food[1]]:SetColorTexture(FOOD[1], FOOD[2], FOOD[3], 1) end
	for i, p in ipairs(snake) do
		local c = i == 1 and HEAD or BODY
		cells[p[2]][p[1]]:SetColorTexture(c[1], c[2], c[3], 1)
	end
	scoreText:SetText(L["Score"] .. ": " .. score)
end

local function Reset()
	local m = math.floor(N / 2)
	snake = { { m, m }, { m - 1, m }, { m - 2, m } }
	occupied = {}
	for _, p in ipairs(snake) do occupied[Key(p[1], p[2])] = true end
	dir, queue = "RIGHT", {}
	step, timer, score = START_STEP, 0, 0
	PlaceFood()
end

local function Tick()
	if #queue > 0 then dir = table.remove(queue, 1) end
	local d = DIRS[dir]
	local head = snake[1]
	local nx, ny = head[1] + d[1], head[2] + d[2]
	if nx < 0 or ny < 0 or nx >= N or ny >= N then state = "over" Message() return end
	local eats = food and nx == food[1] and ny == food[2]
	-- the tail moves away this tick unless it grows, so moving into it is allowed
	local tail = snake[#snake]
	local k = Key(nx, ny)
	if occupied[k] and not (not eats and tail[1] == nx and tail[2] == ny) then
		state = "over" Message() return
	end
	if not eats then
		occupied[Key(tail[1], tail[2])] = nil
		table.remove(snake)
	end
	table.insert(snake, 1, { nx, ny })
	occupied[k] = true
	if eats then
		score = score + 10
		step = math.max(MIN_STEP, step - STEP_DOWN)
		if #snake >= N * N then state = "over" Message() return end
		PlaceFood()
	end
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

	cells = {}
	for y = 0, N - 1 do
		cells[y] = {}
		for x = 0, N - 1 do
			local t = board:CreateTexture(nil, "ARTWORK")
			t:SetSize(CELL - 1, CELL - 1)
			t:SetPoint("TOPLEFT", BX + x * CELL, BY - y * CELL)
			cells[y][x] = t
		end
	end

	scoreText = ns.Text(frame, 13, ns.C.amber)
	scoreText:SetPoint("TOPLEFT", BX, -8)

	shade = ns.Rect(board, { 0, 0, 0, 0.6 }, "OVERLAY", -1)
	shade:SetPoint("TOPLEFT", BX, BY - N * CELL / 2 + 35)
	shade:SetSize(N * CELL, 70)
	msg = ns.Text(board, 16, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -14)
	msg2 = ns.Text(board, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -10)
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

function G.Update(dt)
	if state ~= "play" then return end
	timer = timer + dt
	while timer >= step and state == "play" do
		timer = timer - step
		Tick()
	end
	Render()
end

local OPPOSITE = { UP = "DOWN", DOWN = "UP", LEFT = "RIGHT", RIGHT = "LEFT" }

function G.KeyDown(key)
	key = ALIAS[key] or key
	if DIRS[key] then
		if state == "play" then
			-- compare with the last queued turn so two quick turns can't reverse the snake
			local last = queue[#queue] or dir
			if key ~= last and key ~= OPPOSITE[last] and #queue < 3 then queue[#queue + 1] = key end
		end
		return true
	end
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
