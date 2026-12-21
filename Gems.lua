-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Gems: swap two neighbouring gems to line up three or more of a kind.
-- No timer: the game ends when there are no moves left.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local N, CELL = 8, 38
local BX, BY = (ns.AREA_W - N * CELL) / 2, -36
local KINDS = 7
local SWAP_SPEED, FALL_SPEED, FLASH_TIME, HINT_TIME = 260, 620, 0.22, 2.5

local G = { name = "Gems", desc = "Line up three or more rubies, sapphires, emeralds…",
	help = "Click two neighbouring gems to swap them   H: hint" }

-- colour per kind; even kinds have a dark centre so they differ in shape too
local COLORS = {
	{ 1.00, 0.25, 0.30 },
	{ 1.00, 0.60, 0.15 },
	{ 1.00, 0.92, 0.25 },
	{ 0.30, 0.90, 0.35 },
	{ 0.25, 0.60, 1.00 },
	{ 0.75, 0.35, 1.00 },
	{ 0.92, 0.92, 0.98 },
}

-- the gems, in the same order as the colours
local GEM_SPRITES = { "gem_round", "gem_hex", "gem_tri", "gem_square", "gem_diamond", "gem_drop", "gem_star" }

local frame, board, vis, sel, hintA, hintB, scoreText, msg, msg2, shade
local grid      -- grid[r][c] = { kind, ox, oy } or nil
local state     -- "ready", "idle", "swap", "clear", "fall", "over"
local selected, swapInfo, clearT, marked, combo, score, hintT, hintMove

local function NewGem(kind) return { kind = kind, ox = 0, oy = 0 } end

local function KindAt(r, c)
	local g = grid[r] and grid[r][c]
	return g and g.kind
end

-- is (r, c) part of a line of three?
local function MatchAt(r, c)
	local k = KindAt(r, c)
	if not k then return false end
	local n = 1
	local i = c - 1 while KindAt(r, i) == k do n = n + 1 i = i - 1 end
	i = c + 1 while KindAt(r, i) == k do n = n + 1 i = i + 1 end
	if n >= 3 then return true end
	n = 1
	i = r - 1 while KindAt(i, c) == k do n = n + 1 i = i - 1 end
	i = r + 1 while KindAt(i, c) == k do n = n + 1 i = i + 1 end
	return n >= 3
end

local function Swap(r1, c1, r2, c2)
	grid[r1][c1], grid[r2][c2] = grid[r2][c2], grid[r1][c1]
end

-- a move that makes a line, or nil
local function FindMove()
	for r = 1, N do
		for c = 1, N do
			for _, d in ipairs({ { 0, 1 }, { 1, 0 } }) do
				local r2, c2 = r + d[1], c + d[2]
				if r2 <= N and c2 <= N then
					Swap(r, c, r2, c2)
					local ok = MatchAt(r, c) or MatchAt(r2, c2)
					Swap(r, c, r2, c2)
					if ok then return { r, c, r2, c2 } end
				end
			end
		end
	end
end

local function FindMatches()
	local m, count = {}, 0
	local function Run(cells)
		if #cells >= 3 then
			for _, p in ipairs(cells) do
				local key = p[1] * 100 + p[2]
				if not m[key] then m[key] = p count = count + 1 end
			end
			if #cells >= 4 then score = score + (#cells - 3) * 30 * combo end
		end
	end
	for r = 1, N do
		local run = {}
		for c = 1, N + 1 do
			local k = c <= N and KindAt(r, c)
			if k and #run > 0 and KindAt(run[1][1], run[1][2]) == k then run[#run + 1] = { r, c }
			else Run(run) run = k and { { r, c } } or {} end
		end
	end
	for c = 1, N do
		local run = {}
		for r = 1, N + 1 do
			local k = r <= N and KindAt(r, c)
			if k and #run > 0 and KindAt(run[1][1], run[1][2]) == k then run[#run + 1] = { r, c }
			else Run(run) run = k and { { r, c } } or {} end
		end
	end
	return count > 0 and m or nil, count
end

local function NewBoard()
	repeat
		grid = {}
		for r = 1, N do
			grid[r] = {}
			for c = 1, N do
				local k
				repeat
					k = math.random(KINDS)
				until not ((c > 2 and KindAt(r, c - 1) == k and KindAt(r, c - 2) == k)
					or (r > 2 and KindAt(r - 1, c) == k and KindAt(r - 2, c) == k))
				grid[r][c] = NewGem(k)
				grid[r][c].oy = -(N + 1) * CELL + (N - r) * 4 -- drop in from the top
			end
		end
	until FindMove()
end

local function Message()
	local show = state == "ready" or state == "over"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then msg:SetText(L["Gems"]) msg2:SetText(L["Space or click to start"])
	elseif state == "over" then msg:SetText(L["No moves left"]) msg2:SetText(L["Space or click to play again"]) end
end

local function Approach(v, step)
	if v > 0 then return math.max(0, v - step) elseif v < 0 then return math.min(0, v + step) end
	return 0
end

local function Animate(speed, dt)
	local still = true
	for r = 1, N do for c = 1, N do
		local g = grid[r][c]
		if g then
			g.ox, g.oy = Approach(g.ox, speed * dt), Approach(g.oy, speed * dt)
			if g.ox ~= 0 or g.oy ~= 0 then still = false end
		end
	end end
	return still
end

local function StartSwap(r1, c1, r2, c2, back)
	Swap(r1, c1, r2, c2)
	local a, b = grid[r1][c1], grid[r2][c2]
	a.ox, a.oy = (c2 - c1) * CELL, (r2 - r1) * CELL
	b.ox, b.oy = (c1 - c2) * CELL, (r1 - r2) * CELL
	swapInfo = { r1, c1, r2, c2, back = back }
	state = "swap"
end

local function Settle()
	marked = FindMatches()
	if marked then
		state, clearT = "clear", FLASH_TIME
	else
		combo = 1
		hintMove = FindMove()
		if hintMove then state = "idle" else state = "over" Message() end
	end
end

local function Collapse()
	local n = 0
	for _, p in pairs(marked) do grid[p[1]][p[2]] = nil n = n + 1 end
	score = score + n * 10 * combo
	combo = combo + 1
	marked = nil
	for c = 1, N do
		local write = N
		for r = N, 1, -1 do
			local g = grid[r][c]
			if g then
				if write ~= r then
					grid[write][c], grid[r][c] = g, nil
					g.oy = g.oy - (write - r) * CELL
				end
				write = write - 1
			end
		end
		local missing = write
		for r = write, 1, -1 do
			local g = NewGem(math.random(KINDS))
			g.oy = -missing * CELL
			grid[r][c] = g
		end
	end
	state = "fall"
end

local function CellPos(r, c) return BX + (c - 1) * CELL, BY - (r - 1) * CELL end

local function Render(t)
	for r = 1, N do for c = 1, N do
		local v, g = vis[r][c], grid and grid[r][c]
		if g then
			local x, y = CellPos(r, c)
			local col = COLORS[g.kind]
			local flash = marked and marked[r * 100 + c]
			local a = 1
			if flash then a = 0.35 + 0.65 * math.abs(math.sin(t * 30)) end
			ns.PuzzleSprite(v.gem, GEM_SPRITES[g.kind])
			v.gem:SetVertexColor(1, 1, 1, a)
			v.gem:SetPoint("CENTER", board, "TOPLEFT", x + g.ox + CELL / 2, y - g.oy - CELL / 2)
			v.gem:Show()
		else
			v.gem:Hide() v.shine:Hide() v.core:Hide()
		end
	end end
	if selected then
		local x, y = CellPos(selected[1], selected[2])
		sel:SetPoint("TOPLEFT", board, "TOPLEFT", x, y)
		sel:Show()
	else
		sel:Hide()
	end
	local showHint = hintT > 0 and hintMove and state == "idle"
	hintA:SetShown(showHint) hintB:SetShown(showHint)
	if showHint then
		local x, y = CellPos(hintMove[1], hintMove[2])
		hintA:SetPoint("TOPLEFT", board, "TOPLEFT", x, y)
		x, y = CellPos(hintMove[3], hintMove[4])
		hintB:SetPoint("TOPLEFT", board, "TOPLEFT", x, y)
		local a = 0.4 + 0.6 * math.abs(math.sin(t * 6))
		hintA:SetAlpha(a) hintB:SetAlpha(a)
	end
	scoreText:SetText(L["Score"] .. ": " .. score .. (combo > 2 and ("   x" .. (combo - 1)) or ""))
end

local clock = 0

local function NewGame()
	score, combo, selected, hintT, marked = 0, 1, nil, 0, nil
	NewBoard()
	state = "fall"
	Message()
end

local function Click(r, c)
	if state == "ready" or state == "over" then NewGame() return end
	if state ~= "idle" then return end
	hintT = 0
	if not selected then selected = { r, c } return end
	local sr, sc = selected[1], selected[2]
	if sr == r and sc == c then selected = nil return end
	if math.abs(sr - r) + math.abs(sc - c) == 1 then
		selected = nil
		StartSwap(sr, sc, r, c, false)
	else
		selected = { r, c }
	end
end

local function Frame(parent, color)
	local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	f:SetSize(CELL, CELL)
	if f.SetBackdrop then
		f:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
		f:SetBackdropBorderColor(color[1], color[2], color[3], 1)
	end
	f:SetFrameLevel(parent:GetFrameLevel() + 3)
	f:Hide()
	return f
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	border:SetPoint("TOPLEFT", BX - 3, BY + 3)
	border:SetSize(N * CELL + 6, N * CELL + 6)
	ns.Box(border, ns.C.bg, ns.C.pink, 2)

	board = CreateFrame("Frame", nil, frame)
	board:SetAllPoints()
	board:SetFrameLevel(border:GetFrameLevel() + 2)

	-- checkered background
	for r = 1, N do for c = 1, N do
		local x, y = CellPos(r, c)
		local s = ((r + c) % 2 == 0) and 0.09 or 0.12
		local t = ns.Rect(board, { s, s, s + 0.05 }, "BACKGROUND")
		t:SetSize(CELL, CELL)
		t:SetPoint("TOPLEFT", x, y)
	end end

	vis = {}
	for r = 1, N do
		vis[r] = {}
		for c = 1, N do
			local gem = board:CreateTexture(nil, "ARTWORK")
			gem:SetSize(28, 28)
			local core = ns.Rect(board, ns.C.white, "ARTWORK", 1)
			core:SetSize(12, 12)
			core:SetPoint("CENTER", gem, "CENTER")
			local shine = ns.Rect(board, ns.C.white, "ARTWORK", 2)
			shine:SetSize(7, 7)
			shine:SetPoint("TOPLEFT", gem, "TOPLEFT", 3, -3)
			core:Hide() shine:Hide()      -- the gem sprites have their own shine and cut
			vis[r][c] = { gem = gem, shine = shine, core = core }

			-- click target, fixed on the cell
			local b = CreateFrame("Button", nil, board)
			b:SetSize(CELL, CELL)
			local x, y = CellPos(r, c)
			b:SetPoint("TOPLEFT", x, y)
			b:SetFrameLevel(board:GetFrameLevel() + 5)
			b:SetScript("OnMouseDown", function() Click(r, c) end)
		end
	end

	sel = Frame(board, ns.C.white)
	hintA = Frame(board, ns.C.amber)
	hintB = Frame(board, ns.C.amber)

	scoreText = ns.Text(frame, 13, ns.C.amber)
	scoreText:SetPoint("TOPLEFT", BX, -10)
	local hint = ns.Button(frame, L["Hint"], 70, 20, function() G.KeyDown("H") end, ns.C.amber)
	hint:SetPoint("TOPRIGHT", frame, "TOPLEFT", BX + N * CELL, -6)

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(board:GetFrameLevel() + 8)
	shade = ns.Rect(over, { 0, 0, 0, 0.7 }, "BACKGROUND")
	shade:SetPoint("TOPLEFT", BX, BY - N * CELL / 2 + 35)
	shade:SetSize(N * CELL, 70)
	msg = ns.Text(over, 16, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -14)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -10)
	return frame
end

function G.Start()
	score, combo, selected, hintT, marked = 0, 1, nil, 0, nil
	NewBoard()
	for r = 1, N do for c = 1, N do grid[r][c].oy = 0 end end
	state = "ready"
	Message()
	Render(0)
end

function G.Stop()
	state = "ready"
	selected = nil
end

function G.Update(dt)
	clock = clock + dt
	if hintT > 0 then hintT = hintT - dt end
	if state == "swap" then
		if Animate(SWAP_SPEED * 2, dt) then
			local s = swapInfo
			if s.back then
				state = "idle"
			elseif MatchAt(s[1], s[2]) or MatchAt(s[3], s[4]) then
				Settle()
			else
				StartSwap(s[1], s[2], s[3], s[4], true)
			end
		end
	elseif state == "clear" then
		clearT = clearT - dt
		if clearT <= 0 then Collapse() end
	elseif state == "fall" then
		if Animate(FALL_SPEED, dt) then Settle() end
	end
	Render(clock)
end

function G.KeyDown(key)
	if key == "H" then
		if state == "idle" then hintMove = hintMove or FindMove() hintT = HINT_TIME end
		return true
	end
	if key == "SPACE" or key == "ENTER" or key == "CLICK" then
		if state == "ready" or state == "over" then NewGame() end
		return key ~= "CLICK"
	end
	return false
end

function G.KeyUp() end

ns.RegisterGame("gems", G)
