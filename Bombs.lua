-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Bombs: drop bombs to break the blocks and beat the enemies, then find the
-- exit hidden under a block. Power-ups: more bombs, longer blasts, speed.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local MW, MH, TS = 15, 13, 24
local CX, CY = (ns.AREA_W - MW * TS) / 2, -30
local FUSE, FLAME = 2.2, 0.5
local PLAYER_SPEED, SPEED_UP, MAX_SPEED_UPS = 4, 0.8, 2
local MAX_BOMBS, MAX_RANGE = 6, 6

local G = { name = "Bombs", desc = "Blast the blocks and the enemies, then find the exit.",
	help = "Arrows or WASD: move   Space: bomb   P: pause" }

local FLOOR, WALL, BLOCK = 0, 1, 2
local COL = {
	floor = { 0.13, 0.30, 0.20 }, floor2 = { 0.15, 0.33, 0.22 },
	wall = { 0.45, 0.47, 0.55 }, wallHi = { 0.62, 0.64, 0.72 },
	block = { 0.70, 0.42, 0.22 }, blockLine = { 0.50, 0.28, 0.14 },
	flame = { 1.00, 0.60, 0.15 }, flameCore = { 1.00, 0.95, 0.55 },
}
local ITEM = {
	exit = { color = { 0.20, 0.90, 0.90 }, text = "" },
	B = { color = { 0.30, 0.30, 0.35 }, text = "B" },
	F = { color = { 1.00, 0.45, 0.15 }, text = "F" },
	S = { color = { 0.30, 0.65, 1.00 }, text = "S" },
}
local ENEMY_COLORS = { { 1.0, 0.40, 0.60 }, { 1.0, 0.65, 0.20 }, { 0.75, 0.40, 1.0 } }

local frame, canvas, tileTex, itemTex, flameTex, bombTex, enemyTex, pl, hud, msg, msg2, shade
local map, items, revealed, flames, bombs, enemies, player
local state, level, lives, score, maxBombs, range, speedUps, deadT
local held, lastDir

local DIRS = { UP = { 0, -1 }, DOWN = { 0, 1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }
local DIR_LIST = { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } }

local function BombAt(x, y)
	for _, b in ipairs(bombs) do if b.x == x and b.y == y then return b end end
end

local function Free(x, y)
	return x >= 0 and y >= 0 and x < MW and y < MH and map[y][x] == FLOOR and not BombAt(x, y)
end

local function Tile(e) -- the tile an entity mostly stands on
	if e.moving and e.p >= 0.5 then return e.nx, e.ny end
	return e.tx, e.ty
end

local function PosOf(e)
	if not e.moving then return e.tx, e.ty end
	return e.tx + (e.nx - e.tx) * e.p, e.ty + (e.ny - e.ty) * e.p
end

local function Message()
	local show = state ~= "play"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then msg:SetText(L["Bombs"]) msg2:SetText(L["Space to start"])
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "next" then msg:SetText(string.format(L["Level %d"], level)) msg2:SetText(L["Space to start"])
	elseif state == "dead" then msg:SetText(L["Boom!"]) msg2:SetText("")
	elseif state == "over" then msg:SetText(L["Game over"]) msg2:SetText(L["Space to play again"]) end
end

local function NewEntity(x, y, speed)
	return { tx = x, ty = y, nx = x, ny = y, p = 0, moving = false, speed = speed, dx = 0, dy = 0 }
end

local function BuildLevel()
	map, items, revealed, flames, bombs, enemies = {}, {}, {}, {}, {}, {}
	local density = math.min(0.62, 0.42 + level * 0.02)
	local blocks = {}
	for y = 0, MH - 1 do
		map[y], items[y], revealed[y], flames[y] = {}, {}, {}, {}
		for x = 0, MW - 1 do
			local t = FLOOR
			if x == 0 or y == 0 or x == MW - 1 or y == MH - 1 or (x % 2 == 0 and y % 2 == 0) then
				t = WALL
			elseif not (x + y <= 4) and math.random() < density then
				t = BLOCK
				blocks[#blocks + 1] = { x, y }
			end
			map[y][x] = t
		end
	end
	-- hide the exit and the power-ups under blocks
	for i = #blocks, 2, -1 do local j = math.random(i) blocks[i], blocks[j] = blocks[j], blocks[i] end
	local hide = { "exit", "B", "F" }
	if level >= 2 then hide[#hide + 1] = "S" end
	if level % 2 == 1 then hide[#hide + 1] = (math.random() < 0.5) and "B" or "F" end
	for i, it in ipairs(hide) do
		local b = blocks[i]
		if b then items[b[2]][b[1]] = it end
	end
	-- enemies, away from the start
	local free = {}
	for y = 1, MH - 2 do for x = 1, MW - 2 do
		if map[y][x] == FLOOR and x + y >= 8 then free[#free + 1] = { x, y } end
	end end
	local n = math.min(2 + level, 8)
	for i = 1, n do
		if #free == 0 then break end
		local p = table.remove(free, math.random(#free))
		local kind = 1
		if level >= 3 and i % 3 == 0 then kind = 2 end
		if level >= 4 and i % 4 == 0 then kind = 3 end
		local e = NewEntity(p[1], p[2], kind == 2 and 2.8 or (kind == 3 and 2.2 or 1.8))
		e.kind = kind
		enemies[#enemies + 1] = e
	end
	player = NewEntity(1, 1, PLAYER_SPEED + speedUps * SPEED_UP)
	held, lastDir = {}, nil
end

local function NewGame()
	level, lives, score = 1, 3, 0
	maxBombs, range, speedUps = 1, 1, 0
	BuildLevel()
	state = "next"
	Message()
end

local function Explode(b, list)
	for i, o in ipairs(bombs) do if o == b then table.remove(bombs, i) break end end
	local function Burn(x, y) flames[y][x] = FLAME end
	Burn(b.x, b.y)
	for _, d in ipairs(DIR_LIST) do
		for k = 1, b.range do
			local x, y = b.x + d[1] * k, b.y + d[2] * k
			local t = map[y] and map[y][x]
			if t == nil or t == WALL then break end
			Burn(x, y)
			if t == BLOCK then
				map[y][x] = FLOOR
				if items[y][x] then revealed[y][x] = true end
				score = score + 10
				break
			end
			local other = BombAt(x, y)
			if other then list[#list + 1] = other end
		end
	end
end

local function PlaceBomb()
	if #bombs >= maxBombs then return end
	local x, y = Tile(player)
	if map[y][x] ~= FLOOR or BombAt(x, y) then return end
	bombs[#bombs + 1] = { x = x, y = y, t = FUSE, range = range }
end

local function Die()
	lives = lives - 1
	state, deadT = "dead", 1.5
	Message()
end

-- advance an entity; choose() is called whenever it stands on a tile
local function Advance(e, dt, choose)
	local left = dt
	for _ = 1, 3 do
		if not e.moving then
			local dx, dy = choose(e)
			if not dx then return end
			e.dx, e.dy = dx, dy
			e.nx, e.ny, e.p, e.moving = e.tx + dx, e.ty + dy, 0, true
		end
		e.p = e.p + e.speed * left
		if e.p < 1 then return end
		left = (e.p - 1) / e.speed
		e.tx, e.ty, e.p, e.moving = e.nx, e.ny, 0, false
	end
end

local function PlayerChoose(e)
	-- the last pressed key that's still held wins
	local key = lastDir and held[lastDir] and lastDir
	if not key then for k in pairs(held) do key = k break end end
	if not key then return nil end
	local d = DIRS[key]
	if Free(e.tx + d[1], e.ty + d[2]) then return d[1], d[2] end
	return nil
end

local function EnemyChoose(e)
	local opts = {}
	for _, d in ipairs(DIR_LIST) do
		if Free(e.tx + d[1], e.ty + d[2]) then opts[#opts + 1] = d end
	end
	if #opts == 0 then return nil end
	-- chasers head for the player half the time
	if e.kind == 3 and math.random() < 0.5 then
		local px, py = Tile(player)
		table.sort(opts, function(a, b)
			return math.abs(e.tx + a[1] - px) + math.abs(e.ty + a[2] - py) < math.abs(e.tx + b[1] - px) + math.abs(e.ty + b[2] - py)
		end)
		return opts[1][1], opts[1][2]
	end
	-- keep going straight most of the time, don't turn back unless stuck
	for _, d in ipairs(opts) do
		if d[1] == e.dx and d[2] == e.dy and math.random() < 0.75 then return d[1], d[2] end
	end
	local fwd = {}
	for _, d in ipairs(opts) do if not (d[1] == -e.dx and d[2] == -e.dy) then fwd[#fwd + 1] = d end end
	local pick = #fwd > 0 and fwd[math.random(#fwd)] or opts[1]
	return pick[1], pick[2]
end

local function Render(t)
	for y = 0, MH - 1 do
		for x = 0, MW - 1 do
			local tt = tileTex[y][x]
			local m = map[y][x]
			local c, hi
			if m == WALL then c, hi = COL.wall, COL.wallHi
			elseif m == BLOCK then c, hi = COL.block, COL.blockLine
			else c = ((x + y) % 2 == 0) and COL.floor or COL.floor2 end
			tt:SetColorTexture(c[1], c[2], c[3], 1)
			if hi then tt.hi:SetColorTexture(hi[1], hi[2], hi[3], 1) tt.hi:Show() else tt.hi:Hide() end
			-- items
			local it = items[y][x]
			local ix = itemTex[y][x]
			if it and revealed[y][x] and m == FLOOR then
				local def = ITEM[it]
				local a = 1
				if it == "exit" and #enemies > 0 then a = 0.45 end
				ix:SetColorTexture(def.color[1], def.color[2], def.color[3], a)
				ix.label:SetText(def.text)
				ix:Show() ix.label:Show()
				ix.door:SetShown(it == "exit")
			else
				ix:Hide() ix.label:Hide() ix.door:Hide()
			end
			-- flames
			local f = flames[y][x]
			local ft = flameTex[y][x]
			if f then
				local k = f / FLAME
				ft:SetColorTexture(COL.flame[1], COL.flame[2] * (0.6 + 0.4 * k), COL.flame[3], 0.85)
				ft.core:Show() ft:Show()
			else
				ft:Hide() ft.core:Hide()
			end
		end
	end
	for i, bt in ipairs(bombTex) do
		local b = bombs[i]
		if b then
			local pulse = 18 + math.sin(t * (b.t < 0.8 and 24 or 10)) * 2
			bt:SetSize(pulse, pulse)
			bt:SetPoint("CENTER", canvas, "TOPLEFT", b.x * TS + TS / 2, -(b.y * TS + TS / 2))
			bt.fuse:Show() bt:Show()
		else
			bt:Hide() bt.fuse:Hide()
		end
	end
	for i, et in ipairs(enemyTex) do
		local e = enemies[i]
		if e then
			local x, y = PosOf(e)
			local c = ENEMY_COLORS[e.kind]
			et:SetVertexColor(c[1], c[2], c[3], 1)
			et:SetPoint("CENTER", canvas, "TOPLEFT", x * TS + TS / 2, -(y * TS + TS / 2) + math.sin(t * 6 + i) * 1.5)
			et:Show() et.eyes:Show()
		else
			et:Hide() et.eyes:Hide()
		end
	end
	local px, py = PosOf(player)
	pl:SetPoint("CENTER", canvas, "TOPLEFT", px * TS + TS / 2, -(py * TS + TS / 2))
	pl:SetShown(state ~= "dead" or math.floor(t * 10) % 2 == 0)
	hud:SetText(string.format("%s %d   %s %d   %s %d   B %d  F %d", L["Level"], level, L["Lives"], math.max(lives, 0),
		L["Score"], score, maxBombs, range))
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	border:SetPoint("TOPLEFT", CX - 3, CY + 3)
	border:SetSize(MW * TS + 6, MH * TS + 6)
	ns.Box(border, ns.C.bg, ns.C.amber, 2)

	canvas = CreateFrame("Frame", nil, frame)
	canvas:SetPoint("TOPLEFT", CX, CY)
	canvas:SetSize(MW * TS, MH * TS)
	canvas:SetFrameLevel(border:GetFrameLevel() + 2)

	tileTex, itemTex, flameTex = {}, {}, {}
	for y = 0, MH - 1 do
		tileTex[y], itemTex[y], flameTex[y] = {}, {}, {}
		for x = 0, MW - 1 do
			local t = ns.Rect(canvas, ns.C.white, "BACKGROUND")
			t:SetSize(TS, TS)
			t:SetPoint("TOPLEFT", x * TS, -y * TS)
			t.hi = ns.Rect(canvas, ns.C.white, "BACKGROUND", 1)
			t.hi:SetPoint("TOPLEFT", t, "TOPLEFT", 0, -TS / 2 + 1)
			t.hi:SetSize(TS, 2)
			tileTex[y][x] = t

			local it = ns.Rect(canvas, ns.C.white, "BORDER")
			it:SetSize(TS - 6, TS - 6)
			it:SetPoint("CENTER", t, "CENTER")
			it.label = ns.Text(canvas, 11, ns.C.white)
			it.label:SetPoint("CENTER", t, "CENTER", 1, 0)
			it.door = ns.Rect(canvas, { 0.02, 0.05, 0.10 }, "BORDER", 1)
			it.door:SetSize(8, 12)
			it.door:SetPoint("BOTTOM", it, "BOTTOM", 0, 0)
			itemTex[y][x] = it

			local f = ns.Rect(canvas, COL.flame, "ARTWORK", 3)
			f:SetSize(TS, TS)
			f:SetPoint("TOPLEFT", x * TS, -y * TS)
			f.core = ns.Rect(canvas, COL.flameCore, "ARTWORK", 4)
			f.core:SetSize(TS - 12, TS - 12)
			f.core:SetPoint("CENTER", f, "CENTER")
			flameTex[y][x] = f
		end
	end

	bombTex = {}
	for i = 1, MAX_BOMBS do
		local b = ns.Disc(canvas, 18, { 0.08, 0.08, 0.12 }, "ARTWORK", 1)
		b.fuse = ns.Rect(canvas, { 1, 0.3, 0.2 }, "ARTWORK", 2)
		b.fuse:SetSize(4, 4)
		b.fuse:SetPoint("CENTER", b, "TOPRIGHT", -3, -3)
		bombTex[i] = b
	end

	enemyTex = {}
	for i = 1, 8 do
		local e = ns.Disc(canvas, 18, ns.C.white, "ARTWORK", 2)
		e.eyes = ns.Rect(canvas, { 0.05, 0.05, 0.10 }, "ARTWORK", 3)
		e.eyes:SetSize(10, 3)
		e.eyes:SetPoint("CENTER", e, "CENTER", 0, 2)
		enemyTex[i] = e
	end

	-- the player: a little bomber in white and blue
	pl = CreateFrame("Frame", nil, canvas)
	pl:SetSize(18, 20)
	pl:SetFrameLevel(canvas:GetFrameLevel() + 3)
	local head = ns.Disc(pl, 14, { 0.98, 0.98, 1.0 }, "ARTWORK")
	head:SetPoint("TOP", 0, 0)
	local face = ns.Rect(pl, { 1.0, 0.80, 0.60 }, "ARTWORK", 1)
	face:SetSize(8, 5) face:SetPoint("TOP", 0, -5)
	local eyes = ns.Rect(pl, { 0.05, 0.05, 0.1 }, "ARTWORK", 2)
	eyes:SetSize(6, 2) eyes:SetPoint("TOP", 0, -6)
	local body = ns.Rect(pl, { 0.25, 0.45, 1.0 }, "ARTWORK")
	body:SetSize(12, 7) body:SetPoint("BOTTOM", 0, 0)
	local knob = ns.Rect(pl, { 1, 0.4, 0.6 }, "ARTWORK", 1)
	knob:SetSize(4, 4) knob:SetPoint("BOTTOM", head, "TOP", 0, -2)

	hud = ns.Text(frame, 11, ns.C.amber)
	hud:SetPoint("TOPLEFT", CX, -10)

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(canvas:GetFrameLevel() + 8)
	shade = ns.Rect(over, { 0, 0, 0, 0.7 }, "BACKGROUND")
	shade:SetPoint("TOPLEFT", CX, CY - MH * TS / 2 + 35)
	shade:SetSize(MW * TS, 70)
	msg = ns.Text(over, 16, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -14)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -10)
	return frame
end

local clock = 0

function G.Start()
	level, lives, score = 1, 3, 0
	maxBombs, range, speedUps = 1, 1, 0
	BuildLevel()
	state = "ready"
	Render(0)
	Message()
end

function G.Pause()
	held = {}
	if state == "play" then state = "pause" Message() end
end

function G.Stop()
	held = {}
	state = "ready"
end

function G.Update(dt)
	clock = clock + dt
	if state == "dead" then
		deadT = deadT - dt
		if deadT <= 0 then
			if lives <= 0 then state = "over" else BuildLevel() state = "next" end
			Message()
		end
	end
	if state ~= "play" then Render(clock) return end

	-- flames fade
	for y = 0, MH - 1 do for x = 0, MW - 1 do
		local f = flames[y][x]
		if f then f = f - dt flames[y][x] = f > 0 and f or nil end
	end end

	-- bombs: fuse, then chain explosions
	local boom = {}
	for _, b in ipairs(bombs) do
		b.t = b.t - dt
		if b.t <= 0 then boom[#boom + 1] = b end
	end
	while #boom > 0 do
		local b = table.remove(boom, 1)
		if BombAt(b.x, b.y) == b then Explode(b, boom) end
	end

	Advance(player, dt, PlayerChoose)
	for _, e in ipairs(enemies) do Advance(e, dt, EnemyChoose) end

	-- enemies caught in the flames
	for i = #enemies, 1, -1 do
		local x, y = Tile(enemies[i])
		if flames[y][x] then table.remove(enemies, i) score = score + 100 * level end
	end

	-- power-ups and the exit
	local px, py = Tile(player)
	local it = items[py][px]
	if it and revealed[py][px] and map[py][px] == FLOOR then
		if it == "B" then maxBombs = math.min(MAX_BOMBS, maxBombs + 1) items[py][px] = nil score = score + 50
		elseif it == "F" then range = math.min(MAX_RANGE, range + 1) items[py][px] = nil score = score + 50
		elseif it == "S" then
			if speedUps < MAX_SPEED_UPS then speedUps = speedUps + 1 player.speed = PLAYER_SPEED + speedUps * SPEED_UP end
			items[py][px] = nil score = score + 50
		elseif it == "exit" and #enemies == 0 and not player.moving then
			level = level + 1
			score = score + 500
			BuildLevel()
			state = "next"
			Message()
			Render(clock)
			return
		end
	end

	-- dangers
	if flames[py][px] then Die() Render(clock) return end
	local ax, ay = PosOf(player)
	for _, e in ipairs(enemies) do
		local ex, ey = PosOf(e)
		if math.abs(ex - ax) < 0.65 and math.abs(ey - ay) < 0.65 then Die() break end
	end
	Render(clock)
end

local ALIAS = { W = "UP", S = "DOWN", A = "LEFT", D = "RIGHT" }

function G.KeyDown(key)
	key = ALIAS[key] or key
	if DIRS[key] then
		held[key] = true
		lastDir = key
		return true
	end
	if key == "SPACE" or key == "ENTER" then
		if state == "ready" or state == "over" then NewGame()
		elseif state == "next" or state == "pause" then state = "play" Message()
		elseif state == "play" then PlaceBomb() end
		return true
	end
	if key == "P" then
		if state == "play" then state = "pause" held = {} Message()
		elseif state == "pause" then state = "play" Message() end
		return true
	end
	return false
end

function G.KeyUp(key)
	key = ALIAS[key] or key
	held[key] = nil
end

ns.RegisterGame("bombs", G)
