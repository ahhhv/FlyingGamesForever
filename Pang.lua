-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Balloons: shoot the bouncing balloons with a harpoon; they split into smaller
-- ones until they vanish. 15 levels across Azeroth, with platforms and power-ups
-- (double harpoon, sticky harpoon, gun, shield, clock, dynamite).
-- The hero is a dwarf (Media/Pang/Dwarf.tga). Three difficulties: on Easy you
-- have 5 lives and carry on where you were when you're hit; on Normal and Hard
-- the level starts again. The furthest level reached on each difficulty is
-- saved in FlyingGamesForeverDB.pang.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local W, H = 372, 300
local CX, CY = (ns.AREA_W - W) / 2, -24
local FLOOR = 272
local GRAV = 460
local RADIUS = { 26, 17, 10, 6 }
local BOUNCE = { 190, 140, 100, 64 }      -- height a balloon of each size bounces to
local POINTS = { 50, 100, 150, 200 }
local BALLOON_VX = 62
local PLAYER_SPEED = 115
local ROPE_SPEED = 340
local DROP_CHANCE = 0.14
local MEDIA = "Interface\\AddOns\\FlyingGamesForever\\Media\\Pang\\"

-- difficulties: lives, carry on after a hit (instead of restarting the level),
-- balloon speed, extra seconds / time factor, points per extra life, continues
local DIFFS = {
	{ name = "Easy", lives = 5, carry = true, speed = 0.85, addTime = 30, timeMul = 1, extra = 20000, continues = math.huge },
	{ name = "Normal", lives = 3, carry = false, speed = 1, addTime = 0, timeMul = 1, extra = 50000, continues = 3 },
	{ name = "Hard", lives = 2, carry = false, speed = 1.2, addTime = 0, timeMul = 0.8, extra = nil, continues = 0 },
}

-- the dwarf's frames in Dwarf.tga: left, right, top, bottom, size
local DWARF = {
	dwarf_idle0 = { 0.000000, 0.250000, 0.000000, 0.500000, 64 },
	dwarf_run0 = { 0.250000, 0.500000, 0.000000, 0.500000, 64 },
	dwarf_run1 = { 0.500000, 0.750000, 0.000000, 0.500000, 64 },
	dwarf_run2 = { 0.750000, 1.000000, 0.000000, 0.500000, 64 },
	dwarf_run3 = { 0.000000, 0.250000, 0.500000, 1.000000, 64 },
	dwarf_up0 = { 0.250000, 0.500000, 0.500000, 1.000000, 64 },
	dwarf_dead0 = { 0.500000, 0.750000, 0.500000, 1.000000, 64 },
	dwarf_dead1 = { 0.750000, 1.000000, 0.500000, 1.000000, 64 },
}

local G = { name = "Balloons", desc = "Pop the bouncing balloons with your harpoon.",
	help = "Left/Right: move   Space/Up: shoot   P: pause   1/2/3: difficulty (title)" }

local COLORS = { { 1, 0.3, 0.3 }, { 0.3, 0.55, 1 }, { 0.3, 0.85, 0.35 }, { 1, 0.8, 0.2 }, { 0.8, 0.4, 1 } }

-- levels: background, balloon colour, seconds, balloons { size, x, direction }, platforms { x, y, w, h }
local LEVELS = {
	{ bg = 1, color = 1, time = 60, balloons = { { 1, 110, 1 } } },
	{ bg = 1, color = 2, time = 70, balloons = { { 1, 80, 1 }, { 1, 290, -1 } } },
	{ bg = 2, color = 3, time = 70, balloons = { { 1, 186, 1 } }, platforms = { { 70, 150, 64, 16 }, { 238, 150, 64, 16 } } },
	{ bg = 2, color = 4, time = 80, balloons = { { 1, 60, 1 }, { 2, 220, -1 }, { 2, 300, 1 } } },
	{ bg = 3, color = 5, time = 80, balloons = { { 1, 90, 1 }, { 1, 280, -1 } }, platforms = { { 150, 130, 72, 16 } } },
	{ bg = 3, color = 1, time = 80, balloons = { { 2, 40, 1 }, { 2, 120, 1 }, { 2, 250, -1 }, { 2, 330, -1 } } },
	{ bg = 4, color = 2, time = 90, balloons = { { 1, 186, 1 }, { 3, 40, 1 }, { 3, 330, -1 } }, platforms = { { 40, 170, 96, 16 }, { 236, 170, 96, 16 } } },
	{ bg = 4, color = 3, time = 90, balloons = { { 1, 60, 1 }, { 1, 186, -1 }, { 1, 310, 1 } } },
	{ bg = 5, color = 4, time = 90, balloons = { { 1, 100, 1 }, { 1, 270, -1 } }, platforms = { { 20, 120, 64, 16 }, { 154, 160, 64, 16 }, { 288, 120, 64, 16 } } },
	{ bg = 5, color = 5, time = 100, balloons = { { 1, 70, 1 }, { 2, 186, 1 }, { 1, 300, -1 }, { 3, 150, -1 } } },
	{ bg = 1, color = 1, time = 100, balloons = { { 1, 60, 1 }, { 1, 160, -1 }, { 1, 300, -1 } }, platforms = { { 120, 140, 128, 16 } } },
	{ bg = 2, color = 2, time = 100, balloons = { { 2, 30, 1 }, { 2, 100, 1 }, { 2, 170, 1 }, { 2, 240, -1 }, { 2, 310, -1 } } },
	{ bg = 3, color = 3, time = 110, balloons = { { 1, 80, 1 }, { 1, 186, -1 }, { 1, 290, 1 } }, platforms = { { 30, 150, 80, 16 }, { 262, 150, 80, 16 } } },
	{ bg = 4, color = 4, time = 110, balloons = { { 1, 50, 1 }, { 1, 140, 1 }, { 1, 230, -1 }, { 1, 320, -1 } } },
	{ bg = 5, color = 5, time = 120, balloons = { { 1, 60, 1 }, { 1, 186, 1 }, { 1, 310, -1 }, { 2, 120, -1 }, { 2, 250, 1 } }, platforms = { { 100, 110, 64, 16 }, { 208, 110, 64, 16 } } },
}

-- power-ups: name, colour
local ITEMS = {
	double = { name = "Double harpoon", color = { 0.3, 0.9, 1 } },
	sticky = { name = "Sticky harpoon", color = { 0.8, 0.4, 1 } },
	gun = { name = "Gun", color = { 0.75, 0.75, 0.8 } },
	shield = { name = "Shield", color = { 0.3, 0.55, 1 } },
	clock = { name = "Clock", color = { 1, 1, 1 } },
	dynamite = { name = "Dynamite", color = { 1, 0.3, 0.25 } },
}
local ITEM_KINDS = { "double", "sticky", "gun", "shield", "clock", "dynamite" }

local frame, canvas, bgTex, floorTex, hud, msg, msg2, shade, popup, popupT
local pools = {}
local state, levelNo, lives, score, timeLeft, balloons, ropes, bullets, items, platforms, effects
local px, face, moving, anim, shootT, weapon, shield, freezeT, deadT, inv, keyL, keyR, clock, fireHeld
local diff, continuesLeft, nextExtra

local function Save()
	local db = FlyingGamesForeverDB.pang or { reached = 1 }
	FlyingGamesForeverDB.pang = db
	-- progress per difficulty (older versions kept one number: it becomes Normal's)
	db.reachedBy = db.reachedBy or { 1, db.reached or 1, 1 }
	db.diff = db.diff or 2
	return db
end

local function Reached() return Save().reachedBy[Save().diff] or 1 end
local function Diff() return DIFFS[Save().diff] end
-- balloons move faster on harder difficulties: same bounce heights, quicker
local function Grav() return GRAV * Diff().speed ^ 2 end

local function Level() return LEVELS[levelNo] end

--------------------------------------------------------------------------------
-- drawing helpers
--------------------------------------------------------------------------------

local function Pool(layer, sub)
	local p = { list = {}, used = 0, layer = layer, sub = sub }
	pools[#pools + 1] = p
	return p
end

local function Get(p)
	p.used = p.used + 1
	local t = p.list[p.used]
	if not t then t = canvas:CreateTexture(nil, p.layer, nil, p.sub) p.list[p.used] = t end
	t:Show()
	return t
end

local function Solid(p, x, y, w, h, c, a)
	local t = Get(p)
	t:SetTexture(nil) t.file = nil
	t:SetColorTexture(c[1], c[2], c[3], a or 1)
	t:SetVertexColor(1, 1, 1, 1)
	t:SetTexCoord(0, 1, 0, 1)
	t:SetSize(math.max(1, w), math.max(1, h))
	t:ClearAllPoints()
	t:SetPoint("TOPLEFT", canvas, "TOPLEFT", math.floor(x + 0.5), -math.floor(y + 0.5))
	return t
end

local function Ball(p, x, y, r, c, a)
	local t = Get(p)
	if t.file ~= "circle" then t:SetTexture(ns.CIRCLE) t.file = "circle" end
	t:SetTexCoord(0, 1, 0, 1)
	t:SetVertexColor(c[1], c[2], c[3], a or 1)
	t:SetSize(r * 2, r * 2)
	t:ClearAllPoints()
	t:SetPoint("CENTER", canvas, "TOPLEFT", math.floor(x + 0.5), -math.floor(y + 0.5))
	return t
end

local function Sprite(p, name, x, y, flip, alpha)
	local f = DWARF[name]
	local t = Get(p)
	if t.file ~= "dwarf" then t:SetTexture(MEDIA .. "Dwarf", "CLAMP", "CLAMP", "NEAREST") t.file = "dwarf" end
	if flip then t:SetTexCoord(f[2], f[1], f[3], f[4]) else t:SetTexCoord(f[1], f[2], f[3], f[4]) end
	t:SetVertexColor(1, 1, 1, alpha or 1)
	t:SetSize(f[5], f[5])
	t:ClearAllPoints()
	t:SetPoint("BOTTOM", canvas, "TOPLEFT", math.floor(x + 0.5), -math.floor(y + 0.5))
end

--------------------------------------------------------------------------------
-- game
--------------------------------------------------------------------------------

local function Message()
	local show = state ~= "play"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "title" then
		msg:SetText(L["Balloons"])
		local r = Reached()
		local d = string.format(L["Difficulty: %s   (1/2/3)"], L[Diff().name])
		msg2:SetText(d .. "\n" .. (r > 1 and string.format(L["Space: level 1   C: continue at level %d"], r) or L["Space to start"]))
	elseif state == "intro" then msg:SetText(string.format(L["Level %d"], levelNo)) msg2:SetText(L["Space to start"])
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "clear" then
		msg:SetText(L["Level clear!"])
		msg2:SetText(levelNo < #LEVELS and L["Space: next level"] or "")
	elseif state == "won" then msg:SetText(L["You popped them all!"]) msg2:SetText(L["Space to play again"])
	elseif state == "dead" then msg:SetText(timeLeft <= 0 and L["Time's up!"] or L["Popped!"]) msg2:SetText("")
	elseif state == "over" then
		msg:SetText(L["Game over"])
		if continuesLeft > 0 then
			msg2:SetText(continuesLeft == math.huge and L["Space: try this level again"]
				or string.format(L["Space: try this level again (%d left)"], continuesLeft))
		else
			msg2:SetText(L["Space: back to the start"])
		end
	end
end

local function NewBalloon(size, x, y, dir, vy)
	local spd = Diff().speed
	balloons[#balloons + 1] = { size = size, x = x, y = y, vx = dir * (BALLOON_VX + (levelNo - 1) * 1.5) * spd, vy = (vy or 0) * spd }
end

local function LoadLevel(n)
	levelNo = n
	local lv = Level()
	local s = Save()
	if n > (s.reachedBy[s.diff] or 1) then s.reachedBy[s.diff] = n end
	balloons, ropes, bullets, items, effects = {}, {}, {}, {}, {}
	platforms = lv.platforms or {}
	for _, b in ipairs(lv.balloons) do NewBalloon(b[1], b[2], 60 + (b[1] - 1) * 15, b[3], 0) end
	px, face, anim, shootT, weapon, shield, freezeT, inv = W / 2, 1, 0, 0, "harpoon", false, 0, 0
	keyL, keyR, fireHeld = false, false, false
	timeLeft = math.floor(lv.time * Diff().timeMul) + Diff().addTime
	bgTex:SetTexture(MEDIA .. "Stage" .. lv.bg)
	state = "intro"
	Message()
end

local function NewGame(n)
	local d = Diff()
	lives, score = d.lives, 0
	continuesLeft, nextExtra = d.continues, d.extra
	LoadLevel(n or 1)
end

local function ShowPopup(text)
	popup:SetText(text)
	popupT = 1.4
end

local function Pop(i)
	local b = table.remove(balloons, i)
	score = score + POINTS[b.size]
	effects[#effects + 1] = { x = b.x, y = b.y, r = RADIUS[b.size], t = 0 }
	ns.Sound("Pop")
	if b.size < #RADIUS then
		NewBalloon(b.size + 1, b.x - 4, b.y, -1, -220)
		NewBalloon(b.size + 1, b.x + 4, b.y, 1, -220)
	end
	if math.random() < DROP_CHANCE then
		items[#items + 1] = { kind = ITEM_KINDS[math.random(#ITEM_KINDS)], x = b.x, y = b.y, vy = 0, t = 8 }
	end
end

local function Dynamite()
	-- everything breaks down to the smallest size
	local changed = true
	while changed do
		changed = false
		for i = #balloons, 1, -1 do
			if balloons[i].size < #RADIUS then Pop(i) changed = true end
		end
	end
end

local function Collect(it)
	ShowPopup(L[ITEMS[it.kind].name])
	ns.Sound("PowerUp")
	if it.kind == "shield" then shield = true
	elseif it.kind == "clock" then freezeT = 4
	elseif it.kind == "dynamite" then Dynamite()
	else weapon = it.kind == "double" and "double" or it.kind == "sticky" and "sticky" or "gun" end
end

local function Shoot()
	if weapon == "gun" then
		if shootT > 0 then return end
		bullets[#bullets + 1] = { x = px + face * 2, y = FLOOR - 44 }
		shootT = 0.13
		ns.Sound("Shoot")
	else
		local max = weapon == "double" and 2 or 1
		if #ropes >= max then return end
		ropes[#ropes + 1] = { x = px + face * 3, top = FLOOR - 40, stuck = nil, sticky = weapon == "sticky" }
		shootT = 0.2
	end
end

local function Die()
	if inv > 0 then return end
	if shield then
		shield, inv = false, 1.5
		return
	end
	lives = lives - 1
	state, deadT = "dead", 1.6
	ns.Sound("Boom")
	Message()
end

-- bounce a balloon off the platforms
local function PlatformBounce(b, oldX, oldY)
	local r = RADIUS[b.size]
	for _, p in ipairs(platforms) do
		local x0, y0, x1, y1 = p[1], p[2], p[1] + p[3], p[2] + p[4]
		local cx = math.max(x0, math.min(b.x, x1))
		local cy = math.max(y0, math.min(b.y, y1))
		if (b.x - cx) ^ 2 + (b.y - cy) ^ 2 < r * r then
			if oldY + r <= y0 + 1 then
				b.y, b.vy = y0 - r, -math.sqrt(2 * Grav() * BOUNCE[b.size] * 0.8)
			elseif oldY - r >= y1 - 1 then
				b.y, b.vy = y1 + r, math.abs(b.vy)
			else
				b.x, b.vx = oldX, -b.vx
			end
		end
	end
end

local function RopeStop(rope, oldTop)
	-- the rope stops under a platform
	for _, p in ipairs(platforms) do
		if rope.x >= p[1] and rope.x <= p[1] + p[3] and oldTop >= p[2] + p[4] and rope.top <= p[2] + p[4] then
			return p[2] + p[4]
		end
	end
	if rope.top <= 0 then return 0 end
end

local function UpdatePlay(dt)
	timeLeft = timeLeft - dt
	if timeLeft <= 0 then timeLeft = 0 Die() return end
	if inv > 0 then inv = inv - dt end
	if shootT > 0 then shootT = shootT - dt end
	if popupT and popupT > 0 then popupT = popupT - dt end

	-- player
	local dir = (keyR and 1 or 0) - (keyL and 1 or 0)
	moving = dir ~= 0
	if moving then face = dir anim = anim + dt * 10 end
	px = math.max(10, math.min(W - 10, px + dir * PLAYER_SPEED * dt))
	if fireHeld and weapon == "gun" then Shoot() end

	-- ropes
	for i = #ropes, 1, -1 do
		local r = ropes[i]
		if r.stuck then
			r.stuck = r.stuck - dt
			if r.stuck <= 0 then table.remove(ropes, i) end
		else
			local old = r.top
			r.top = r.top - ROPE_SPEED * dt
			local stop = RopeStop(r, old)
			if stop then
				r.top = stop
				if r.sticky then r.stuck = 2.5 else table.remove(ropes, i) end
			end
		end
	end
	for i = #bullets, 1, -1 do
		local b = bullets[i]
		b.y = b.y - 420 * dt
		if b.y < 0 then table.remove(bullets, i) end
	end

	-- balloons
	local frozen = freezeT > 0
	if frozen then freezeT = freezeT - dt end
	for _, b in ipairs(balloons) do
		if not frozen then
			local r = RADIUS[b.size]
			local ox, oy = b.x, b.y
			b.vy = b.vy + Grav() * dt
			b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
			if b.y + r >= FLOOR then b.y, b.vy = FLOOR - r, -math.sqrt(2 * Grav() * BOUNCE[b.size]) end
			if b.y - r < 0 then b.y, b.vy = r, math.abs(b.vy) end
			if b.x - r < 0 then b.x, b.vx = r, math.abs(b.vx) end
			if b.x + r > W then b.x, b.vx = W - r, -math.abs(b.vx) end
			PlatformBounce(b, ox, oy)
		end
	end

	-- hits
	for i = #balloons, 1, -1 do
		local b = balloons[i]
		local r = RADIUS[b.size]
		local hit = false
		for j = #ropes, 1, -1 do
			local rp = ropes[j]
			if math.abs(b.x - rp.x) < r + 1 and b.y + r > rp.top then hit = true table.remove(ropes, j) break end
		end
		if not hit then
			for j = #bullets, 1, -1 do
				local bl = bullets[j]
				if (b.x - bl.x) ^ 2 + (b.y - bl.y) ^ 2 < (r + 3) ^ 2 then hit = true table.remove(bullets, j) break end
			end
		end
		if hit then Pop(i) end
	end

	-- touching a balloon (a little forgiving)
	for _, b in ipairs(balloons) do
		local r = RADIUS[b.size] * 0.85
		local cx = math.max(px - 7, math.min(b.x, px + 7))
		local cy = math.max(FLOOR - 38, math.min(b.y, FLOOR))
		if (b.x - cx) ^ 2 + (b.y - cy) ^ 2 < r * r then Die() return end
	end

	-- power-ups fall and wait a while
	for i = #items, 1, -1 do
		local it = items[i]
		it.t = it.t - dt
		local land = FLOOR
		for _, p in ipairs(platforms) do
			if it.x >= p[1] and it.x <= p[1] + p[3] and it.y <= p[2] then land = math.min(land, p[2]) end
		end
		if it.y < land then it.vy = it.vy + GRAV * dt it.y = math.min(land, it.y + it.vy * dt) end
		if it.t <= 0 then table.remove(items, i)
		elseif math.abs(it.x - px) < 16 and it.y > FLOOR - 40 then Collect(it) table.remove(items, i) end
	end

	for i = #effects, 1, -1 do
		effects[i].t = effects[i].t + dt
		if effects[i].t > 0.25 then table.remove(effects, i) end
	end

	if #balloons == 0 then
		score = score + math.floor(timeLeft) * 10
		if levelNo >= #LEVELS then state = "won" else state = "clear" Save().reached = math.max(Save().reached, levelNo + 1) end
		ns.Sound("Win")
		Message()
	end
end

local function Draw()
	for _, p in ipairs(pools) do p.used = 0 end
	local lv = Level()
	local col = COLORS[lv.color]

	for _, p in ipairs(platforms) do
		local t = Get(pools.plat)
		if t.file ~= "block" then t:SetTexture(MEDIA .. "Block", "REPEAT", "REPEAT") t.file = "block" end
		t:SetVertexColor(1, 1, 1, 1)
		t:SetTexCoord(0, p[3] / 32, 0, p[4] / 32)
		t:SetSize(p[3], p[4])
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", canvas, "TOPLEFT", p[1], -p[2])
	end
	for _, r in ipairs(ropes) do
		local blink = r.stuck and r.stuck < 0.6 and math.floor(clock * 12) % 2 == 0
		if not blink then
			Solid(pools.rope, r.x - 1, r.top, 2, FLOOR - r.top, r.sticky and { 0.8, 0.5, 1 } or { 0.85, 0.85, 0.9 })
			-- zigzag look: small notches along the rope
			for y = r.top + 6, FLOOR - 4, 10 do Solid(pools.rope, r.x - 2, y, 4, 2, { 0.6, 0.6, 0.7 }) end
			Solid(pools.rope, r.x - 3, r.top - 4, 6, 5, { 0.95, 0.95, 1 })
		end
	end
	for _, b in ipairs(bullets) do Solid(pools.rope, b.x - 1, b.y, 3, 7, { 1, 0.9, 0.4 }) end
	for _, it in ipairs(items) do
		if it.t > 2 or math.floor(clock * 10) % 2 == 0 then
			local c = ITEMS[it.kind].color
			Solid(pools.items, it.x - 9, it.y - 18, 18, 18, { 0.08, 0.08, 0.12 })
			Solid(pools.items, it.x - 8, it.y - 17, 16, 16, { c[1] * 0.35, c[2] * 0.35, c[3] * 0.35 })
			if it.kind == "double" then
				Solid(pools.items, it.x - 4, it.y - 15, 2, 12, c) Solid(pools.items, it.x + 2, it.y - 15, 2, 12, c)
			elseif it.kind == "sticky" then
				Solid(pools.items, it.x - 1, it.y - 14, 2, 11, c) Solid(pools.items, it.x - 4, it.y - 15, 8, 2, c)
			elseif it.kind == "gun" then
				Solid(pools.items, it.x - 5, it.y - 12, 10, 4, c) Solid(pools.items, it.x - 5, it.y - 9, 3, 5, c)
			elseif it.kind == "shield" then
				Ball(pools.items, it.x, it.y - 9, 6, c)
			elseif it.kind == "clock" then
				Ball(pools.items, it.x, it.y - 9, 6, c) Solid(pools.items, it.x - 1, it.y - 13, 2, 5, { 0, 0, 0 })
			else
				Solid(pools.items, it.x - 2, it.y - 13, 4, 10, c) Solid(pools.items, it.x - 1, it.y - 16, 2, 3, { 1, 0.85, 0.2 })
			end
		end
	end
	local frozen = freezeT > 0
	for _, b in ipairs(balloons) do
		local r = RADIUS[b.size]
		local c = (frozen and math.floor(clock * 6) % 2 == 0) and { 0.7, 0.85, 1 } or col
		Ball(pools.balloons, b.x, b.y, r, c)
		Ball(pools.shine, b.x - r * 0.35, b.y - r * 0.35, math.max(2, r * 0.28), { 1, 1, 1 }, 0.7)
	end
	for _, e in ipairs(effects) do
		local k = e.t / 0.25
		Ball(pools.shine, e.x, e.y, e.r * (1 + k), { 1, 1, 1 }, 0.6 * (1 - k))
	end

	-- the dwarf
	if state == "dead" then
		Sprite(pools.hero, "dwarf_dead" .. (deadT < 0.8 and "1" or "0"), px, FLOOR + 1, face < 0)
	elseif not (inv > 0 and math.floor(clock * 14) % 2 == 0) then
		local name = shootT > 0.05 and "dwarf_up0" or (moving and ("dwarf_run" .. (math.floor(anim) % 4)) or "dwarf_idle0")
		Sprite(pools.hero, name, px, FLOOR + 1, face < 0)
		if shield then Ball(pools.shine, px, FLOOR - 22, 26, { 0.4, 0.7, 1 }, 0.3 + 0.1 * math.sin(clock * 6)) end
	end

	for _, p in ipairs(pools) do
		for i = p.used + 1, #p.list do p.list[i]:Hide() end
	end

	local wname = weapon == "double" and L["Double harpoon"] or weapon == "sticky" and L["Sticky harpoon"] or weapon == "gun" and L["Gun"] or L["Harpoon"]
	hud:SetText(string.format("%s %d   %s %d   %s %d   %s %d   %s", L["Level"], levelNo, L["Lives"], math.max(0, lives),
		L["Score"], score, L["Time"], math.ceil(timeLeft), wname))
	popup:SetShown(popupT and popupT > 0)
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

	bgTex = canvas:CreateTexture(nil, "BACKGROUND", nil, 0)
	bgTex:SetPoint("TOPLEFT")
	bgTex:SetSize(W, FLOOR)
	bgTex:SetTexCoord(0, W / 512, 0, 1)
	floorTex = canvas:CreateTexture(nil, "BACKGROUND", nil, 1)
	floorTex:SetTexture(MEDIA .. "Floor", "REPEAT", "REPEAT")
	floorTex:SetPoint("TOPLEFT", 0, -FLOOR)
	floorTex:SetSize(W, H - FLOOR)
	floorTex:SetTexCoord(0, W / 64, 0, (H - FLOOR) / 64)

	pools.plat = Pool("BORDER", 0)
	pools.rope = Pool("ARTWORK", 0)
	pools.items = Pool("ARTWORK", 1)
	pools.hero = Pool("ARTWORK", 2)
	pools.balloons = Pool("ARTWORK", 3)
	pools.shine = Pool("ARTWORK", 4)

	hud = ns.Text(frame, 10, ns.C.amber)
	hud:SetPoint("TOPLEFT", CX, -7)
	popup = ns.Text(canvas, 13, ns.C.white)
	popup:SetPoint("TOP", 0, -12)

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(canvas:GetFrameLevel() + 10)
	shade = ns.Rect(over, { 0, 0, 0, 0.7 }, "BACKGROUND")
	shade:SetPoint("TOPLEFT", CX, CY - 110)
	shade:SetSize(W, 76)
	msg = ns.Text(over, 16, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -12)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start()
	clock, lives, score = 0, Diff().lives, 0
	continuesLeft, nextExtra = Diff().continues, Diff().extra
	LoadLevel(1)
	state = "title"
	Message()
	Draw()
end

function G.Pause()
	keyL, keyR, fireHeld = false, false, false
	if state == "play" then state = "pause" Message() end
end

function G.Stop()
	keyL, keyR, fireHeld = false, false, false
	state = "title"
end

function G.Update(dt)
	clock = clock + dt
	if state == "play" then
		UpdatePlay(dt)
		if nextExtra and score >= nextExtra then
			lives = lives + 1
			nextExtra = nextExtra + Diff().extra
			ShowPopup(L["Extra life!"])
			ns.Sound("PowerUp")
		end
	elseif state == "dead" then
		deadT = deadT - dt
		if deadT <= 0 then
			if lives <= 0 then state = "over" Message()
			elseif Diff().carry then
				-- Easy: carry on where you were, a moment untouchable
				state, inv = "play", 2
				ropes, bullets = {}, {}
				keyL, keyR, fireHeld = false, false, false
				if timeLeft <= 0 then timeLeft = math.floor(Level().time * Diff().timeMul) + Diff().addTime end
				Message()
			else LoadLevel(levelNo) end
		end
	end
	Draw()
end

local ALIAS = { A = "LEFT", D = "RIGHT", W = "UP", Z = "SPACE", J = "SPACE", CLICK = "SPACE" }

function G.KeyDown(key)
	key = ALIAS[key] or key
	if key == "LEFT" then keyL = true return true end
	if key == "RIGHT" then keyR = true return true end
	if key == "P" then
		if state == "play" then state = "pause" Message()
		elseif state == "pause" then state = "play" Message() end
		return true
	end
	if key == "C" and state == "title" then NewGame(Reached()) return true end
	local n = tonumber(key)
	if n and DIFFS[n] and state == "title" then
		Save().diff = n
		Message()
		return true
	end
	if key == "SPACE" or key == "UP" or key == "ENTER" then
		if state == "title" or state == "won" then NewGame(1)
		elseif state == "intro" or state == "pause" then state = "play" Message()
		elseif state == "clear" then LoadLevel(levelNo + 1)
		elseif state == "over" then
			if continuesLeft > 0 then
				continuesLeft = continuesLeft - 1
				lives = Diff().lives
				LoadLevel(levelNo)
			else
				state = "title"
				Message()
			end
		elseif state == "play" then fireHeld = true Shoot() end
		return true
	end
	return false
end

function G.KeyUp(key)
	key = ALIAS[key] or key
	if key == "LEFT" then keyL = false elseif key == "RIGHT" then keyR = false
	elseif key == "SPACE" or key == "UP" then fireHeld = false end
end

ns.RegisterGame("pang", G)
