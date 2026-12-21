-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Mines: open every cell that has no mine. Numbers tell how many mines touch a
-- cell. Right-click plants a flag; clicking a number whose flags are all placed
-- opens its neighbours. The first click is never a mine.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local LEVELS = {
	{ name = "Easy", cols = 9, rows = 9, mines = 10, cell = 30 },
	{ name = "Medium", cols = 16, rows = 16, mines = 40, cell = 20 },
	{ name = "Hard", cols = 24, rows = 18, mines = 85, cell = 15 },
}
local TOP = -30

local G = { name = "Minefield", desc = "Clear a gnomish minefield without setting one off.",
	help = "Click: open   Right-click: flag   Click a number: open around it   1/2/3: level" }

local NUM_COLORS = {
	{ 0.35, 0.6, 1 }, { 0.35, 0.85, 0.4 }, { 1, 0.35, 0.35 }, { 0.7, 0.45, 1 },
	{ 1, 0.6, 0.2 }, { 0.3, 0.9, 0.9 }, { 0.9, 0.9, 0.9 }, { 0.6, 0.6, 0.6 },
}

local frame, cellsF, hud, lvlBtns, msg, msg2, shade
local levelNo, lv, mine, open, flag, count, placed, state, time, opened, flags, boomAt

local function K(c, r) return r * 64 + c end

local function Neighbours(c, r)
	local list = {}
	for dr = -1, 1 do for dc = -1, 1 do
		local nc, nr = c + dc, r + dr
		if (dc ~= 0 or dr ~= 0) and nc >= 0 and nr >= 0 and nc < lv.cols and nr < lv.rows then list[#list + 1] = { nc, nr } end
	end end
	return list
end

local function Message()
	local show = state == "won" or state == "lost"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "won" then msg:SetText(L["Field cleared!"]) msg2:SetText(string.format(L["In %d seconds   R: new game"], math.floor(time)))
	elseif state == "lost" then msg:SetText(L["Boom!"]) msg2:SetText(L["R: new game"]) end
end

local function PlaceMines(sc, sr)
	-- the first cell and its neighbours stay clear
	local safe = { [K(sc, sr)] = true }
	for _, n in ipairs(Neighbours(sc, sr)) do safe[K(n[1], n[2])] = true end
	local free = {}
	for r = 0, lv.rows - 1 do for c = 0, lv.cols - 1 do
		if not safe[K(c, r)] then free[#free + 1] = K(c, r) end
	end end
	for i = 1, math.min(lv.mines, #free) do
		local j = math.random(i, #free)
		free[i], free[j] = free[j], free[i]
		mine[free[i]] = true
	end
	for r = 0, lv.rows - 1 do for c = 0, lv.cols - 1 do
		local n = 0
		for _, nb in ipairs(Neighbours(c, r)) do if mine[K(nb[1], nb[2])] then n = n + 1 end end
		count[K(c, r)] = n
	end end
	placed = true
end

local function Paint()
	local cs = lv.cell
	for r = 0, lv.rows - 1 do
		for c = 0, lv.cols - 1 do
			local b = cellsF[r * 24 + c + 1]
			local k = K(c, r)
			local isOpen = open[k]
			local showMine = mine[k] and (isOpen or (state == "lost"))
			if isOpen or showMine then
				-- dug earth (red where the mine went off)
				local red = boomAt == k
				b.bg:SetTexture(nil) b.bg.pzFile = nil
				b.bg:SetColorTexture(red and 0.7 or 0.17, red and 0.15 or 0.14, red and 0.15 or 0.11, 1)
			else
				-- covered: a riveted gnomish plate
				ns.PuzzleSprite(b.bg, "plate")
				b.bg:SetVertexColor(1, 1, 1, 1)
			end
			b.hi:Hide()
			b.mine:SetShown(showMine and true or false)
			local wrongFlag = state == "lost" and flag[k] and not mine[k]
			b.flag:SetShown((flag[k] and not isOpen and not showMine) or false)
			b.pole:Hide()
			b.cross:SetShown(wrongFlag or false)
			local n = isOpen and not mine[k] and count[k] or 0
			if n > 0 then
				local col = NUM_COLORS[n]
				b.text:SetText(n)
				b.text:SetTextColor(col[1], col[2], col[3])
			else
				b.text:SetText("")
			end
		end
	end
	hud:SetText(string.format("%s %d   %s %d", L["Mines left"], lv.mines - flags, L["Time"], math.floor(time)))
end

local function Layout()
	local cs = lv.cell
	local x0 = (ns.AREA_W - lv.cols * cs) / 2
	local y0 = TOP - math.max(0, (320 - lv.rows * cs) / 2)
	for i, b in ipairs(cellsF) do
		local c, r = (i - 1) % 24, math.floor((i - 1) / 24)
		if c < lv.cols and r < lv.rows then
			b:SetSize(cs - 1, cs - 1)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", frame, "TOPLEFT", x0 + c * cs, y0 - r * cs)
			b.text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", math.max(9, math.floor(cs * 0.6)), "OUTLINE, MONOCHROME")
			b.mine:SetSize(cs * 0.85, cs * 0.85)
			b.flag:SetSize(cs * 0.85, cs * 0.85)
			b.pole:SetSize(math.max(1, cs * 0.08), cs * 0.55)
			b.cross:SetSize(cs * 0.7, math.max(2, cs * 0.12))
			b.c, b.r = c, r
			b:Show()
		else
			b:Hide()
		end
	end
end

local function NewGame(n)
	levelNo = n or levelNo or 1
	lv = LEVELS[levelNo]
	mine, open, flag, count = {}, {}, {}, {}
	placed, state, time, opened, flags, boomAt = false, "play", 0, 0, 0, nil
	for i, b in ipairs(lvlBtns) do b.label:SetTextColor(i == levelNo and 1 or 0.6, i == levelNo and 0.75 or 0.6, i == levelNo and 0.2 or 0.7) end
	Layout()
	Message()
	Paint()
end

local function CheckWin()
	if opened >= lv.cols * lv.rows - lv.mines then
		state = "won"
		for k in pairs(mine) do if not flag[k] then flag[k] = true flags = flags + 1 end end
		ns.Sound("Win")
		Message()
	end
end

local function Open(c, r)
	local k = K(c, r)
	if open[k] or flag[k] then return end
	if mine[k] then
		boomAt, state = k, "lost"
		open[k] = true
		ns.Sound("Boom")
		Message()
		return
	end
	-- flood fill from empty cells
	local stack = { { c, r } }
	while #stack > 0 do
		local p = table.remove(stack)
		local pk = K(p[1], p[2])
		if not open[pk] and not flag[pk] then
			open[pk] = true
			opened = opened + 1
			if count[pk] == 0 then
				for _, nb in ipairs(Neighbours(p[1], p[2])) do
					if not open[K(nb[1], nb[2])] then stack[#stack + 1] = nb end
				end
			end
		end
	end
end

local function Click(b, button)
	if state ~= "play" then return end
	local c, r = b.c, b.r
	local k = K(c, r)
	if button == "RightButton" then
		if not open[k] then
			flag[k] = not flag[k] or nil
			flags = flags + (flag[k] and 1 or -1)
		end
	elseif open[k] then
		-- a number with all its flags placed opens the cells around it
		local n = 0
		for _, nb in ipairs(Neighbours(c, r)) do if flag[K(nb[1], nb[2])] then n = n + 1 end end
		if n == count[k] and n > 0 then
			for _, nb in ipairs(Neighbours(c, r)) do
				if state == "play" then Open(nb[1], nb[2]) end
			end
		end
	else
		if not placed then PlaceMines(c, r) end
		Open(c, r)
		if state == "play" then ns.Sound("Pop") end
	end
	if state == "play" then CheckWin() end
	Paint()
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	hud = ns.Text(frame, 11, ns.C.amber)
	hud:SetPoint("TOPLEFT", 10, -8)
	lvlBtns = {}
	for i, l in ipairs(LEVELS) do
		local b = ns.Button(frame, L[l.name], 64, 18, function() NewGame(i) end, ns.C.dim)
		b:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10 - (#LEVELS - i) * 68, -4)
		lvlBtns[i] = b
	end

	cellsF = {}
	for i = 1, 24 * 18 do
		local b = CreateFrame("Button", nil, frame)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b.bg = ns.Rect(b, ns.C.white, "BACKGROUND")
		b.bg:SetAllPoints()
		b.hi = ns.Rect(b, { 0.36, 0.38, 0.56 }, "BORDER")
		b.hi:SetPoint("TOPLEFT") b.hi:SetPoint("TOPRIGHT") b.hi:SetHeight(2)
		b.text = ns.Text(b, 12, ns.C.white)
		b.text:SetPoint("CENTER", 1, 0)
		b.mine = b:CreateTexture(nil, "ARTWORK")
		ns.PuzzleSprite(b.mine, "mine")
		b.mine:SetPoint("CENTER")
		b.pole = ns.Rect(b, { 0.85, 0.85, 0.9 }, "ARTWORK")
		b.pole:SetPoint("CENTER", 0, 0)
		b.flag = b:CreateTexture(nil, "ARTWORK", nil, 1)
		ns.PuzzleSprite(b.flag, "flag")
		b.flag:SetPoint("CENTER")
		b.cross = ns.Rect(b, { 1, 0.3, 0.3 }, "OVERLAY")
		b.cross:SetPoint("CENTER")
		b:SetScript("OnClick", function(self, button) Click(self, button) end)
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
	return frame
end

function G.Start() NewGame(levelNo or 1) end

function G.Stop() end
function G.Restart() NewGame() end
function G.IsOver() return state ~= "play" end

function G.Update(dt)
	if state == "play" and placed then
		time = time + dt
		hud:SetText(string.format("%s %d   %s %d", L["Mines left"], lv.mines - flags, L["Time"], math.floor(time)))
	end
end

function G.KeyDown(key)
	local n = tonumber(key)
	if n and LEVELS[n] then NewGame(n) return true end
	if (state ~= "play" and (key == "SPACE" or key == "ENTER")) then NewGame() return true end
	return false
end

function G.KeyUp() end

ns.RegisterGame("mines", G)
