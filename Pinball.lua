-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Pinball: one table themed on Stormwind. Two flippers, a spring plunger,
-- three pop bumpers, two slingshots, three top lanes (they raise the bonus
-- multiplier), a bank of four drop targets and a kick-out hole. Three balls,
-- ball save at the start of each ball, best score saved.
--
-- Physics: the ball is a circle moving under gravity; walls are line segments
-- (some kick, like the slingshots), bumpers are circles, flippers are capsules
-- turning round a pivot. Every frame is split into small steps so the ball never
-- goes through a wall.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local TEX = "Interface\\AddOns\\FlyingGamesForever\\Media\\Pinball\\Table"
local TW, TH = 256, 352                -- the table, in pixels
local TX, TY = 4, -4                   -- its top-left corner in the game area
local R = 6                            -- ball radius
local GRAVITY = 1000
local STEPS = 10
local MAX_SPEED = 1500
local BALLS = 3
local SAVE_TIME = 8
local LAUNCH_MIN, LAUNCH_MAX, CHARGE_TIME = 520, 1300, 1.0

local FLIP_LEN, FLIP_R = 34, 5.5
local FLIP_UP_SPEED, FLIP_DOWN_SPEED = 22, 14
local LEFT_PIVOT, RIGHT_PIVOT = { 76, 310 }, { 162, 310 }
local LEFT_REST, LEFT_UP = 0.52, -0.45
local RIGHT_REST, RIGHT_UP = math.pi - 0.52, math.pi + 0.45

local PLUNGER = { 243, 335 }           -- where the ball waits to be launched
local SAUCER = { 34, 150 }

local G = { name = "Pinball", desc = "A pinball table in Stormwind: flippers, bumpers and targets.",
	help = "Left/Right or A/D: flippers   Hold Space or Down: launch the ball" }

local frame, tableTex, ballTex, ballShine, flipL, flipR, bumpTex, laneTex, targetTex, saucerLight
local scoreText, ballText, bonusText, bestText, noteText, chargeBar, chargeBack, msg, msg2, shade
local walls, bumpers, targets, lanes, flippers
local bx, by, vx, vy, inPlay, charging, charge, state, ballNo, score, bonus, mult, saveT
local saucerT, noteT, stillT, newBest, saveGiven

local function DB()
	FlyingGamesForeverDB.pinball = FlyingGamesForeverDB.pinball or { best = 0 }
	return FlyingGamesForeverDB.pinball
end

--------------------------------------------------------------------------------
-- the table
--------------------------------------------------------------------------------

local function Seg(x1, y1, x2, y2, opt)
	local s = { x1 = x1, y1 = y1, x2 = x2, y2 = y2, e = 0.45 }
	if opt then for k, v in pairs(opt) do s[k] = v end end
	walls[#walls + 1] = s
	return s
end

local function BuildTable()
	walls = {}
	-- top arc
	local cx, cy, rad, n = 128, 128, 124, 28
	local px, py
	for i = 0, n do
		local a = math.pi + math.pi * i / n
		local x, y = cx + rad * math.cos(a), cy + rad * math.sin(a)
		if px then Seg(px, py, x, y, { e = 0.3 }) end
		px, py = x, y
	end
	Seg(4, 128, 4, 352)                       -- left wall
	Seg(4, 104, 28, 132, { e = 0.4 })         -- deflector: the launched ball comes off the arc into play
	Seg(252, 128, 252, 342)                   -- right wall (plunger lane)
	Seg(234, 150, 234, 342)                   -- plunger lane, inside
	Seg(234, 342, 252, 342, { e = 0.1 })      -- plunger lane floor
	-- inlane guides from under the slingshots to the flippers; outside them,
	-- the outlanes go straight down to the drain
	Seg(26, 272, 26, 352) Seg(26, 276, 74, 306)
	Seg(212, 272, 212, 352) Seg(212, 276, 164, 306)
	-- slingshots: the face towards the middle kicks
	Seg(26, 232, 54, 288, { kick = 330, points = 10 })
	Seg(26, 232, 26, 272) Seg(26, 272, 54, 288)
	Seg(212, 232, 184, 288, { kick = 330, points = 10 })
	Seg(212, 232, 212, 272) Seg(212, 272, 184, 288)
	-- posts between the top lanes
	Seg(97, 22, 97, 48, { e = 0.5 }) Seg(132, 22, 132, 48, { e = 0.5 })

	bumpers = {
		{ x = 84, y = 104, r = 13 }, { x = 152, y = 100, r = 13 }, { x = 118, y = 150, r = 13 },
	}
	targets = {}
	for i = 0, 3 do
		local y = 170 + i * 19
		local s = Seg(224, y, 224, y + 14, { e = 0.3, target = true, up = true })
		targets[#targets + 1] = s
	end
	lanes = { { x = 80, lit = false }, { x = 115, lit = false }, { x = 150, lit = false } }
end

local function SetFlipper(f, a)
	f.a = a
	f.x2 = f.px + FLIP_LEN * math.cos(a)
	f.y2 = f.py + FLIP_LEN * math.sin(a)
end

--------------------------------------------------------------------------------
-- collisions
--------------------------------------------------------------------------------

-- closest point of segment ab to p
local function Closest(px, py, x1, y1, x2, y2)
	local dx, dy = x2 - x1, y2 - y1
	local len2 = dx * dx + dy * dy
	local t = len2 > 0 and ((px - x1) * dx + (py - y1) * dy) / len2 or 0
	if t < 0 then t = 0 elseif t > 1 then t = 1 end
	return x1 + t * dx, y1 + t * dy
end

local function AddScore(n)
	score = score + n * 1
end

local function Note(text)
	noteText:SetText(text)
	noteT = 2.5
end

local function HitTarget(s)
	s.up = false
	AddScore(250)
	bonus = bonus + 1
	ns.Sound("Pop")
	for _, t in ipairs(targets) do if t.up then return end end
	-- the whole bank down: big points and they come back up
	AddScore(5000)
	saveT = math.max(saveT, 5)
	Note(L["Targets complete!"])
	ns.Sound("PowerUp")
	for _, t in ipairs(targets) do t.up = true end
end

-- push the ball out of a wall and bounce it; sv: the wall's own velocity
local function Bounce(cx, cy, radius, e, svx, svy)
	local dx, dy = bx - cx, by - cy
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist >= radius or dist == 0 then return false end
	local nx, ny = dx / dist, dy / dist
	bx, by = cx + nx * radius, cy + ny * radius
	local rvx, rvy = vx - (svx or 0), vy - (svy or 0)
	local vn = rvx * nx + rvy * ny
	if vn < 0 then
		vx = vx - (1 + e) * vn * nx
		vy = vy - (1 + e) * vn * ny
	end
	return true, nx, ny, -vn
end

local function Collide()
	for _, s in ipairs(walls) do
		if not s.target or s.up then
			local cx, cy = Closest(bx, by, s.x1, s.y1, s.x2, s.y2)
			local hit, nx, ny, speedIn = Bounce(cx, cy, R, s.e)
			if hit then
				if s.kick and speedIn > 60 then
					vx, vy = vx + nx * s.kick, vy + ny * s.kick
					AddScore(s.points or 0)
					ns.Sound("Shoot")
				elseif s.target and speedIn > 40 then
					HitTarget(s)
				end
			end
		end
	end
	for _, b in ipairs(bumpers) do
		local hit, nx, ny = Bounce(b.x, b.y, b.r + R, 0.7)
		if hit then
			-- pop bumpers always throw the ball out hard
			local out = vx * nx + vy * ny
			if out < 380 then vx, vy = vx + nx * (380 - out), vy + ny * (380 - out) end
			b.flash = 0.15
			AddScore(100)
			ns.Sound("Pop")
		end
	end
	for _, f in ipairs(flippers) do
		local cx, cy = Closest(bx, by, f.px, f.py, f.x2, f.y2)
		-- the flipper's own speed where it touches the ball
		local svx, svy = -f.w * (cy - f.py), f.w * (cx - f.px)
		Bounce(cx, cy, R + FLIP_R, 0.25, svx, svy)
	end
end

--------------------------------------------------------------------------------
-- drawing
--------------------------------------------------------------------------------

local function At(t, x, y)
	t:ClearAllPoints()
	t:SetPoint("CENTER", frame, "TOPLEFT", TX + x, TY - y)
end

local function PaintFlipper(f, discs)
	for i, d in ipairs(discs) do
		local k = (i - 1) / (#discs - 1)
		At(d, f.px + (f.x2 - f.px) * k, f.py + (f.y2 - f.py) * k)
	end
end

local function Paint()
	At(ballTex, bx, by)
	ballShine:ClearAllPoints()
	ballShine:SetPoint("CENTER", ballTex, "CENTER", -2, 2)
	ballTex:SetShown(state ~= "over")
	ballShine:SetShown(state ~= "over")
	PaintFlipper(flippers[1], flipL)
	PaintFlipper(flippers[2], flipR)
	for i, b in ipairs(bumpers) do
		local t = bumpTex[i]
		t.lit:SetShown((b.flash or 0) > 0)
	end
	for i, l in ipairs(lanes) do
		local c = l.lit and ns.C.amber or { 0.35, 0.3, 0.15 }
		laneTex[i]:SetVertexColor(c[1], c[2], c[3], 1)
	end
	for i, t in ipairs(targets) do targetTex[i]:SetShown(t.up) end
	saucerLight:SetShown(saucerT > 0 or (math.floor(GetTime and GetTime() * 2 or 0) % 2 == 0))
	-- plunger charge
	chargeBar:SetHeight(math.max(1, 40 * charge))
	chargeBack:SetShown(not inPlay and state == "play")
	chargeBar:SetShown(not inPlay and state == "play" and charge > 0)

	scoreText:SetText(tostring(math.floor(score)))
	ballText:SetText(string.format(L["Ball %d/%d"], math.min(ballNo, BALLS), BALLS))
	bonusText:SetText(string.format(L["Bonus %d x%d"], bonus * 1000, mult))
	bestText:SetText(tostring(DB().best))
end

local function Message()
	local show = state ~= "play"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then
		msg:SetText(L["Pinball"])
		msg2:SetText(L["Space: start"])
	elseif state == "over" then
		msg:SetText(newBest and L["New record!"] or L["Game over"])
		msg2:SetText(string.format(L["%d points   Space: play again"], math.floor(score)))
	end
end

--------------------------------------------------------------------------------
-- game flow
--------------------------------------------------------------------------------

local function NewBall()
	bx, by, vx, vy = PLUNGER[1], PLUNGER[2], 0, 0
	inPlay, charging, charge = false, false, 0
	saucerT, stillT = 0, 0
	for _, t in ipairs(targets) do t.up = true end
end

local function NewGame()
	score, ballNo, bonus, mult, saveT, noteT, newBest = 0, 1, 0, 1, 0, 0, false
	saveGiven = false
	for _, l in ipairs(lanes) do l.lit = false end
	noteText:SetText("")
	NewBall()
	state = "play"
	Message()
	Paint()
end

local function Drained()
	if saveT > 0 then
		saveT = 0
		Note(L["Ball saved!"])
		ns.Sound("PowerUp")
		NewBall()
		return
	end
	-- end-of-ball bonus
	local b = bonus * 1000 * mult
	if b > 0 then AddScore(b) Note(string.format(L["Bonus: %d"], b)) end
	bonus, mult = 0, 1
	saveGiven = false
	for _, l in ipairs(lanes) do l.lit = false end
	ns.Sound("Boom")
	ballNo = ballNo + 1
	if ballNo > BALLS then
		state = "over"
		local db = DB()
		if math.floor(score) > db.best then db.best = math.floor(score) newBest = true ns.Sound("Win") end
		Message()
	else
		NewBall()
	end
end

local function Launch()
	if inPlay or state ~= "play" then return end
	vy = -(LAUNCH_MIN + (LAUNCH_MAX - LAUNCH_MIN) * charge)
	vx = 0
	inPlay, charging, charge = true, false, 0
	-- ball save: only once per ball, not again after the ball is saved
	if not saveGiven then saveT = SAVE_TIME saveGiven = true end
end

-- the top lanes: roll through one to light it; all three raise the multiplier
local function Lanes(oy)
	if oy >= 36 or by < 36 then return end
	for _, l in ipairs(lanes) do
		if math.abs(bx - l.x) < 12 and not l.lit then
			l.lit = true
			AddScore(500)
			bonus = bonus + 1
			ns.Sound("Pop")
		end
	end
	if lanes[1].lit and lanes[2].lit and lanes[3].lit then
		mult = math.min(5, mult + 1)
		Note(string.format(L["Bonus x%d!"], mult))
		ns.Sound("PowerUp")
		for _, l in ipairs(lanes) do l.lit = false end
	end
end

-- flipper buttons also move the lit lanes along, like a real table
local function RotateLanes(dir)
	local a, b, c = lanes[1].lit, lanes[2].lit, lanes[3].lit
	if dir > 0 then lanes[1].lit, lanes[2].lit, lanes[3].lit = c, a, b
	else lanes[1].lit, lanes[2].lit, lanes[3].lit = b, c, a end
end

local function StepFlippers(h, f)
	local target = f.held and f.up or f.rest
	local speed = f.held and FLIP_UP_SPEED or FLIP_DOWN_SPEED
	local a = f.a
	if a < target then a = math.min(target, a + speed * h) elseif a > target then a = math.max(target, a - speed * h) end
	f.w = (a - f.a) / h
	SetFlipper(f, a)
end

local function Physics(dt)
	local h = dt / STEPS
	for _ = 1, STEPS do
		StepFlippers(h, flippers[1])
		StepFlippers(h, flippers[2])
		if saucerT > 0 then
			saucerT = saucerT - h
			if saucerT <= 0 then
				-- kick the ball out towards the bumpers
				bx, by = SAUCER[1] + 9, SAUCER[2] - 2
				vx, vy = 330, -260
			end
		else
			local oy = by
			vy = vy + GRAVITY * h
			local sp = math.sqrt(vx * vx + vy * vy)
			if sp > MAX_SPEED then vx, vy = vx * MAX_SPEED / sp, vy * MAX_SPEED / sp end
			bx, by = bx + vx * h, by + vy * h
			Collide()
			Lanes(oy)
			-- the kick-out hole catches slow balls
			local dx, dy = bx - SAUCER[1], by - SAUCER[2]
			if dx * dx + dy * dy < 36 and sp < 700 then
				saucerT = 1.0
				bx, by, vx, vy = SAUCER[1], SAUCER[2], 0, 0
				AddScore(2500)
				bonus = bonus + 2
				Note(L["Stormwind Keep!"])
				ns.Sound("PowerUp")
			end
		end
		if by > TH + 12 then Drained() return end
	end
end

--------------------------------------------------------------------------------

local function Disc(size, color, layer, sub)
	local t = frame:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
	t:SetTexture(ns.CIRCLE)
	t:SetSize(size, size)
	t:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
	return t
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()
	BuildTable()
	flippers = {
		{ px = LEFT_PIVOT[1], py = LEFT_PIVOT[2], rest = LEFT_REST, up = LEFT_UP, w = 0 },
		{ px = RIGHT_PIVOT[1], py = RIGHT_PIVOT[2], rest = RIGHT_REST, up = RIGHT_UP, w = 0 },
	}
	SetFlipper(flippers[1], LEFT_REST)
	SetFlipper(flippers[2], RIGHT_REST)

	tableTex = frame:CreateTexture(nil, "BACKGROUND")
	tableTex:SetTexture(TEX, nil, nil, "NEAREST")
	tableTex:SetTexCoord(0, 1, 0, TH / 512)
	tableTex:SetPoint("TOPLEFT", TX, TY)
	tableTex:SetSize(TW, TH)

	bumpTex = {}
	for i, b in ipairs(bumpers) do
		local ring = Disc(b.r * 2 + 4, { 0.91, 0.75, 0.25 }, "BORDER")
		At(ring, b.x, b.y)
		local body = Disc(b.r * 2, { 0.12, 0.25, 0.62 }, "BORDER", 1)
		At(body, b.x, b.y)
		local cap = Disc(b.r, { 0.95, 0.95, 1 }, "BORDER", 2)
		At(cap, b.x, b.y)
		local lit = Disc(b.r * 2 + 8, { 1, 0.95, 0.5, 0.6 }, "ARTWORK", 1)
		At(lit, b.x, b.y)
		lit:Hide()
		bumpTex[i] = { lit = lit }
	end
	laneTex = {}
	for i, l in ipairs(lanes) do
		local t = Disc(8, ns.C.amber, "BORDER")
		At(t, l.x, 40)
		laneTex[i] = t
	end
	targetTex = {}
	for i, s in ipairs(targets) do
		local slot = ns.Rect(frame, { 0.05, 0.05, 0.1 }, "BORDER")
		slot:SetSize(5, 14)
		At(slot, s.x1 + 2, (s.y1 + s.y2) / 2)
		local t = ns.Rect(frame, { 0.9, 0.2, 0.2 }, "BORDER", 1)
		t:SetSize(5, 14)
		At(t, s.x1 + 2, (s.y1 + s.y2) / 2)
		targetTex[i] = t
	end
	saucerLight = Disc(8, { 1, 0.85, 0.3, 0.8 }, "BORDER")
	At(saucerLight, SAUCER[1], SAUCER[2])

	flipL, flipR = {}, {}
	for i = 1, 8 do
		local size = (FLIP_R * 2) - (i - 1) * 0.5
		flipL[i] = Disc(size, { 0.92, 0.92, 0.96 }, "ARTWORK", 2)
		flipR[i] = Disc(size, { 0.92, 0.92, 0.96 }, "ARTWORK", 2)
	end
	-- red rubber on the flippers' pivots
	for _, p in ipairs({ LEFT_PIVOT, RIGHT_PIVOT }) do
		local t = Disc(7, { 0.85, 0.15, 0.15 }, "ARTWORK", 3)
		At(t, p[1], p[2])
	end

	ballTex = Disc(R * 2, { 0.78, 0.8, 0.86 }, "OVERLAY")
	ballShine = Disc(4, { 1, 1, 1, 0.9 }, "OVERLAY", 1)

	chargeBack = ns.Rect(frame, { 0.1, 0.1, 0.15 }, "ARTWORK")
	chargeBack:SetSize(6, 40)
	chargeBack:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", TX + TW + 2, TY - 344)
	chargeBar = ns.Rect(frame, ns.C.pink, "ARTWORK", 1)
	chargeBar:SetWidth(6)
	chargeBar:SetPoint("BOTTOMLEFT", chargeBack, "BOTTOMLEFT")

	-- the score column
	local col = TX + TW + 14
	local function Label(text, y, size, color)
		local t = ns.Text(frame, size or 10, color or ns.C.dim)
		t:SetPoint("TOPLEFT", col, y)
		t:SetJustifyH("LEFT")
		if text then t:SetText(text) end
		return t
	end
	Label(L["Score"], -10)
	scoreText = Label(nil, -24, 16, ns.C.amber)
	ballText = Label(nil, -58, 11, ns.C.white)
	bonusText = Label(nil, -78, 10, ns.C.cyan)
	Label(L["Best"], -110)
	bestText = Label(nil, -124, 12, ns.C.white)
	noteText = ns.Text(frame, 11, ns.C.pink)
	noteText:SetPoint("TOPLEFT", col, -160)
	noteText:SetWidth(ns.AREA_W - col - 4)
	noteText:SetJustifyH("LEFT")

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 10)
	shade = ns.Rect(over, { 0, 0, 0, 0.78 }, "BACKGROUND")
	shade:SetPoint("TOPLEFT", TX, TY - 140) shade:SetSize(TW, 64)
	msg = ns.Text(over, 18, ns.C.amber)
	msg:SetPoint("TOP", shade, "TOP", 0, -12)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start()
	score, ballNo, bonus, mult, saveT, noteT = 0, 1, 0, 1, 0, 0
	NewBall()
	state = "ready"
	Message()
	Paint()
end

function G.Stop()
	flippers[1].held, flippers[2].held = false, false
	charging = false
end
G.Pause = G.Stop
function G.Restart() NewGame() end
function G.IsOver() return state ~= "play" end

function G.Update(dt)
	if state ~= "play" then return end
	dt = math.min(dt, 1 / 30)
	if charging then charge = math.min(1, charge + dt / CHARGE_TIME) end
	saveT = math.max(0, saveT - dt)
	noteT = math.max(0, noteT - dt)
	if noteT == 0 then noteText:SetText(saveT > 0 and inPlay and L["Ball save"] or "") end
	for _, b in ipairs(bumpers) do b.flash = math.max(0, (b.flash or 0) - dt) end
	Physics(dt)
	-- a ball resting somewhere for too long gets a little nudge
	if inPlay and state == "play" and saucerT <= 0 then
		if vx * vx + vy * vy < 400 then stillT = stillT + dt else stillT = 0 end
		if stillT > 2.5 then vx, vy, stillT = (math.random() - 0.5) * 300, -250, 0 end
	end
	-- a ball back at the bottom of the plunger lane can be launched again
	if inPlay and bx > 236 and by > PLUNGER[2] - 4 and math.abs(vy) < 30 then
		inPlay = false
		bx, by, vx, vy = PLUNGER[1], PLUNGER[2], 0, 0
	end
	Paint()
end

function G.KeyDown(key)
	if state ~= "play" then
		if key == "SPACE" or key == "ENTER" or key == "CLICK" then NewGame() return true end
		return key == "LEFT" or key == "RIGHT" or key == "DOWN" or key == "A" or key == "D"
	end
	if key == "LEFT" or key == "A" then
		if not flippers[1].held then RotateLanes(-1) end
		flippers[1].held = true
		return true
	end
	if key == "RIGHT" or key == "D" then
		if not flippers[2].held then RotateLanes(1) end
		flippers[2].held = true
		return true
	end
	if key == "SPACE" or key == "DOWN" or key == "S" then
		if not inPlay then charging = true end
		return true
	end
	return false
end

function G.KeyUp(key)
	if not flippers then return end
	if key == "LEFT" or key == "A" then flippers[1].held = false end
	if key == "RIGHT" or key == "D" then flippers[2].held = false end
	if (key == "SPACE" or key == "DOWN" or key == "S") and charging then Launch() end
end

ns.RegisterGame("pinball", G)
