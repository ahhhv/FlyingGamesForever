-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Paddle: two-paddle tennis against the machine. First to WIN points.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local W, H = 360, 270
local PW, PH, BALL = 8, 50, 8
local PLAYER_X, AI_X = 14, W - 14 - PW
local PLAYER_SPEED, AI_SPEED = 280, 190
local BALL_START, BALL_MAX, BALL_UP = 230, 520, 1.06
local WIN = 7

local G = { name = "Paddle", desc = "Paddle tennis against the machine.",
	help = "Up/Down or W/S: move   P: pause" }

local frame, canvas, pl, ai, ball, plScore, aiScore, msg, msg2, shade, info
local state, py, ay, bx, by, vx, vy, speed, sp, sa, wait, serveDir, aiAim
local up, down

local function Draw()
	pl:SetPoint("TOPLEFT", canvas, "TOPLEFT", PLAYER_X, -py)
	ai:SetPoint("TOPLEFT", canvas, "TOPLEFT", AI_X, -ay)
	ball:SetPoint("TOPLEFT", canvas, "TOPLEFT", bx, -by)
end

local function CenterBall()
	bx, by = W / 2 - BALL / 2, H / 2 - BALL / 2
	vx, vy = 0, 0
end

local function Serve()
	speed = BALL_START
	local a = math.rad(math.random(-30, 30))
	vx = math.cos(a) * speed * serveDir
	vy = math.sin(a) * speed
	aiAim = (math.random() - 0.5) * PH * 0.8
end

local function Message()
	local show = state ~= "play" and state ~= "serve"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then
		msg:SetText(L["Paddle"]) msg2:SetText(L["Space to start"])
	elseif state == "pause" then
		msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "over" then
		msg:SetText(sp > sa and L["You win!"] or L["The machine wins"]) msg2:SetText(L["Space to play again"])
	end
end

local function NewMatch()
	py, ay = H / 2 - PH / 2, H / 2 - PH / 2
	sp, sa = 0, 0
	plScore:SetText(0) aiScore:SetText(0)
	CenterBall()
	serveDir = math.random() < 0.5 and -1 or 1
	state, wait = "serve", 0.8
	Message()
	Draw()
end

local function Point(playerScored)
	if playerScored then sp = sp + 1 else sa = sa + 1 end
	plScore:SetText(sp) aiScore:SetText(sa)
	CenterBall()
	if sp >= WIN or sa >= WIN then
		state = "over"
	else
		serveDir = playerScored and 1 or -1 -- serve towards whoever lost the point
		state, wait = "serve", 0.8
	end
	Message()
end

-- bounce off a paddle: the further from the middle, the steeper
local function Hit(paddleY, dir)
	local off = ((by + BALL / 2) - (paddleY + PH / 2)) / (PH / 2)
	off = math.max(-1, math.min(1, off))
	speed = math.min(speed * BALL_UP, BALL_MAX)
	local a = off * math.rad(55)
	vx = math.cos(a) * speed * dir
	vy = math.sin(a) * speed
	aiAim = (math.random() - 0.5) * PH * 0.9
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	border:SetSize(W + 6, H + 6)
	border:SetPoint("TOP", 0, -24)
	ns.Box(border, ns.C.bg, ns.C.pink, 2)

	canvas = CreateFrame("Frame", nil, border)
	canvas:SetSize(W, H)
	canvas:SetPoint("CENTER")
	if canvas.SetClipsChildren then canvas:SetClipsChildren(true) end

	-- dashed middle line
	for yy = 4, H - 8, 16 do
		local d = ns.Rect(canvas, { 0.3, 0.3, 0.4 }, "BACKGROUND", 1)
		d:SetSize(3, 8)
		d:SetPoint("TOP", canvas, "TOP", 0, -yy)
	end

	pl = ns.Rect(canvas, ns.C.cyan, "ARTWORK") pl:SetSize(PW, PH)
	ai = ns.Rect(canvas, ns.C.pink, "ARTWORK") ai:SetSize(PW, PH)
	ball = ns.Rect(canvas, ns.C.white, "ARTWORK", 1) ball:SetSize(BALL, BALL)

	plScore = ns.Text(canvas, 26, ns.C.cyan, "ARTWORK")
	plScore:SetPoint("TOP", canvas, "TOP", -40, -10)
	aiScore = ns.Text(canvas, 26, ns.C.pink, "ARTWORK")
	aiScore:SetPoint("TOP", canvas, "TOP", 40, -10)

	info = ns.Text(frame, 10, ns.C.dim)
	info:SetPoint("TOP", border, "BOTTOM", 0, -10)
	info:SetText(string.format(L["First to %d points"], WIN))

	shade = ns.Rect(canvas, { 0, 0, 0, 0.6 }, "OVERLAY", -1)
	shade:SetPoint("LEFT") shade:SetPoint("RIGHT") shade:SetHeight(70)
	msg = ns.Text(canvas, 16, ns.C.amber)
	msg:SetPoint("TOP", shade, "TOP", 0, -14)
	msg2 = ns.Text(canvas, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -10)
	return frame
end

function G.Start()
	py, ay = H / 2 - PH / 2, H / 2 - PH / 2
	sp, sa = 0, 0
	plScore:SetText(0) aiScore:SetText(0)
	CenterBall()
	up, down = false, false
	state = "ready"
	Message()
	Draw()
end

function G.Pause()
	up, down = false, false
	if state == "play" or state == "serve" then G.pausedFrom = state state = "pause" Message() end
end

function G.Stop()
	up, down = false, false
	state = "ready"
end

local function Clamp(v) return math.max(0, math.min(H - PH, v)) end

function G.Update(dt)
	if state == "ready" or state == "pause" or state == "over" then return end

	-- player
	local dir = (down and 1 or 0) - (up and 1 or 0)
	py = Clamp(py + dir * PLAYER_SPEED * dt)

	-- machine: follows the ball when it comes its way, drifts to the middle otherwise
	local target = (vx > 0) and (by + BALL / 2 - PH / 2 + (aiAim or 0)) or (H / 2 - PH / 2)
	local diff = target - ay
	local step = AI_SPEED * dt
	if math.abs(diff) > 2 then ay = Clamp(ay + math.max(-step, math.min(step, diff))) end

	if state == "serve" then
		wait = wait - dt
		if wait <= 0 then state = "play" Serve() end
		Draw()
		return
	end

	bx, by = bx + vx * dt, by + vy * dt
	if by < 0 then by, vy = 0, math.abs(vy) end
	if by > H - BALL then by, vy = H - BALL, -math.abs(vy) end

	-- paddles
	if vx < 0 and bx <= PLAYER_X + PW and bx + BALL >= PLAYER_X and by + BALL >= py and by <= py + PH then
		bx = PLAYER_X + PW
		Hit(py, 1)
	elseif vx > 0 and bx + BALL >= AI_X and bx <= AI_X + PW and by + BALL >= ay and by <= ay + PH then
		bx = AI_X - BALL
		Hit(ay, -1)
	end

	if bx + BALL < 0 then Point(false)
	elseif bx > W then Point(true) end
	Draw()
end

local ALIAS = { W = "UP", S = "DOWN" }

function G.KeyDown(key)
	key = ALIAS[key] or key
	if key == "UP" then up = true return true end
	if key == "DOWN" then down = true return true end
	if key == "SPACE" or key == "ENTER" then
		if state == "ready" or state == "over" then NewMatch()
		elseif state == "pause" then state = G.pausedFrom or "play" Message() end
		return true
	end
	if key == "P" then
		if state == "play" or state == "serve" then
			G.pausedFrom = state
			state = "pause"
		elseif state == "pause" then
			state = G.pausedFrom or "play"
		end
		Message()
		return true
	end
	return false
end

function G.KeyUp(key)
	key = ALIAS[key] or key
	if key == "UP" then up = false elseif key == "DOWN" then down = false end
end

ns.RegisterGame("paddle", G)
