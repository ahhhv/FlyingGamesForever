-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Asteroids: a gnomish rocket in the Twisting Nether, among drifting void
-- rocks, drawn in glowing vector lines like the 1979 arcade. Turn, thrust and
-- shoot; big rocks split into smaller ones. A goblin saucer turns up now and
-- then and shoots at you, and some rocks leave power-ups behind: triple shot,
-- shield and rapid fire. Everything wraps round the edges of the screen.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local W, H = ns.AREA_W, ns.AREA_H
local atan2 = math.atan2 or math.atan

local TURN = 4.6               -- radians per second
local THRUST, DRAG, MAX_V = 260, 0.55, 300
local SHIP_R = 8
local BULLET_V, BULLET_LIFE, FIRE_GAP, RAPID_GAP, MAX_BULLETS = 430, 0.85, 0.2, 0.09, 6
local LIVES, EXTRA_LIFE = 3, 10000
local INVUL = 2.5
local SIZES = { { r = 32, pts = 20, v = 45 }, { r = 17, pts = 50, v = 75 }, { r = 9, pts = 100, v = 110 } }
local POWER_CHANCE, POWER_TIME, POWER_LIFE = 0.1, 10, 9
local SAUCER_EVERY = { 14, 24 }

local COL = {
	ship = { 0.35, 0.95, 1.0 }, flame = { 1.0, 0.55, 0.15 }, bullet = { 1.0, 0.85, 0.3 },
	rock = { 0.72, 0.42, 1.0 }, saucer = { 1.0, 0.35, 0.7 }, enemy = { 1.0, 0.4, 0.4 },
	power = { 0.4, 1.0, 0.5 }, shield = { 0.45, 0.75, 1.0 },
}

local G = { name = "Asteroids", desc = "Steer a gnomish rocket through the Nether and blast the void rocks.",
	help = "Mouse: aim   Click: shoot   Right-click or Up: thrust   (or Left/Right and Space)" }
local MOUSE_TURN = 9           -- radians per second when turning towards the mouse

local frame, linePool, lineN, hud, hud2, hud3, msg, msg2, shade, stars
local ship, bullets, rocks, saucer, enemyShots, powers, sparks
local score, lives, wave, state, keys, fireT, nextLife, saucerT, waveT, respawnT
local triple, rapid, shieldT, flameT, mouseAim, lastMX, lastMY

--------------------------------------------------------------------------------
-- drawing with lines (each drawn twice: a wide faint glow and a thin core)
--------------------------------------------------------------------------------

local function NextLine()
	lineN = lineN + 1
	local ln = linePool[lineN]
	if not ln then
		ln = frame:CreateLine(nil, "ARTWORK")
		linePool[lineN] = ln
	end
	ln:Show()
	return ln
end

local function Seg(x1, y1, x2, y2, c, a)
	a = a or 1
	local g = NextLine()
	g:SetThickness(4)
	g:SetColorTexture(c[1], c[2], c[3], 0.22 * a)
	g:SetStartPoint("TOPLEFT", frame, x1, -y1)
	g:SetEndPoint("TOPLEFT", frame, x2, -y2)
	local l = NextLine()
	l:SetThickness(1.5)
	l:SetColorTexture(c[1], c[2], c[3], a)
	l:SetStartPoint("TOPLEFT", frame, x1, -y1)
	l:SetEndPoint("TOPLEFT", frame, x2, -y2)
end

-- a closed or open path of local points, turned by angle a and moved to x, y
local function Path(pts, x, y, a, scale, c, closed, alpha)
	local ca, sa = math.cos(a), math.sin(a)
	scale = scale or 1
	local px, py, fx, fy
	for i, p in ipairs(pts) do
		local qx = x + (p[1] * ca - p[2] * sa) * scale
		local qy = y + (p[1] * sa + p[2] * ca) * scale
		if px then Seg(px, py, qx, qy, c, alpha) else fx, fy = qx, qy end
		px, py = qx, qy
	end
	if closed and px then Seg(px, py, fx, fy, c, alpha) end
end

-- the gnomish rocket, pointing along +x
local ROCKET = { { 12, 0 }, { 5, -5 }, { -8, -5 }, { -8, 5 }, { 5, 5 } }
local FIN1 = { { -8, -5 }, { -13, -9 }, { -10, -3 } }
local FIN2 = { { -8, 5 }, { -13, 9 }, { -10, 3 } }
local PORT = { { 3, -2 }, { 5, 0 }, { 3, 2 }, { 1, 0 } }
-- the goblin saucer
local SAUCER_RIM = { { -14, 0 }, { -8, 5 }, { 8, 5 }, { 14, 0 }, { 8, -4 }, { -8, -4 } }
local SAUCER_DOME = { { -5, -4 }, { -3, -9 }, { 3, -9 }, { 5, -4 } }
local SAUCER_MID = { { -14, 0 }, { 14, 0 } }
local HEX = {}
for i = 0, 5 do HEX[#HEX + 1] = { 8 * math.cos(i * math.pi / 3), 8 * math.sin(i * math.pi / 3) } end
local OCT = {}
for i = 0, 7 do OCT[#OCT + 1] = { 4 * math.cos(i * math.pi / 4), 4 * math.sin(i * math.pi / 4) } end

--------------------------------------------------------------------------------
-- objects
--------------------------------------------------------------------------------

local function Wrap(o, r)
	r = r or 0
	if o.x < -r then o.x = o.x + W + 2 * r elseif o.x > W + r then o.x = o.x - W - 2 * r end
	if o.y < -r then o.y = o.y + H + 2 * r elseif o.y > H + r then o.y = o.y - H - 2 * r end
end

local function NewRock(size, x, y)
	local s = SIZES[size]
	local pts = {}
	local n = size == 1 and 11 or (size == 2 and 9 or 7)
	for i = 1, n do
		local a = (i - 1) / n * math.pi * 2
		local rr = s.r * (0.72 + math.random() * 0.4)
		pts[i] = { math.cos(a) * rr, math.sin(a) * rr }
	end
	local dir = math.random() * math.pi * 2
	local v = s.v * (0.6 + math.random() * 0.7) * (1 + 0.06 * (wave - 1))
	rocks[#rocks + 1] = { size = size, r = s.r * 0.92, x = x, y = y, vx = math.cos(dir) * v, vy = math.sin(dir) * v,
		a = 0, spin = (math.random() - 0.5) * 2, pts = pts }
end

local function Burst(x, y, c, n)
	for _ = 1, n do
		local a, v = math.random() * math.pi * 2, 40 + math.random() * 110
		sparks[#sparks + 1] = { x = x, y = y, vx = math.cos(a) * v, vy = math.sin(a) * v, life = 0.6, c = c }
	end
end

local function StartWave()
	local n = math.min(10, 3 + wave)
	for _ = 1, n do
		-- not too close to the middle, where the ship is
		local x, y
		repeat x, y = math.random() * W, math.random() * H until (x - W / 2) ^ 2 + (y - H / 2) ^ 2 > 110 ^ 2
		NewRock(1, x, y)
	end
end

local function NewShip()
	ship = { x = W / 2, y = H / 2, vx = 0, vy = 0, a = -math.pi / 2, invul = INVUL }
end

local function AddScore(n)
	score = score + n
	if score >= nextLife then
		lives = lives + 1
		nextLife = nextLife + EXTRA_LIFE
		ns.Sound("PowerUp")
	end
end

local function BreakRock(i)
	local r = table.remove(rocks, i)
	AddScore(SIZES[r.size].pts)
	Burst(r.x, r.y, COL.rock, 6 + (3 - r.size) * 3)
	ns.Sound(r.size == 1 and "Boom" or "Pop")
	if r.size < 3 then
		NewRock(r.size + 1, r.x, r.y)
		NewRock(r.size + 1, r.x, r.y)
	end
	if r.size < 3 and math.random() < POWER_CHANCE then
		local kinds = { "triple", "shield", "rapid" }
		powers[#powers + 1] = { kind = kinds[math.random(3)], x = r.x, y = r.y, life = POWER_LIFE,
			vx = r.vx * 0.3, vy = r.vy * 0.3 }
	end
end

local function Message()
	local show = state ~= "play"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then
		msg:SetText(L["Asteroids"])
		msg2:SetText(L["Space: start"])
	elseif state == "over" then
		msg:SetText(L["Game over"])
		msg2:SetText(string.format(L["%d points   Space: play again"], score))
	end
end

local function ShipHit()
	if ship.invul > 0 then return end
	if shieldT > 0 then
		shieldT = 0
		ship.invul = 1
		Burst(ship.x, ship.y, COL.shield, 10)
		ns.Sound("Shoot")
		return
	end
	Burst(ship.x, ship.y, COL.ship, 18)
	ns.Sound("Boom")
	lives = lives - 1
	triple, rapid = 0, 0
	ship = nil
	if lives <= 0 then
		state = "over"
		Message()
	else
		respawnT = 1.5
	end
end

local function NewGame()
	rocks, bullets, enemyShots, powers, sparks = {}, {}, {}, {}, {}
	saucer = nil
	score, lives, wave, nextLife = 0, LIVES, 1, EXTRA_LIFE
	fireT, waveT, respawnT, flameT = 0, 0, nil, 0
	triple, rapid, shieldT = 0, 0, 0
	saucerT = SAUCER_EVERY[1] + math.random() * (SAUCER_EVERY[2] - SAUCER_EVERY[1])
	keys = {}
	NewShip()
	StartWave()
	state = "play"
	Message()
end

local function Fire()
	local gap = rapid > 0 and RAPID_GAP or FIRE_GAP
	if fireT > 0 or not ship or #bullets >= MAX_BULLETS * (triple > 0 and 3 or 1) then return end
	fireT = gap
	local spreads = triple > 0 and { -0.22, 0, 0.22 } or { 0 }
	for _, d in ipairs(spreads) do
		local a = ship.a + d
		bullets[#bullets + 1] = { x = ship.x + math.cos(a) * 12, y = ship.y + math.sin(a) * 12,
			vx = ship.vx + math.cos(a) * BULLET_V, vy = ship.vy + math.sin(a) * BULLET_V, life = BULLET_LIFE }
	end
end

local function NewSaucer()
	local small = score >= 8000 and math.random() < 0.6
	local fromLeft = math.random() < 0.5
	saucer = { x = fromLeft and -16 or W + 16, y = 30 + math.random() * (H - 60), vx = (fromLeft and 1 or -1) * (small and 95 or 70),
		vy = 0, r = small and 9 or 14, small = small, shotT = 1, turnT = 1.5, scale = small and 0.65 or 1 }
end

local function Hit(ax, ay, bx, by, r)
	local dx, dy = ax - bx, ay - by
	return dx * dx + dy * dy < r * r
end

--------------------------------------------------------------------------------
-- update
--------------------------------------------------------------------------------

local function Step(dt)
	fireT = math.max(0, fireT - dt)
	triple, rapid = math.max(0, triple - dt), math.max(0, rapid - dt)
	shieldT = math.max(0, shieldT - dt)
	flameT = flameT + dt

	-- the ship
	if ship then
		-- the mouse aims while it's being moved over the board; the arrow keys take over again when used
		local mx, my = ns.Cursor(frame)
		if mx and lastMX and (math.abs(mx - lastMX) + math.abs(my - lastMY)) > 1 then mouseAim = true end
		lastMX, lastMY = mx, my
		if keys.LEFT or keys.RIGHT then mouseAim = false end
		if keys.LEFT then ship.a = ship.a - TURN * dt end
		if keys.RIGHT then ship.a = ship.a + TURN * dt end
		if mouseAim and mx then
			local want = atan2(my - ship.y, mx - ship.x)
			local diff = (want - ship.a + math.pi) % (2 * math.pi) - math.pi
			local turn = MOUSE_TURN * dt
			if math.abs(diff) <= turn then ship.a = want else ship.a = ship.a + (diff > 0 and turn or -turn) end
		end
		if keys.UP then
			ship.vx = ship.vx + math.cos(ship.a) * THRUST * dt
			ship.vy = ship.vy + math.sin(ship.a) * THRUST * dt
		end
		local drag = math.max(0, 1 - DRAG * dt)
		ship.vx, ship.vy = ship.vx * drag, ship.vy * drag
		local v = math.sqrt(ship.vx ^ 2 + ship.vy ^ 2)
		if v > MAX_V then ship.vx, ship.vy = ship.vx * MAX_V / v, ship.vy * MAX_V / v end
		ship.x, ship.y = ship.x + ship.vx * dt, ship.y + ship.vy * dt
		Wrap(ship, 10)
		ship.invul = math.max(0, ship.invul - dt)
		if keys.SPACE then Fire() end
	elseif respawnT then
		respawnT = respawnT - dt
		-- come back when the middle is clear (or after a while anyway)
		local clear = true
		for _, r in ipairs(rocks) do if Hit(r.x, r.y, W / 2, H / 2, r.r + 60) then clear = false end end
		if respawnT <= 0 and (clear or respawnT < -3) then NewShip() respawnT = nil end
	end

	-- bullets
	for i = #bullets, 1, -1 do
		local b = bullets[i]
		b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
		Wrap(b)
		b.life = b.life - dt
		local gone = b.life <= 0
		if not gone then
			for j = #rocks, 1, -1 do
				local r = rocks[j]
				if Hit(b.x, b.y, r.x, r.y, r.r) then BreakRock(j) gone = true break end
			end
		end
		if not gone and saucer and Hit(b.x, b.y, saucer.x, saucer.y, saucer.r) then
			AddScore(saucer.small and 1000 or 200)
			Burst(saucer.x, saucer.y, COL.saucer, 16)
			ns.Sound("Boom")
			saucer = nil
			gone = true
		end
		if gone then table.remove(bullets, i) end
	end

	-- rocks
	for i = #rocks, 1, -1 do
		local r = rocks[i]
		r.x, r.y = r.x + r.vx * dt, r.y + r.vy * dt
		r.a = r.a + r.spin * dt
		Wrap(r, r.r)
		if ship and Hit(ship.x, ship.y, r.x, r.y, r.r + SHIP_R - 2) and ship.invul <= 0 then
			if shieldT > 0 then BreakRock(i) end
			ShipHit()
			if state ~= "play" then return end
		end
	end

	-- the saucer
	if saucer then
		local s = saucer
		s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
		s.turnT = s.turnT - dt
		if s.turnT <= 0 then s.turnT = 0.8 + math.random() * 1.2 s.vy = (math.random(3) - 2) * 55 end
		if s.y < 12 then s.y = H - 12 elseif s.y > H - 12 then s.y = 12 end
		s.shotT = s.shotT - dt
		if s.shotT <= 0 and ship then
			s.shotT = s.small and 0.9 or 1.3
			local a
			if s.small then
				a = atan2(ship.y - s.y, ship.x - s.x) + (math.random() - 0.5) * 0.3
			else
				a = math.random() * math.pi * 2
			end
			enemyShots[#enemyShots + 1] = { x = s.x, y = s.y, vx = math.cos(a) * 240, vy = math.sin(a) * 240, life = 1.4 }
			ns.Sound("Shoot")
		end
		for j = #rocks, 1, -1 do
			if Hit(s.x, s.y, rocks[j].x, rocks[j].y, rocks[j].r + s.r - 2) then
				Burst(s.x, s.y, COL.saucer, 12)
				table.remove(rocks, j)
				saucer = nil
				break
			end
		end
		if saucer and ship and Hit(ship.x, ship.y, s.x, s.y, s.r + SHIP_R) then
			saucer = nil
			ShipHit()
			if state ~= "play" then return end
		end
		if saucer and (s.x < -30 or s.x > W + 30) then saucer = nil end
	else
		saucerT = saucerT - dt
		if saucerT <= 0 then
			NewSaucer()
			saucerT = SAUCER_EVERY[1] + math.random() * (SAUCER_EVERY[2] - SAUCER_EVERY[1])
		end
	end
	for i = #enemyShots, 1, -1 do
		local b = enemyShots[i]
		b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
		Wrap(b)
		b.life = b.life - dt
		if ship and Hit(b.x, b.y, ship.x, ship.y, SHIP_R) then
			b.life = 0
			ShipHit()
			if state ~= "play" then return end
		end
		if b.life <= 0 then table.remove(enemyShots, i) end
	end

	-- power-ups
	for i = #powers, 1, -1 do
		local p = powers[i]
		p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
		Wrap(p, 8)
		p.life = p.life - dt
		if ship and Hit(p.x, p.y, ship.x, ship.y, 8 + SHIP_R) then
			if p.kind == "triple" then triple = POWER_TIME
			elseif p.kind == "rapid" then rapid = POWER_TIME
			else shieldT = POWER_TIME * 1.5 end
			ns.Sound("PowerUp")
			p.life = 0
		end
		if p.life <= 0 then table.remove(powers, i) end
	end

	for i = #sparks, 1, -1 do
		local s = sparks[i]
		s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
		s.life = s.life - dt
		if s.life <= 0 then table.remove(sparks, i) end
	end

	-- next wave
	if #rocks == 0 then
		waveT = waveT + dt
		if waveT > 1.5 then
			waveT = 0
			wave = wave + 1
			StartWave()
		end
	end
end

local function Draw()
	lineN = 0
	for _, r in ipairs(rocks) do Path(r.pts, r.x, r.y, r.a, 1, COL.rock, true) end
	if ship then
		local blink = ship.invul > 0 and math.floor(ship.invul * 10) % 2 == 0
		if not blink then
			Path(ROCKET, ship.x, ship.y, ship.a, 1, COL.ship, true)
			Path(FIN1, ship.x, ship.y, ship.a, 1, COL.ship)
			Path(FIN2, ship.x, ship.y, ship.a, 1, COL.ship)
			Path(PORT, ship.x, ship.y, ship.a, 1, COL.ship, true)
			if keys.UP and math.floor(flameT * 20) % 2 == 0 then
				local len = 15 + math.random() * 5
				Path({ { -8, -3 }, { -len, 0 }, { -8, 3 } }, ship.x, ship.y, ship.a, 1, COL.flame)
			end
		end
		if shieldT > 0 then
			local alpha = (shieldT < 2 and math.floor(shieldT * 6) % 2 == 0) and 0.3 or 0.8
			local ring = {}
			for i = 0, 11 do ring[#ring + 1] = { 15 * math.cos(i * math.pi / 6), 15 * math.sin(i * math.pi / 6) } end
			Path(ring, ship.x, ship.y, flameT, 1, COL.shield, true, alpha)
		end
	end
	for _, b in ipairs(bullets) do Seg(b.x, b.y, b.x - b.vx * 0.012, b.y - b.vy * 0.012, COL.bullet) end
	for _, b in ipairs(enemyShots) do Seg(b.x, b.y, b.x - b.vx * 0.015, b.y - b.vy * 0.015, COL.enemy) end
	if saucer then
		local s = saucer
		Path(SAUCER_RIM, s.x, s.y, 0, s.scale, COL.saucer, true)
		Path(SAUCER_DOME, s.x, s.y, 0, s.scale, COL.saucer)
		Path(SAUCER_MID, s.x, s.y, 0, s.scale, COL.saucer)
	end
	for _, p in ipairs(powers) do
		local alpha = (p.life < 2.5 and math.floor(p.life * 6) % 2 == 0) and 0.3 or 1
		Path(HEX, p.x, p.y, 0, 1, COL.power, true, alpha)
		if p.kind == "triple" then
			for _, d in ipairs({ -0.5, 0, 0.5 }) do Seg(p.x, p.y + 3, p.x + math.sin(d) * 6, p.y + 3 - math.cos(d) * 6, COL.power, alpha) end
		elseif p.kind == "shield" then
			Path(OCT, p.x, p.y, 0, 1, COL.shield, true, alpha)
		else
			Path({ { -4, 2 }, { 0, -2 }, { 4, 2 } }, p.x, p.y - 2, 0, 1, COL.power, false, alpha)
			Path({ { -4, 2 }, { 0, -2 }, { 4, 2 } }, p.x, p.y + 2, 0, 1, COL.power, false, alpha)
		end
	end
	for _, s in ipairs(sparks) do Seg(s.x, s.y, s.x - s.vx * 0.03, s.y - s.vy * 0.03, s.c, s.life / 0.6) end
	for i = lineN + 1, #linePool do linePool[i]:Hide() end

	hud:SetText(string.format("%s %d", L["Score"], score))
	hud2:SetText(string.format(L["Lives %d   Wave %d"], math.max(0, lives), wave))
	local p = {}
	if triple > 0 then p[#p + 1] = string.format(L["Triple %d"], math.ceil(triple)) end
	if rapid > 0 then p[#p + 1] = string.format(L["Rapid %d"], math.ceil(rapid)) end
	if shieldT > 0 then p[#p + 1] = string.format(L["Shield %d"], math.ceil(shieldT)) end
	hud3:SetText(table.concat(p, "   "))
end

--------------------------------------------------------------------------------

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()
	if frame.SetClipsChildren then frame:SetClipsChildren(true) end
	linePool, lineN = {}, 0
	rocks, bullets, enemyShots, powers, sparks = {}, {}, {}, {}, {}
	keys, wave, score, lives = {}, 1, 0, LIVES
	triple, rapid, shieldT, flameT = 0, 0, 0, 0

	local bg = ns.Rect(frame, { 0.02, 0.01, 0.05 }, "BACKGROUND")
	bg:SetAllPoints()
	-- the Nether: faint purple haze and stars
	for i = 1, 3 do
		local haze = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
		haze:SetTexture(ns.CIRCLE)
		local s = 160 + i * 60
		haze:SetSize(s, s * 0.7)
		haze:SetVertexColor(0.35, 0.1, 0.55, 0.08)
		haze:SetPoint("CENTER", frame, "TOPLEFT", ({ 90, 290, 180 })[i], -({ 100, 250, 190 })[i])
	end
	stars = {}
	for i = 1, 60 do
		local t = ns.Rect(frame, { 1, 1, 1, 0.25 + math.random() * 0.5 }, "BACKGROUND", 2)
		t:SetSize(1, 1)
		t:SetPoint("TOPLEFT", math.random(0, W), -math.random(0, H))
		stars[i] = t
	end

	hud = ns.Text(frame, 12, ns.C.amber)
	hud:SetPoint("TOPLEFT", 8, -6)
	hud2 = ns.Text(frame, 10, ns.C.white)
	hud2:SetPoint("TOPRIGHT", -8, -8)
	hud3 = ns.Text(frame, 10, COL.power)
	hud3:SetPoint("TOPLEFT", 8, -22)

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 10)
	shade = ns.Rect(over, { 0, 0, 0, 0.7 }, "BACKGROUND")
	shade:SetPoint("LEFT", 0, 0) shade:SetPoint("RIGHT", 0, 0) shade:SetHeight(64)
	msg = ns.Text(over, 18, ns.C.cyan)
	msg:SetPoint("TOP", shade, "TOP", 0, -12)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start()
	rocks, bullets, enemyShots, powers, sparks = {}, {}, {}, {}, {}
	saucer, ship = nil, nil
	score, lives, wave = 0, LIVES, 1
	keys = {}
	StartWave()
	state = "ready"
	Message()
	Draw()
end

function G.Stop() keys = {} end
G.Pause = G.Stop
function G.Restart() NewGame() end
function G.IsOver() return state ~= "play" end

function G.Update(dt)
	dt = math.min(dt, 1 / 20)
	if state == "play" then
		Step(dt)
	else
		-- rocks keep drifting behind the title
		for _, r in ipairs(rocks) do
			r.x, r.y = r.x + r.vx * dt, r.y + r.vy * dt
			r.a = r.a + r.spin * dt
			Wrap(r, r.r)
		end
		for i = #sparks, 1, -1 do
			local s = sparks[i]
			s.x, s.y, s.life = s.x + s.vx * dt, s.y + s.vy * dt, s.life - dt
			if s.life <= 0 then table.remove(sparks, i) end
		end
	end
	Draw()
end

local MAP = { LEFT = "LEFT", A = "LEFT", RIGHT = "RIGHT", D = "RIGHT", UP = "UP", W = "UP", SPACE = "SPACE",
	CLICK = "SPACE", RCLICK = "UP" }

function G.KeyDown(key)
	if state ~= "play" then
		if key == "SPACE" or key == "ENTER" or key == "CLICK" then NewGame() return true end
		return MAP[key] ~= nil or key == "DOWN" or key == "S"
	end
	if key == "CLICK" or key == "RCLICK" then mouseAim = true end
	local k = MAP[key]
	if k then
		keys[k] = true
		if k == "SPACE" then Fire() end
		return true
	end
	return key == "DOWN" or key == "S"
end

function G.KeyUp(key)
	local k = MAP[key]
	if k and keys then keys[k] = false end
end

ns.RegisterGame("asteroids", G)
