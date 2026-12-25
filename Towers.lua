-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Towers: stop the Scourge on the road. Three maps (Elwynn Forest, Duskwood,
-- the Eastern Plaguelands), ten waves each, a boss in the last one.
-- Towers (each with two upgrades):
--   Rifleman: quick shots, hits flyers        Frost mage: slows, hits flyers
--   Dwarven mortar: splash, ground only       Holy shrine: pulses damage around it
-- Enemies: ghouls, plague rats (fast), skeletons (armoured), abominations
-- (tough), gargoyles (fly) and necromancers (heal those near them).
-- Three difficulties; the maps you've reached are saved.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local W, CELL, COLS, ROWS = ns.AREA_W, 20, 19, 15
local MAPH = CELL * ROWS                -- 300; the bar with buttons goes below
local SPR = "Interface\\AddOns\\FlyingGamesForever\\Media\\Invaders\\Sprites"
local SPRITE = {   -- in the Invaders sprite sheet (256x128)
	ghoul = { 0, 0, 12, 12 }, garg = { 26, 0, 12, 12 }, skel = { 52, 0, 12, 12 }, abom = { 78, 0, 12, 12 },
	necro = { 104, 0, 12, 12 }, wyrm = { 202, 0, 40, 24 }, lich = { 0, 25, 28, 28 },
}
local WAVES = 10

local DIFFS = {
	{ name = "Easy", hp = 0.75, lives = 20, gold = 220 },
	{ name = "Normal", hp = 1, lives = 15, gold = 180 },
	{ name = "Hard", hp = 1.2, lives = 10, gold = 170 },
}

local MAPS = {
	{ name = "Elwynn Forest", grass = { 0.18, 0.40, 0.16 }, grass2 = { 0.2, 0.44, 0.18 }, road = { 0.55, 0.45, 0.28 }, deco = { 0.1, 0.28, 0.1 },
		path = { { -1, 2 }, { 5, 2 }, { 5, 7 }, { 12, 7 }, { 12, 3 }, { 16, 3 }, { 16, 11 }, { 8, 11 }, { 8, 13 }, { 19, 13 } }, boss = "colossus" },
	{ name = "Duskwood", grass = { 0.10, 0.16, 0.14 }, grass2 = { 0.12, 0.19, 0.16 }, road = { 0.32, 0.28, 0.24 }, deco = { 0.05, 0.09, 0.08 },
		path = { { -1, 7 }, { 3, 7 }, { 3, 1 }, { 9, 1 }, { 9, 12 }, { 14, 12 }, { 14, 4 }, { 19, 4 } }, boss = "lich" },
	{ name = "Eastern Plaguelands", grass = { 0.32, 0.34, 0.18 }, grass2 = { 0.35, 0.37, 0.2 }, road = { 0.38, 0.33, 0.30 }, deco = { 0.22, 0.26, 0.1 },
		path = { { 9, -1 }, { 9, 3 }, { 2, 3 }, { 2, 10 }, { 7, 10 }, { 7, 6 }, { 12, 6 }, { 12, 12 }, { 17, 12 }, { 17, 2 }, { 19, 2 } }, boss = "wyrm" },
}

-- towers: cost; per level: damage, range, reload; extras
local TOWERS = {
	{ id = "rifle", name = "Rifleman", cost = 50, color = { 0.85, 0.7, 0.35 }, icon = "Interface\\Icons\\INV_Weapon_Rifle_02", air = true,
		levels = { { dmg = 7, range = 72, rate = 0.55 }, { dmg = 11, range = 78, rate = 0.45 }, { dmg = 17, range = 86, rate = 0.35 } } },
	{ id = "frost", name = "Frost mage", cost = 70, color = { 0.45, 0.75, 1 }, icon = "Interface\\Icons\\Spell_Frost_FrostBolt02", air = true,
		levels = { { dmg = 4, range = 66, rate = 0.8, slow = 0.4 }, { dmg = 7, range = 72, rate = 0.7, slow = 0.5 }, { dmg = 11, range = 78, rate = 0.6, slow = 0.6 } } },
	{ id = "mortar", name = "Dwarven mortar", cost = 90, color = { 0.6, 0.6, 0.65 }, icon = "Interface\\Icons\\INV_Misc_Bomb_04", air = false,
		levels = { { dmg = 14, range = 82, rate = 1.4, splash = 28 }, { dmg = 24, range = 88, rate = 1.3, splash = 32 }, { dmg = 38, range = 94, rate = 1.2, splash = 38 } } },
	{ id = "holy", name = "Holy shrine", cost = 100, color = { 1, 0.9, 0.5 }, icon = "Interface\\Icons\\Spell_Holy_HolyNova", air = true,
		levels = { { dmg = 6, range = 52, rate = 1.2, pulse = true }, { dmg = 10, range = 58, rate = 1.1, pulse = true }, { dmg = 16, range = 64, rate = 1.0, pulse = true } } },
}

-- enemies: hp, speed (px/s), gold, armour (taken off every hit), flags
local FOES = {
	ghoul = { hp = 30, speed = 40, gold = 5, armor = 0, size = 12 },
	rat = { hp = 8, speed = 60, gold = 3, armor = 0, size = 7 },
	skel = { hp = 45, speed = 35, gold = 7, armor = 3, size = 12 },
	abom = { hp = 180, speed = 24, gold = 18, armor = 2, size = 16 },
	garg = { hp = 34, speed = 50, gold = 8, armor = 0, size = 12, fly = true },
	necro = { hp = 60, speed = 30, gold = 14, armor = 0, size = 12, heals = true },
	colossus = { hp = 1500, speed = 16, gold = 150, armor = 4, size = 36, boss = true, sprite = "abom" },
	lich = { hp = 1800, speed = 20, gold = 150, armor = 2, size = 40, boss = true, raises = true, sprite = "lich" },
	wyrm = { hp = 2200, speed = 26, gold = 150, armor = 2, size = 48, boss = true, fly = true, sprite = "wyrm" },
}

-- waves: groups of { kind, count, gap in seconds }
local function WaveList(w, boss)
	local W = {
		{ { "ghoul", 8, 1.2 } },
		{ { "rat", 10, 1.0 } },
		{ { "ghoul", 10, 1 }, { "skel", 4, 1.4 } },
		{ { "garg", 8, 1.1 }, { "ghoul", 8, 0.9 } },
		{ { "abom", 3, 3 }, { "rat", 12, 0.5 } },
		{ { "skel", 10, 1 }, { "necro", 2, 3 } },
		{ { "garg", 12, 0.8 }, { "abom", 2, 3 } },
		{ { "ghoul", 14, 0.6 }, { "necro", 3, 2 }, { "skel", 8, 0.8 } },
		{ { "abom", 5, 2.2 }, { "garg", 10, 0.7 }, { "rat", 16, 0.4 } },
		{ { boss, 1, 1 }, { "skel", 10, 1 }, { "garg", 8, 1 }, { "necro", 2, 3 } },
	}
	return W[w]
end

local G = { name = "Towers", desc = "Build towers along the road and stop the Scourge.",
	help = "1-4: choose a tower, click to build   Click a tower: U upgrade, S sell   Space: next wave   F: speed" }

local frame, mapT, decoT, towerPool, foePool, shotPool, ringT, hover, hud, info, btns, upBtn, sellBtn, waveBtn, speedBtn
local msg, msg2, shade, popup, popupT, mapBtns, diffBtns
local state, mapNo, diffNo, gold, lives, wave, spawnQ, spawnT, towers, foes, shots, rings, pathPts, pathCells, blocked
local build, picked, speed, clock

local function DB()
	local db = FlyingGamesForeverDB.towers or {}
	FlyingGamesForeverDB.towers = db
	db.diff = db.diff or 2
	db.reached = db.reached or { 1, 1, 1 }
	return db
end
local function Diff() return DIFFS[diffNo] end
local function Map() return MAPS[mapNo] end
local function Popup(t) popup:SetText(t) popupT = 1.8 end

--------------------------------------------------------------------------------
-- map
--------------------------------------------------------------------------------

local function CK(c, r) return r * COLS + c end
local function CellXY(c, r) return c * CELL + CELL / 2, r * CELL + CELL / 2 end

local function BuildMap()
	local m = Map()
	pathPts, pathCells, blocked = {}, {}, {}
	for i, p in ipairs(m.path) do
		local x, y = CellXY(p[1], p[2])
		pathPts[i] = { x, y }
		if i > 1 then
			local a = m.path[i - 1]
			local dc, dr = (p[1] > a[1] and 1 or (p[1] < a[1] and -1 or 0)), (p[2] > a[2] and 1 or (p[2] < a[2] and -1 or 0))
			local c, r = a[1], a[2]
			while true do
				if c >= 0 and r >= 0 and c < COLS and r < ROWS then pathCells[CK(c, r)] = true end
				if c == p[1] and r == p[2] then break end
				c, r = c + dc, r + dr
			end
		end
	end
	-- some trees and rocks you can't build on (always the same for a map)
	local seed = mapNo * 7919
	for _ = 1, 22 do
		seed = (seed * 1103515245 + 12345) % 2147483648
		local c = seed % COLS
		seed = (seed * 1103515245 + 12345) % 2147483648
		local r = seed % ROWS
		if not pathCells[CK(c, r)] then blocked[CK(c, r)] = true end
	end
	for r = 0, ROWS - 1 do for c = 0, COLS - 1 do
		local k = CK(c, r)
		local col = pathCells[k] and m.road or ((c + r) % 2 == 0 and m.grass or m.grass2)
		mapT[k]:SetColorTexture(col[1], col[2], col[3], 1)
		local d = decoT[k]
		if blocked[k] then d:SetVertexColor(m.deco[1], m.deco[2], m.deco[3], 1) d:Show() else d:Hide() end
	end end
end

--------------------------------------------------------------------------------
-- pools of textures
--------------------------------------------------------------------------------

local function Pool(make)
	return { list = {}, used = 0, make = make }
end
local function Take(p)
	p.used = p.used + 1
	local t = p.list[p.used]
	if not t then t = p.make() p.list[p.used] = t end
	return t
end
local function Release(p) for i = p.used + 1, #p.list do p.list[i]:Hide() end p.used = 0 end

--------------------------------------------------------------------------------
-- play
--------------------------------------------------------------------------------

local function Message()
	local show = state == "title" or state == "won" or state == "lost"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	for i, b in ipairs(mapBtns) do
		b:SetShown(state == "title")
		local open = i <= DB().reached[diffNo]
		b:SetAlpha(open and 1 or 0.35)
		b.label:SetTextColor(i == mapNo and 1 or 0.7, i == mapNo and 0.8 or 0.7, i == mapNo and 0.2 or 0.75)
	end
	for i, b in ipairs(diffBtns) do
		b:SetShown(state == "title")
		b.label:SetTextColor(i == diffNo and 1 or 0.6, i == diffNo and 0.75 or 0.6, i == diffNo and 0.2 or 0.7)
	end
	if state == "title" then msg:SetText(L["Towers"]) msg2:SetText(L["Choose a map and difficulty, then Space"])
	elseif state == "won" then msg:SetText(L["The road holds!"]) msg2:SetText(mapNo < #MAPS and L["The next map is open   Space: continue"] or L["All maps cleared!   Space: back"])
	elseif state == "lost" then msg:SetText(L["The Scourge broke through"]) msg2:SetText(L["Space: try again"]) end
end

local function NewMap()
	gold, lives, wave = Diff().gold + 40 * (mapNo - 1), Diff().lives, 0
	spawnQ, spawnT, towers, foes, shots, rings = {}, 0, {}, {}, {}, {}
	build, picked, speed = nil, nil, 1
	BuildMap()
	state = "build"
	Message()
end

local function NextWave()
	if state ~= "build" and state ~= "wave" then return end
	if wave >= WAVES then return end
	-- calling a wave early earns a little gold
	if state == "wave" and #spawnQ > 0 then return end
	if state == "wave" then gold = gold + 10 end
	wave = wave + 1
	local mul = Diff().hp * (1 + 0.14 * (wave - 1)) * (1 + 0.3 * (mapNo - 1))
	local t = 0
	for _, g in ipairs(WaveList(wave, Map().boss)) do
		for i = 1, g[2] do
			spawnQ[#spawnQ + 1] = { kind = g[1], at = t, mul = mul }
			t = t + g[3]
		end
		t = t + 1.5
	end
	spawnT = 0
	state = "wave"
	Popup(wave == WAVES and L["The last wave: a boss!"] or string.format(L["Wave %d"], wave))
	ns.Sound("PowerUp")
end

local function Spawn(kind, mul, x, y, seg)
	local f = FOES[kind]
	local hp = math.floor(f.hp * mul + 0.5)
	foes[#foes + 1] = { kind = kind, f = f, hp = hp, max = hp, seg = seg or 2, x = x or pathPts[1][1], y = y or pathPts[1][2],
		slowT = 0, slow = 0, healT = 3, raiseT = 6 }
end

local function Damage(e, dmg)
	if e.hp <= 0 then return end
	e.hp = e.hp - math.max(1, dmg - e.f.armor)
	if e.hp <= 0 then
		gold = gold + e.f.gold
		if e.f.boss then Popup(L["The boss falls!"]) ns.Sound("Boom") else ns.Sound("Pop") end
	end
end

local function Cost(t) -- what the next upgrade costs
	local base = TOWERS[t.type].cost
	return t.level == 1 and math.floor(base * 0.8) or math.floor(base * 1.4)
end

local function TowerAt(c, r)
	for _, t in ipairs(towers) do if t.c == c and t.r == r then return t end end
end

local function CanBuild(c, r)
	if c < 0 or r < 0 or c >= COLS or r >= ROWS then return false end
	local k = CK(c, r)
	return not pathCells[k] and not blocked[k] and not TowerAt(c, r)
end

local function Build(typeNo, c, r)
	local def = TOWERS[typeNo]
	if gold < def.cost or not CanBuild(c, r) then return false end
	gold = gold - def.cost
	local x, y = CellXY(c, r)
	towers[#towers + 1] = { type = typeNo, def = def, level = 1, c = c, r = r, x = x, y = y, cool = 0, spent = def.cost }
	ns.Sound("Shoot")
	return true
end

local function Upgrade()
	local t = picked
	if not t or t.level >= 3 then return end
	local cost = Cost(t)
	if gold < cost then return end
	gold = gold - cost
	t.spent = t.spent + cost
	t.level = t.level + 1
	ns.Sound("PowerUp")
end

local function Sell()
	local t = picked
	if not t then return end
	gold = gold + math.floor(t.spent * 0.6)
	for i, o in ipairs(towers) do if o == t then table.remove(towers, i) break end end
	picked = nil
	ns.Sound("Pop")
end

local function Step(dt)
	-- spawning
	if #spawnQ > 0 then
		spawnT = spawnT + dt
		while spawnQ[1] and spawnQ[1].at <= spawnT do
			local s = table.remove(spawnQ, 1)
			Spawn(s.kind, s.mul)
		end
	end
	-- enemies walk the road
	for _, e in ipairs(foes) do
		if e.hp > 0 then
			e.slowT = math.max(0, e.slowT - dt)
			local v = e.f.speed * (e.slowT > 0 and (1 - e.slow) or 1)
			local move = v * dt
			while move > 0 and e.seg <= #pathPts do
				local tx, ty = pathPts[e.seg][1], pathPts[e.seg][2]
				local dx, dy = tx - e.x, ty - e.y
				local d = math.sqrt(dx * dx + dy * dy)
				if d <= move then e.x, e.y = tx, ty move = move - d e.seg = e.seg + 1
				else e.x, e.y = e.x + dx / d * move, e.y + dy / d * move move = 0 end
			end
			if e.seg > #pathPts then
				-- got through: lose lives (bosses take more)
				lives = lives - (e.f.boss and 5 or 1)
				e.hp = 0
				e.escaped = true
				ns.Sound("Boom")
			end
			if e.f.heals then
				e.healT = e.healT - dt
				if e.healT <= 0 then
					e.healT = 4
					for _, o in ipairs(foes) do
						if o ~= e and o.hp > 0 and (o.x - e.x) ^ 2 + (o.y - e.y) ^ 2 < 50 * 50 then o.hp = math.min(o.max, o.hp + math.floor(o.max * 0.2)) end
					end
					rings[#rings + 1] = { x = e.x, y = e.y, r = 50, t = 0, c = { 0.4, 1, 0.4 } }
				end
			end
			if e.f.raises then
				e.raiseT = e.raiseT - dt
				if e.raiseT <= 0 then
					e.raiseT = 7
					for _ = 1, 3 do Spawn("skel", Diff().hp * (1 + 0.3 * (mapNo - 1)), e.x, e.y, e.seg) end
				end
			end
		end
	end
	-- towers
	for _, t in ipairs(towers) do
		local lv = t.def.levels[t.level]
		t.cool = t.cool - dt
		if t.cool <= 0 then
			if lv.pulse then
				local any = false
				for _, e in ipairs(foes) do
					if e.hp > 0 and (e.x - t.x) ^ 2 + (e.y - t.y) ^ 2 <= lv.range ^ 2 then Damage(e, lv.dmg) any = true end
				end
				if any then
					t.cool = lv.rate
					rings[#rings + 1] = { x = t.x, y = t.y, r = lv.range, t = 0, c = { 1, 0.9, 0.5 } }
				end
			else
				-- the one furthest along the road
				local target, best = nil, -1
				for _, e in ipairs(foes) do
					if e.hp > 0 and (t.def.air or not e.f.fly) and (e.x - t.x) ^ 2 + (e.y - t.y) ^ 2 <= lv.range ^ 2 then
						local prog = e.seg * 10000 - ((pathPts[math.min(e.seg, #pathPts)][1] - e.x) ^ 2 + (pathPts[math.min(e.seg, #pathPts)][2] - e.y) ^ 2)
						if prog > best then target, best = e, prog end
					end
				end
				if target then
					t.cool = lv.rate
					shots[#shots + 1] = { x = t.x, y = t.y, target = target, dmg = lv.dmg, slow = lv.slow, splash = lv.splash,
						speed = lv.splash and 170 or 320, kind = t.def.id }
				end
			end
		end
	end
	-- shots fly to their target
	for i = #shots, 1, -1 do
		local s = shots[i]
		local e = s.target
		local dx, dy = e.x - s.x, e.y - s.y
		local d = math.sqrt(dx * dx + dy * dy)
		local step = s.speed * dt
		if d <= step or e.hp <= 0 then
			if e.hp > 0 or s.splash then
				if s.splash then
					for _, o in ipairs(foes) do
						if o.hp > 0 and not o.f.fly and (o.x - e.x) ^ 2 + (o.y - e.y) ^ 2 <= s.splash ^ 2 then Damage(o, s.dmg) end
					end
					rings[#rings + 1] = { x = e.x, y = e.y, r = s.splash, t = 0, c = { 1, 0.6, 0.2 } }
				else
					Damage(e, s.dmg)
					if s.slow and e.hp > 0 then e.slow, e.slowT = math.max(e.slowT > 0 and e.slow or 0, s.slow), 1.6 end
				end
			end
			table.remove(shots, i)
		else
			s.x, s.y = s.x + dx / d * step, s.y + dy / d * step
		end
	end
	for i = #foes, 1, -1 do if foes[i].hp <= 0 then table.remove(foes, i) end end
	for i = #rings, 1, -1 do rings[i].t = rings[i].t + dt if rings[i].t > 0.35 then table.remove(rings, i) end end

	if lives <= 0 then
		lives = 0
		state = "lost"
		ns.Sound("Boom")
		Message()
	elseif #spawnQ == 0 and #foes == 0 then
		gold = gold + 30 + 8 * wave
		if wave >= WAVES then
			state = "won"
			local db = DB()
			if mapNo < #MAPS and db.reached[diffNo] <= mapNo then db.reached[diffNo] = mapNo + 1 end
			ns.Sound("Win")
			Message()
		else
			state = "build"
			Popup(string.format(L["Wave %d cleared"], wave))
		end
	end
end

--------------------------------------------------------------------------------
-- drawing
--------------------------------------------------------------------------------

local function Draw()
	-- towers
	Release(towerPool)
	for _, t in ipairs(towers) do
		local f = Take(towerPool)
		f:ClearAllPoints()
		f:SetPoint("CENTER", frame, "TOPLEFT", t.x, -t.y)
		f.base:SetColorTexture(t.def.color[1] * 0.5, t.def.color[2] * 0.5, t.def.color[3] * 0.5, 1)
		if t.def.icon then f.icon:SetTexture(t.def.icon) f.icon:Show() else f.icon:Hide() end
		for i = 1, 3 do f.pips[i]:SetShown(i <= t.level) end
		f.sel:SetShown(t == picked)
		f:Show()
	end
	-- enemies
	Release(foePool)
	for _, e in ipairs(foes) do
		local f = Take(foePool)
		local spr = SPRITE[e.f.sprite or e.kind]
		if spr then
			f.tex:SetTexture(SPR, nil, nil, "NEAREST")
			f.tex:SetTexCoord(spr[1] / 256, (spr[1] + spr[3]) / 256, spr[2] / 128, (spr[2] + spr[4]) / 128)
			local s = e.f.size
			f.tex:SetSize(s * (spr[3] / math.max(spr[3], spr[4])), s * (spr[4] / math.max(spr[3], spr[4])))
		else
			f.tex:SetTexture(ns.CIRCLE)
			f.tex:SetTexCoord(0, 1, 0, 1)
			f.tex:SetSize(e.f.size, e.f.size)
		end
		if e.kind == "rat" then f.tex:SetVertexColor(0.55, 0.5, 0.45, 1)
		elseif e.slowT > 0 then f.tex:SetVertexColor(0.6, 0.85, 1, 1)
		else f.tex:SetVertexColor(1, 1, 1, 1) end
		f:ClearAllPoints()
		f:SetPoint("CENTER", frame, "TOPLEFT", e.x, -e.y)
		f.bar:SetWidth(math.max(1, 16 * e.hp / e.max))
		f.barBack:SetPoint("BOTTOM", f.tex, "TOP", 0, 2)
		f:Show()
	end
	-- shots and rings
	Release(shotPool)
	for _, s in ipairs(shots) do
		local t = Take(shotPool)
		local c = s.kind == "frost" and { 0.5, 0.85, 1 } or (s.kind == "mortar" and { 0.2, 0.2, 0.22 } or { 1, 0.9, 0.4 })
		t:SetVertexColor(c[1], c[2], c[3], 1)
		t:SetSize(s.splash and 6 or 4, s.splash and 6 or 4)
		t:ClearAllPoints()
		t:SetPoint("CENTER", frame, "TOPLEFT", s.x, -s.y)
		t:Show()
	end
	for _, r in ipairs(rings) do
		local t = Take(shotPool)
		local k = r.t / 0.35
		t:SetVertexColor(r.c[1], r.c[2], r.c[3], 0.35 * (1 - k))
		t:SetSize(r.r * 2 * (0.6 + 0.4 * k), r.r * 2 * (0.6 + 0.4 * k))
		t:ClearAllPoints()
		t:SetPoint("CENTER", frame, "TOPLEFT", r.x, -r.y)
		t:Show()
	end
	-- the range of the tower you're placing or have picked
	local mx, my = ns.Cursor(frame)
	local show = false
	if build and mx and my < MAPH then
		local c, r = math.floor(mx / CELL), math.floor(my / CELL)
		local x, y = CellXY(c, r)
		local ok = CanBuild(c, r) and gold >= TOWERS[build].cost
		hover:ClearAllPoints()
		hover:SetPoint("TOPLEFT", frame, "TOPLEFT", c * CELL, -r * CELL)
		hover:SetColorTexture(ok and 0.3 or 0.9, ok and 0.9 or 0.2, 0.2, 0.45)
		hover:Show()
		ringT:SetSize(TOWERS[build].levels[1].range * 2, TOWERS[build].levels[1].range * 2)
		ringT:ClearAllPoints()
		ringT:SetPoint("CENTER", frame, "TOPLEFT", x, -y)
		show = true
	else
		hover:Hide()
	end
	if picked then
		local lv = picked.def.levels[picked.level]
		ringT:SetSize(lv.range * 2, lv.range * 2)
		ringT:ClearAllPoints()
		ringT:SetPoint("CENTER", frame, "TOPLEFT", picked.x, -picked.y)
		show = true
	end
	ringT:SetShown(show)

	hud:SetText(string.format(L["Gold %d   Lives %d   Wave %d/%d"], gold, lives, wave, WAVES))
	for i, b in ipairs(btns) do
		local def = TOWERS[i]
		b:SetAlpha(gold >= def.cost and 1 or 0.45)
		b.label:SetTextColor(build == i and 1 or 0.85, build == i and 0.85 or 0.85, build == i and 0.2 or 0.85)
	end
	if picked then
		local def = picked.def
		info:SetText(string.format("%s %d", L[def.name], picked.level))
		upBtn:SetShown(picked.level < 3)
		upBtn.label:SetText(string.format(L["Upgrade %d"], Cost(picked)))
		sellBtn:Show()
		sellBtn.label:SetText(string.format(L["Sell %d"], math.floor(picked.spent * 0.6)))
	else
		info:SetText(build and string.format("%s: %d %s", L[TOWERS[build].name], TOWERS[build].cost, L["gold"]) or "")
		upBtn:Hide() sellBtn:Hide()
	end
	waveBtn:SetAlpha((state == "build" or (state == "wave" and #spawnQ == 0)) and wave < WAVES and 1 or 0.4)
	speedBtn.label:SetText(speed == 2 and ">>" or ">")
	if popupT and popupT > 0 then popup:Show() else popup:Hide() end
end

--------------------------------------------------------------------------------

function G.Create(area)
	for _, def in ipairs(TOWERS) do
		if GetFileIDFromPath and not GetFileIDFromPath(def.icon) then def.icon = nil end
	end
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()
	if frame.SetClipsChildren then frame:SetClipsChildren(true) end
	mapT, decoT = {}, {}
	for r = 0, ROWS - 1 do for c = 0, COLS - 1 do
		local t = frame:CreateTexture(nil, "BACKGROUND")
		t:SetSize(CELL, CELL)
		t:SetPoint("TOPLEFT", c * CELL, -r * CELL)
		mapT[CK(c, r)] = t
		local d = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
		d:SetTexture(ns.CIRCLE)
		d:SetSize(CELL - 4, CELL - 4)
		d:SetPoint("CENTER", t, "CENTER")
		d:Hide()
		decoT[CK(c, r)] = d
	end end
	hover = ns.Rect(frame, { 1, 1, 1, 0.4 }, "BORDER")
	hover:SetSize(CELL, CELL)
	hover:Hide()
	ringT = frame:CreateTexture(nil, "BORDER", nil, 1)
	ringT:SetTexture(ns.CIRCLE)
	ringT:SetVertexColor(1, 1, 1, 0.15)
	ringT:Hide()

	towerPool = Pool(function()
		local f = CreateFrame("Frame", nil, frame)
		f:SetSize(CELL, CELL)
		f:SetFrameLevel(frame:GetFrameLevel() + 2)
		f.base = f:CreateTexture(nil, "BACKGROUND")
		f.base:SetAllPoints()
		f.icon = f:CreateTexture(nil, "ARTWORK")
		f.icon:SetPoint("TOPLEFT", 2, -2) f.icon:SetPoint("BOTTOMRIGHT", -2, 2)
		f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		f.pips = {}
		for i = 1, 3 do
			local p = f:CreateTexture(nil, "OVERLAY")
			p:SetColorTexture(1, 0.85, 0.2, 1)
			p:SetSize(4, 3)
			p:SetPoint("BOTTOMLEFT", 1 + (i - 1) * 6, 1)
			f.pips[i] = p
		end
		f.sel = f:CreateTexture(nil, "OVERLAY", nil, 1)
		f.sel:SetColorTexture(1, 1, 1, 0.25)
		f.sel:SetAllPoints()
		return f
	end)
	foePool = Pool(function()
		local f = CreateFrame("Frame", nil, frame)
		f:SetSize(16, 16)
		f:SetFrameLevel(frame:GetFrameLevel() + 3)
		f.tex = f:CreateTexture(nil, "ARTWORK")
		f.tex:SetPoint("CENTER")
		f.barBack = f:CreateTexture(nil, "OVERLAY")
		f.barBack:SetColorTexture(0, 0, 0, 0.7)
		f.barBack:SetSize(18, 3)
		f.bar = f:CreateTexture(nil, "OVERLAY", nil, 1)
		f.bar:SetColorTexture(0.3, 1, 0.3, 1)
		f.bar:SetHeight(1)
		f.bar:SetPoint("LEFT", f.barBack, "LEFT", 1, 0)
		return f
	end)
	shotPool = Pool(function()
		local t = frame:CreateTexture(nil, "OVERLAY")
		t:SetTexture(ns.CIRCLE)
		return t
	end)

	-- the bar under the map
	local bar = ns.Rect(frame, { 0.06, 0.06, 0.1 }, "BACKGROUND", 2)
	bar:SetPoint("TOPLEFT", 0, -MAPH) bar:SetSize(W, ns.AREA_H - MAPH)
	hud = ns.Text(frame, 11, ns.C.amber)
	hud:SetPoint("TOPLEFT", 6, -MAPH - 4)
	info = ns.Text(frame, 10, ns.C.white)
	info:SetPoint("TOPRIGHT", -6, -MAPH - 5)
	btns = {}
	for i, def in ipairs(TOWERS) do
		local b = ns.Button(frame, string.format("%d %s", i, L[def.name]), 88, 18, function() build = (build == i) and nil or i picked = nil end, ns.C.cyan)
		b:SetPoint("TOPLEFT", 4 + (i - 1) * 92, -MAPH - 20)
		btns[i] = b
	end
	waveBtn = ns.Button(frame, L["Next wave"], 86, 18, function() NextWave() end, ns.C.pink)
	waveBtn:SetPoint("TOPLEFT", 4, -MAPH - 40)
	speedBtn = ns.Button(frame, ">", 30, 18, function() speed = speed == 1 and 2 or 1 end, ns.C.dim)
	speedBtn:SetPoint("TOPLEFT", 94, -MAPH - 40)
	upBtn = ns.Button(frame, "", 100, 18, function() Upgrade() end, ns.C.amber)
	upBtn:SetPoint("TOPLEFT", 160, -MAPH - 40)
	sellBtn = ns.Button(frame, "", 80, 18, function() Sell() end, ns.C.dim)
	sellBtn:SetPoint("TOPLEFT", 264, -MAPH - 40)
	popup = ns.Text(frame, 14, ns.C.white)
	popup:SetPoint("CENTER", frame, "TOPLEFT", W / 2, -MAPH / 2)

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 20)
	shade = ns.Rect(over, { 0, 0, 0, 0.8 }, "BACKGROUND")
	shade:SetPoint("LEFT", 0, 20) shade:SetPoint("RIGHT", 0, 20) shade:SetHeight(120)
	msg = ns.Text(over, 16, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -10)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -6)
	mapBtns = {}
	for i, m in ipairs(MAPS) do
		local b = ns.Button(over, L[m.name], 118, 18, function()
			if i <= DB().reached[diffNo] then mapNo = i BuildMap() Message() end
		end, ns.C.cyan)
		b:SetPoint("TOP", shade, "TOP", (i - 2) * 122, -58)
		mapBtns[i] = b
	end
	diffBtns = {}
	for i, d in ipairs(DIFFS) do
		local b = ns.Button(over, L[d.name], 70, 18, function() G.SetDiff(i) end, ns.C.dim)
		b:SetPoint("TOP", shade, "TOP", (i - 2) * 76, -84)
		diffBtns[i] = b
	end
	return frame
end

function G.SetDiff(i)
	diffNo = i
	DB().diff = i
	if mapNo > DB().reached[i] then mapNo = DB().reached[i] BuildMap() end
	Message()
end

function G.Start()
	diffNo = DB().diff
	mapNo = math.min(DB().reached[diffNo], #MAPS)
	gold, lives, wave, speed, clock = Diff().gold, Diff().lives, 0, 1, 0
	spawnQ, towers, foes, shots, rings = {}, {}, {}, {}, {}
	build, picked = nil, nil
	BuildMap()
	state = "title"
	Message()
	Draw()
end

function G.Stop() end
function G.Restart() NewMap() end
function G.IsOver() return state == "title" or state == "won" or state == "lost" end

function G.Update(dt)
	if popupT and popupT > 0 then popupT = popupT - dt end
	if state == "wave" then
		local s = math.min(dt, 0.05) * speed
		-- two half steps at double speed, so nothing jumps over anything
		Step(s / 2)
		if state == "wave" then Step(s / 2) end
	end
	Draw()
end

local function Click()
	if state ~= "build" and state ~= "wave" then return end
	local mx, my = ns.Cursor(frame)
	if not mx or my >= MAPH then return end
	local c, r = math.floor(mx / CELL), math.floor(my / CELL)
	local t = TowerAt(c, r)
	if t then picked = (picked == t) and nil or t build = nil return end
	if build then
		if Build(build, c, r) and gold < TOWERS[build].cost then build = nil end
	else
		picked = nil
	end
end

function G.KeyDown(key)
	if state == "title" or state == "won" or state == "lost" then
		local n = tonumber(key)
		if n and DIFFS[n] and state == "title" then G.SetDiff(n) return true end
		if key == "SPACE" or key == "ENTER" then
			if state == "won" then
				-- back to the map list, with the next map chosen
				mapNo = math.min(#MAPS, DB().reached[diffNo])
				state = "title" BuildMap() Message()
			else
				NewMap()
			end
			return true
		end
		return false
	end
	local n = tonumber(key)
	if n and TOWERS[n] then build = (build == n) and nil or n picked = nil return true end
	if key == "CLICK" then Click() return true end
	if key == "RCLICK" then build, picked = nil, nil return true end
	if key == "SPACE" then NextWave() return true end
	if key == "U" then Upgrade() return true end
	if key == "S" then Sell() return true end
	if key == "F" then speed = speed == 1 and 2 or 1 return true end
	return false
end

function G.KeyUp() end

ns.RegisterGame("towers", G)
