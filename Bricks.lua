-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Bricks: break the wall with the ball. Levels, tough and metal bricks, and
-- capsules that drop: long paddle, multi-ball, slow ball, extra life.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local W, H = 340, 318
local COLS, BW, BH, GAP = 10, 32, 12, 2
local TOP = 34                    -- first brick row
local PW, PW_LONG, PH = 56, 92, 8
local PADDLE_Y = H - 22
local PADDLE_SPEED = 340
local BALL = 7
local BALL_SPEED, SPEED_PER_LEVEL, SLOW = 230, 18, 0.65
local MAX_BALLS = 6
local DROP_CHANCE, CAPSULE_SPEED = 0.14, 95
local LONG_TIME, SLOW_TIME = 15, 10

local G = { name = "Bricks", desc = "Break the wall. Catch the capsules.",
	help = "Left/Right, A/D or mouse: move   Space: launch   P: pause" }

-- "." empty, "1".."3" hits, "#" metal (can't be broken)
local LEVELS = {
	{ "..........", "1111111111", "1111111111", "2222222222", "1111111111", "1111111111" },
	{ "3........3", "23......32", "123....321", "1123..3211", "11122221111", "1111111111" },
	{ "2.2.2.2.2.", ".1.1.1.1.1", "2.2.2.2.2.", ".1.1.1.1.1", "#.#.##.#.#", "1111111111" },
	{ "...3333...", "..222222..", ".11111111.", "1111111111", ".11111111.", "..222222..", "...3333..." },
	{ "#33333333#", "#2......2#", "#2.1111.2#", "#2.1##1.2#", "#2.1111.2#", "#2......2#", "####..####" },
	{ "1.1.1.1.1.", "2222222222", "3.3.3.3.3.", "##..##..##", "1111111111", "2222222222", "3333333333" },
}

local HP_COLORS = {
	{ 0.30, 0.85, 1.00 },
	{ 1.00, 0.75, 0.20 },
	{ 1.00, 0.35, 0.55 },
}
local METAL = { 0.55, 0.58, 0.65 }

local CAPS = {
	{ id = "L", color = { 0.30, 0.55, 1.00 } }, -- long paddle
	{ id = "M", color = { 0.30, 0.95, 0.40 } }, -- multi-ball
	{ id = "S", color = { 1.00, 0.70, 0.20 } }, -- slow ball
	{ id = "V", color = { 1.00, 0.35, 0.45 } }, -- extra life
}

local frame, canvas, paddle, brickTex, ballTex, capTex, hud, msg, msg2, shade
local state, level, lives, score
local bricks, left           -- bricks[i] = { x, y, hp } (hp -1 = metal); left = breakable count
local balls, caps
local px, pw, longT, slowT
local keyL, keyR, lastMouseX

local function Speed()
	return (BALL_SPEED + (level - 1) * SPEED_PER_LEVEL) * (slowT > 0 and SLOW or 1)
end

local function LoadLevel()
	local rows = LEVELS[(level - 1) % #LEVELS + 1]
	bricks, left = {}, 0
	local loop = math.floor((level - 1) / #LEVELS) -- after the last level, bricks get tougher
	for r, row in ipairs(rows) do
		for c = 1, COLS do
			local ch = row:sub(c, c)
			local hp = ch == "#" and -1 or tonumber(ch)
			if hp then
				if hp > 0 then hp = math.min(3, hp + loop) left = left + 1 end
				bricks[#bricks + 1] = { x = (c - 1) * (BW + GAP), y = TOP + (r - 1) * (BH + GAP), hp = hp }
			end
		end
	end
end

local function ResetBall()
	balls = { { x = px + pw / 2 - BALL / 2, y = PADDLE_Y - BALL - 1, vx = 0, vy = 0, stuck = true } }
end

local function ResetPaddle()
	pw, longT, slowT = PW, 0, 0
	px = W / 2 - pw / 2
	caps = {}
end

local function Launch(b)
	local a = math.rad(math.random(-35, 35))
	local s = Speed()
	b.vx, b.vy, b.stuck = math.sin(a) * s, -math.cos(a) * s, false
end

local function Message()
	local show = state ~= "play"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then msg:SetText(L["Bricks"]) msg2:SetText(L["Space to start"])
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "next" then msg:SetText(string.format(L["Level %d"], level)) msg2:SetText(L["Space to start"])
	elseif state == "over" then msg:SetText(L["Game over"]) msg2:SetText(L["Space to play again"]) end
end

local function NewGame()
	level, lives, score = 1, 3, 0
	ResetPaddle()
	LoadLevel()
	ResetBall()
	state = "next"
	Message()
end

-- keep the speed after a change, and never let the ball go too flat
local function Normalize(b)
	local s = Speed()
	local len = math.sqrt(b.vx * b.vx + b.vy * b.vy)
	if len == 0 then return end
	b.vx, b.vy = b.vx / len * s, b.vy / len * s
	if math.abs(b.vy) < s * 0.3 then
		b.vy = (b.vy < 0 and -1 or 1) * s * 0.3
		b.vx = (b.vx < 0 and -1 or 1) * math.sqrt(s * s - b.vy * b.vy)
	end
end

local function Catch(id)
	if id == "L" then pw = PW_LONG longT = LONG_TIME px = math.max(0, math.min(W - pw, px - (PW_LONG - PW) / 2))
	elseif id == "S" then slowT = SLOW_TIME for _, b in ipairs(balls) do Normalize(b) end
	elseif id == "V" then lives = math.min(9, lives + 1)
	elseif id == "M" then
		local add = {}
		for _, b in ipairs(balls) do
			if not b.stuck then
				for _, ang in ipairs({ -0.5, 0.5 }) do
					if #balls + #add < MAX_BALLS then
						local cs, sn = math.cos(ang), math.sin(ang)
						add[#add + 1] = { x = b.x, y = b.y, vx = b.vx * cs - b.vy * sn, vy = b.vx * sn + b.vy * cs }
					end
				end
			end
		end
		for _, b in ipairs(add) do Normalize(b) balls[#balls + 1] = b end
	end
	score = score + 50
end

local function HitBrick(br)
	if br.hp < 0 then return end
	br.hp = br.hp - 1
	score = score + 10
	if br.hp == 0 then
		left = left - 1
		score = score + 20 * level
		if #caps < 6 and math.random() < DROP_CHANCE then
			local c = CAPS[math.random(#CAPS)]
			caps[#caps + 1] = { x = br.x + BW / 2 - 9, y = br.y, kind = c }
		end
	end
end

-- move one ball by a small step and bounce it
local function StepBall(b, dt)
	b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
	if b.x < 0 then b.x, b.vx = 0, math.abs(b.vx) end
	if b.x > W - BALL then b.x, b.vx = W - BALL, -math.abs(b.vx) end
	if b.y < 0 then b.y, b.vy = 0, math.abs(b.vy) end

	-- paddle
	if b.vy > 0 and b.y + BALL >= PADDLE_Y and b.y + BALL <= PADDLE_Y + PH + 4
		and b.x + BALL >= px and b.x <= px + pw then
		local off = ((b.x + BALL / 2) - (px + pw / 2)) / (pw / 2)
		off = math.max(-1, math.min(1, off))
		local a = off * math.rad(60)
		local s = Speed()
		b.vx, b.vy = math.sin(a) * s, -math.cos(a) * s
		b.y = PADDLE_Y - BALL
		return
	end

	-- bricks: bounce on the side with the smallest overlap
	for _, br in ipairs(bricks) do
		if br.hp ~= 0 and b.x + BALL > br.x and b.x < br.x + BW and b.y + BALL > br.y and b.y < br.y + BH then
			local ox = math.min(b.x + BALL - br.x, br.x + BW - b.x)
			local oy = math.min(b.y + BALL - br.y, br.y + BH - b.y)
			if ox < oy then
				b.vx = (b.x + BALL / 2 < br.x + BW / 2) and -math.abs(b.vx) or math.abs(b.vx)
			else
				b.vy = (b.y + BALL / 2 < br.y + BH / 2) and -math.abs(b.vy) or math.abs(b.vy)
			end
			HitBrick(br)
			return
		end
	end
end

local function Render()
	paddle:SetSize(pw, PH)
	paddle:SetPoint("TOPLEFT", canvas, "TOPLEFT", px, -PADDLE_Y)
	for i, t in ipairs(brickTex) do
		local br = bricks[i]
		if br and br.hp ~= 0 then
			local c = br.hp < 0 and METAL or HP_COLORS[br.hp]
			t.body:SetColorTexture(c[1], c[2], c[3], 1)
			t.shine:SetColorTexture(math.min(1, c[1] + 0.3), math.min(1, c[2] + 0.3), math.min(1, c[3] + 0.3), 1)
			t.body:SetPoint("TOPLEFT", canvas, "TOPLEFT", br.x, -br.y)
			t.body:Show() t.shine:Show()
		else
			t.body:Hide() t.shine:Hide()
		end
	end
	for i, t in ipairs(ballTex) do
		local b = balls[i]
		if b then t:SetPoint("TOPLEFT", canvas, "TOPLEFT", b.x, -b.y) t:Show() else t:Hide() end
	end
	for i, t in ipairs(capTex) do
		local c = caps[i]
		if c then
			local col = c.kind.color
			t:SetColorTexture(col[1], col[2], col[3], 1)
			t:SetPoint("TOPLEFT", canvas, "TOPLEFT", c.x, -c.y)
			t.label:SetText(L["CAP_" .. c.kind.id])
			t:Show() t.label:Show()
		else
			t:Hide() t.label:Hide()
		end
	end
	hud:SetText(string.format("%s %d     %s %d     %s %d", L["Level"], level, L["Lives"], lives, L["Score"], score))
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	border:SetSize(W + 6, H + 6)
	border:SetPoint("TOP", 0, -30)
	ns.Box(border, ns.C.bg, ns.C.amber, 2)

	canvas = CreateFrame("Frame", nil, border)
	canvas:SetSize(W, H)
	canvas:SetPoint("CENTER")
	canvas:SetFrameLevel(border:GetFrameLevel() + 2)
	if canvas.SetClipsChildren then canvas:SetClipsChildren(true) end

	hud = ns.Text(frame, 12, ns.C.amber)
	hud:SetPoint("TOP", 0, -10)

	brickTex = {}
	for i = 1, COLS * 8 do
		local body = ns.Rect(canvas, ns.C.white, "ARTWORK")
		body:SetSize(BW, BH)
		local shine = ns.Rect(canvas, ns.C.white, "ARTWORK", 1)
		shine:SetPoint("TOPLEFT", body, "TOPLEFT")
		shine:SetPoint("TOPRIGHT", body, "TOPRIGHT")
		shine:SetHeight(3)
		brickTex[i] = { body = body, shine = shine }
	end

	paddle = ns.Rect(canvas, ns.C.cyan, "ARTWORK", 2)
	ballTex = {}
	for i = 1, MAX_BALLS do
		local b = ns.Rect(canvas, ns.C.white, "ARTWORK", 3)
		b:SetSize(BALL, BALL)
		ballTex[i] = b
	end
	capTex = {}
	for i = 1, 6 do
		local c = ns.Rect(canvas, ns.C.white, "ARTWORK", 4)
		c:SetSize(18, 10)
		c.label = ns.Text(canvas, 9, { 0, 0, 0 })
		c.label:SetPoint("CENTER", c, "CENTER", 0, 0)
		capTex[i] = c
	end

	shade = ns.Rect(canvas, { 0, 0, 0, 0.6 }, "OVERLAY", -1)
	shade:SetPoint("LEFT", 0, -40) shade:SetPoint("RIGHT", 0, -40) shade:SetHeight(70)
	msg = ns.Text(canvas, 16, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -14)
	msg2 = ns.Text(canvas, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -10)
	return frame
end

function G.Start()
	level, lives, score = 1, 3, 0
	ResetPaddle()
	LoadLevel()
	ResetBall()
	keyL, keyR, lastMouseX = false, false, nil
	state = "ready"
	Render()
	Message()
end

function G.Stop()
	keyL, keyR = false, false
	state = "ready"
end

local function MouseX()
	if not (canvas.IsMouseOver and canvas:IsMouseOver() and GetCursorPosition) then return nil end
	local cx = GetCursorPosition()
	local s = canvas:GetEffectiveScale()
	local l = canvas:GetLeft()
	if not (cx and s and l) then return nil end
	return cx / s - l
end

function G.Update(dt)
	if state ~= "play" then return end

	-- paddle: keys, or the mouse when it moves over the board
	local dir = (keyR and 1 or 0) - (keyL and 1 or 0)
	if dir ~= 0 then
		px = px + dir * PADDLE_SPEED * dt
		lastMouseX = MouseX()
	else
		local mx = MouseX()
		if mx and lastMouseX and math.abs(mx - lastMouseX) > 0.5 then px = mx - pw / 2 end
		lastMouseX = mx
	end
	px = math.max(0, math.min(W - pw, px))

	-- timers
	if longT > 0 then
		longT = longT - dt
		if longT <= 0 then px = px + (pw - PW) / 2 pw = PW end
	end
	if slowT > 0 then
		slowT = slowT - dt
		if slowT <= 0 then for _, b in ipairs(balls) do Normalize(b) end end
	end

	-- balls, in small steps so they can't pass through a brick
	for i = #balls, 1, -1 do
		local b = balls[i]
		if b.stuck then
			b.x, b.y = px + pw / 2 - BALL / 2, PADDLE_Y - BALL - 1
		else
			local dist = math.sqrt(b.vx * b.vx + b.vy * b.vy) * dt
			local n = math.max(1, math.ceil(dist / 3))
			for _ = 1, n do StepBall(b, dt / n) end
			if b.y > H then table.remove(balls, i) end
		end
	end

	-- capsules
	for i = #caps, 1, -1 do
		local c = caps[i]
		c.y = c.y + CAPSULE_SPEED * dt
		if c.y + 10 >= PADDLE_Y and c.y <= PADDLE_Y + PH and c.x + 18 >= px and c.x <= px + pw then
			Catch(c.kind.id)
			table.remove(caps, i)
		elseif c.y > H then
			table.remove(caps, i)
		end
	end

	if #balls == 0 then
		lives = lives - 1
		if lives <= 0 then
			state = "over"
		else
			ResetPaddle()
			ResetBall()
		end
		Message()
	elseif left <= 0 then
		level = level + 1
		score = score + 500
		ResetPaddle()
		LoadLevel()
		ResetBall()
		state = "next"
		Message()
	end
	Render()
end

local ALIAS = { A = "LEFT", D = "RIGHT" }

function G.KeyDown(key)
	key = ALIAS[key] or key
	if key == "LEFT" then keyL = true return true end
	if key == "RIGHT" then keyR = true return true end
	if key == "SPACE" or key == "ENTER" or key == "CLICK" then
		if state == "ready" or state == "over" then NewGame()
		elseif state == "next" then
			state = "play" Message()
			for _, b in ipairs(balls) do if b.stuck then Launch(b) end end
		elseif state == "pause" then state = "play" Message()
		elseif state == "play" then
			for _, b in ipairs(balls) do if b.stuck then Launch(b) end end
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

ns.RegisterGame("bricks", G)
