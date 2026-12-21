-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Invaders: the Scourge attacks Stormwind and you hold the wall with a cannon.
-- Each wave flies in and takes formation; then they dive at you in curves.
--   ghouls (plain), gargoyles (dive a lot), skeleton archers (aim at you),
--   abominations (take three hits), necromancers (raise fallen undead).
-- Every fifth wave a boss: a frost wyrm, then the lich, taking turns.
-- Power-ups: spread shot, piercing laser, shield, holy bomb, slow time.
-- Hits in a row build a score multiplier; a wave without being hit is Perfect.
-- Three difficulties; best score saved for each.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local MEDIA = "Interface\\AddOns\\FlyingGamesForever\\Media\\Invaders\\"
local W, H = ns.AREA_W, ns.AREA_H
local PX = 2                          -- screen pixels per art pixel
local PY = 330                        -- bottom of the cannon
local PLAYER_SPEED = 190
local SHOT_V, LASER_V = 430, 700
local COLS, COLW, ROWH, TOPY = 8, 34, 28, 44
local ENTER_TIME = 1.4

local SPR = {
	ghoul1 = { 0, 0, 12, 12 }, ghoul2 = { 13, 0, 12, 12 }, garg1 = { 26, 0, 12, 12 }, garg2 = { 39, 0, 12, 12 },
	skel1 = { 52, 0, 12, 12 }, skel2 = { 65, 0, 12, 12 }, abom1 = { 78, 0, 12, 12 }, abom2 = { 91, 0, 12, 12 },
	necro1 = { 104, 0, 12, 12 }, necro2 = { 117, 0, 12, 12 }, cannon = { 130, 0, 16, 10 },
	pw_spread = { 147, 0, 10, 10 }, pw_laser = { 158, 0, 10, 10 }, pw_shield = { 169, 0, 10, 10 },
	pw_bomb = { 180, 0, 10, 10 }, pw_slow = { 191, 0, 10, 10 }, wyrm = { 202, 0, 40, 24 }, lich = { 0, 25, 28, 28 },
}

local KINDS = {
	ghoul = { hp = 1, pts = 10, dive = 0.4, drop = 0.06 },
	garg = { hp = 1, pts = 20, dive = 1.6, drop = 0.06 },
	skel = { hp = 1, pts = 30, dive = 0.5, drop = 0.08, aims = true },
	abom = { hp = 3, pts = 50, dive = 0, drop = 0.25 },
	necro = { hp = 2, pts = 80, dive = 0, drop = 0.3, raises = true },
}

local DIFFS = {
	{ name = "Easy", lives = 5, fire = 0.6, bullet = 0.75, dive = 0.7, maxShots = 3, extra = 20000 },
	{ name = "Normal", lives = 3, fire = 1, bullet = 1, dive = 1, maxShots = 6, extra = 30000 },
	{ name = "Hard", lives = 2, fire = 1.5, bullet = 1.2, dive = 1.35, maxShots = 9, extra = nil },
}

local POWERS = { "spread", "laser", "shield", "bomb", "slow" }
local POWER_TIME = { spread = 10, laser = 8, slow = 6 }

local G = { name = "Invaders", desc = "Hold Stormwind's wall against the Scourge.",
	help = "Left/Right: move   Space: shoot   P: pause   1/2/3: difficulty (title)" }

local frame, bg, pools, hud, hud2, popup, msg, msg2, shade, bossBar, bossBarBack
local state, wave, lives, score, combo, nextExtra, hitThisWave
local px, keyL, keyR, fireHeld, fireT, inv, deadT, shots, eshots, enemies, items, booms
local spread, laser, slow, shieldOn, clock, swayT, waveT, fireTimer, diveTimer, popupT, boss

local function DB()
	local db = FlyingGamesForeverDB.invaders or {}
	FlyingGamesForeverDB.invaders = db
	db.diff = db.diff or 2
	db.best = db.best or { 0, 0, 0 }
	return db
end
local function Diff() return DIFFS[DB().diff] end

--------------------------------------------------------------------------------
-- drawing
--------------------------------------------------------------------------------

local function Pool(layer, sub, file)
	local p = { list = {}, used = 0, layer = layer, sub = sub, file = file }
	pools[#pools + 1] = p
	return p
end

local function Get(p)
	p.used = p.used + 1
	local t = p.list[p.used]
	if not t then
		t = frame:CreateTexture(nil, p.layer, nil, p.sub)
		if p.file then t:SetTexture(p.file, nil, nil, "NEAREST") end
		p.list[p.used] = t
	end
	t:Show()
	return t
end

-- a sprite centred on x, y
local function Sprite(p, name, x, y, alpha, tint)
	local s = SPR[name]
	local t = Get(p)
	t:SetTexCoord(s[1] / 256, (s[1] + s[3]) / 256, s[2] / 128, (s[2] + s[4]) / 128)
	t:SetSize(s[3] * PX, s[4] * PX)
	if tint then t:SetVertexColor(tint[1], tint[2], tint[3], alpha or 1) else t:SetVertexColor(1, 1, 1, alpha or 1) end
	t:ClearAllPoints()
	t:SetPoint("CENTER", frame, "TOPLEFT", math.floor(x + 0.5), -math.floor(y + 0.5))
end

local function Box(p, x, y, w, h, c, a)
	local t = Get(p)
	t:SetColorTexture(c[1], c[2], c[3], a or 1)
	t:SetSize(math.max(1, w), math.max(1, h))
	t:ClearAllPoints()
	t:SetPoint("CENTER", frame, "TOPLEFT", math.floor(x + 0.5), -math.floor(y + 0.5))
end

local function Disc(p, x, y, r, c, a)
	local t = Get(p)
	t:SetVertexColor(c[1], c[2], c[3], a or 1)
	t:SetSize(r * 2, r * 2)
	t:ClearAllPoints()
	t:SetPoint("CENTER", frame, "TOPLEFT", math.floor(x + 0.5), -math.floor(y + 0.5))
end

--------------------------------------------------------------------------------
-- waves
--------------------------------------------------------------------------------

local function SlotXY(r, c)
	local x0 = (W - (COLS - 1) * COLW) / 2
	return x0 + (c - 1) * COLW + math.sin(swayT * 0.8) * 26, TOPY + (r - 1) * ROWH
end

local function AddEnemy(kind, r, c, delay, fromLeft)
	local k = KINDS[kind]
	local sx, sy = SlotXY(r, c)
	enemies[#enemies + 1] = { kind = kind, k = k, r = r, c = c, hp = k.hp, mode = "enter", t = -delay,
		x0 = fromLeft and -20 or W + 20, y0 = 230, x = fromLeft and -20 or W + 20, y = 230, flash = 0 }
end

-- which kinds make up each row (top first) for a normal wave
local function WaveRows(w)
	if w == 1 then return { "garg", "ghoul", "ghoul" } end
	if w == 2 then return { "skel", "garg", "ghoul", "ghoul" } end
	if w == 3 then return { "abom", "skel", "garg", "ghoul" } end
	if w == 4 then return { "necro", "abom", "garg", "ghoul" } end
	local pick = { "ghoul", "garg", "skel", "abom", "garg", "skel" }
	local rows = { w % 2 == 0 and "necro" or "abom" }
	for i = 2, 4 do rows[i] = pick[math.random(#pick)] end
	return rows
end

local function Popup(text)
	popup:SetText(text)
	popupT = 1.6
end

local function StartWave()
	enemies, eshots, items = {}, {}, {}
	boss = nil
	hitThisWave = false
	swayT, fireTimer, diveTimer = 0, 2, 3
	if wave % 5 == 0 then
		-- boss wave: the wyrm and the lich take turns
		local lich = (wave / 5) % 2 == 0
		local n = math.floor(wave / 5)
		boss = { kind = lich and "lich" or "wyrm", x = W / 2, y = -40, ty = 74, hp = 50 + 25 * n, max = 50 + 25 * n,
			t = 0, attackT = 2, summonT = 5, flash = 0, enter = true }
		for c = 1, COLS do AddEnemy("garg", 4, c, 1 + c * 0.1, c <= COLS / 2) end
		Popup(lich and L["The Lich!"] or L["A frost wyrm!"])
	else
		local rows = WaveRows(wave)
		for r, kind in ipairs(rows) do
			local n = (kind == "necro") and 2 or ((kind == "abom") and 4 or COLS)
			local first = math.floor((COLS - n) / 2) + 1
			for c = first, first + n - 1 do
				AddEnemy(kind, r, c, (r - 1) * 0.9 + (c - first) * 0.08, r % 2 == 1)
			end
		end
	end
	state = "play"
end

--------------------------------------------------------------------------------
-- play
--------------------------------------------------------------------------------

local function Message()
	local show = state ~= "play" and state ~= "dead"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "title" then
		msg:SetText(L["Invaders"])
		msg2:SetText(string.format(L["Difficulty: %s   (1/2/3)"], L[Diff().name]) .. "\n"
			.. string.format(L["Best: %d   Space to start"], DB().best[DB().diff]))
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "over" then
		msg:SetText(L["Game over"])
		msg2:SetText(string.format(L["%d points   Space: play again"], score))
	end
end

local function Mult() return math.min(5, 1 + math.floor(combo / 8)) end

local function AddScore(n)
	score = score + n * Mult()
	if nextExtra and score >= nextExtra then
		lives = lives + 1
		nextExtra = nextExtra + Diff().extra
		Popup(L["Extra life!"])
		ns.Sound("PowerUp")
	end
end

local function Boom(x, y, big)
	booms[#booms + 1] = { x = x, y = y, t = 0, big = big }
end

local function Kill(i)
	local e = table.remove(enemies, i)
	AddScore(e.k.pts)
	Boom(e.x, e.y)
	ns.Sound("Pop")
	if math.random() < e.k.drop then
		items[#items + 1] = { kind = POWERS[math.random(#POWERS)], x = e.x, y = e.y }
	end
end

local function HitEnemy(i, dmg)
	local e = enemies[i]
	e.hp = e.hp - dmg
	e.flash = 0.1
	if e.hp <= 0 then Kill(i) return true end
	ns.Sound("Shoot")
	return false
end

local function HitBoss(dmg)
	boss.hp = boss.hp - dmg
	boss.flash = 0.08
	AddScore(5)
	if boss.hp <= 0 then
		AddScore(2000 + 500 * math.floor(wave / 5))
		for k = 0, 5 do Boom(boss.x + math.random(-30, 30), boss.y + math.random(-18, 18), true) end
		ns.Sound("Boom")
		Popup(boss.kind == "lich" and L["The Lich falls!"] or L["The wyrm falls!"])
		boss = nil
	end
end

local function PlayerHit()
	if inv > 0 then return end
	if shieldOn then
		shieldOn = false
		inv = 1
		ns.Sound("Shoot")
		return
	end
	lives = lives - 1
	hitThisWave = true
	combo = 0
	spread, laser = 0, 0
	Boom(px, PY - 10, true)
	ns.Sound("Boom")
	eshots = {}
	if lives <= 0 then
		state = "over"
		local db = DB()
		if score > db.best[db.diff] then db.best[db.diff] = score Popup(L["New record!"]) end
		Message()
	else
		state, deadT = "dead", 1.2
	end
end

local function Fire()
	if fireT > 0 or state ~= "play" then return end
	local laserOn = laser > 0
	local max = spread > 0 and 9 or (laserOn and 6 or 2)
	if #shots >= max then return end
	fireT = laserOn and 0.12 or 0.22
	local v = laserOn and LASER_V or SHOT_V
	local dirs = spread > 0 and { -0.28, 0, 0.28 } or { 0 }
	for _, d in ipairs(dirs) do
		shots[#shots + 1] = { x = px, y = PY - 22, vx = math.sin(d) * v, vy = -math.cos(d) * v, laser = laserOn, hit = false }
	end
	ns.Sound("Shoot")
end

local function EnemyShoot(x, y, aimed, speed)
	if #eshots >= Diff().maxShots + math.floor(wave / 4) then return end
	local v = (speed or 150) * Diff().bullet
	local vx, vy = 0, v
	if aimed then
		local dx, dy = px - x, PY - 10 - y
		local d = math.sqrt(dx * dx + dy * dy)
		vx, vy = dx / d * v, dy / d * v
	end
	eshots[#eshots + 1] = { x = x, y = y, vx = vx, vy = vy }
end

local function Collect(it)
	ns.Sound("PowerUp")
	if it.kind == "spread" then spread = POWER_TIME.spread Popup(L["Spread shot"])
	elseif it.kind == "laser" then laser = POWER_TIME.laser Popup(L["Laser"])
	elseif it.kind == "slow" then slow = POWER_TIME.slow Popup(L["Slow time"])
	elseif it.kind == "shield" then shieldOn = true Popup(L["Shield"])
	else
		-- holy bomb: every undead on screen is struck down, the boss takes a blow
		Popup(L["Holy bomb!"])
		for i = #enemies, 1, -1 do Kill(i) end
		if boss then HitBoss(12) end
		eshots = {}
	end
end

local function BossAttack(dt, f)
	local b = boss
	b.t = b.t + dt * f
	if b.enter then
		b.y = b.y + 60 * dt
		if b.y >= b.ty then b.y, b.enter = b.ty, false end
		return
	end
	if b.kind == "wyrm" then
		b.x = W / 2 + math.sin(b.t * 0.7) * (W / 2 - 60)
		b.y = b.ty + math.sin(b.t * 1.6) * 10
		b.attackT = b.attackT - dt * f
		if b.attackT <= 0 then
			-- frost breath: a fan of shards
			b.attackT = 2.2 / Diff().fire
			for k = -3, 3 do
				local a = math.pi / 2 + k * 0.16
				eshots[#eshots + 1] = { x = b.x, y = b.y + 24, vx = math.cos(a) * 150 * Diff().bullet, vy = math.sin(a) * 150 * Diff().bullet, frost = true }
			end
			ns.Sound("Shoot")
		end
	else
		-- the lich blinks from place to place and sends rings of frost orbs
		b.attackT = b.attackT - dt * f
		if b.attackT <= 0 then
			b.attackT = 3 / Diff().fire
			b.x = 60 + math.random() * (W - 120)
			for k = 0, 11 do
				local a = k / 12 * math.pi * 2
				eshots[#eshots + 1] = { x = b.x, y = b.y, vx = math.cos(a) * 110 * Diff().bullet, vy = math.sin(a) * 110 * Diff().bullet + 30, frost = true }
			end
			ns.Sound("Shoot")
		end
	end
	b.summonT = b.summonT - dt * f
	if b.summonT <= 0 then
		b.summonT = 7
		local kind = b.kind == "lich" and "skel" or "garg"
		for k = 1, 2 do
			enemies[#enemies + 1] = { kind = kind, k = KINDS[kind], r = 4, c = k * 3, hp = 1, mode = "dive", t = 0,
				x = b.x + (k == 1 and -20 or 20), y = b.y + 10, flash = 0, wob = math.random() * 6 }
		end
	end
end

local function Step(dt)
	local f = slow > 0 and 0.5 or 1     -- enemies' speed factor
	clock = clock + dt
	swayT = swayT + dt * f
	fireT = math.max(0, fireT - dt)
	inv = math.max(0, inv - dt)
	spread, laser, slow = math.max(0, spread - dt), math.max(0, laser - dt), math.max(0, slow - dt)

	-- the cannon
	if keyL then px = px - PLAYER_SPEED * dt end
	if keyR then px = px + PLAYER_SPEED * dt end
	px = math.max(18, math.min(W - 18, px))
	if fireHeld then Fire() end

	-- player shots
	for i = #shots, 1, -1 do
		local s = shots[i]
		s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
		local gone = false
		for j = #enemies, 1, -1 do
			local e = enemies[j]
			if math.abs(s.x - e.x) < 12 and math.abs(s.y - e.y) < 12 and not (s.done and s.done[e]) then
				-- a laser goes through, but hits each one only once
				if s.laser then s.done = s.done or {} s.done[e] = true end
				HitEnemy(j, 1)
				s.hit = true
				combo = combo + 1
				if not s.laser then gone = true break end
			end
		end
		if not gone and boss and not boss.enter then
			local bw, bh = boss.kind == "wyrm" and 34 or 22, boss.kind == "wyrm" and 18 or 24
			if math.abs(s.x - boss.x) < bw and math.abs(s.y - boss.y) < bh then
				HitBoss(s.laser and 0.5 or 1)
				s.hit = true
				combo = combo + 1
				gone = true
			end
		end
		if not gone and (s.y < -10 or s.x < -10 or s.x > W + 10) then
			if not s.hit then combo = 0 end     -- a miss breaks the chain
			gone = true
		end
		if gone then table.remove(shots, i) end
	end
	if state ~= "play" then return end

	-- enemies
	fireTimer = fireTimer - dt * f
	diveTimer = diveTimer - dt * f
	local formation = {}
	for _, e in ipairs(enemies) do
		e.flash = math.max(0, e.flash - dt)
		if e.mode == "enter" then
			e.t = e.t + dt * f
			if e.t >= 0 then
				local k = math.min(1, e.t / ENTER_TIME)
				local sx, sy = SlotXY(e.r, e.c)
				local cx, cy = W / 2, 30
				local u = 1 - k
				e.x = u * u * e.x0 + 2 * u * k * cx + k * k * sx
				e.y = u * u * e.y0 + 2 * u * k * cy + k * k * sy
				if k >= 1 then e.mode = "form" end
			end
		elseif e.mode == "form" then
			e.x, e.y = SlotXY(e.r, e.c)
			formation[#formation + 1] = e
			-- necromancers raise a fallen ghoul in an empty slot
			if e.k.raises then
				e.raiseT = (e.raiseT or 6) - dt * f
				if e.raiseT <= 0 then
					e.raiseT = 6
					local taken = {}
					for _, o in ipairs(enemies) do taken[o.r * 10 + o.c] = true end
					local done = false
					for r = 4, 2, -1 do
						for c = 1, COLS do
							if not done and not taken[r * 10 + c] then
								local sx, sy = SlotXY(r, c)
								enemies[#enemies + 1] = { kind = "ghoul", k = KINDS.ghoul, r = r, c = c, hp = 1, mode = "enter",
									t = 0, x0 = e.x, y0 = e.y, x = e.x, y = e.y, flash = 0.3 }
								Boom(sx, sy)
								done = true
							end
						end
					end
				end
			end
		elseif e.mode == "dive" then
			e.t = e.t + dt * f
			e.wob = e.wob or 0
			local target = (px - e.x) * 1.1
			e.x = e.x + (math.max(-130, math.min(130, target)) + math.sin(e.t * 4 + e.wob) * 90) * dt * f
			e.y = e.y + (e.t < 0.35 and -60 or 150 * Diff().dive) * dt * f
			if not e.shot and e.y > 120 and math.random() < dt * 2 then e.shot = true EnemyShoot(e.x, e.y + 10, e.k.aims) end
			if e.y > H + 20 then e.y, e.mode = -20, "return" end
		elseif e.mode == "return" then
			local sx, sy = SlotXY(e.r, e.c)
			local dx, dy = sx - e.x, sy - e.y
			local d = math.sqrt(dx * dx + dy * dy)
			if d < 4 then e.mode = "form" else e.x, e.y = e.x + dx / d * 160 * dt * f, e.y + dy / d * 160 * dt * f end
		end
		-- divers that reach the cannon crash into it
		if (e.mode == "dive" or e.mode == "return") and math.abs(e.x - px) < 18 and math.abs(e.y - (PY - 10)) < 14 then
			e.hp = 0
			PlayerHit()
			if state ~= "play" and state ~= "dead" then return end
		end
	end
	for i = #enemies, 1, -1 do if enemies[i].hp <= 0 then table.remove(enemies, i) end end

	-- formation shooting and diving
	local level = math.min(1.6, 0.8 + wave * 0.08)
	if fireTimer <= 0 and #formation > 0 then
		fireTimer = (1.3 / level) / Diff().fire * (0.6 + math.random() * 0.8)
		local e = formation[math.random(#formation)]
		EnemyShoot(e.x, e.y + 10, e.k.aims)
		if e.kind == "abom" then EnemyShoot(e.x - 8, e.y + 10) end
	end
	if diveTimer <= 0 and #formation > 0 then
		diveTimer = (3.2 / level) / Diff().dive * (0.6 + math.random() * 0.8)
		-- prefer kinds that like to dive
		local best, bestV = nil, -1
		for _, e in ipairs(formation) do
			local v = e.k.dive * math.random()
			if v > bestV then best, bestV = e, v end
		end
		if best and bestV > 0 then best.mode, best.t, best.shot, best.wob = "dive", 0, false, math.random() * 6 end
	end

	if boss then BossAttack(dt, f) end

	-- enemy shots
	for i = #eshots, 1, -1 do
		local s = eshots[i]
		s.x, s.y = s.x + s.vx * dt * f, s.y + s.vy * dt * f
		if math.abs(s.x - px) < 14 and s.y > PY - 20 and s.y < PY then
			table.remove(eshots, i)
			PlayerHit()
			if state ~= "play" then return end
		elseif s.y > H + 10 or s.y < -20 or s.x < -20 or s.x > W + 20 then
			table.remove(eshots, i)
		end
	end

	-- power-ups fall
	for i = #items, 1, -1 do
		local it = items[i]
		it.y = it.y + 70 * dt
		if math.abs(it.x - px) < 18 and math.abs(it.y - (PY - 10)) < 16 then
			table.remove(items, i)
			Collect(it)
		elseif it.y > H + 10 then
			table.remove(items, i)
		end
	end

	-- wave cleared
	if #enemies == 0 and not boss then
		waveT = (waveT or 0) + dt
		if waveT > 1.2 then
			waveT = 0
			if not hitThisWave then
				AddScore(250 * wave)
				Popup(L["Perfect!"])
			end
			wave = wave + 1
			StartWave()
			if wave % 5 ~= 0 then Popup(string.format(L["Wave %d"], wave)) end
		end
	end
end

local function Draw()
	for _, p in ipairs(pools) do p.used = 0 end
	local anim = math.floor(clock * 3) % 2 == 0 and "1" or "2"
	for _, e in ipairs(enemies) do
		Sprite(pools.enemies, e.kind .. anim, e.x, e.y, 1, e.flash > 0 and { 2, 2, 2 } or nil)
	end
	if boss then
		local a = boss.flash > 0 and 0.6 or 1
		Sprite(pools.boss, boss.kind, boss.x, boss.y, a)
		boss.flash = math.max(0, boss.flash - 0.016)
	end
	for _, it in ipairs(items) do Sprite(pools.items, "pw_" .. it.kind, it.x, it.y) end
	for _, s in ipairs(shots) do
		if s.laser then Box(pools.shots, s.x, s.y, 3, 16, { 0.45, 0.9, 1 }) else Box(pools.shots, s.x, s.y, 3, 8, { 1, 0.9, 0.4 }) end
	end
	for _, s in ipairs(eshots) do
		if s.frost then Disc(pools.orbs, s.x, s.y, 4, { 0.5, 0.85, 1 })
		else Box(pools.eshots, s.x, s.y, 3, 7, { 0.55, 1, 0.45 }) end
	end
	if state ~= "dead" and state ~= "over" and not (inv > 0 and math.floor(clock * 14) % 2 == 0) then
		Sprite(pools.player, "cannon", px, PY - 10)
		if shieldOn then Disc(pools.orbs, px, PY - 12, 22, { 0.4, 0.65, 1 }, 0.3) end
	end
	for i = #booms, 1, -1 do
		local b = booms[i]
		b.t = b.t + 0.016
		local k = b.t / 0.35
		if k >= 1 then table.remove(booms, i)
		else Disc(pools.orbs, b.x, b.y, (b.big and 22 or 12) * (0.4 + k), { 1, 0.8 - 0.5 * k, 0.3 }, 0.8 * (1 - k)) end
	end
	for _, p in ipairs(pools) do for i = p.used + 1, #p.list do p.list[i]:Hide() end end

	-- boss health
	if boss then
		bossBarBack:Show() bossBar:Show()
		bossBar:SetWidth(math.max(1, 200 * boss.hp / boss.max))
	else
		bossBarBack:Hide() bossBar:Hide()
	end
	hud:SetText(string.format("%s %d   x%d", L["Score"], score, Mult()))
	local p = {}
	if spread > 0 then p[#p + 1] = string.format("%s %d", L["Spread shot"], math.ceil(spread)) end
	if laser > 0 then p[#p + 1] = string.format("%s %d", L["Laser"], math.ceil(laser)) end
	if slow > 0 then p[#p + 1] = string.format("%s %d", L["Slow time"], math.ceil(slow)) end
	hud2:SetText(string.format(L["Lives %d   Wave %d"], math.max(0, lives), wave) .. (#p > 0 and ("   " .. table.concat(p, "  ")) or ""))
	if popupT and popupT > 0 then popupT = popupT - 0.016 popup:Show() else popup:Hide() end
end

--------------------------------------------------------------------------------

local function NewGame()
	local d = Diff()
	wave, lives, score, combo, nextExtra = 1, d.lives, 0, 0, d.extra
	px, fireT, inv, deadT = W / 2, 0, 0, 0
	shots, eshots, items, booms = {}, {}, {}, {}
	spread, laser, slow, shieldOn = 0, 0, 0, false
	keyL, keyR, fireHeld = false, false, false
	waveT = 0
	StartWave()
	Popup(string.format(L["Wave %d"], 1))
	Message()
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()
	if frame.SetClipsChildren then frame:SetClipsChildren(true) end
	bg = frame:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture(MEDIA .. "Background", nil, nil, "NEAREST")
	bg:SetTexCoord(0, 190 / 256, 0, 180 / 256)
	bg:SetAllPoints()
	pools = {}
	local spr = MEDIA .. "Sprites"
	pools.items = Pool("ARTWORK", 0, spr)
	pools.enemies = Pool("ARTWORK", 1, spr)
	pools.boss = Pool("ARTWORK", 2, spr)
	pools.player = Pool("ARTWORK", 3, spr)
	pools.shots = Pool("ARTWORK", 4)
	pools.eshots = Pool("ARTWORK", 5)
	pools.orbs = Pool("OVERLAY", 0, ns.CIRCLE)

	hud = ns.Text(frame, 12, ns.C.amber)
	hud:SetPoint("TOPLEFT", 8, -6)
	hud2 = ns.Text(frame, 10, ns.C.white)
	hud2:SetPoint("TOPRIGHT", -8, -8)
	popup = ns.Text(frame, 14, ns.C.cyan)
	popup:SetPoint("CENTER", frame, "TOPLEFT", W / 2, -200)
	bossBarBack = ns.Rect(frame, { 0.1, 0.1, 0.15, 0.8 }, "OVERLAY")
	bossBarBack:SetPoint("TOP", 0, -24) bossBarBack:SetSize(204, 7)
	bossBar = ns.Rect(frame, { 0.45, 0.8, 1 }, "OVERLAY", 1)
	bossBar:SetPoint("LEFT", bossBarBack, "LEFT", 2, 0) bossBar:SetHeight(3)

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 10)
	shade = ns.Rect(over, { 0, 0, 0, 0.75 }, "BACKGROUND")
	shade:SetPoint("LEFT", 0, 10) shade:SetPoint("RIGHT", 0, 10) shade:SetHeight(76)
	msg = ns.Text(over, 18, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -12)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start()
	wave, lives, score, combo = 1, Diff().lives, 0, 0
	px, fireT, inv, clock, swayT = W / 2, 0, 0, 0, 0
	shots, eshots, items, booms, enemies = {}, {}, {}, {}, {}
	spread, laser, slow, shieldOn, boss = 0, 0, 0, false, nil
	state = "title"
	Message()
	Draw()
end

function G.Stop() keyL, keyR, fireHeld = false, false, false end
function G.Pause()
	G.Stop()
	if state == "play" then state = "pause" Message() end
end
function G.Restart() NewGame() end
function G.IsOver() return state == "title" or state == "over" end

function G.Update(dt)
	dt = math.min(dt, 1 / 20)
	if state == "play" then
		Step(dt)
	elseif state == "dead" then
		clock = clock + dt
		deadT = deadT - dt
		if deadT <= 0 then state, inv, px = "play", 2, W / 2 end
	end
	Draw()
end

local ALIAS = { A = "LEFT", D = "RIGHT", W = "SPACE", UP = "SPACE", CLICK = "SPACE", ENTER = "SPACE" }

function G.KeyDown(key)
	key = ALIAS[key] or key
	if state == "title" or state == "over" then
		local n = tonumber(key)
		if n and DIFFS[n] and state == "title" then DB().diff = n Message() return true end
		if key == "SPACE" then NewGame() return true end
		return key == "LEFT" or key == "RIGHT"
	end
	if key == "P" then
		if state == "play" then state = "pause" G.Stop() Message()
		elseif state == "pause" then state = "play" Message() end
		return true
	end
	if state == "pause" then return key == "SPACE" or key == "LEFT" or key == "RIGHT" end
	if key == "LEFT" then keyL = true return true end
	if key == "RIGHT" then keyR = true return true end
	if key == "SPACE" then fireHeld = true Fire() return true end
	return false
end

function G.KeyUp(key)
	key = ALIAS[key] or key
	if key == "LEFT" then keyL = false end
	if key == "RIGHT" then keyR = false end
	if key == "SPACE" then fireHeld = false end
end

ns.RegisterGame("invaders", G)
