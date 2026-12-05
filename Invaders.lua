-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Invaders: waves of invaders march down; shoot them before they land.
-- Shields wear away under fire, and a saucer crosses the top now and then.
-- Drawn only with plain rectangles (no lines, rotations or stretched textures).
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local W, H = 340, 316
local CX, CY = (ns.AREA_W - W) / 2, -30
local COLS, ROWS = 9, 5
local COLW, ROWH = 30, 24
local AW, AH = 20, 14                 -- invader size
local PLAYER_Y = H - 22
local PW, PH = 24, 10
local PLAYER_SPEED = 170
local SHOT_SPEED, ENEMY_SHOT_SPEED = 380, 150
local MAX_ENEMY_SHOTS = 3
local SHIELDS, SBW, SBH, SB = 4, 8, 5, 4   -- shields, blocks across/down, block size
local SHIELD_Y = H - 70
local UFO_Y, UFO_W = 26, 28

local G = { name = "Invaders", desc = "Shoot down the waves before they land.",
	help = "Left/Right or A/D: move   Space: shoot   P: pause" }

local ROW_KIND = { 3, 2, 2, 1, 1 }    -- top row is worth more
local KIND_COLOR = { { 0.35, 1.00, 0.45 }, { 0.30, 0.85, 1.00 }, { 1.00, 0.40, 0.70 } }
local KIND_POINTS = { 10, 20, 30 }

local frame, canvas, aliensTex, playerTex, shotTex, eshotTex, shieldTex, ufoTex, hud, msg, msg2, shade
local state, wave, lives, score, alive, aliveCount, formX, formY, dir, stepT, animFrame
local px, keyL, keyR, shot, eshots, shields, ufo, ufoT, deadT, clock

local function Message()
	local show = state ~= "play"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then msg:SetText(L["Invaders"]) msg2:SetText(L["Space to start"])
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "next" then msg:SetText(string.format(L["Wave %d"], wave)) msg2:SetText(L["Space to start"])
	elseif state == "dead" then msg:SetText(L["Hit!"]) msg2:SetText("")
	elseif state == "over" then msg:SetText(L["Game over"]) msg2:SetText(L["Space to play again"]) end
end

local function AlienXY(r, c) return formX + (c - 1) * COLW, formY + (r - 1) * ROWH end

local function NewWave()
	alive, aliveCount = {}, ROWS * COLS
	for r = 1, ROWS do
		alive[r] = {}
		for c = 1, COLS do alive[r][c] = true end
	end
	formX = (W - (COLS - 1) * COLW - AW) / 2
	formY = 44 + math.min(4, wave - 1) * 10
	dir, stepT, animFrame = 1, 0, 0
	shot, eshots = nil, {}
	ufo, ufoT = nil, 18 + math.random() * 10
end

local function NewShields()
	shields = {}
	for s = 1, SHIELDS do
		shields[s] = {}
		for y = 1, SBH do
			shields[s][y] = {}
			for x = 1, SBW do
				-- an arch: no blocks in the bottom middle
				local hole = y >= SBH - 1 and x >= 3 and x <= SBW - 2
				local corner = y == 1 and (x == 1 or x == SBW)
				shields[s][y][x] = not hole and not corner
			end
		end
	end
end

local function ShieldX(s) return (s - 0.5) * W / SHIELDS - SBW * SB / 2 end

-- a shot hitting a shield block removes it
local function HitShield(x, y, w, h)
	for s = 1, SHIELDS do
		local sx = ShieldX(s)
		if x + w > sx and x < sx + SBW * SB and y + h > SHIELD_Y and y < SHIELD_Y + SBH * SB then
			for by = 1, SBH do
				for bx = 1, SBW do
					if shields[s][by][bx] then
						local bxp, byp = sx + (bx - 1) * SB, SHIELD_Y + (by - 1) * SB
						if x + w > bxp and x < bxp + SB and y + h > byp and y < byp + SB then
							shields[s][by][bx] = false
							return true
						end
					end
				end
			end
		end
	end
	return false
end

local function NewGame()
	wave, lives, score = 1, 3, 0
	px = W / 2 - PW / 2
	NewWave()
	NewShields()
	state = "next"
	Message()
end

local function StepInterval()
	return 0.05 + 0.55 * (aliveCount / (ROWS * COLS)) / (1 + (wave - 1) * 0.15)
end

local function Bounds()
	local minC, maxC, maxR = COLS, 1, 1
	for r = 1, ROWS do for c = 1, COLS do
		if alive[r][c] then minC = math.min(minC, c) maxC = math.max(maxC, c) maxR = math.max(maxR, r) end
	end end
	return minC, maxC, maxR
end

local function Die()
	lives = lives - 1
	state, deadT = "dead", 1.2
	shot, eshots = nil, {}
	ns.Sound("InvBoom")
	Message()
end

local function Render()
	for r = 1, ROWS do
		for c = 1, COLS do
			local a = aliensTex[r][c]
			if alive[r][c] then
				local x, y = AlienXY(r, c)
				a:SetPoint("TOPLEFT", canvas, "TOPLEFT", x, -y)
				a:Show()
				-- legs out on one step, in on the next
				local out = animFrame % 2 == 0
				a.legL:SetPoint("TOPLEFT", a, "TOPLEFT", out and 0 or 4, -10)
				a.legR:SetPoint("TOPRIGHT", a, "TOPRIGHT", out and 0 or -4, -10)
			else
				a:Hide()
			end
		end
	end
	playerTex:SetPoint("TOPLEFT", canvas, "TOPLEFT", px, -PLAYER_Y)
	playerTex:SetShown(state ~= "dead" or math.floor(clock * 10) % 2 == 0)
	if shot then shotTex:SetPoint("TOPLEFT", canvas, "TOPLEFT", shot.x, -shot.y) shotTex:Show() else shotTex:Hide() end
	for i, t in ipairs(eshotTex) do
		local s = eshots[i]
		if s then
			t:SetPoint("TOPLEFT", canvas, "TOPLEFT", s.x + ((math.floor(clock * 12) % 2 == 0) and 1 or -1), -s.y)
			t:Show()
		else
			t:Hide()
		end
	end
	for s = 1, SHIELDS do
		for by = 1, SBH do
			for bx = 1, SBW do shieldTex[s][by][bx]:SetShown(shields[s][by][bx]) end
		end
	end
	if ufo then ufoTex:SetPoint("TOPLEFT", canvas, "TOPLEFT", ufo.x, -UFO_Y) ufoTex:Show() else ufoTex:Hide() end
	hud:SetText(string.format("%s %d     %s %d     %s %d", L["Score"], score, L["Lives"], math.max(lives, 0), L["Wave"], wave))
end

-- an invader, from a handful of rectangles
local function Invader(parent, kind)
	local col = KIND_COLOR[kind]
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(AW, AH)
	local head = ns.Rect(f, col, "ARTWORK") head:SetSize(12, 4) head:SetPoint("TOP", 0, 0)
	local body = ns.Rect(f, col, "ARTWORK") body:SetSize(AW, 6) body:SetPoint("TOP", 0, -4)
	if kind == 3 then
		local a1 = ns.Rect(f, col, "ARTWORK") a1:SetSize(2, 3) a1:SetPoint("BOTTOMLEFT", head, "TOPLEFT", 1, 0)
		local a2 = ns.Rect(f, col, "ARTWORK") a2:SetSize(2, 3) a2:SetPoint("BOTTOMRIGHT", head, "TOPRIGHT", -1, 0)
	elseif kind == 2 then
		local e1 = ns.Rect(f, col, "ARTWORK") e1:SetSize(3, 4) e1:SetPoint("TOPLEFT", body, "TOPLEFT", -2, 2)
		local e2 = ns.Rect(f, col, "ARTWORK") e2:SetSize(3, 4) e2:SetPoint("TOPRIGHT", body, "TOPRIGHT", 2, 2)
	end
	local eye1 = ns.Rect(f, { 0.03, 0.03, 0.08 }, "ARTWORK", 1) eye1:SetSize(3, 3) eye1:SetPoint("TOPLEFT", body, "TOPLEFT", 5, -1)
	local eye2 = ns.Rect(f, { 0.03, 0.03, 0.08 }, "ARTWORK", 1) eye2:SetSize(3, 3) eye2:SetPoint("TOPRIGHT", body, "TOPRIGHT", -5, -1)
	f.legL = ns.Rect(f, col, "ARTWORK") f.legL:SetSize(4, 4)
	f.legR = ns.Rect(f, col, "ARTWORK") f.legR:SetSize(4, 4)
	return f
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	border:SetPoint("TOPLEFT", CX - 3, CY + 3)
	border:SetSize(W + 6, H + 6)
	ns.Box(border, ns.C.bg, ns.C.pink, 2)

	canvas = CreateFrame("Frame", nil, frame)
	canvas:SetPoint("TOPLEFT", CX, CY)
	canvas:SetSize(W, H)
	canvas:SetFrameLevel(border:GetFrameLevel() + 2)
	if canvas.SetClipsChildren then canvas:SetClipsChildren(true) end

	for i = 1, 30 do
		local s = ns.Rect(canvas, { 0.55, 0.55, 0.75, 0.6 }, "BACKGROUND")
		s:SetSize(2, 2) s:SetPoint("TOPLEFT", math.random(2, W - 4), -math.random(2, H - 40))
	end
	local ground = ns.Rect(canvas, { 0.30, 0.90, 0.40 }, "BACKGROUND", 1)
	ground:SetPoint("BOTTOMLEFT", 0, 6) ground:SetPoint("BOTTOMRIGHT", 0, 6) ground:SetHeight(2)

	aliensTex = {}
	for r = 1, ROWS do
		aliensTex[r] = {}
		for c = 1, COLS do aliensTex[r][c] = Invader(canvas, ROW_KIND[r]) end
	end

	-- cannon
	playerTex = CreateFrame("Frame", nil, canvas)
	playerTex:SetSize(PW, PH + 6)
	local base = ns.Rect(playerTex, ns.C.cyan, "ARTWORK") base:SetSize(PW, PH - 2) base:SetPoint("BOTTOM", 0, 0)
	local mid = ns.Rect(playerTex, ns.C.cyan, "ARTWORK") mid:SetSize(PW - 8, 3) mid:SetPoint("BOTTOM", 0, PH - 2)
	local gun = ns.Rect(playerTex, ns.C.cyan, "ARTWORK") gun:SetSize(4, 5) gun:SetPoint("BOTTOM", 0, PH + 1)

	shotTex = ns.Rect(canvas, { 1, 1, 0.6 }, "ARTWORK", 2)
	shotTex:SetSize(2, 8)
	eshotTex = {}
	for i = 1, MAX_ENEMY_SHOTS do
		local t = ns.Rect(canvas, { 1, 0.45, 0.35 }, "ARTWORK", 2)
		t:SetSize(3, 8)
		eshotTex[i] = t
	end

	shieldTex = {}
	for s = 1, SHIELDS do
		shieldTex[s] = {}
		for by = 1, SBH do
			shieldTex[s][by] = {}
			for bx = 1, SBW do
				local t = ns.Rect(canvas, { 0.30, 0.90, 0.40 }, "ARTWORK")
				t:SetSize(SB, SB)
				t:SetPoint("TOPLEFT", ShieldX(s) + (bx - 1) * SB, -(SHIELD_Y + (by - 1) * SB))
				shieldTex[s][by][bx] = t
			end
		end
	end

	-- saucer
	ufoTex = CreateFrame("Frame", nil, canvas)
	ufoTex:SetSize(UFO_W, 12)
	local dome = ns.Rect(ufoTex, { 1, 0.3, 0.3 }, "ARTWORK") dome:SetSize(12, 4) dome:SetPoint("TOP", 0, 0)
	local hull = ns.Rect(ufoTex, { 1, 0.3, 0.3 }, "ARTWORK") hull:SetSize(UFO_W, 5) hull:SetPoint("TOP", 0, -4)
	local feet = ns.Rect(ufoTex, { 1, 0.3, 0.3 }, "ARTWORK") feet:SetSize(UFO_W - 10, 3) feet:SetPoint("TOP", 0, -9)
	for i = -1, 1 do
		local w = ns.Rect(ufoTex, { 1, 0.9, 0.5 }, "ARTWORK", 1) w:SetSize(3, 2) w:SetPoint("TOP", i * 7, -6)
	end

	hud = ns.Text(frame, 11, ns.C.amber)
	hud:SetPoint("TOPLEFT", CX, -10)

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(canvas:GetFrameLevel() + 10)
	shade = ns.Rect(over, { 0, 0, 0, 0.7 }, "BACKGROUND")
	shade:SetPoint("TOPLEFT", CX, CY - H / 2 + 50)
	shade:SetSize(W, 64)
	msg = ns.Text(over, 16, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -12)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start()
	wave, lives, score, clock = 1, 3, 0, 0
	px = W / 2 - PW / 2
	keyL, keyR = false, false
	NewWave()
	NewShields()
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
	clock = clock + dt
	if state == "dead" then
		deadT = deadT - dt
		if deadT <= 0 then
			if lives <= 0 then state = "over" else state = "play" px = W / 2 - PW / 2 end
			Message()
		end
		Render()
		return
	end
	if state ~= "play" then Render() return end

	-- cannon
	local d = (keyR and 1 or 0) - (keyL and 1 or 0)
	px = math.max(2, math.min(W - PW - 2, px + d * PLAYER_SPEED * dt))

	-- the formation steps sideways, and down at the edges
	stepT = stepT + dt
	if stepT >= StepInterval() then
		stepT = 0
		animFrame = animFrame + 1
		local minC, maxC, maxR = Bounds()
		local left = formX + (minC - 1) * COLW
		local right = formX + (maxC - 1) * COLW + AW
		if (dir > 0 and right + 6 > W - 4) or (dir < 0 and left - 6 < 4) then
			dir = -dir
			formY = formY + 10
		else
			formX = formX + dir * 6
		end
		local _, by = AlienXY(maxR, 1)
		if by + AH >= PLAYER_Y then lives = 0 Die() Render() return end
		-- invaders crush the shields they walk through
		for r = 1, ROWS do for c = 1, COLS do
			if alive[r][c] then
				local x, y = AlienXY(r, c)
				if y + AH > SHIELD_Y then for _ = 1, 4 do HitShield(x, y, AW, AH) end end
			end
		end end
	end

	-- your shot
	if shot then
		shot.y = shot.y - SHOT_SPEED * dt
		if shot.y < 0 then shot = nil
		elseif HitShield(shot.x, shot.y, 2, 8) then shot = nil
		else
			for r = 1, ROWS do
				for c = 1, COLS do
					if shot and alive[r][c] then
						local x, y = AlienXY(r, c)
						if shot.x + 2 > x and shot.x < x + AW and shot.y < y + AH and shot.y + 8 > y then
							alive[r][c] = false
							aliveCount = aliveCount - 1
							score = score + KIND_POINTS[ROW_KIND[r]]
							shot = nil
							ns.Sound("InvBoom")
						end
					end
				end
			end
			if shot and ufo and shot.y < UFO_Y + 12 and shot.x + 2 > ufo.x and shot.x < ufo.x + UFO_W then
				score = score + ({ 50, 100, 150, 300 })[math.random(4)]
				ufo, shot = nil, nil
				ns.Sound("InvBoom")
			end
		end
	end

	-- their shots, from the lowest invader of a random column
	local rate = (0.6 + (1 - aliveCount / (ROWS * COLS)) * 1.2) * (1 + (wave - 1) * 0.1)
	if #eshots < MAX_ENEMY_SHOTS and math.random() < rate * dt then
		local c = math.random(COLS)
		for r = ROWS, 1, -1 do
			if alive[r][c] then
				local x, y = AlienXY(r, c)
				eshots[#eshots + 1] = { x = x + AW / 2 - 1, y = y + AH }
				break
			end
		end
	end
	for i = #eshots, 1, -1 do
		local s = eshots[i]
		s.y = s.y + ENEMY_SHOT_SPEED * (1 + (wave - 1) * 0.08) * dt
		if s.y > H then table.remove(eshots, i)
		elseif HitShield(s.x, s.y, 3, 8) then table.remove(eshots, i)
		elseif s.y + 8 >= PLAYER_Y and s.y <= PLAYER_Y + PH + 6 and s.x + 3 > px and s.x < px + PW then
			Die() Render() return
		end
	end

	-- saucer
	if ufo then
		ufo.x = ufo.x + ufo.dir * 90 * dt
		if ufo.x < -UFO_W - 4 or ufo.x > W + 4 then ufo = nil end
	else
		ufoT = ufoT - dt
		if ufoT <= 0 then
			local fromLeft = math.random() < 0.5
			ufo = { x = fromLeft and -UFO_W or W, dir = fromLeft and 1 or -1 }
			ufoT = 20 + math.random() * 12
		end
	end

	if aliveCount <= 0 then
		wave = wave + 1
		score = score + 200
		NewWave()
		state = "next"
		Message()
	end
	Render()
end

local ALIAS = { A = "LEFT", D = "RIGHT", W = "UP" }

function G.KeyDown(key)
	key = ALIAS[key] or key
	if key == "LEFT" then keyL = true return true end
	if key == "RIGHT" then keyR = true return true end
	if key == "SPACE" or key == "UP" or key == "ENTER" then
		if state == "ready" or state == "over" then NewGame()
		elseif state == "next" or state == "pause" then state = "play" Message()
		elseif state == "play" and not shot then
			shot = { x = px + PW / 2 - 1, y = PLAYER_Y - 8 }
			ns.Sound("InvShoot")
		end
		return true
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

ns.RegisterGame("invaders", G)
