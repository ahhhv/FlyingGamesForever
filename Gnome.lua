-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Gnomeregan: a platformer in the spirit of the classics. A gnome runs and jumps
-- through six levels (GnomeLevels.lua): stomp troggs, kick robot shells, grab the
-- gear to grow and the ray gun to shoot sparks, collect coins, reach the pole.
-- Levels 3 and 6 end with a boss. Sprites: Media/Gnome (GnomeFrames.lua).
-- The furthest level reached is saved in FlyingGamesForeverDB.gnome.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local TS = 16
local W, H = 368, 288
local CX, CY = (ns.AREA_W - W) / 2, -26
local MEDIA = "Interface\\AddOns\\FlyingGamesForever\\Media\\Gnome\\"

-- movement (pixels and seconds)
local WALK, RUN, ACC, AIR_ACC, FRICTION = 85, 140, 430, 320, 540
local GRAV, GRAV_HOLD, MAX_FALL = 1150, 600, 430
local JUMP, JUMP_RUN, STOMP = -335, -360, -240
local INV_TIME = 2
local TIME_UNITS, TIME_RATE = 300, 2

local G = { name = "Gnomeregan", desc = "Run, jump and stomp through six levels of Gnomeregan.",
	help = "Left/Right: move   Space/Up: jump (hold: higher)   Z/J: run, and shoot with the ray gun   P: pause" }

local SOLID = { ["#"] = true, ["="] = true, B = true, ["?"] = true, M = true, U = true, ["["] = true, ["]"] = true, ["{"] = true, ["}"] = true }

local ENEMY = {
	t = { kind = "trogg", w = 12, h = 14, speed = 30, score = 100 },
	r = { kind = "robot", w = 12, h = 14, speed = 28, score = 100 },
	o = { kind = "ooze", w = 12, h = 10, speed = 40, score = 150 },
	d = { kind = "drone", w = 12, h = 10, speed = 35, score = 200 },
}
local BOSS = {
	{ name = "Iron sentry", hp = 12, speed = 45, shots = 1, frame = "boss1_" },
	{ name = "Master mechanic", hp = 20, speed = 60, shots = 3, frame = "boss2_" },
}

local FR, LEVELS
local frame, canvas, bgTex, hud, msg, msg2, shade, picker, pickBtns, bossBar, bossBarBg, bossName
local pools = {}
local state, levelNo, lives, coins, score, timeLeft, cam, map, mapW, clock
local pl, held, enemies, items, sparks, effects, lifts, bumps, boss, bossDown, goalX, deadT, clearT, jumpHeld

local function Save()
	FlyingGamesForeverDB.gnome = FlyingGamesForeverDB.gnome or { reached = 1 }
	return FlyingGamesForeverDB.gnome
end

--------------------------------------------------------------------------------
-- map
--------------------------------------------------------------------------------

local function Tile(c, r)
	if r < 0 then return "." end
	if r >= 18 or c < 0 or c >= mapW then return c < 0 and "#" or "." end
	return map[r][c]
end

local function SetTile(c, r, ch) if map[r] and c >= 0 and c < mapW then map[r][c] = ch end end

local function SolidAt(px, py) return SOLID[Tile(math.floor(px / TS), math.floor(py / TS))] end

local function LoadMap(n)
	local lv = LEVELS[n]
	map, mapW = {}, #lv.map[1]
	enemies, items, sparks, effects, lifts, bumps, boss, bossDown, goalX = {}, {}, {}, {}, {}, {}, nil, false, nil
	local start = { 3 * TS, 16 * TS }
	for r = 0, 17 do
		map[r] = {}
		local row = lv.map[r + 1]
		for c = 0, mapW - 1 do
			local ch = row:sub(c + 1, c + 1)
			local x, y = c * TS + TS / 2, (r + 1) * TS
			if ch == "@" then start = { x, y } ch = "."
			elseif ENEMY[ch] then
				local d = ENEMY[ch]
				enemies[#enemies + 1] = { kind = d.kind, def = d, x = x, y = y, vx = -d.speed, vy = 0, state = "walk", t = 0, baseY = y, baseX = x, awake = false, anim = 0 }
				ch = "."
			elseif ch == "V" or ch == "H" then
				lifts[#lifts + 1] = { x = c * TS, y = r * TS, baseX = c * TS, baseY = r * TS, vert = ch == "V", w = 48, phase = c * 0.7, dx = 0, dy = 0 }
				ch = "."
			elseif ch == "K" then
				boss = { def = BOSS[n <= 3 and 1 or 2], x = x, y = y, vx = 0, vy = 0, hp = 0, face = -1, t = 2, inv = 0, awake = false, ground = true, anim = 0 }
				boss.hp = boss.def.hp
				ch = "."
			elseif ch == "F" then goalX = x
			end
			map[r][c] = ch
		end
	end
	if not boss then bossDown = true end
	bgTex:SetTexture(MEDIA .. "Back" .. lv.back, "REPEAT", "CLAMP")
	return start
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
		t:SetTexture(MEDIA .. "Sheet", "CLAMP", "CLAMP", "NEAREST")
		p.list[p.used] = t
	end
	t:Show()
	return t
end

-- x, y: where the bottom centre of the frame goes (world pixels)
local function Spr(p, name, x, y, flip, alpha, anchorTop)
	local f = FR[name]
	if not f then return end
	local t = Get(p)
	if flip then t:SetTexCoord(f[2], f[1], f[3], f[4]) else t:SetTexCoord(f[1], f[2], f[3], f[4]) end
	t:SetSize(f[5], f[6])
	t:SetVertexColor(1, 1, 1, alpha or 1)
	t:ClearAllPoints()
	if anchorTop then
		t:SetPoint("TOPLEFT", canvas, "TOPLEFT", math.floor(x - cam + 0.5), -math.floor(y + 0.5))
	else
		t:SetPoint("BOTTOM", canvas, "TOPLEFT", math.floor(x - cam + 0.5), -math.floor(y + 0.5))
	end
	return t
end

--------------------------------------------------------------------------------
-- player
--------------------------------------------------------------------------------

local function Height() return pl.size == 1 and 14 or 28 end

local function NewPlayer(start)
	local size = pl and pl.size or 1
	pl = { x = start[1], y = start[2], vx = 0, vy = 0, ground = false, face = 1, size = size, inv = 0, anim = 0, dead = false, shotT = 0 }
end

local function Message()
	local show = state ~= "play" and state ~= "pick"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	picker:SetShown(state == "pick")
	if state == "intro" then
		msg:SetText(string.format(L["Level %d: %s"], levelNo, L[LEVELS[levelNo].name])) msg2:SetText(L["Space to start"])
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "clear" then msg:SetText(L["Level clear!"]) msg2:SetText(levelNo < #LEVELS and L["Space: next level"] or "")
	elseif state == "won" then msg:SetText(L["Gnomeregan is safe!"]) msg2:SetText(L["Space to play again"])
	elseif state == "over" then msg:SetText(L["Game over"]) msg2:SetText(L["Space: try this level again"]) end
end

local function StartLevel(n, keepSize)
	levelNo = n
	local s = Save()
	if n > s.reached then s.reached = n end
	local start = LoadMap(n)
	if not keepSize and pl then pl.size = 1 end
	NewPlayer(start)
	cam = 0
	timeLeft = TIME_UNITS
	held, jumpHeld = {}, false
	state = "intro"
	Message()
end

local function Hurt()
	if pl.inv > 0 or pl.dead then return end
	if pl.size > 1 then
		pl.size, pl.inv = 1, INV_TIME
		ns.Sound("Stomp")
	else
		pl.dead, pl.vy, pl.vx = true, -320, 0
		deadT = 2
		lives = lives - 1
		ns.Sound("Boom")
	end
end

local function AddCoin(n)
	coins = coins + (n or 1)
	score = score + 200
	ns.Sound("Coin")
	if coins >= 100 then coins = coins - 100 lives = lives + 1 ns.Sound("PowerUp") end
end

local function Bump(c, r)
	local ch = Tile(c, r)
	if ch == "?" then
		SetTile(c, r, "U")
		AddCoin()
		effects[#effects + 1] = { kind = "coin", x = c * TS + TS / 2, y = r * TS, vy = -220, t = 0.45 }
	elseif ch == "M" then
		SetTile(c, r, "U")
		ns.Sound("PowerUp")
		items[#items + 1] = { kind = pl.size == 1 and "gear" or "raygun", x = c * TS + TS / 2, y = r * TS, vx = 0, vy = 0, rise = TS, ground = false }
	elseif ch == "B" then
		if pl.size > 1 then
			SetTile(c, r, ".")
			score = score + 50
			for i = 1, 4 do
				effects[#effects + 1] = { kind = "debris", x = c * TS + (i % 2) * 8 + 4, y = r * TS + (i > 2 and 8 or 0), vx = (i % 2 == 0 and 1 or -1) * 60, vy = -200 - (i > 2 and 0 or 80), t = 1 }
			end
			ns.Sound("Boom")
			return
		end
	else
		return
	end
	bumps[c * 100 + r] = 0.15
	-- enemies standing on a bumped block are knocked out
	for _, e in ipairs(enemies) do
		if not e.dead and math.abs(e.x - (c * TS + TS / 2)) < 12 and math.abs(e.y - r * TS) < 4 then
			e.dead, e.vy, e.flip = true, -200, true
			score = score + e.def.score
		end
	end
end

-- move a body through the tiles (x centre, y feet, w, h); returns hitWall, hitHead, onGround
local function MoveBody(b, w, h, dt, isPlayer)
	local hitWall, hitHead, onGround = false, false, false
	-- horizontal
	b.x = b.x + b.vx * dt
	local top, bottom = b.y - h + 1, b.y - 1
	for _, side in ipairs({ -1, 1 }) do
		local ex = b.x + side * w / 2
		if (side < 0 and b.vx <= 0) or (side > 0 and b.vx >= 0) then
			for _, yy in ipairs({ top, (top + bottom) / 2, bottom }) do
				if SolidAt(ex, yy) then
					local c = math.floor(ex / TS)
					b.x = side < 0 and (c + 1) * TS + w / 2 or c * TS - w / 2 - 0.01
					hitWall = true
					break
				end
			end
		end
	end
	-- vertical
	local oldY = b.y
	b.y = b.y + b.vy * dt
	if b.vy >= 0 then
		for _, xx in ipairs({ b.x - w / 2 + 1, b.x + w / 2 - 1 }) do
			local r = math.floor(b.y / TS)
			local ch = Tile(math.floor(xx / TS), r)
			local oneWay = ch == "-" and oldY <= r * TS + 0.5
			if SOLID[ch] or oneWay then
				b.y, b.vy, onGround = r * TS, 0, true
				break
			end
		end
		-- lifts
		for _, lf in ipairs(lifts) do
			if b.x + w / 2 > lf.x and b.x - w / 2 < lf.x + lf.w and oldY <= lf.y + 1 and b.y >= lf.y then
				b.y, b.vy, onGround = lf.y, 0, true
				if isPlayer then b.x = b.x + lf.dx b.y = b.y + math.min(0, lf.dy) b.lift = lf end
			end
		end
	else
		for _, xx in ipairs({ b.x - w / 2 + 2, b.x + w / 2 - 2 }) do
			local yy = b.y - h
			if SolidAt(xx, yy) then
				local r = math.floor(yy / TS)
				b.y, b.vy, hitHead = (r + 1) * TS + h, 0, true
				if isPlayer then
					-- the block nearest the head's centre gets bumped
					local c = math.floor(b.x / TS)
					if not SOLID[Tile(c, r)] then c = math.floor(xx / TS) end
					Bump(c, r)
				end
				break
			end
		end
	end
	return hitWall, hitHead, onGround
end

local function UpdatePlayer(dt)
	if pl.dead then
		pl.vy = pl.vy + GRAV * dt
		pl.y = pl.y + pl.vy * dt
		deadT = deadT - dt
		if deadT <= 0 then
			if lives <= 0 then state = "over" Message()
			else
				-- start the level again straight away, keeping the keys you're holding
				local keep, keepJump = held, jumpHeld
				pl.size = 1
				StartLevel(levelNo, false)
				held, jumpHeld = keep, keepJump
				state = "play"
				Message()
			end
		end
		return
	end
	if pl.inv > 0 then pl.inv = pl.inv - dt end
	if pl.shotT > 0 then pl.shotT = pl.shotT - dt end

	local dir = (held.RIGHT and 1 or 0) - (held.LEFT and 1 or 0)
	local max = held.RUN and RUN or WALK
	local acc = pl.ground and ACC or AIR_ACC
	if dir ~= 0 then
		pl.face = dir
		if pl.vx * dir < max then pl.vx = math.min(max, pl.vx * dir + acc * dt) * dir end
		if pl.vx * dir > max and pl.ground then pl.vx = pl.vx - dir * FRICTION * dt end
	elseif pl.ground then
		if pl.vx > 0 then pl.vx = math.max(0, pl.vx - FRICTION * dt) elseif pl.vx < 0 then pl.vx = math.min(0, pl.vx + FRICTION * dt) end
	end
	local g = (jumpHeld and pl.vy < 0) and GRAV_HOLD or GRAV
	pl.vy = math.min(MAX_FALL, pl.vy + g * dt)
	pl.lift = nil
	local _, _, onGround = MoveBody(pl, 12, Height(), dt, true)
	pl.ground = onGround
	pl.x = math.max(cam + 6, math.min(mapW * TS - 6, pl.x))
	if pl.ground and pl.vx ~= 0 then pl.anim = pl.anim + math.abs(pl.vx) * dt * 0.12 end

	-- hazards
	local c, r = math.floor(pl.x / TS), math.floor((pl.y - 2) / TS)
	if Tile(c, r) == "~" or pl.y > H + 20 then pl.size = 1 Hurt() if not pl.dead then pl.dead, deadT, pl.vy = true, 2, -320 lives = lives - 1 end return end
	if Tile(c, r) == "^" and (pl.y - 2) % TS > 6 then Hurt() end

	-- coins in the map
	for _, yy in ipairs({ pl.y - 4, pl.y - Height() + 4 }) do
		local cc, rr = math.floor(pl.x / TS), math.floor(yy / TS)
		if Tile(cc, rr) == "C" then SetTile(cc, rr, ".") AddCoin() end
	end

	-- shooting sparks with the ray gun
	if pl.size == 3 and held.FIREPRESS and #sparks < 2 then
		sparks[#sparks + 1] = { x = pl.x + pl.face * 8, y = pl.y - 18, vx = pl.face * 190, vy = 60, t = 3 }
		pl.shotT = 0.15
		ns.Sound("Shoot")
	end
	held.FIREPRESS = nil

	-- the goal pole
	if goalX and bossDown and math.abs(pl.x - goalX) < 8 then
		local h = math.max(0, math.floor((16 * TS - pl.y) / TS))
		score = score + 500 + h * 200 + math.floor(timeLeft) * 10
		ns.Sound("Win")
		if levelNo >= #LEVELS then state = "won" else state = "clear" Save().reached = math.max(Save().reached, levelNo + 1) end
		Message()
	end
end

--------------------------------------------------------------------------------
-- enemies, items, sparks, boss
--------------------------------------------------------------------------------

local function Overlap(ax, ay, aw, ah, bx, by, bw, bh)
	return math.abs(ax - bx) < (aw + bw) / 2 and ay - ah < by and by - bh < ay
end

local function Kill(e, flip)
	e.dead, e.t = true, 0
	if flip then e.vy, e.flip = -180, true end
	score = score + e.def.score
end

local function UpdateEnemies(dt)
	for i = #enemies, 1, -1 do
		local e = enemies[i]
		local d = e.def
		if not e.awake and e.x < cam + W + 32 then e.awake = true end
		if e.dead then
			e.t = e.t + dt
			if e.flip then e.vy = e.vy + GRAV * dt e.y = e.y + e.vy * dt end
			if e.t > (e.flip and 2 or 0.5) then table.remove(enemies, i) end
		elseif e.awake then
			e.anim = e.anim + dt * 6
			if e.kind == "drone" then
				e.t = e.t + dt
				e.x = e.baseX - math.sin(e.t * 0.8) * 48
				e.vx = -math.cos(e.t * 0.8)
				e.y = e.baseY - 18 + math.sin(e.t * 2.4) * 14
			else
				if e.kind == "ooze" then
					e.t = e.t + dt
					if e.ground and e.t > 1.2 then
						e.t, e.vy = 0, -270
						e.vx = (pl.x < e.x and -1 or 1) * d.speed
					elseif e.ground then e.vx = 0 end
				end
				if e.state == "shell" then
					-- a shell sits still until kicked, then slides fast
				end
				e.vy = math.min(MAX_FALL, e.vy + GRAV * dt)
				local hitWall, _, onGround = MoveBody(e, d.w, d.h, dt, false)
				e.ground = onGround
				if hitWall and e.kind ~= "ooze" then e.vx = -e.vx end
				if e.y > H + 40 then table.remove(enemies, i) e = nil end
			end
			if e then
				-- moving shells knock out other enemies
				if e.state == "slide" then
					e.grace = (e.grace or 0) - dt
					for _, o in ipairs(enemies) do
						if o ~= e and not o.dead and Overlap(e.x, e.y, d.w, d.h, o.x, o.y, o.def.w, o.def.h) then Kill(o, true) end
					end
					if boss and boss.awake and not boss.dead and Overlap(e.x, e.y, d.w, d.h, boss.x, boss.y, 40, 44) then
						boss.hp, boss.inv = boss.hp - 2, 0.6 Kill(e, true)
					end
				end
				-- the player
				if not pl.dead and Overlap(pl.x, pl.y, 12, Height(), e.x, e.y, d.w, d.h) then
					local stomp = pl.vy > 0 and pl.y - e.y < 8
					if e.state == "shell" then
						-- kick it away
						e.state, e.vx, e.grace = "slide", (pl.x < e.x and 1 or -1) * 210, 0.25
						pl.vy = stomp and STOMP or pl.vy
						ns.Sound("Stomp")
					elseif stomp then
						pl.vy = jumpHeld and STOMP * 1.4 or STOMP
						ns.Sound("Stomp")
						if e.kind == "robot" and e.state ~= "slide" then
							e.state, e.vx = "shell", 0
							score = score + 100
						elseif e.kind == "robot" then
							e.state, e.vx = "shell", 0
						else
							Kill(e)
						end
					elseif e.state ~= "slide" or e.grace <= 0 then
						Hurt()
					end
				end
			end
		end
	end
end

local function UpdateItems(dt)
	for i = #items, 1, -1 do
		local it = items[i]
		if it.rise > 0 then
			-- rising out of the block
			local s = 40 * dt
			it.rise, it.y = it.rise - s, it.y - s
			if it.rise <= 0 then it.vx = it.kind == "gear" and 55 or 0 end
		else
			it.vy = math.min(MAX_FALL, it.vy + GRAV * dt)
			local hitWall = MoveBody(it, 12, 14, dt, false)
			if hitWall then it.vx = -it.vx end
			if it.y > H + 40 then table.remove(items, i) it = nil end
		end
		if it and Overlap(pl.x, pl.y, 12, Height(), it.x, it.y, 12, 14) and not pl.dead then
			if it.kind == "gear" then pl.size = math.max(pl.size, 2) else pl.size = 3 end
			score = score + 1000
			ns.Sound("PowerUp")
			table.remove(items, i)
		end
	end
	for i = #sparks, 1, -1 do
		local s = sparks[i]
		s.t = s.t - dt
		s.vy = math.min(MAX_FALL, s.vy + GRAV * dt)
		local hitWall, _, onGround = MoveBody(s, 6, 6, dt, false)
		if onGround then s.vy = -200 end
		local gone = hitWall or s.t <= 0 or s.x < cam - 16 or s.x > cam + W + 16 or s.y > H
		for _, e in ipairs(enemies) do
			if not gone and not e.dead and Overlap(s.x, s.y, 6, 6, e.x, e.y, e.def.w, e.def.h) then Kill(e, true) gone = true end
		end
		if not gone and boss and boss.awake and not boss.dead and boss.inv <= 0 and Overlap(s.x, s.y, 6, 6, boss.x, boss.y, 40, 44) then
			boss.hp, boss.inv, gone = boss.hp - 1, 0.25, true
		end
		if gone then table.remove(sparks, i) end
	end
	for i = #effects, 1, -1 do
		local f = effects[i]
		f.t = f.t - dt
		if f.vy then f.vy = f.vy + GRAV * dt f.y = f.y + f.vy * dt end
		if f.vx then f.x = f.x + f.vx * dt end
		if f.t <= 0 then table.remove(effects, i) end
	end
	for k, v in pairs(bumps) do
		v = v - dt
		bumps[k] = v > 0 and v or nil
	end
	for _, lf in ipairs(lifts) do
		local ox, oy = lf.x, lf.y
		if lf.vert then lf.y = lf.baseY + math.sin(clock * 1.1 + lf.phase) * 40
		else lf.x = lf.baseX + math.sin(clock * 0.9 + lf.phase) * 56 end
		lf.dx, lf.dy = lf.x - ox, lf.y - oy
	end
end

local function UpdateBoss(dt)
	local b = boss
	if not b or bossDown then return end
	if not b.awake then
		if b.x - pl.x < 200 then b.awake = true end
		return
	end
	if b.inv > 0 then b.inv = b.inv - dt end
	if b.dead then
		b.t = b.t - dt
		b.y = b.y + 60 * dt
		if math.random() < dt * 10 then effects[#effects + 1] = { kind = "spark", x = b.x + math.random(-20, 20), y = b.y - math.random(0, 40), t = 0.3 } end
		if b.t <= 0 then bossDown = true score = score + 5000 ns.Sound("Win") end
		return
	end
	if b.hp <= 0 then b.dead, b.t = true, 1.6 return end
	b.anim = b.anim + dt
	b.face = pl.x < b.x and -1 or 1
	b.t = b.t - dt
	if b.ground then
		b.vx = b.face * b.def.speed * (math.sin(clock * 0.7) > -0.3 and 1 or -1)
		if b.t <= 0 then
			b.t = 1.6 + math.random()
			if math.random() < 0.45 then
				b.vy = -380
			else
				for k = 1, b.def.shots do
					effects[#effects + 1] = { kind = "bolt", x = b.x + b.face * 22, y = b.y - 30, vx = b.face * (120 + k * 30), vy = -160 - k * 40, t = 3, hurts = true }
				end
				ns.Sound("Shoot")
			end
		end
	end
	b.vy = math.min(MAX_FALL, b.vy + GRAV * dt)
	local hitWall, _, onGround = MoveBody(b, 36, 44, dt, false)
	b.ground = onGround
	-- stomping the boss
	if not pl.dead and Overlap(pl.x, pl.y, 12, Height(), b.x, b.y, 36, 44) then
		if pl.vy > 0 and pl.y - (b.y - 44) < 12 then
			-- landing on top always bounces you off; it only hurts the boss when it isn't flashing
			pl.vy = STOMP * 1.3
			if b.inv <= 0 then b.hp, b.inv = b.hp - 4, 1.2 end
			ns.Sound("Stomp")
		elseif b.inv <= 0.9 then
			Hurt()
		end
	end
end

local function UpdateBolts()
	for _, f in ipairs(effects) do
		if f.hurts and not pl.dead and Overlap(pl.x, pl.y, 12, Height(), f.x, f.y + 4, 8, 8) then Hurt() end
	end
end

--------------------------------------------------------------------------------
-- render
--------------------------------------------------------------------------------

local TILEFR = { ["="] = "girder0", B = "brick0", U = "used0", ["["] = "pipeTL0", ["]"] = "pipeTR0", ["{"] = "pipeL0", ["}"] = "pipeR0", ["-"] = "platform0" }

local function Draw()
	for _, p in ipairs(pools) do p.used = 0 end
	bgTex:SetTexCoord(cam * 0.3 / 512, (cam * 0.3 + W) / 512, 0, 1)
	local c0 = math.floor(cam / TS)
	local anim2 = math.floor(clock * 3) % 2
	for c = c0, c0 + 24 do
		for r = 0, 17 do
			local ch = Tile(c, r)
			if ch ~= "." and c >= 0 and c < mapW then
				local name
				if ch == "#" then name = SOLID[Tile(c, r - 1)] and "fill0" or "ground0"
				elseif ch == "?" or ch == "M" then name = "qblock" .. anim2
				elseif ch == "^" then name = "spikes" .. anim2
				elseif ch == "~" then name = "sludge" .. anim2
				elseif ch == "C" then name = "coin" .. (math.floor(clock * 8) % 4)
				elseif ch == "F" then name = bossDown and "lever0" or nil
				else name = TILEFR[ch] end
				if name then
					local off = bumps[c * 100 + r] and -4 or 0
					Spr(pools.tiles, name, c * TS, r * TS + off, false, 1, true)
				end
			end
		end
	end
	-- the goal pole
	if goalX and bossDown and goalX > cam - 16 and goalX < cam + W + 16 then
		for k = 1, 8 do Spr(pools.tiles, "pole0", goalX - TS / 2, (15 - k) * TS, false, 1, true) end
		Spr(pools.tiles, "poletop0", goalX - TS / 2, 6 * TS, false, 1, true)
		Spr(pools.tiles, "flag0", goalX + 1, 7 * TS, false, 1, true)
	end
	for _, lf in ipairs(lifts) do
		for k = 0, 2 do Spr(pools.tiles, "platform0", lf.x + k * TS, lf.y, false, 1, true) end
	end
	for _, it in ipairs(items) do Spr(pools.ents, it.kind, it.x, it.y + 1) end
	for _, e in ipairs(enemies) do
		if e.x > cam - 32 and e.x < cam + W + 32 then
			local name
			if e.kind == "robot" and (e.state == "shell" or e.state == "slide") then name = "robot_shell"
			elseif e.dead and not e.flip then name = (e.kind == "trogg" and "trogg_flat") or (e.kind == "ooze" and "ooze_flat") or e.kind .. "_1"
			else name = e.kind .. "_" .. (math.floor(e.anim) % 2 + 1) end
			local t = Spr(pools.ents, name, e.x, e.y + 1, (e.vx or 0) > 0)
			if t and e.flip then t:SetTexCoord(FR[name][1], FR[name][2], FR[name][4], FR[name][3]) end
		end
	end
	if boss and not bossDown and boss.awake then
		local name = boss.def.frame .. ((boss.inv > 0 and math.floor(clock * 16) % 2 == 0) and "2" or tostring(math.floor(boss.anim * 4) % 2))
		Spr(pools.ents, name, boss.x, boss.y + 1, boss.face > 0)
	end
	for _, s in ipairs(sparks) do Spr(pools.fx, "spark" .. (math.floor(clock * 12) % 2), s.x, s.y + 8) end
	for _, f in ipairs(effects) do
		if f.kind == "coin" then Spr(pools.fx, "coin" .. (math.floor(clock * 16) % 4), f.x, f.y)
		elseif f.kind == "debris" then Spr(pools.fx, "debris", f.x, f.y + 8)
		elseif f.kind == "spark" then Spr(pools.fx, "spark1", f.x, f.y + 8)
		elseif f.kind == "bolt" then
			local t = Spr(pools.fx, "spark1", f.x, f.y + 8)
			if t then t:SetVertexColor(1, 0.4, 0.3, 1) end
		end
	end
	-- the gnome
	if not (pl.inv > 0 and math.floor(clock * 14) % 2 == 0) then
		local name
		if pl.dead then name = "small_dead"
		else
			local pre = (pl.size == 3 and "ray_" or "") .. (pl.size == 1 and "small_" or "big_")
			if not pl.ground then name = pre .. "jump"
			elseif pl.vx ~= 0 then name = pre .. "run" .. (math.floor(pl.anim) % 3 + 1)
			else name = pre .. "idle" end
		end
		Spr(pools.ents, name, pl.x, pl.y + 1, pl.face < 0)
	end
	for _, p in ipairs(pools) do
		for i = p.used + 1, #p.list do p.list[i]:Hide() end
	end
	hud:SetText(string.format("%s %d   %s %d   %s %d   %s %d   %s %d", L["Level"], levelNo, L["Lives"], math.max(0, lives),
		L["Coins"], coins, L["Score"], score, L["Time"], math.max(0, math.ceil(timeLeft))))
	local showBar = boss and boss.awake and not bossDown
	bossBar:SetShown(showBar) bossBarBg:SetShown(showBar) bossName:SetShown(showBar)
	if showBar then
		bossBar:SetWidth(math.max(1, 160 * math.max(0, boss.hp) / boss.def.hp))
		bossName:SetText(L[boss.def.name])
	end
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
	FR, LEVELS = ns.GN_FRAMES, ns.GN_LEVELS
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

	bgTex = canvas:CreateTexture(nil, "BACKGROUND", nil, 0)
	bgTex:SetAllPoints()

	pools.tiles = Pool("BORDER", 0)
	pools.ents = Pool("ARTWORK", 0)
	pools.fx = Pool("OVERLAY", 0)

	hud = ns.Text(frame, 10, ns.C.amber)
	hud:SetPoint("TOPLEFT", CX, -8)

	bossBarBg = ns.Rect(canvas, { 0.1, 0.1, 0.15, 0.85 }, "OVERLAY", 1)
	bossBarBg:SetSize(164, 10) bossBarBg:SetPoint("TOP", 0, -6)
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
	msg = ns.Text(over, 15, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -12)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)

	picker = CreateFrame("Frame", nil, over)
	picker:SetAllPoints()
	local pbg = ns.Rect(picker, { 0, 0, 0, 0.75 }, "BACKGROUND")
	pbg:SetPoint("TOPLEFT", CX, CY - 30) pbg:SetSize(W, 240)
	local title = ns.Text(picker, 16, ns.C.pink)
	title:SetPoint("TOP", 0, CY - 42)
	title:SetText(L["Gnomeregan"])
	local sub = ns.Text(picker, 10, ns.C.dim)
	sub:SetPoint("TOP", title, "BOTTOM", 0, -6)
	sub:SetText(L["Pick a level"])
	pickBtns = {}
	for i = 1, #LEVELS do
		local b = ns.Button(picker, string.format("%d. %s", i, L[LEVELS[i].name]), 220, 24, function()
			lives, coins, score = 3, 0, 0
			pl = nil
			StartLevel(i)
		end, ns.C.pink)
		b:SetPoint("TOP", 0, CY - 80 - (i - 1) * 28)
		pickBtns[i] = b
	end
	return frame
end

function G.Start()
	clock, lives, coins, score = 0, 3, 0, 0
	pl = nil
	levelNo = 1
	local start = LoadMap(1)
	NewPlayer(start)
	cam, timeLeft = 0, TIME_UNITS
	held = {}
	Draw()
	ShowPicker()
end

function G.Pause()
	held, jumpHeld = {}, false
	if state == "play" then state = "pause" Message() end
end

function G.Stop()
	held, jumpHeld = {}, false
	state = "pick"
end

function G.Update(dt)
	clock = clock + dt
	if state == "play" then
		if not pl.dead then
			timeLeft = timeLeft - dt * TIME_RATE
			if timeLeft <= 0 then pl.size = 1 Hurt() end
		end
		UpdatePlayer(dt)
		if state == "play" then
			UpdateEnemies(dt)
			UpdateItems(dt)
			UpdateBoss(dt)
			UpdateBolts()
			-- the camera only moves forward
			local target = math.min(mapW * TS - W, pl.x - W * 0.4)
			if boss and not bossDown and boss.awake then target = math.min(target, mapW * TS - W) end
			if target > cam then cam = target end
		end
	end
	Draw()
end

local KEYS = { LEFT = "LEFT", RIGHT = "RIGHT", A = "LEFT", D = "RIGHT", SPACE = "JUMP", UP = "JUMP", W = "JUMP",
	Z = "RUN", J = "RUN", LSHIFT = "RUN", RSHIFT = "RUN", CLICK = "RUN" }

function G.KeyDown(key)
	local k = KEYS[key]
	if state == "pick" then
		local n = tonumber(key)
		if n and pickBtns[n] and n <= Save().reached then lives, coins, score = 3, 0, 0 pl = nil StartLevel(n) return true end
		return k ~= nil
	end
	if key == "P" then
		if state == "play" then G.Pause()
		elseif state == "pause" then state = "play" Message() end
		return true
	end
	if state ~= "play" then
		if key == "SPACE" or key == "ENTER" then
			if state == "intro" or state == "pause" then state = "play" Message()
			elseif state == "clear" then StartLevel(levelNo + 1, true) state = "intro" Message()
			elseif state == "won" then ShowPicker()
			elseif state == "over" then lives, coins = 3, 0 pl = nil StartLevel(levelNo) end
		end
		return k ~= nil or key == "ENTER"
	end
	if not k then return false end
	held[k] = true
	if k == "JUMP" then
		jumpHeld = true
		if pl.ground and not pl.dead then
			pl.vy = math.abs(pl.vx) > 100 and JUMP_RUN or JUMP
			pl.ground = false
			ns.Sound("Jump")
		end
	elseif k == "RUN" then
		held.FIREPRESS = true
	end
	return key ~= "CLICK"
end

function G.KeyUp(key)
	local k = KEYS[key]
	if k then held[k] = nil end
	if k == "JUMP" then jumpHeld = false end
end

ns.RegisterGame("gnome", G)
