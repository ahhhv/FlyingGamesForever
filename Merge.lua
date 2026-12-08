-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- 2048: slide the tiles; two equal tiles merge into their sum.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local N, T, GAP = 4, 72, 8
local SIZE = N * T + (N + 1) * GAP
local BX, BY = (ns.AREA_W - SIZE) / 2, -30
local SLIDE_TIME, POP_TIME = 0.09, 0.12

local G = { name = "2048", desc = "Slide and merge the tiles up to 2048.",
	help = "Arrows or WASD: slide" }

-- tile colours by value (log2), then text colour
local TILE = {
	[1] = { 0.30, 0.85, 0.95 }, [2] = { 0.25, 0.65, 1.00 }, [3] = { 0.50, 0.45, 1.00 },
	[4] = { 0.75, 0.35, 1.00 }, [5] = { 1.00, 0.35, 0.75 }, [6] = { 1.00, 0.30, 0.40 },
	[7] = { 1.00, 0.55, 0.20 }, [8] = { 1.00, 0.75, 0.20 }, [9] = { 1.00, 0.90, 0.30 },
	[10] = { 0.70, 1.00, 0.35 }, [11] = { 0.35, 1.00, 0.50 },
}
local BIG = { 1, 1, 1 }

local frame, board, tiles, slots, scoreText, msg, msg2, shade
local grid, state, score, won, anim, animT, pops

local function Pos(r, c) return GAP + (c - 1) * (T + GAP), -(GAP + (r - 1) * (T + GAP)) end

local function Empty()
	local list = {}
	for r = 1, N do for c = 1, N do if grid[r][c] == 0 then list[#list + 1] = { r, c } end end end
	return list
end

local function AddTile()
	local e = Empty()
	if #e == 0 then return end
	local p = e[math.random(#e)]
	grid[p[1]][p[2]] = math.random() < 0.9 and 2 or 4
	pops[p[1] * 10 + p[2]] = POP_TIME
end

local function CanMove()
	for r = 1, N do for c = 1, N do
		local v = grid[r][c]
		if v == 0 then return true end
		if c < N and grid[r][c + 1] == v then return true end
		if r < N and grid[r + 1][c] == v then return true end
	end end
	return false
end

local function Message()
	local show = state == "ready" or state == "over" or state == "won"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then msg:SetText("2048") msg2:SetText(L["Press an arrow to start"])
	elseif state == "won" then msg:SetText(L["2048! You did it!"]) msg2:SetText(L["Any arrow to keep going"])
	elseif state == "over" then msg:SetText(L["No moves left"]) msg2:SetText(L["Space to play again"]) end
end

-- slide in a direction; returns true if anything moved. Fills anim with the moves.
local function Slide(dr, dc)
	local moved = false
	anim = {}
	local merged = {}
	local rs, re, rstep = 1, N, 1
	local cs, ce, cstep = 1, N, 1
	if dr == 1 then rs, re, rstep = N, 1, -1 end
	if dc == 1 then cs, ce, cstep = N, 1, -1 end
	for r = rs, re, rstep do
		for c = cs, ce, cstep do
			local v = grid[r][c]
			if v ~= 0 then
				local nr, nc = r, c
				while true do
					local tr, tc = nr + dr, nc + dc
					if tr < 1 or tr > N or tc < 1 or tc > N then break end
					if grid[tr][tc] == 0 then
						nr, nc = tr, tc
					elseif grid[tr][tc] == v and not merged[tr * 10 + tc] then
						nr, nc = tr, tc
						break
					else
						break
					end
				end
				if nr ~= r or nc ~= c then
					moved = true
					anim[#anim + 1] = { v = v, r1 = r, c1 = c, r2 = nr, c2 = nc }
					grid[r][c] = 0
					if grid[nr][nc] == v then
						grid[nr][nc] = v * 2
						merged[nr * 10 + nc] = true
						score = score + v * 2
						pops[nr * 10 + nc] = POP_TIME
						if v * 2 == 2048 and not won then won = true end
					else
						grid[nr][nc] = v
					end
				end
			end
		end
	end
	return moved
end

local function Paint(tile, v)
	local lg = math.floor(math.log(v) / math.log(2) + 0.5)
	local col = TILE[lg] or BIG
	tile.bg:SetColorTexture(col[1], col[2], col[3], 1)
	tile.text:SetText(v)
	local size = v >= 1024 and 20 or v >= 128 and 24 or 28
	tile.text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "OUTLINE, MONOCHROME")
end

local function Render()
	-- sliding: moving tiles at their in-between positions, the rest still
	local moving = {}
	if anim and animT > 0 then
		local f = 1 - animT / SLIDE_TIME
		for _, a in ipairs(anim) do moving[a.r1 * 10 + a.c1] = true end
		local i = 0
		for _, a in ipairs(anim) do
			i = i + 1
			local t = tiles[i]
			local x1, y1 = Pos(a.r1, a.c1)
			local x2, y2 = Pos(a.r2, a.c2)
			t:SetPoint("TOPLEFT", board, "TOPLEFT", x1 + (x2 - x1) * f, y1 + (y2 - y1) * f)
			t:SetSize(T, T)
			Paint(t, a.v)
			t:Show()
		end
		for j = i + 1, #tiles do tiles[j]:Hide() end
		-- standing tiles (not part of a move, not a destination)
		local dest = {}
		for _, a in ipairs(anim) do dest[a.r2 * 10 + a.c2] = true end
		for r = 1, N do for c = 1, N do
			local s = slots[r][c]
			local v = grid[r][c]
			if v ~= 0 and not dest[r * 10 + c] and not pops[r * 10 + c] then
				Paint(s, v) s:Show()
			else
				s:Hide()
			end
		end end
	else
		for _, t in ipairs(tiles) do t:Hide() end
		for r = 1, N do for c = 1, N do
			local s = slots[r][c]
			local v = grid[r][c]
			if v ~= 0 then
				local p = pops[r * 10 + c]
				local k = p and (1 - 0.35 * (p / POP_TIME)) or 1
				local x, y = Pos(r, c)
				s:SetSize(T * k, T * k)
				s:SetPoint("TOPLEFT", board, "TOPLEFT", x + T * (1 - k) / 2, y - T * (1 - k) / 2)
				Paint(s, v)
				s:Show()
			else
				s:Hide()
			end
		end end
	end
	scoreText:SetText(L["Score"] .. ": " .. score)
end

local function NewGame()
	grid, pops, anim, animT = {}, {}, nil, 0
	for r = 1, N do grid[r] = {} for c = 1, N do grid[r][c] = 0 end end
	score, won = 0, false
	AddTile() AddTile()
end

local function Tile(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(T, T)
	f.bg = ns.Rect(f, ns.C.white, "ARTWORK")
	f.bg:SetAllPoints()
	f.text = ns.Text(f, 28, { 0.05, 0.05, 0.10 })
	f.text:SetShadowOffset(0, 0)
	f.text:SetPoint("CENTER", 1, 0)
	f:Hide()
	return f
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	border:SetPoint("TOPLEFT", BX - 3, BY + 3)
	border:SetSize(SIZE + 6, SIZE + 6)
	ns.Box(border, ns.C.panel, ns.C.amber, 2)

	board = CreateFrame("Frame", nil, frame)
	board:SetPoint("TOPLEFT", BX, BY)
	board:SetSize(SIZE, SIZE)
	board:SetFrameLevel(border:GetFrameLevel() + 2)

	slots = {}
	for r = 1, N do
		slots[r] = {}
		for c = 1, N do
			local x, y = Pos(r, c)
			local e = ns.Rect(board, { 0.12, 0.12, 0.20 }, "BACKGROUND")
			e:SetSize(T, T)
			e:SetPoint("TOPLEFT", x, y)
			local s = Tile(board)
			s:SetPoint("TOPLEFT", x, y)
			slots[r][c] = s
		end
	end
	tiles = {}
	for i = 1, N * N do
		local t = Tile(board)
		t:SetFrameLevel(board:GetFrameLevel() + 3)
		tiles[i] = t
	end

	scoreText = ns.Text(frame, 14, ns.C.amber)
	scoreText:SetPoint("TOPLEFT", BX, -8)

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(board:GetFrameLevel() + 8)
	shade = ns.Rect(over, { 0, 0, 0, 0.75 }, "BACKGROUND")
	shade:SetPoint("TOPLEFT", BX, BY - SIZE / 2 + 35)
	shade:SetSize(SIZE, 70)
	msg = ns.Text(over, 16, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -14)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -10)
	return frame
end

function G.Start()
	NewGame()
	G.wonShown = false
	state = "ready"
	Render()
	Message()
end

function G.Stop() state = "ready" end
function G.IsOver() return state == "over" end

function G.Update(dt)
	if animT > 0 then animT = math.max(0, animT - dt) end
	if animT == 0 then
		for k, p in pairs(pops) do
			p = p - dt
			pops[k] = p > 0 and p or nil
		end
	end
	Render()
end

local DIRS = { UP = { -1, 0 }, DOWN = { 1, 0 }, LEFT = { 0, -1 }, RIGHT = { 0, 1 } }
local ALIAS = { W = "UP", S = "DOWN", A = "LEFT", D = "RIGHT" }

function G.KeyDown(key)
	key = ALIAS[key] or key
	local d = DIRS[key]
	if d then
		if state == "over" then return true end
		if state == "ready" or state == "won" then state = "play" Message() end
		if animT > 0 then animT = 0 end -- finish the last slide at once
		if Slide(d[1], d[2]) then
			animT = SLIDE_TIME
			-- the new tile only pops in after the slide
			AddTile()
			if won and state == "play" and not G.wonShown then G.wonShown = true state = "won" Message() end
			if not CanMove() then state = "over" Message() end
		end
		return true
	end
	if key == "SPACE" or key == "ENTER" then
		if state == "over" then NewGame() G.wonShown = false state = "play" Message() end
		return true
	end
	return false
end

function G.KeyUp() end

ns.RegisterGame("merge", G)
