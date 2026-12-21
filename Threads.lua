-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Threads: join each pair of same-coloured dots with a thread. Threads can't
-- cross, and to win every cell of the board has to be covered. Boards from 5x5
-- to 9x9 are made at random and always have a solution: a random path through
-- every cell is cut into pieces, and the ends of each piece become the dots.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local SIZES = { 5, 6, 7, 8, 9 }
local TOP = -30
local ROOM = 322

local COLORS = {
	{ 1.00, 0.22, 0.22 }, { 0.25, 0.48, 1.00 }, { 0.22, 0.82, 0.28 },
	{ 1.00, 0.88, 0.15 }, { 1.00, 0.55, 0.10 }, { 0.20, 0.92, 0.92 },
	{ 1.00, 0.38, 0.80 }, { 0.62, 0.30, 0.16 }, { 0.62, 0.38, 1.00 },
}

local G = { name = "Ley Lines", desc = "Connect each pair of arcane crystals and charge the whole board.",
	help = "Drag from a dot to its pair   Z: undo   C: clear   1-5: size" }

local frame, hud, sizeBtns, cellsF, msg, msg2, shade, note, noteBg
local sizeNo, n, cell, x0, y0
local dots, owner, paths, ncol, history, state, time
local active, drawing, before, solution
local noteT = 0     -- "everything joined, but there are empty cells": seconds left
local NOTE_TIME = 3

--------------------------------------------------------------------------------
-- board generation
--------------------------------------------------------------------------------

local function Neighbours(i)
	local x, y = (i - 1) % n, math.floor((i - 1) / n)
	local list = {}
	if x > 0 then list[#list + 1] = i - 1 end
	if x < n - 1 then list[#list + 1] = i + 1 end
	if y > 0 then list[#list + 1] = i - n end
	if y < n - 1 then list[#list + 1] = i + n end
	return list
end

local function Adjacent(a, b)
	local d = math.abs(a - b)
	if d == n then return true end
	return d == 1 and math.floor((a - 1) / n) == math.floor((b - 1) / n)
end

local function Reverse(p, i, j)
	while i < j do p[i], p[j] = p[j], p[i] i, j = i + 1, j - 1 end
end

-- a random path through every cell: start from a zig-zag and apply many
-- "backbite" moves (join an end to a neighbour and reverse the loop it makes)
local function RandomPath()
	local p = {}
	for y = 0, n - 1 do
		for x = 0, n - 1 do
			local xx = (y % 2 == 0) and x or (n - 1 - x)
			p[#p + 1] = y * n + xx + 1
		end
	end
	local pos = {}
	for k, c in ipairs(p) do pos[c] = k end
	local total = #p
	for _ = 1, total * 40 do
		local head = math.random() < 0.5
		local endCell = head and p[1] or p[total]
		local nb = Neighbours(endCell)
		local m = nb[math.random(#nb)]
		local k = pos[m]
		if head then
			if k > 2 then Reverse(p, 1, k - 1) for t = 1, k - 1 do pos[p[t]] = t end end
		else
			if k < total - 1 then Reverse(p, k + 1, total) for t = k + 1, total do pos[p[t]] = t end end
		end
	end
	return p
end

-- cut the path into k pieces of at least 3 cells
local function Cut(p, k)
	local lens = {}
	for i = 1, k do lens[i] = 3 end
	for _ = 1, #p - 3 * k do
		local i = math.random(k)
		lens[i] = lens[i] + 1
	end
	local pieces, at = {}, 1
	for i = 1, k do
		local piece = {}
		for t = at, at + lens[i] - 1 do piece[#piece + 1] = p[t] end
		at = at + lens[i]
		pieces[i] = piece
	end
	return pieces
end

local function Generate()
	local k = math.min(#COLORS, n)
	local best
	for _ = 1, 30 do
		local pieces = Cut(RandomPath(), k)
		local ok = true
		for _, piece in ipairs(pieces) do
			-- dots side by side make a thread that is too easy
			if Adjacent(piece[1], piece[#piece]) then ok = false break end
		end
		best = pieces
		if ok then break end
	end
	-- shuffle the colours so the same colour isn't always the same length
	for i = #best, 2, -1 do local j = math.random(i) best[i], best[j] = best[j], best[i] end
	solution = best
	dots = {}
	for col, piece in ipairs(best) do
		dots[piece[1]] = col
		dots[piece[#piece]] = col
	end
	ncol = k
end

--------------------------------------------------------------------------------
-- threads
--------------------------------------------------------------------------------

local function Complete(col)
	local p = paths[col]
	return #p >= 2 and dots[p[1]] == col and dots[p[#p]] == col and p[1] ~= p[#p]
end

local function Truncate(col, c)
	local p = paths[col]
	for k = #p, 1, -1 do
		if p[k] == c then return end
		owner[p[k]] = nil
		p[k] = nil
	end
end

-- remove c and everything after it from a thread
local function CutAt(col, c)
	local p = paths[col]
	for k = 1, #p do
		if p[k] == c then
			for t = #p, k, -1 do owner[p[t]] = nil p[t] = nil end
			return
		end
	end
end

local function Clear(col)
	for _, c in ipairs(paths[col]) do owner[c] = nil end
	paths[col] = {}
end

local function Filled()
	local f = 0
	for i = 1, n * n do if owner[i] then f = f + 1 end end
	return f
end

local function Done()
	local d = 0
	for col = 1, ncol do if Complete(col) then d = d + 1 end end
	return d
end

local function Snapshot()
	local s = {}
	for col = 1, ncol do
		local copy = {}
		for k, c in ipairs(paths[col]) do copy[k] = c end
		s[col] = copy
	end
	return s
end

local function Same(a, b)
	for col = 1, ncol do
		if #a[col] ~= #b[col] then return false end
		for k = 1, #a[col] do if a[col][k] ~= b[col][k] then return false end end
	end
	return true
end

local function Restore(s)
	owner = {}
	for col = 1, ncol do
		paths[col] = s[col]
		for _, c in ipairs(s[col]) do owner[c] = col end
	end
end

-- one step of the thread being drawn, to a cell next to its end
local function Step(t)
	local p = paths[active]
	local last = p[#p]
	if not last or not Adjacent(last, t) then return false end
	if #p >= 2 and p[#p - 1] == t then
		owner[last] = nil
		p[#p] = nil
		return true
	end
	if owner[t] == active then Truncate(active, t) return true end
	if Complete(active) then return false end
	if dots[t] and dots[t] ~= active then return false end
	if owner[t] then CutAt(owner[t], t) end
	p[#p + 1] = t
	owner[t] = active
	return true
end

-- follow the mouse: walk towards the cell under it, one cell at a time
local function DragTo(t)
	for _ = 1, 2 * n do
		local p = paths[active]
		local last = p[#p]
		if not last or last == t then return end
		local lx, ly = (last - 1) % n, math.floor((last - 1) / n)
		local tx, ty = (t - 1) % n, math.floor((t - 1) / n)
		local dx, dy = tx - lx, ty - ly
		local first, second
		local sx = dx > 0 and 1 or (dx < 0 and -1 or 0)
		local sy = dy > 0 and n or (dy < 0 and -n or 0)
		if math.abs(dx) >= math.abs(dy) then first, second = sx, sy else first, second = sy, sx end
		local moved = false
		if first ~= 0 then moved = Step(last + first) end
		if not moved and second ~= 0 then moved = Step(last + second) end
		if not moved then return end
	end
end

local function CellAt(x, y)
	if not x then return nil end
	-- x, y: pixels from the frame's left / top; y0 is the board's (negative) top
	local cx = math.floor((x - x0) / cell)
	local cy = math.floor((y + y0) / cell)
	if cx < 0 or cy < 0 or cx >= n or cy >= n then return nil end
	return cy * n + cx + 1
end

--------------------------------------------------------------------------------
-- drawing
--------------------------------------------------------------------------------

local function Paint()
	for i = 1, n * n do
		local b = cellsF[i]
		local col = owner[i]
		local c = col and COLORS[col]
		if c then b.tint:SetColorTexture(c[1], c[2], c[3], 0.22) else b.tint:SetColorTexture(0, 0, 0, 0) end
		b.center:Hide()
		for _, arm in pairs(b.arms) do arm:Hide() end
		local d = dots[i]
		if d then
			local dc = COLORS[d]
			b.dot:SetVertexColor(dc[1], dc[2], dc[3], 1)
			b.dot:Show()
		else
			b.dot:Hide()
		end
	end
	for col = 1, ncol do
		local p = paths[col]
		local c = COLORS[col]
		for k, a in ipairs(p) do
			local b = cellsF[a]
			b.center:SetColorTexture(c[1], c[2], c[3], 1)
			b.center:Show()
			-- half a link in each of the two cells it joins
			for _, other in ipairs({ p[k - 1] or 0, p[k + 1] or 0 }) do
				if other > 0 then
					local d = other - a
					local arm = b.arms[d == 1 and "R" or d == -1 and "L" or d > 0 and "D" or "U"]
					arm:SetColorTexture(c[1], c[2], c[3], 1)
					arm:Show()
				end
			end
		end
	end
	hud:SetText(string.format("%s %d/%d   %s %d%%", L["Ley Lines"], Done(), ncol, L["Filled"], math.floor(Filled() * 100 / (n * n) + 0.5)))
end

local function Message()
	local show = state == "won"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if show then
		msg:SetText(L["Board complete!"])
		msg2:SetText(string.format(L["In %d seconds   R: new board"], math.floor(time)))
	end
end

local function Layout()
	cell = math.min(56, math.floor(ROOM / n))
	x0 = math.floor((ns.AREA_W - n * cell) / 2)
	y0 = TOP - math.floor((ROOM - n * cell) / 2)
	local th = math.max(4, math.floor(cell * 0.34))
	for i, b in ipairs(cellsF) do
		if i <= n * n then
			local x, y = (i - 1) % n, math.floor((i - 1) / n)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", frame, "TOPLEFT", x0 + x * cell, y0 - y * cell)
			b:SetSize(cell, cell)
			b.dot:SetSize(math.floor(cell * 0.72), math.floor(cell * 0.72))
			b.center:SetSize(th, th)
			local half = math.ceil(cell / 2)
			b.arms.L:SetSize(half, th) b.arms.R:SetSize(half, th)
			b.arms.U:SetSize(th, half) b.arms.D:SetSize(th, half)
			b:Show()
		else
			b:Hide()
		end
	end
end

-- the note and the empty cells blinking while it shows
local function ShowNote()
	local on = noteT > 0 and state == "play"
	note:SetShown(on) noteBg:SetShown(on)
	if not on then return end
	local a = 0.12 + 0.22 * (0.5 + 0.5 * math.sin(noteT * 9))
	for i = 1, n * n do
		if not owner[i] then cellsF[i].tint:SetColorTexture(1, 0.75, 0.2, a) end
	end
end

local function NewGame(s)
	sizeNo = s or sizeNo or 1
	n = SIZES[sizeNo]
	Generate()
	owner, paths, history = {}, {}, {}
	for col = 1, ncol do paths[col] = {} end
	active, drawing, time, noteT = nil, false, 0, 0
	state = "play"
	for i, b in ipairs(sizeBtns) do b.label:SetTextColor(i == sizeNo and 1 or 0.6, i == sizeNo and 0.75 or 0.6, i == sizeNo and 0.2 or 0.7) end
	Layout()
	Message()
	ShowNote()
	Paint()
end

local function Begin()
	if state ~= "play" then return end
	local c = CellAt(ns.Cursor(frame))
	if not c then return end
	local col
	if dots[c] then
		col = dots[c]
		before = Snapshot()
		Clear(col)
		paths[col] = { c }
		owner[c] = col
	elseif owner[c] then
		col = owner[c]
		before = Snapshot()
		Truncate(col, c)
	else
		return
	end
	active, drawing = col, true
	noteT = 0
	ShowNote()
	Paint()
end

local function Finish()
	if not drawing then return end
	drawing = false
	-- a thread that only covers its own dot is no thread at all
	local p = paths[active]
	if #p == 1 then Clear(active) end
	if before and not Same(before, Snapshot()) then
		history[#history + 1] = before
		if Complete(active) then ns.Sound("Pop") end
	end
	before, active = nil, nil
	noteT = 0
	if Done() == ncol then
		if Filled() == n * n then
			state = "won"
			ns.Sound("Win")
			Message()
		else
			noteT = NOTE_TIME
		end
	end
	Paint()
end

local function Undo()
	if state ~= "play" or drawing then return end
	local s = table.remove(history)
	if s then Restore(s) Paint() end
end

local function ClearAll()
	if state ~= "play" or drawing then return end
	local any = false
	for col = 1, ncol do if #paths[col] > 0 then any = true end end
	if not any then return end
	history[#history + 1] = Snapshot()
	for col = 1, ncol do Clear(col) end
	Paint()
end

--------------------------------------------------------------------------------

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	hud = ns.Text(frame, 11, ns.C.amber)
	hud:SetPoint("TOPLEFT", 10, -8)
	sizeBtns = {}
	for i, s in ipairs(SIZES) do
		local b = ns.Button(frame, s .. "x" .. s, 36, 18, function() NewGame(i) end, ns.C.dim)
		b:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10 - (#SIZES - i) * 40, -4)
		sizeBtns[i] = b
	end

	cellsF = {}
	for i = 1, 81 do
		local b = CreateFrame("Frame", nil, frame)
		local bg = ns.Rect(b, { 0.09, 0.06, 0.15 }, "BACKGROUND")
		bg:SetPoint("TOPLEFT", 1, -1) bg:SetPoint("BOTTOMRIGHT", -1, 1)
		b.tint = ns.Rect(b, { 0, 0, 0, 0 }, "BORDER")
		b.tint:SetPoint("TOPLEFT", 1, -1) b.tint:SetPoint("BOTTOMRIGHT", -1, 1)
		b.arms = {
			L = ns.Rect(b, ns.C.white, "ARTWORK"), R = ns.Rect(b, ns.C.white, "ARTWORK"),
			U = ns.Rect(b, ns.C.white, "ARTWORK"), D = ns.Rect(b, ns.C.white, "ARTWORK"),
		}
		b.arms.L:SetPoint("RIGHT", b, "CENTER", 0, 0)
		b.arms.R:SetPoint("LEFT", b, "CENTER", 0, 0)
		b.arms.U:SetPoint("BOTTOM", b, "CENTER", 0, 0)
		b.arms.D:SetPoint("TOP", b, "CENTER", 0, 0)
		b.center = ns.Rect(b, ns.C.white, "ARTWORK", 1)
		b.center:SetPoint("CENTER")
		b.dot = b:CreateTexture(nil, "OVERLAY")
		ns.PuzzleSprite(b.dot, "crystal")
		b.dot:SetPoint("CENTER")
		b:Hide()
		cellsF[i] = b
	end

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 20)
	shade = ns.Rect(over, { 0, 0, 0, 0.8 }, "BACKGROUND")
	shade:SetPoint("LEFT", 0, -10) shade:SetPoint("RIGHT", 0, -10) shade:SetHeight(60)
	msg = ns.Text(over, 16, ns.C.amber)
	msg:SetPoint("TOP", shade, "TOP", 0, -10)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	noteBg = ns.Rect(over, { 0, 0, 0, 0.8 }, "BACKGROUND")
	noteBg:SetPoint("LEFT", 0, -10) noteBg:SetPoint("RIGHT", 0, -10) noteBg:SetHeight(26)
	noteBg:Hide()
	note = ns.Text(over, 12, ns.C.amber)
	note:SetPoint("CENTER", noteBg, "CENTER")
	note:SetText(L["All joined, but there are empty cells left"])
	note:Hide()
	return frame
end

function G.Start() NewGame(sizeNo or 1) end
function G.Stop() if drawing then Finish() end end
function G.Pause() if drawing then Finish() end end
function G.Restart() NewGame() end
function G.IsOver() return state == "won" end

function G.Update(dt)
	if state == "play" then time = time + dt end
	if noteT > 0 then
		noteT = math.max(0, noteT - dt)
		ShowNote()
		if noteT == 0 then Paint() end
	end
	if drawing then
		if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then Finish() return end
		local c = CellAt(ns.Cursor(frame))
		if c then
			local p = paths[active]
			local last = p[#p]
			if c ~= last then DragTo(c) Paint() end
		end
	end
end

function G.KeyDown(key)
	local num = tonumber(key)
	if num and SIZES[num] then NewGame(num) return true end
	if key == "CLICK" then
		if state == "won" then NewGame() else Begin() end
		return true
	end
	if state == "won" and (key == "SPACE" or key == "ENTER") then NewGame() return true end
	if key == "Z" then Undo() return true end
	if key == "C" then ClearAll() return true end
	return false
end

function G.KeyUp(key)
	if key == "CLICK" then Finish() end
end

ns.RegisterGame("threads", G)
