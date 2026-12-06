-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Rifleman: a side-scrolling run and gun. A dwarf rifleman fights through three
-- short stages (Westfall fields, a mine, a pirate ship), each with a boss.
-- Sprites: Media/Rifleman (drawn by art.py), frames in RiflemanFrames.lua.
-- The furthest stage reached is saved in FlyingGamesForeverDB.rifleman.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local W, H = 372, 300
local CX, CY = (ns.AREA_W - W) / 2, -26
local GROUND = 256
local PATH = "Interface\\AddOns\\FlyingGamesForever\\Media\\Rifleman\\"
local GRAV, PGRAV = 900, 1500        -- projectiles, player
local RUN, JUMP, AIR_JUMP = 135, -560, -500
local ROLL_TIME, ROLL_SPEED, ROLL_COOLDOWN = 0.36, 280, 0.45
local COYOTE = 0.09                  -- you can still jump this long after stepping off an edge
local INVULN = 2.5

local G = { name = "Rifleman", desc = "Run and gun through three stages and their bosses.",
	help = "Arrows: move/aim   Space: jump (twice: double jump)   Z/J: shoot   X/K: grenade   C/L/Shift: roll" }

-- weapons: delay between shots, bullet speed, damage, bullets per shot, spread, range (s)
local WEAPONS = {
	rifle = { delay = 0.24, speed = 460, dmg = 1, n = 1, spread = 0, life = 1.2 },
	hmg = { delay = 0.07, speed = 520, dmg = 1, n = 1, spread = 40, life = 1.0, ammo = 150 },
	shotgun = { delay = 0.55, speed = 480, dmg = 2, n = 5, spread = 160, life = 0.3, ammo = 20 },
}

-- enemy kinds: hitbox, hit points, speed, points, sprite prefix
local KINDS = {
	bandit = { w = 18, h = 40, hp = 1, speed = 85, score = 100, spr = "bandit" },
	pirate = { w = 18, h = 44, hp = 2, speed = 105, score = 150, spr = "pirate" },
	gunner = { w = 18, h = 44, hp = 2, speed = 60, score = 150, spr = "gunner" },
	goblin = { w = 18, h = 34, hp = 2, speed = 70, score = 200, spr = "goblin" },
	cannon = { w = 40, h = 32, hp = 6, speed = 0, score = 300, spr = "cannon" },
}

-- stages: length, platforms, crates, and events (when the camera reaches "at", the
-- enemies come in from the right (+) or left (-) edge; "lock" holds the screen until
-- they're all down)
local STAGES = {
	{
		name = "Westfall fields", len = 2600, boss = "golem",
		platforms = { { 520, 200, 128 }, { 900, 192, 160 }, { 1480, 200, 128 }, { 1960, 196, 160 } },
		crates = { { 700, "H" }, { 1250, "G" }, { 1700, "S" } },
		events = {
			{ at = 60, e = { { "bandit", 30 }, { "bandit", 90 } } },
			{ at = 300, e = { { "gunner", 20 }, { "bandit", 70 } } },
			{ at = 560, e = { { "bandit", 20 }, { "bandit", 60 }, { "bandit", -30 }, { "gunner", 110 } }, lock = true },
			{ at = 900, e = { { "gunner", 10 }, { "gunner", 70 } } },
			{ at = 1150, e = { { "bandit", 20 }, { "bandit", 50 }, { "bandit", 80 }, { "bandit", -30 } }, lock = true },
			{ at = 1500, e = { { "gunner", 20 }, { "bandit", 60 }, { "bandit", 100 } } },
			{ at = 1800, e = { { "bandit", 20 }, { "gunner", 50 }, { "bandit", -30 }, { "gunner", 110 } }, lock = true },
		},
	},
	{
		name = "The mine", len = 2800, boss = "shredder",
		platforms = { { 450, 196, 128 }, { 800, 186, 96 }, { 1120, 200, 192 }, { 1700, 190, 128 }, { 2100, 196, 128 } },
		crates = { { 600, "H" }, { 1300, "S" }, { 1900, "G" }, { 2200, "H" } },
		events = {
			{ at = 60, e = { { "bandit", 30 }, { "goblin", 100 } } },
			{ at = 320, e = { { "gunner", 20 }, { "goblin", 80 }, { "bandit", -30 } } },
			{ at = 620, e = { { "goblin", 20 }, { "goblin", 90 }, { "bandit", 50 }, { "bandit", -30 } }, lock = true },
			{ at = 950, e = { { "gunner", 10 }, { "gunner", 60 }, { "goblin", 110 } } },
			{ at = 1300, e = { { "bandit", 20 }, { "bandit", 60 }, { "goblin", 100 }, { "bandit", -30 }, { "gunner", 140 } }, lock = true },
			{ at = 1650, e = { { "goblin", 30 }, { "goblin", 80 } } },
			{ at = 2000, e = { { "bandit", 20 }, { "gunner", 60 }, { "goblin", 110 }, { "bandit", -30 }, { "bandit", -60 } }, lock = true },
		},
	},
	{
		name = "The pirate ship", len = 2800, boss = "captain",
		platforms = { { 420, 192, 160 }, { 860, 200, 96 }, { 1250, 186, 160 }, { 1760, 196, 128 }, { 2150, 190, 160 } },
		crates = { { 500, "S" }, { 1100, "H" }, { 1600, "G" }, { 2050, "H" } },
		events = {
			{ at = 60, e = { { "pirate", 30 }, { "pirate", 90 } } },
			{ at = 320, e = { { "cannon", -60 }, { "pirate", 60 } } },
			{ at = 620, e = { { "pirate", 20 }, { "pirate", 60 }, { "goblin", 100 }, { "pirate", -30 } }, lock = true },
			{ at = 950, e = { { "gunner", 10 }, { "cannon", -40 }, { "pirate", 80 } } },
			{ at = 1300, e = { { "pirate", 20 }, { "pirate", 50 }, { "pirate", 90 }, { "pirate", -30 }, { "goblin", 130 } }, lock = true },
			{ at = 1700, e = { { "cannon", -50 }, { "gunner", 40 }, { "pirate", 90 } } },
			{ at = 2050, e = { { "pirate", 20 }, { "pirate", 60 }, { "gunner", 110 }, { "pirate", -30 }, { "pirate", -60 } }, lock = true },
		},
	},
}

local BOSSES = {
	golem = { name = "Harvest golem", hp = 50, w = 60, h = 96, score = 3000 },
	shredder = { name = "Goblin shredder", hp = 70, w = 64, h = 70, score = 4000 },
	captain = { name = "Captain Redsail", hp = 75, w = 30, h = 92, score = 5000 },
}

local FR -- ns.RG_FRAMES

local frame, canvas, bgTex, groundTex, hud, bossBar, bossBarBg, bossName, msg, msg2, shade, picker, pickBtns
local pools = {}
local state, stageNo, lives, score, cam, lockAt, lockEvent, nextEvent, clock
local pl, held, bullets, eproj, enemies, effects, crates, boss, deadT, clearT, pressFire

local function Save()
	FlyingGamesForeverDB.rifleman = FlyingGamesForeverDB.rifleman or { reached = 1 }
	return FlyingGamesForeverDB.rifleman
end

--------------------------------------------------------------------------------
-- drawing
--------------------------------------------------------------------------------

local function Pool(layer, sub)
	local p = { list = {}, used = 0, layer = layer, sub = sub }
	pools[#pools + 1] = p
	return p
end

local function Get(p)
	p.used = p.used + 1
	local t = p.list[p.used]
	if not t then
		t = canvas:CreateTexture(nil, p.layer, nil, p.sub)
		p.list[p.used] = t
	end
	t:Show()
	return t
end

local function Sprite(p, name, x, y, flip, anchor, alpha)
	local f = FR[name]
	if not f then return end
	local t = Get(p)
	if t.file ~= f[1] then
		t:SetTexture(PATH .. f[1], "CLAMP", "CLAMP", "NEAREST")
		t.file = f[1]
	end
	if flip then t:SetTexCoord(f[3], f[2], f[4], f[5]) else t:SetTexCoord(f[2], f[3], f[4], f[5]) end
	t:SetSize(f[6], f[6])
	t:SetVertexColor(1, 1, 1, alpha or 1)
	t:ClearAllPoints()
	t:SetPoint(anchor or "BOTTOM", canvas, "TOPLEFT", math.floor(x - cam + 0.5), -math.floor(y + 0.5))
	return t
end

--------------------------------------------------------------------------------
-- world
--------------------------------------------------------------------------------

local function Stage() return STAGES[stageNo] end

local function Message()
	local show = state ~= "play"
	shade:SetShown(show and state ~= "pick") msg:SetShown(show and state ~= "pick") msg2:SetShown(show and state ~= "pick")
	picker:SetShown(state == "pick")
	if state == "intro" then
		msg:SetText(string.format(L["Stage %d: %s"], stageNo, L[Stage().name])) msg2:SetText(L["Space to start"])
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "clear" then msg:SetText(L["Stage clear!"]) msg2:SetText(stageNo < #STAGES and L["Space: next stage"] or "")
	elseif state == "won" then msg:SetText(L["You beat Captain Redsail!"]) msg2:SetText(L["Space to play again"])
	elseif state == "over" then msg:SetText(L["Game over"]) msg2:SetText(L["Space: try this stage again"]) end
end

local function NewPlayer(x, fromTop)
	pl = { x = x, y = fromTop and 40 or GROUND, vx = 0, vy = 0, ground = not fromTop, face = 1, aim = "fwd",
		crouch = false, fireT = 0, weapon = "rifle", ammo = 0, grenades = pl and pl.grenades or 10,
		inv = INVULN, dead = false, flashT = 0, drop = 0, anim = 0,
		airJumps = 0, spin = 0, roll = 0, rollCd = 0, coyote = 0 }
end

local function StartStage(n)
	stageNo = n
	local s = Save()
	if n > s.reached then s.reached = n end
	cam, lockAt, lockEvent, nextEvent = 0, nil, nil, 1
	bullets, eproj, enemies, effects, boss = {}, {}, {}, {}, nil
	crates = {}
	for _, c in ipairs(Stage().crates) do crates[#crates + 1] = { x = c[1], kind = c[2] } end
	lives = 3
	pl = nil
	NewPlayer(60, false)
	pl.grenades, pl.inv = 10, 0
	held = {}
	bgTex:SetTexture(PATH .. "Stage" .. n, "REPEAT", "CLAMP")
	groundTex:SetTexture(PATH .. "Ground" .. n, "REPEAT", "REPEAT")
	state = "intro"
	Message()
end

local function Boom(x, y, big)
	effects[#effects + 1] = { kind = "boom", x = x, y = y, t = 0, big = big }
end

local function Spawn(kind, x)
	local k = KINDS[kind]
	local e = { kind = kind, x = x, y = GROUND, hp = k.hp, face = -1, t = 0, cool = 1 + math.random(), anim = 0, flash = 0 }
	if kind == "gunner" then e.stopAt = cam + W - 50 - math.random(0, 80) end
	if kind == "cannon" then e.x = cam + W + x; e.stopAt = e.x end
	enemies[#enemies + 1] = e
	return e
end

local function SpawnBoss()
	local d = BOSSES[Stage().boss]
	boss = { kind = Stage().boss, x = cam + W - 70, y = GROUND, vx = 0, vy = 0, hp = d.hp, max = d.hp, face = -1,
		st = "enter", t = 1.2, flash = 0, anim = 0, ground = true }
	bossName:SetText(L[d.name])
end

--------------------------------------------------------------------------------
-- player
--------------------------------------------------------------------------------

local function PlayerBox()
	local h = (pl.crouch or pl.roll > 0 or pl.spin > 0) and 26 or 40
	return pl.x - 8, pl.y - h, pl.x + 8, pl.y
end

local function Overlap(ax0, ay0, ax1, ay1, bx0, by0, bx1, by1)
	return ax1 > bx0 and ax0 < bx1 and ay1 > by0 and ay0 < by1
end

local function HitsPlayer(x0, y0, x1, y1)
	if pl.dead or pl.inv > 0 or pl.roll > 0 then return false end
	local a, b, c, d = PlayerBox()
	return Overlap(a, b, c, d, x0, y0, x1, y1)
end

local function KillPlayer()
	if pl.dead or pl.inv > 0 or pl.roll > 0 then return end
	pl.dead, deadT = true, 1.4
	lives = lives - 1
	ns.Sound("Boom")
end

local HurtEnemy -- defined below

-- point blank: a stab instead of a shot (a bullet would come out past the enemy)
local function Melee()
	if pl.aim ~= "fwd" then return false end
	for _, e in ipairs(enemies) do
		if not e.dead then
			local d = (e.x - pl.x) * pl.face
			if d > -8 and d < 34 and math.abs(e.y - pl.y) < 30 then
				HurtEnemy(e, 3)
				pl.flashT, pl.stab = 0.12, 0.15
				return true
			end
		end
	end
	return false
end

local function Shoot()
	if Melee() then return end
	local w = WEAPONS[pl.weapon]
	local dx, dy, ox, oy
	if pl.aim == "up" then dx, dy, ox, oy = 0, -1, pl.face * 3, -64
	elseif pl.aim == "down" then dx, dy, ox, oy = 0, 1, pl.face * 1, -6
	else dx, dy, ox, oy = pl.face, 0, pl.face * 30, pl.crouch and -15 or -27 end
	for i = 1, w.n do
		local spread = (w.n > 1) and ((i - (w.n + 1) / 2) / ((w.n - 1) / 2)) * w.spread / 2 or (math.random() - 0.5) * w.spread
		local vx, vy = dx * w.speed, dy * w.speed
		if dx ~= 0 then vy = vy + spread else vx = vx + spread end
		bullets[#bullets + 1] = { x = pl.x + ox, y = pl.y + oy, vx = vx, vy = vy, dmg = w.dmg, life = w.life }
	end
	pl.flashT = 0.06
	if w.ammo then
		pl.ammo = pl.ammo - 1
		if pl.ammo <= 0 then pl.weapon = "rifle" end
	end
	ns.Sound("Shoot")
end

local function Grenade()
	if pl.grenades <= 0 or pl.dead then return end
	pl.grenades = pl.grenades - 1
	eproj[#eproj + 1] = { kind = "grenade", x = pl.x + pl.face * 10, y = pl.y - 30, vx = pl.face * 230 + pl.vx * 0.5, vy = -320, mine = true, t = 0 }
end

local function OnPlatform(x, yOld, yNew)
	for _, p in ipairs(Stage().platforms) do
		if x >= p[1] and x <= p[1] + p[3] and yOld <= p[2] and yNew >= p[2] then return p[2] end
	end
end

local function UpdatePlayer(dt)
	if pl.dead then
		deadT = deadT - dt
		if deadT <= 0 then
			if lives <= 0 then state = "over" Message() return end
			NewPlayer(math.max(cam + 50, math.min(pl.x, cam + W - 50)), true)
		end
		return
	end
	if pl.inv > 0 then pl.inv = pl.inv - dt end
	if pl.flashT > 0 then pl.flashT = pl.flashT - dt end
	if pl.drop > 0 then pl.drop = pl.drop - dt end

	if pl.rollCd > 0 then pl.rollCd = pl.rollCd - dt end
	if pl.spin > 0 then pl.spin = pl.spin - dt end
	local dir = (held.RIGHT and 1 or 0) - (held.LEFT and 1 or 0)
	pl.crouch = (held.DOWN and pl.ground and pl.roll <= 0) or false
	if pl.roll > 0 then
		-- rolling: fast and untouchable, no turning or shooting
		pl.roll = pl.roll - dt
		pl.vx = pl.face * ROLL_SPEED
		pl.anim = pl.anim + dt * 22
	else
		if dir ~= 0 then pl.face = dir end
		pl.vx = pl.crouch and dir * RUN * 0.4 or dir * RUN
	end
	if held.UP then pl.aim = "up" elseif held.DOWN and not pl.ground then pl.aim = "down" else pl.aim = "fwd" end

	-- move
	local oldY = pl.y
	pl.vy = pl.vy + PGRAV * dt
	pl.x = pl.x + pl.vx * dt
	pl.y = pl.y + pl.vy * dt
	local wasGround = pl.ground
	pl.ground = false
	if pl.y >= GROUND then pl.y, pl.vy, pl.ground = GROUND, 0, true
	elseif pl.vy > 0 and pl.drop <= 0 then
		local py = OnPlatform(pl.x, oldY, pl.y)
		if py then pl.y, pl.vy, pl.ground = py, 0, true end
	end
	pl.x = math.max(cam + 10, math.min(cam + W - 10, pl.x))
	if pl.ground then pl.airJumps, pl.coyote = 0, COYOTE
	elseif wasGround and pl.vy >= 0 then pl.coyote = COYOTE
	else pl.coyote = math.max(0, pl.coyote - dt) end
	if pl.vx ~= 0 and pl.ground and pl.roll <= 0 then pl.anim = pl.anim + dt * 11 end

	-- shooting (hold to keep firing)
	pl.fireT = pl.fireT - dt
	if (held.FIRE or pressFire) and pl.fireT <= 0 and pl.roll <= 0 then
		Shoot()
		pl.fireT = WEAPONS[pl.weapon].delay
	end
	pressFire = false

	-- crates
	for i = #crates, 1, -1 do
		local c = crates[i]
		if math.abs(c.x - pl.x) < 18 and pl.y >= GROUND - 4 then
			if c.kind == "G" then pl.grenades = pl.grenades + 10
			elseif c.kind == "H" then pl.weapon, pl.ammo = "hmg", WEAPONS.hmg.ammo
			else pl.weapon, pl.ammo = "shotgun", WEAPONS.shotgun.ammo end
			score = score + 200
			table.remove(crates, i)
		end
	end
end

--------------------------------------------------------------------------------
-- enemies
--------------------------------------------------------------------------------

local function EnemyBox(e)
	local k = KINDS[e.kind]
	return e.x - k.w / 2, e.y - k.h, e.x + k.w / 2, e.y
end

local function Lob(x, y, tx, kind, time)
	time = time or 1.1
	eproj[#eproj + 1] = { kind = kind, x = x, y = y, vx = (tx - x) / time, vy = -0.5 * GRAV * time, t = 0 }
end

local function UpdateEnemy(e, dt)
	local k = KINDS[e.kind]
	e.t = e.t + dt
	if e.dead then return e.t > 1.2 end
	if e.flash > 0 then e.flash = e.flash - dt end
	local dx = pl.x - e.x
	if e.kind ~= "cannon" then e.face = dx >= 0 and 1 or -1 end
	e.cool = e.cool - dt

	if e.kind == "bandit" or e.kind == "pirate" then
		if e.atk then
			e.atk = e.atk - dt
			if e.atk < 0.25 and e.atk > 0.05 then
				local x0 = e.face > 0 and e.x + 4 or e.x - 30
				if HitsPlayer(x0, e.y - 34, x0 + 26, e.y - 14) then KillPlayer() end
			end
			if e.atk <= 0 then e.atk, e.cool = nil, 0.6 end
		elseif math.abs(dx) > 22 or pl.dead then
			e.x = e.x + e.face * k.speed * dt
			e.anim = e.anim + dt * 9
		elseif e.cool <= 0 then
			e.atk = 0.45
		end
	elseif e.kind == "gunner" then
		if e.x > e.stopAt + 2 or e.x < cam + 20 then
			e.x = e.x + (e.x > e.stopAt and -1 or 1) * k.speed * dt
		elseif e.cool <= 0 and not pl.dead then
			e.shot = 0.25
			e.cool = 1.8 + math.random() * 0.8
			eproj[#eproj + 1] = { kind = "ebullet", x = e.x + e.face * 26, y = e.y - 27, vx = e.face * 190, vy = 0, t = 0 }
		end
		if e.shot then e.shot = e.shot - dt if e.shot <= 0 then e.shot = nil end end
	elseif e.kind == "goblin" then
		local dist = math.abs(dx)
		if dist < 120 then e.x = e.x - e.face * k.speed * dt e.anim = e.anim + dt * 9
		elseif dist > 210 then e.x = e.x + e.face * k.speed * dt e.anim = e.anim + dt * 9 end
		e.x = math.max(cam + 12, math.min(cam + W - 12, e.x))
		if e.cool <= 0 and not pl.dead and dist < 300 then
			e.shot, e.cool = 0.3, 2 + math.random()
			Lob(e.x, e.y - 40, pl.x, "bomb", 1.0)
		end
		if e.shot then e.shot = e.shot - dt if e.shot <= 0 then e.shot = nil end end
	elseif e.kind == "cannon" then
		e.face = -1
		if e.cool <= 0 and not pl.dead then
			e.cool = 3 + math.random()
			Lob(e.x - 22, e.y - 18, pl.x, "cannonball", 1.3)
			Boom(e.x - 24, e.y - 18)
		end
	end
	-- touching an enemy doesn't kill (only its attacks), except the cannon's blast
	return false
end

function HurtEnemy(e, dmg)
	e.hp = e.hp - dmg
	e.flash = 0.08
	if e.hp <= 0 and not e.dead then
		e.dead, e.t = true, 0
		score = score + KINDS[e.kind].score
		if e.kind == "cannon" or e.kind == "goblin" then Boom(e.x, e.y - 14) end
	end
end

--------------------------------------------------------------------------------
-- bosses
--------------------------------------------------------------------------------

local function BossBox()
	local d = BOSSES[boss.kind]
	return boss.x - d.w / 2, boss.y - d.h, boss.x + d.w / 2, boss.y
end

local function BossAttackBox(x0, y0, w, h)
	local a = boss.face > 0 and boss.x + x0 or boss.x - x0 - w
	return a, boss.y - y0 - h, a + w, boss.y - y0
end

local function UpdateBoss(dt)
	local b = boss
	if b.flash > 0 then b.flash = b.flash - dt end
	if b.dying then
		b.dying = b.dying - dt
		if math.random() < dt * 12 then Boom(b.x + math.random(-30, 30), b.y - math.random(10, 80), true) end
		if b.dying <= 0 then
			score = score + BOSSES[b.kind].score
			boss = nil
			if stageNo >= #STAGES then state = "won" else state = "clear" end
			if stageNo < #STAGES then local s = Save() s.reached = math.max(s.reached, stageNo + 1) end
			Message()
		end
		return
	end
	local dx = pl.x - b.x
	b.t = b.t - dt
	b.anim = b.anim + dt
	-- gravity for jumps
	if not b.ground then
		b.vy = b.vy + PGRAV * dt
		b.x = b.x + b.vx * dt
		b.y = b.y + b.vy * dt
		if b.y >= GROUND then
			b.y, b.vy, b.vx, b.ground = GROUND, 0, 0, true
			if b.kind == "golem" then
				-- shockwave: jump to dodge it
				Boom(b.x - 40, GROUND - 6) Boom(b.x + 40, GROUND - 6)
				if pl.ground and math.abs(dx) < 120 then KillPlayer() end
			end
		end
	end
	b.x = math.max(cam + 30, math.min(cam + W - 30, b.x))

	if b.st == "enter" then
		if b.t <= 0 then b.st, b.t = "walk", 1.5 end
	elseif b.kind == "golem" then
		if b.st == "walk" then
			b.face = dx >= 0 and 1 or -1
			b.x = b.x + b.face * 45 * dt
			if math.abs(dx) < 95 then b.st, b.t = "wind", 0.6
			elseif b.t <= 0 then
				b.st, b.t, b.ground, b.vy, b.vx = "leap", 2, false, -520, (dx > 0 and 1 or -1) * math.min(220, math.abs(dx))
			end
		elseif b.st == "wind" then
			if b.t <= 0 then b.st, b.t = "strike", 0.35 end
		elseif b.st == "strike" then
			local x0, y0, x1, y1 = BossAttackBox(20, 0, 64, 60)
			if HitsPlayer(x0, y0, x1, y1) then KillPlayer() end
			if b.t <= 0 then b.st, b.t = "walk", 2 + math.random() * 1.5 end
		elseif b.st == "leap" then
			if b.ground then b.st, b.t = "walk", 2.5 end
		end
	elseif b.kind == "shredder" then
		if b.st == "walk" then
			b.face = dx >= 0 and 1 or -1
			local dist = math.abs(dx)
			if dist > 170 then b.x = b.x + b.face * 50 * dt elseif dist < 120 then b.x = b.x - b.face * 50 * dt end
			if b.t <= 0 then
				b.volleys = (b.volleys or 0) + 1
				if b.volleys % 3 == 0 then b.st, b.t = "rev", 0.7 else b.st, b.t = "fire", 0.6 end
			end
		elseif b.st == "fire" then
			if b.t <= 0 then
				Lob(b.x - b.face * 30, b.y - 60, pl.x - 25, "rocket", 1.15)
				Lob(b.x - b.face * 30, b.y - 60, pl.x + 25, "rocket", 1.3)
				b.st, b.t = "walk", 2.4
			end
		elseif b.st == "rev" then
			b.x = b.x + math.sin(b.anim * 60) * 0.6   -- shaking before the dash
			if b.t <= 0 then b.st, b.dashDir = "dash", dx >= 0 and 1 or -1 b.face = b.dashDir end
		elseif b.st == "dash" then
			b.x = b.x + b.dashDir * 250 * dt
			if (b.dashDir > 0 and b.x >= cam + W - 34) or (b.dashDir < 0 and b.x <= cam + 34) then b.st, b.t = "walk", 1.8 end
		end
	elseif b.kind == "captain" then
		if b.st == "walk" then
			b.face = dx >= 0 and 1 or -1
			if b.t <= 0 then
				local r = math.random()
				if r < 0.35 then b.st, b.t = "charge", 2
				elseif r < 0.6 then
					b.st, b.ground, b.vy = "jump", false, -560
					local target = (b.x < cam + W / 2) and cam + W - 50 or cam + 50
					b.vx = (target - b.x) / 0.75
				elseif r < 0.8 then
					b.st, b.t = "bombs", 0.5
				else
					b.st, b.t, b.rain = "rain", 2.2, {}
					for i = 1, 4 do b.rain[i] = { x = pl.x + (i - 2.5) * 50 + math.random(-10, 10), t = 0.6 + i * 0.25 } end
				end
			end
		elseif b.st == "charge" then
			b.face = dx >= 0 and 1 or -1
			if math.abs(dx) < 46 then b.st, b.t = "slash", 0.35
			else b.x = b.x + b.face * 210 * dt end
			if b.t <= 0 then b.st, b.t = "walk", 1 end
		elseif b.st == "slash" then
			local x0, y0, x1, y1 = BossAttackBox(4, 30, 56, 34)
			if HitsPlayer(x0, y0, x1, y1) then KillPlayer() end
			if b.t <= 0 then b.st, b.t = "walk", 1.2 + math.random() end
		elseif b.st == "jump" then
			if b.ground then b.st, b.t = "walk", 0.8 end
		elseif b.st == "bombs" then
			if b.t <= 0 then
				for i = -1, 1 do Lob(b.x, b.y - 70, pl.x + i * 45, "bomb", 1.0 + math.abs(i) * 0.15) end
				b.st, b.t = "walk", 1.6
			end
		elseif b.st == "rain" then
			for _, r in ipairs(b.rain) do
				if r.t then
					r.t = r.t - dt
					if r.t <= 0 then
						r.t = nil
						eproj[#eproj + 1] = { kind = "cannonball", x = r.x, y = -20, vx = 0, vy = 200, t = 0 }
					end
				end
			end
			if b.t <= 0 then b.st, b.t = "walk", 1.2 end
		end
	end

	-- touching the boss's body
	local x0, y0, x1, y1 = BossBox()
	if HitsPlayer(x0 + 6, y0 + 8, x1 - 6, y1) then KillPlayer() end
end

--------------------------------------------------------------------------------
-- projectiles and effects
--------------------------------------------------------------------------------

local function Explode(x, y, radius, mine)
	Boom(x, y, radius > 35)
	ns.Sound("Boom")
	if mine then
		for _, e in ipairs(enemies) do
			if not e.dead and math.abs(e.x - x) < radius and math.abs((e.y - 20) - y) < radius + 10 then HurtEnemy(e, 5) end
		end
		if boss and not boss.dying and math.abs(boss.x - x) < radius + 30 then
			boss.hp, boss.flash = boss.hp - 5, 0.1
		end
	else
		if HitsPlayer(x - radius, y - radius, x + radius, y + radius) then KillPlayer() end
	end
end

local function UpdateProjectiles(dt)
	-- yours
	for i = #bullets, 1, -1 do
		local b = bullets[i]
		b.x, b.y, b.life = b.x + b.vx * dt, b.y + b.vy * dt, b.life - dt
		local gone = b.life <= 0 or b.x < cam - 10 or b.x > cam + W + 10 or b.y < -10 or b.y > GROUND + 2
		if not gone then
			for _, e in ipairs(enemies) do
				if not e.dead then
					local x0, y0, x1, y1 = EnemyBox(e)
					if b.x > x0 and b.x < x1 and b.y > y0 and b.y < y1 then HurtEnemy(e, b.dmg) gone = true break end
				end
			end
		end
		if not gone and boss and not boss.dying and boss.st ~= "enter" then
			local x0, y0, x1, y1 = BossBox()
			if b.x > x0 and b.x < x1 and b.y > y0 and b.y < y1 then
				boss.hp, boss.flash, gone = boss.hp - b.dmg, 0.06, true
			end
		end
		-- enemy bullets can be shot down
		if not gone then
			for j = #eproj, 1, -1 do
				local p = eproj[j]
				if (p.kind == "rocket" or p.kind == "bomb") and math.abs(p.x - b.x) < 8 and math.abs(p.y - b.y) < 8 then
					Explode(p.x, p.y, 20, true) table.remove(eproj, j) gone = true break
				end
			end
		end
		if gone then table.remove(bullets, i) end
	end
	if boss and boss.hp <= 0 and not boss.dying then boss.dying = 1.6 end

	-- thrown and fired things
	for i = #eproj, 1, -1 do
		local p = eproj[i]
		p.t = p.t + dt
		if p.kind ~= "ebullet" then p.vy = p.vy + GRAV * dt end
		p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
		local remove = false
		if p.kind == "ebullet" then
			if HitsPlayer(p.x - 4, p.y - 4, p.x + 4, p.y + 4) then KillPlayer() remove = true end
			if p.x < cam - 20 or p.x > cam + W + 20 then remove = true end
		elseif p.mine then
			-- your grenade: explodes on the ground or on an enemy
			local hit = p.y >= GROUND - 4
			for _, e in ipairs(enemies) do
				if not e.dead then
					local x0, y0, x1, y1 = EnemyBox(e)
					if p.x > x0 and p.x < x1 and p.y > y0 and p.y < y1 then hit = true end
				end
			end
			if boss and not boss.dying then
				local x0, y0, x1, y1 = BossBox()
				if p.x > x0 and p.x < x1 and p.y > y0 and p.y < y1 then hit = true end
			end
			if hit then Explode(p.x, math.min(p.y, GROUND - 8), 44, true) remove = true end
		else
			if p.y >= GROUND - 6 or HitsPlayer(p.x - 6, p.y - 6, p.x + 6, p.y + 6) then
				Explode(p.x, math.min(p.y, GROUND - 8), p.kind == "cannonball" and 30 or 26, false)
				remove = true
			end
		end
		if p.x < cam - 80 or p.x > cam + W + 80 then remove = true end
		if remove then table.remove(eproj, i) end
	end

	for i = #effects, 1, -1 do
		local f = effects[i]
		f.t = f.t + dt
		if f.t > 0.4 then table.remove(effects, i) end
	end
end

--------------------------------------------------------------------------------
-- camera and level script
--------------------------------------------------------------------------------

local function UpdateCamera()
	local s = Stage()
	local limit = s.len - W
	if lockAt then limit = lockAt end
	local target = math.min(limit, pl.x - W * 0.38)
	if target > cam then cam = target end

	local ev = s.events[nextEvent]
	if ev and cam >= ev.at then
		nextEvent = nextEvent + 1
		local group = {}
		for _, sp in ipairs(ev.e) do
			local off = sp[2]
			local x = off >= 0 and cam + W + off or cam + off
			if sp[1] == "cannon" then x = off end
			group[#group + 1] = Spawn(sp[1], x)
		end
		if ev.lock then lockAt, lockEvent = cam, group end
	end
	if lockEvent then
		local alive = false
		for _, e in ipairs(lockEvent) do if not e.dead then alive = true end end
		if not alive then lockAt, lockEvent = nil, nil end
	end
	if not boss and nextEvent > #s.events and not lockAt and cam >= s.len - W - 1 and state == "play" then
		lockAt = cam
		SpawnBoss()
	end
end

--------------------------------------------------------------------------------
-- render
--------------------------------------------------------------------------------

local function EnemyFrame(e)
	local k = KINDS[e.kind]
	if e.kind == "cannon" then return "cannon0" end
	if e.dead then return k.spr .. "_dead1" end
	if e.kind == "bandit" or e.kind == "pirate" then
		if e.atk then return k.spr .. (e.atk < 0.25 and "_attack1" or "_attack0") end
		return k.spr .. "_run" .. (math.floor(e.anim) % 4)
	elseif e.kind == "gunner" then
		return e.shot and "gunner_attack0" or "gunner_idle0"
	elseif e.kind == "goblin" then
		if e.shot then return "goblin_attack0" end
		return (math.floor(e.anim) % 2 == 0) and "goblin_run0" or "goblin_run2"
	end
end

local function PlayerFrame()
	if pl.dead then return "dwarf_dead" .. ((deadT < 0.8) and "1" or "0") end
	if pl.roll > 0 then return "dwarf_roll" .. (math.floor(pl.anim) % 4) end
	if pl.spin > 0 then return "dwarf_roll" .. (math.floor(pl.spin * 26) % 4) end
	if not pl.ground then
		if pl.aim == "up" then return "dwarf_up0" end
		if pl.aim == "down" then return "dwarf_down0" end
		return "dwarf_jump0"
	end
	if pl.crouch then return "dwarf_crouch0" end
	if pl.aim == "up" then return "dwarf_up0" end
	if pl.vx ~= 0 then return "dwarf_run" .. (math.floor(pl.anim) % 4) end
	return "dwarf_idle0"
end

local function BossFrame()
	local b = boss
	local k = b.kind
	if k == "golem" then
		if b.st == "wind" then return "golem2" end
		if b.st == "strike" then return "golem3" end
		return "golem" .. (math.floor(b.anim * 3) % 2)
	elseif k == "shredder" then
		if b.st == "dash" or b.st == "rev" then return "shredder" .. (2 + math.floor(b.anim * 12) % 2) end
		return "shredder" .. (math.floor(b.anim * 3) % 2)
	else
		if b.st == "slash" then return "captain3" end
		if b.st == "charge" then return "captain" .. (1 + math.floor(b.anim * 8) % 2) end
		return "captain0"
	end
end

local function Draw()
	for _, p in ipairs(pools) do p.used = 0 end
	local s = Stage()
	bgTex:SetTexCoord(cam * 0.35 / 512, (cam * 0.35 + W) / 512, 0, 1)
	groundTex:SetTexCoord(cam / 64, (cam + W) / 64, 0, (H - GROUND) / 64)

	for _, p in ipairs(s.platforms) do
		if p[1] + p[3] > cam and p[1] < cam + W then
			local t = Get(pools.plat)
			if not t.file then t:SetTexture(PATH .. "Platform", "REPEAT", "CLAMP") t.file = "Platform" end
			t:SetSize(p[3], 16)
			t:SetTexCoord(0, p[3] / 64, 0, 1)
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", canvas, "TOPLEFT", math.floor(p[1] - cam), -p[2])
		end
	end
	for _, c in ipairs(crates) do
		if c.x > cam - 40 and c.x < cam + W + 40 then Sprite(pools.ent, "crate" .. c.kind .. "0", c.x, GROUND + 1) end
	end
	-- boss rain warnings
	if boss and boss.st == "rain" and boss.rain then
		for _, r in ipairs(boss.rain) do
			if r.t then
				local t = Get(pools.fx)
				t:SetTexture(nil) t.file = nil
				t:SetColorTexture(1, 0.2, 0.2, 0.5 + 0.5 * math.abs(math.sin(clock * 12)))
				t:SetTexCoord(0, 1, 0, 1)
				t:SetSize(26, 3)
				t:ClearAllPoints()
				t:SetPoint("CENTER", canvas, "TOPLEFT", math.floor(r.x - cam), -(GROUND - 2))
			end
		end
	end
	for _, e in ipairs(enemies) do
		local t = Sprite(pools.ent, EnemyFrame(e), e.x, e.y + 1, e.face < 0, "BOTTOM", e.dead and math.max(0, 1 - (e.t - 0.6) / 0.6) or 1)
		if t and e.flash > 0 then t:SetVertexColor(1, 0.45, 0.45, 1) end
	end
	if boss then
		local t = Sprite(pools.boss, BossFrame(), boss.x, boss.y + 1, boss.face < 0)
		if t and (boss.flash > 0 or boss.dying) then t:SetVertexColor(1, 0.5, 0.5, 1) end
	end
	if not (pl.inv > 0 and math.floor(clock * 14) % 2 == 0) then
		Sprite(pools.ent, PlayerFrame(), pl.x, pl.y + 1, pl.face < 0)
		if pl.flashT > 0 and not pl.dead then
			local fx, fy
			if pl.aim == "up" then fx, fy = pl.x + pl.face * 3, pl.y - 66
			elseif pl.aim == "down" then fx, fy = pl.x + pl.face, pl.y + 2
			else fx, fy = pl.x + pl.face * 34, pl.y - (pl.crouch and 15 or 27) end
			Sprite(pools.fx, "flash0", fx, fy, pl.face < 0, "CENTER")
		end
	end
	for _, b in ipairs(bullets) do
		Sprite(pools.fx, "bullet0", b.x, b.y, b.vx < 0, "CENTER")
	end
	for _, p in ipairs(eproj) do
		local name = p.kind == "rocket" and ("rocket" .. (math.floor(clock * 12) % 2)) or
			p.kind == "bomb" and ("bomb" .. (math.floor(clock * 8) % 2)) or
			p.kind == "grenade" and "grenade0" or p.kind == "cannonball" and "cannonball0" or "ebullet0"
		Sprite(pools.fx, name, p.x, p.y, p.vx < 0, "CENTER")
	end
	for _, f in ipairs(effects) do
		Sprite(pools.fx, "boom" .. math.min(3, math.floor(f.t / 0.1)), f.x, f.y, false, "CENTER")
	end
	for _, p in ipairs(pools) do
		for i = p.used + 1, #p.list do p.list[i]:Hide() end
	end

	-- HUD
	local w = pl.weapon == "rifle" and L["Rifle"] or (pl.weapon == "hmg" and L["Machine gun"] or L["Shotgun"])
	local ammo = pl.weapon == "rifle" and "" or (" " .. pl.ammo)
	hud:SetText(string.format("%s %d   %s %d   %s %d   %s%s   %s %d", L["Stage"], stageNo, L["Lives"], math.max(0, lives),
		L["Score"], score, w, ammo, L["Grenades"], pl.grenades))
	local showBar = boss ~= nil
	bossBar:SetShown(showBar) bossBarBg:SetShown(showBar) bossName:SetShown(showBar)
	if showBar then bossBar:SetWidth(math.max(1, 200 * math.max(0, boss.hp) / boss.max)) end
end

--------------------------------------------------------------------------------
-- game module
--------------------------------------------------------------------------------

local function ShowPicker()
	state = "pick"
	local reached = Save().reached
	for i, b in ipairs(pickBtns) do
		local open = i <= reached
		b:SetEnabled(open)
		b.label:SetTextColor(open and 1 or 0.45, open and 0.75 or 0.45, open and 0.2 or 0.55)
	end
	Message()
end

function G.Create(area)
	FR = ns.RG_FRAMES
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	border:SetPoint("TOPLEFT", CX - 3, CY + 3)
	border:SetSize(W + 6, H + 6)
	ns.Box(border, ns.C.bg, ns.C.amber, 2)

	canvas = CreateFrame("Frame", nil, frame)
	canvas:SetPoint("TOPLEFT", CX, CY)
	canvas:SetSize(W, H)
	canvas:SetFrameLevel(border:GetFrameLevel() + 2)
	if canvas.SetClipsChildren then canvas:SetClipsChildren(true) end

	bgTex = canvas:CreateTexture(nil, "BACKGROUND", nil, 0)
	bgTex:SetPoint("TOPLEFT")
	bgTex:SetSize(W, GROUND)
	groundTex = canvas:CreateTexture(nil, "BACKGROUND", nil, 1)
	groundTex:SetPoint("TOPLEFT", 0, -GROUND)
	groundTex:SetSize(W, H - GROUND)

	pools.plat = Pool("BORDER", 0)
	pools.ent = Pool("ARTWORK", 0)
	pools.boss = Pool("ARTWORK", 1)
	pools.fx = Pool("OVERLAY", 0)

	hud = ns.Text(frame, 10, ns.C.amber)
	hud:SetPoint("TOPLEFT", CX, -8)

	bossBarBg = ns.Rect(canvas, { 0.1, 0.1, 0.15, 0.85 }, "OVERLAY", 1)
	bossBarBg:SetSize(204, 10) bossBarBg:SetPoint("TOP", 0, -8)
	bossBar = ns.Rect(canvas, { 1, 0.3, 0.3 }, "OVERLAY", 2)
	bossBar:SetHeight(6) bossBar:SetPoint("TOPLEFT", bossBarBg, "TOPLEFT", 2, -2)
	bossName = ns.Text(canvas, 10, ns.C.white)
	bossName:SetPoint("TOP", bossBarBg, "BOTTOM", 0, -2)

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(canvas:GetFrameLevel() + 10)
	shade = ns.Rect(over, { 0, 0, 0, 0.7 }, "BACKGROUND")
	shade:SetPoint("TOPLEFT", CX, CY - 110)
	shade:SetSize(W, 64)
	msg = ns.Text(over, 15, ns.C.amber)
	msg:SetPoint("TOP", shade, "TOP", 0, -12)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)

	-- stage picker
	picker = CreateFrame("Frame", nil, over)
	picker:SetAllPoints()
	local pbg = ns.Rect(picker, { 0, 0, 0, 0.75 }, "BACKGROUND")
	pbg:SetPoint("TOPLEFT", CX, CY - 60) pbg:SetSize(W, 170)
	local title = ns.Text(picker, 16, ns.C.amber)
	title:SetPoint("TOP", 0, CY - 72)
	title:SetText(L["Rifleman"])
	local sub = ns.Text(picker, 10, ns.C.dim)
	sub:SetPoint("TOP", title, "BOTTOM", 0, -6)
	sub:SetText(L["Pick a stage"])
	pickBtns = {}
	for i = 1, #STAGES do
		local b = ns.Button(picker, string.format("%d. %s", i, L[STAGES[i].name]), 220, 24, function()
			score = 0
			StartStage(i)
		end, ns.C.amber)
		b:SetPoint("TOP", 0, CY - 112 - (i - 1) * 30)
		pickBtns[i] = b
	end
	return frame
end

function G.Start()
	clock, score, lives = 0, 0, 3
	stageNo = 1
	cam = 0
	bullets, eproj, enemies, effects, crates, boss = {}, {}, {}, {}, {}, nil
	held = {}
	pl = nil
	NewPlayer(60, false)
	pl.inv = 0
	bgTex:SetTexture(PATH .. "Stage1", "REPEAT", "CLAMP")
	groundTex:SetTexture(PATH .. "Ground1", "REPEAT", "REPEAT")
	Draw()
	ShowPicker()
end

function G.Pause()
	held = {}
	if state == "play" then state = "pause" Message() end
end

function G.Stop()
	held = {}
	state = "pick"
end

function G.Update(dt)
	clock = clock + dt
	if state == "play" then
		UpdatePlayer(dt)
		if state ~= "play" then Draw() return end
		for i = #enemies, 1, -1 do
			local e = enemies[i]
			local remove = UpdateEnemy(e, dt)
			if e.x < cam - 80 and not e.dead and e.kind ~= "cannon" then remove = true end
			if remove then table.remove(enemies, i) end
		end
		if boss then UpdateBoss(dt) end
		UpdateProjectiles(dt)
		if state == "play" then UpdateCamera() end
	elseif state == "clear" or state == "won" then
		-- let the last explosions finish
		for i = #effects, 1, -1 do
			effects[i].t = effects[i].t + dt
			if effects[i].t > 0.4 then table.remove(effects, i) end
		end
	end
	Draw()
end

local KEYS = { LEFT = "LEFT", RIGHT = "RIGHT", UP = "UP", DOWN = "DOWN", A = "LEFT", D = "RIGHT", W = "UP", S = "DOWN",
	Z = "FIRE", J = "FIRE", CLICK = "FIRE", X = "GRENADE", K = "GRENADE", SPACE = "JUMP",
	C = "ROLL", L = "ROLL", LSHIFT = "ROLL", RSHIFT = "ROLL" }

function G.KeyDown(key)
	local k = KEYS[key]
	if state == "pick" then
		local n = tonumber(key)
		if n and pickBtns[n] and n <= Save().reached then score = 0 StartStage(n) return true end
		return key == "SPACE" or k ~= nil
	end
	if key == "P" then
		if state == "play" then state = "pause" held = {} Message()
		elseif state == "pause" then state = "play" Message() end
		return true
	end
	if state ~= "play" then
		if key == "SPACE" or key == "ENTER" then
			if state == "intro" or state == "pause" then state = "play" Message()
			elseif state == "clear" then StartStage(stageNo + 1)
			elseif state == "won" then ShowPicker()
			elseif state == "over" then
				local s = stageNo
				StartStage(s)
			end
		end
		return k ~= nil or key == "ENTER"
	end
	if not k then return false end
	held[k] = true
	if k == "JUMP" and not pl.dead then
		if (pl.ground or pl.coyote > 0) and held.DOWN and pl.y < GROUND then
			-- drop through a platform
			pl.drop, pl.ground, pl.vy = 0.25, false, 40
		elseif pl.ground or pl.coyote > 0 then
			pl.vy, pl.ground, pl.coyote = JUMP, false, 0
		elseif pl.airJumps < 1 then
			-- double jump, with a spin
			pl.vy, pl.airJumps, pl.spin = AIR_JUMP, 1, 0.35
		end
	elseif k == "ROLL" and not pl.dead and pl.roll <= 0 and pl.rollCd <= 0 then
		pl.roll, pl.rollCd = ROLL_TIME, ROLL_TIME + ROLL_COOLDOWN
	elseif k == "FIRE" then
		pressFire = true
	elseif k == "GRENADE" then
		Grenade()
	end
	return key ~= "CLICK"
end

function G.KeyUp(key)
	local k = KEYS[key]
	if k then held[k] = nil end
end

ns.RegisterGame("rifleman", G)
