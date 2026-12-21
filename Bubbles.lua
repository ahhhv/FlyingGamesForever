-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Bubbles: aim and shoot bubbles; three or more of a colour pop, and whatever
-- hangs from them falls. The ceiling comes down every few shots.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local D = 28                     -- bubble size
local R = D / 2
local COLS = 10                  -- bubbles in an even row (odd rows have one less)
local ROWH = D * 0.866
local W, H = COLS * D, 340
local CX, CY = 10, -12           -- canvas position in the area
local SHOOT_X, SHOOT_Y = W / 2, H - 26
local DEATH_Y = H - 52           -- a bubble below this line ends the game
local MAXROWS = 14
local SPEED = 620
local AIM_MIN, AIM_MAX = math.rad(-78), math.rad(78)
local AIM_SPEED = 1.8            -- radians per second
local SHOTS_PER_DROP = 8

local COLORS = {
	{ 1.00, 0.30, 0.35 },
	{ 0.30, 0.65, 1.00 },
	{ 1.00, 0.85, 0.25 },
	{ 0.35, 0.90, 0.40 },
	{ 0.80, 0.40, 1.00 },
	{ 1.00, 0.55, 0.15 },
}

local G = { name = "Bubbles", desc = "Aim, shoot and pop three elemental orbs alike.",
	help = "Left/Right or mouse: aim   Space, Up or click: shoot   P: pause" }

local frame, canvas, cellTex, shotTex, nextTex, guide, fallTex, ceilingTex, deathLine
local scoreText, levelText, msg, msg2, shade
local grid, ceil, shots, level, score, ncolors
local state, aim, keyL, keyR, lastMouse
local shot, cur, nextColor, falling

local function CellXY(r, c)
	local odd = r % 2 == 1
	return c * D + (odd and R or 0) + R, ceil + r * ROWH + R
end

local function RowLen(r) return (r % 2 == 1) and COLS - 1 or COLS end

local function Valid(r, c) return r >= 0 and r < MAXROWS and c >= 0 and c < RowLen(r) end

local function Get(r, c) return grid[r] and grid[r][c] end

local function Neighbours(r, c)
	local odd = r % 2 == 1
	local list = { { r, c - 1 }, { r, c + 1 } }
	local dc = odd and 0 or -1
	for _, dr in ipairs({ -1, 1 }) do
		list[#list + 1] = { r + dr, c + dc }
		list[#list + 1] = { r + dr, c + dc + 1 }
	end
	return list
end

local function ColorsLeft()
	local seen, list = {}, {}
	for r = 0, MAXROWS - 1 do
		for c = 0, COLS - 1 do
			local k = Get(r, c)
			if k and not seen[k] then seen[k] = true list[#list + 1] = k end
		end
	end
	return list
end

local function RandomColor()
	local left = ColorsLeft()
	if #left == 0 then return math.random(ncolors) end
	return left[math.random(#left)]
end

local function Message()
	local show = state ~= "play"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then msg:SetText(L["Bubbles"]) msg2:SetText(L["Space or click to start"])
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "next" then msg:SetText(string.format(L["Level %d"], level)) msg2:SetText(L["Space or click to start"])
	elseif state == "over" then msg:SetText(L["Game over"]) msg2:SetText(L["Space or click to play again"]) end
end

local function LoadLevel()
	grid, ceil, shots, falling, shot = {}, 0, 0, {}, nil
	ncolors = math.min(#COLORS, 3 + math.floor((level + 1) / 2))
	local rows = math.min(8, 4 + level)
	for r = 0, MAXROWS - 1 do
		grid[r] = {}
		if r < rows then
			for c = 0, RowLen(r) - 1 do grid[r][c] = math.random(ncolors) end
		end
	end
	cur, nextColor = RandomColor(), RandomColor()
end

local function NewGame()
	level, score = 1, 0
	LoadLevel()
	state = "play"
	Message()
end

local function Lowest()
	local y = 0
	for r = 0, MAXROWS - 1 do
		for c = 0, COLS - 1 do
			if Get(r, c) then local _, cy = CellXY(r, c) y = math.max(y, cy + R) end
		end
	end
	return y
end

-- pop matches and drop what no longer hangs from the ceiling
local function Resolve(r, c)
	local k = grid[r][c]
	local group, seen, stack = {}, { [r * 100 + c] = true }, { { r, c } }
	while #stack > 0 do
		local p = table.remove(stack)
		group[#group + 1] = p
		for _, n in ipairs(Neighbours(p[1], p[2])) do
			local key = n[1] * 100 + n[2]
			if not seen[key] and Valid(n[1], n[2]) and Get(n[1], n[2]) == k then
				seen[key] = true
				stack[#stack + 1] = n
			end
		end
	end
	if #group < 3 then return end
	for _, p in ipairs(group) do
		local x, y = CellXY(p[1], p[2])
		falling[#falling + 1] = { x = x, y = y, vy = -60, k = grid[p[1]][p[2]], pop = 0.15 }
		grid[p[1]][p[2]] = nil
	end
	score = score + #group * 10

	-- what's still attached to the top row
	local attached, st = {}, {}
	for c = 0, COLS - 1 do
		if Get(0, c) then attached[c] = true st[#st + 1] = { 0, c } end
	end
	while #st > 0 do
		local p = table.remove(st)
		for _, n in ipairs(Neighbours(p[1], p[2])) do
			local key = n[1] * 100 + n[2]
			if Valid(n[1], n[2]) and Get(n[1], n[2]) and not attached[key] then
				attached[key] = true
				st[#st + 1] = n
			end
		end
	end
	local dropped = 0
	for rr = 1, MAXROWS - 1 do
		for cc = 0, COLS - 1 do
			if Get(rr, cc) and not attached[rr * 100 + cc] then
				local x, y = CellXY(rr, cc)
				falling[#falling + 1] = { x = x, y = y, vy = 0, k = grid[rr][cc] }
				grid[rr][cc] = nil
				dropped = dropped + 1
			end
		end
	end
	score = score + dropped * 20 * math.max(1, dropped)
end

local function Stick(x, y)
	-- nearest free cell to where the bubble stopped
	local best, bd
	local r0 = math.floor((y - ceil - R) / ROWH + 0.5)
	for r = math.max(0, r0 - 1), math.min(MAXROWS - 1, r0 + 1) do
		for c = 0, RowLen(r) - 1 do
			if not Get(r, c) then
				local cx, cy = CellXY(r, c)
				local d = (cx - x) ^ 2 + (cy - y) ^ 2
				-- it must touch the ceiling or another bubble
				local touches = r == 0
				if not touches then
					for _, n in ipairs(Neighbours(r, c)) do
						if Valid(n[1], n[2]) and Get(n[1], n[2]) then touches = true break end
					end
				end
				if touches and (not bd or d < bd) then best, bd = { r, c }, d end
			end
		end
	end
	if not best then state = "over" Message() return end
	grid[best[1]][best[2]] = shot.k
	shot = nil
	Resolve(best[1], best[2])

	if #ColorsLeft() == 0 then
		level = level + 1
		score = score + 1000
		LoadLevel()
		state = "next"
		Message()
		return
	end
	shots = shots + 1
	if shots % SHOTS_PER_DROP == 0 then ceil = ceil + ROWH end
	if Lowest() > DEATH_Y then state = "over" Message() return end
	-- the next colour must still be on the board
	local left, ok = ColorsLeft(), false
	for _, k in ipairs(left) do if k == cur then ok = true end end
	if not ok then cur = RandomColor() end
	ok = false
	for _, k in ipairs(left) do if k == nextColor then ok = true end end
	if not ok then nextColor = RandomColor() end
end

local function Shoot()
	if shot then return end
	shot = { x = SHOOT_X, y = SHOOT_Y, vx = math.sin(aim) * SPEED, vy = -math.cos(aim) * SPEED, k = cur }
	cur, nextColor = nextColor, RandomColor()
end

local function MoveShot(dt)
	local s = shot
	s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
	if s.x < R then s.x, s.vx = R, math.abs(s.vx) end
	if s.x > W - R then s.x, s.vx = W - R, -math.abs(s.vx) end
	if s.y - R <= ceil then Stick(s.x, s.y) return end
	local lim = (D * 0.85) ^ 2
	for r = 0, MAXROWS - 1 do
		for c = 0, COLS - 1 do
			if Get(r, c) then
				local cx, cy = CellXY(r, c)
				if (cx - s.x) ^ 2 + (cy - s.y) ^ 2 < lim then Stick(s.x, s.y) return end
			end
		end
	end
end

-- elemental orbs, in the same order as the colours
local ORBS = { "orb_fire", "orb_frost", "orb_holy", "orb_nature", "orb_arcane", "orb_shadow" }

local function Tint(t, k, a)
	ns.PuzzleSprite(t, ORBS[k])
	t:SetVertexColor(1, 1, 1, a or 1)
end

local function Render()
	for r = 0, MAXROWS - 1 do
		for c = 0, COLS - 1 do
			local t = cellTex[r][c]
			local k = Get(r, c)
			if t and k then
				local x, y = CellXY(r, c)
				t:SetPoint("CENTER", canvas, "TOPLEFT", x, -y)
				Tint(t, k)
				t:Show() t.shine:Show()
			elseif t then
				t:Hide() t.shine:Hide()
			end
		end
	end
	if shot then
		shotTex:SetPoint("CENTER", canvas, "TOPLEFT", shot.x, -shot.y)
		Tint(shotTex, shot.k)
		shotTex:Show()
	else
		shotTex:Hide()
	end
	-- loaded bubble, next bubble, aim guide
	Tint(nextTex.cur, cur) Tint(nextTex.nxt, nextColor)
	for i, d in ipairs(guide) do
		local dist = 18 + i * 16
		d:SetPoint("CENTER", canvas, "TOPLEFT", SHOOT_X + math.sin(aim) * dist, -(SHOOT_Y - math.cos(aim) * dist))
	end
	for i, t in ipairs(fallTex) do
		local f = falling[i]
		if f then
			t:SetPoint("CENTER", canvas, "TOPLEFT", f.x, -f.y)
			Tint(t, f.k, f.pop and 0.6 or 1)
			t:Show()
		else
			t:Hide()
		end
	end
	ceilingTex:SetHeight(math.max(1, ceil))
	scoreText:SetText(score)
	levelText:SetText(level)
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	border:SetPoint("TOPLEFT", CX - 3, CY + 3)
	border:SetSize(W + 6, H + 6)
	ns.Box(border, ns.C.bg, ns.C.cyan, 2)

	canvas = CreateFrame("Frame", nil, frame)
	canvas:SetPoint("TOPLEFT", CX, CY)
	canvas:SetSize(W, H)
	canvas:SetFrameLevel(border:GetFrameLevel() + 2)
	if canvas.SetClipsChildren then canvas:SetClipsChildren(true) end

	ceilingTex = ns.Rect(canvas, { 0.25, 0.25, 0.40 }, "BACKGROUND", 1)
	ceilingTex:SetPoint("TOPLEFT") ceilingTex:SetPoint("TOPRIGHT")
	deathLine = ns.Rect(canvas, { 1, 0.3, 0.4, 0.35 }, "BACKGROUND", 2)
	deathLine:SetPoint("TOPLEFT", 0, -DEATH_Y) deathLine:SetPoint("TOPRIGHT", 0, -DEATH_Y) deathLine:SetHeight(1)

	local function Bubble(layer)
		local t = ns.Disc(canvas, D - 2, ns.C.white, "ARTWORK", layer or 0)
		t.shine = ns.Rect(canvas, { 1, 1, 1, 0 }, "ARTWORK", (layer or 0) + 1)   -- the orbs have their own shine
		t.shine:SetSize(5, 5)
		t.shine:SetPoint("CENTER", t, "CENTER", -5, 5)
		return t
	end

	cellTex = {}
	for r = 0, MAXROWS - 1 do
		cellTex[r] = {}
		for c = 0, RowLen(r) - 1 do cellTex[r][c] = Bubble() end
	end
	shotTex = ns.Disc(canvas, D - 2, ns.C.white, "ARTWORK", 3)
	fallTex = {}
	for i = 1, 40 do fallTex[i] = ns.Disc(canvas, D - 2, ns.C.white, "ARTWORK", 2) end

	guide = {}
	for i = 1, 9 do
		local d = ns.Rect(canvas, { 1, 1, 1, 0.5 - i * 0.04 }, "ARTWORK", 4)
		d:SetSize(3, 3)
		guide[i] = d
	end

	-- launcher
	local base = ns.Rect(canvas, { 0.25, 0.25, 0.40 }, "ARTWORK", -1)
	base:SetSize(44, 10)
	base:SetPoint("CENTER", canvas, "TOPLEFT", SHOOT_X, -(SHOOT_Y + 16))
	nextTex = {}
	nextTex.cur = ns.Disc(canvas, D - 2, ns.C.white, "ARTWORK", 1)
	nextTex.cur:SetPoint("CENTER", canvas, "TOPLEFT", SHOOT_X, -SHOOT_Y)

	-- side panel
	local sx = CX + W + 16
	local nl = ns.Text(frame, 11, ns.C.dim)
	nl:SetPoint("TOPLEFT", sx, CY - 6)
	nl:SetText(L["Next"])
	nextTex.nxt = ns.Disc(frame, D - 2, ns.C.white, "ARTWORK")
	nextTex.nxt:SetPoint("TOPLEFT", sx + 10, CY - 24)
	local function Label(text, y)
		local l = ns.Text(frame, 11, ns.C.dim)
		l:SetPoint("TOPLEFT", sx, y)
		l:SetText(L[text])
		local v = ns.Text(frame, 16, ns.C.amber)
		v:SetPoint("TOPLEFT", sx, y - 14)
		return v
	end
	scoreText = Label("Score", CY - 70)
	levelText = Label("Level", CY - 110)

	shade = ns.Rect(canvas, { 0, 0, 0, 0.65 }, "OVERLAY", -1)
	shade:SetPoint("LEFT", 0, 10) shade:SetPoint("RIGHT", 0, 10) shade:SetHeight(70)
	msg = ns.Text(canvas, 16, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -14)
	msg2 = ns.Text(canvas, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -10)
	return frame
end

function G.Start()
	level, score, aim = 1, 0, 0
	keyL, keyR, lastMouse = false, false, nil
	LoadLevel()
	state = "ready"
	Render()
	Message()
end

function G.Pause()
	keyL, keyR = false, false
	if state == "play" then state = "pause" Message() end
end

function G.Stop()
	keyL, keyR = false, false
	state = "ready"
end

function G.Update(dt)
	-- falling bubbles keep falling whatever the state
	for i = #falling, 1, -1 do
		local f = falling[i]
		if f.pop then
			f.pop = f.pop - dt
			if f.pop <= 0 then table.remove(falling, i) end
		else
			f.vy = f.vy + 900 * dt
			f.y = f.y + f.vy * dt
			if f.y > H + D then table.remove(falling, i) end
		end
	end
	if state == "play" then
		local dir = (keyR and 1 or 0) - (keyL and 1 or 0)
		if dir ~= 0 then
			aim = aim + dir * AIM_SPEED * dt
		else
			local mx, my = ns.Cursor(canvas)
			if mx and (not lastMouse or math.abs(mx - lastMouse[1]) + math.abs(my - lastMouse[2]) > 0.5) then
				if my < SHOOT_Y - 4 then aim = math.atan((mx - SHOOT_X) / (SHOOT_Y - my)) end
				lastMouse = { mx, my }
			end
		end
		aim = math.max(AIM_MIN, math.min(AIM_MAX, aim))
		if shot then
			local n = math.max(1, math.ceil(SPEED * dt / 6))
			for _ = 1, n do
				if not shot or state ~= "play" then break end
				MoveShot(dt / n)
			end
		end
	end
	Render()
end

local ALIAS = { A = "LEFT", D = "RIGHT", W = "UP" }

function G.KeyDown(key)
	key = ALIAS[key] or key
	if key == "LEFT" then keyL = true return true end
	if key == "RIGHT" then keyR = true return true end
	if key == "SPACE" or key == "UP" or key == "ENTER" or key == "CLICK" then
		if state == "ready" or state == "over" then NewGame()
		elseif state == "next" or state == "pause" then state = "play" Message()
		elseif state == "play" then Shoot() end
		return key ~= "CLICK"
	end
	if key == "P" then
		if state == "play" then state = "pause" Message()
		elseif state == "pause" then state = "play" Message() end
		return true
	end
	return false
end

function G.KeyUp(key)
	key = ALIAS[key] or key
	if key == "LEFT" then keyL = false elseif key == "RIGHT" then keyR = false end
end

ns.RegisterGame("bubbles", G)
