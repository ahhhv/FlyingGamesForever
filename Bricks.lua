-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Bricks: break your way through five dungeons, two levels each and then the
-- boss: Edwin VanCleef, Archmage Arugal, Herod, Emperor Thaurissan, Ragnaros.
-- Bosses move, throw bolts that stun your paddle and need many hits.
-- Bricks: plain (1-3 hits), iron (unbreakable), powder kegs (explode around
-- them) and cursed ones that grow back. Capsules are spells: Fireball (ball
-- burns through), Frost Nova (slow ball), Blessing of Protection (one save on
-- the floor), Arcane Missiles (the paddle shoots), Arcane Explosion (more
-- balls), Divine Shield (long paddle) and Reincarnation (extra life).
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
local BALL_SPEED, SPEED_PER_LEVEL, SLOW = 225, 12, 0.65
local MAX_BALLS = 6
local DROP_CHANCE, CAPSULE_SPEED = 0.15, 95
local SPELL_TIME = { long = 15, slow = 10, fire = 8, laser = 9 }
local REGROW = 8
local BOSSES = "Interface\\AddOns\\FlyingGamesForever\\Media\\Bricks\\Bosses"

local G = { name = "Bricks", desc = "Break through five dungeons and their bosses.",
	help = "Left/Right, A/D or mouse: move   Space: launch / shoot   P: pause" }

-- "." empty, "1".."3" hits, "#" iron, "X" powder keg, "C" cursed (grows back)
local DUNGEONS = {
	{ name = "The Deadmines", bg = { 0.12, 0.09, 0.06 }, hp = { { 0.62, 0.42, 0.22 }, { 0.55, 0.55, 0.6 }, { 0.8, 0.65, 0.3 } },
		boss = { name = "Edwin VanCleef", x = 0, hp = 14, rows = { "..........", "1111111111" } },
		levels = {
			{ "1111111111", "1111111111", "2X222222X2", "1111111111", "1111111111" },
			{ "##......##", "1X1.11.1X1", "2222222222", "1111111111", "11X1111X11", "1111111111" },
		} },
	{ name = "Shadowfang Keep", bg = { 0.08, 0.08, 0.12 }, hp = { { 0.45, 0.45, 0.55 }, { 0.5, 0.35, 0.65 }, { 0.7, 0.7, 0.8 } },
		boss = { name = "Archmage Arugal", x = 25, hp = 18, rows = { "..........", "C1C1C1C1C1" } },
		levels = {
			{ "2222222222", "1C1C1C1C1C", "1111111111", "C1C1C1C1C1", "2222222222" },
			{ "#2222222#.", "#1CCCCC1#.", "#1111111#.", ".#11111#..", "..#C1C#...", "...#1#...." },
		} },
	{ name = "Scarlet Monastery", bg = { 0.14, 0.05, 0.05 }, hp = { { 0.85, 0.2, 0.2 }, { 0.92, 0.9, 0.85 }, { 0.95, 0.75, 0.2 } },
		boss = { name = "Herod", x = 50, hp = 22, rows = { "..........", "2121212121", "#........#" } },
		levels = {
			{ "...3333...", "..222222..", ".11111111.", "1111111111", ".11111111.", "..222222..", "...3333..." },
			{ "3.3.3.3.3.", "2222222222", "1X1X1X1X1X", "##..##..##", "1111111111", "2222222222" },
		} },
	{ name = "Blackrock Depths", bg = { 0.1, 0.07, 0.06 }, hp = { { 0.4, 0.33, 0.3 }, { 0.85, 0.45, 0.15 }, { 0.95, 0.3, 0.1 } },
		boss = { name = "Emperor Thaurissan", x = 75, hp = 26, rows = { "..........", "X2X2X2X2X2", "##......##" } },
		levels = {
			{ "#33333333#", "#2......2#", "#2.1111.2#", "#2.1XX1.2#", "#2.1111.2#", "#2......2#", "####..####" },
			{ "2X2X2X2X2X", "3333333333", "1C1C1C1C1C", "##2##2##2#", "1111111111" },
		} },
	{ name = "Molten Core", bg = { 0.16, 0.05, 0.02 }, hp = { { 0.95, 0.5, 0.1 }, { 0.9, 0.25, 0.05 }, { 1, 0.85, 0.3 } },
		boss = { name = "Ragnaros", x = 100, hp = 32, rows = { "..........", "3X3X3X3X3X", "#..####..#" } },
		levels = {
			{ "X3X3X3X3X3", "2222222222", "C2C2C2C2C2", "#3#3#3#3#3", "2222222222", "3333333333" },
			{ "3333333333", "3X3XX3X3X3", "#22222222#", "#2CCCCCC2#", "#22222222#", "##########" },
		} },
}
local IRON = { 0.32, 0.34, 0.4 }
local KEG = { 0.8, 0.2, 0.15 }
local CURSE = { 0.35, 0.8, 0.35 }

local SPELLS = {
	{ id = "fire", name = "Fireball", icon = "Interface\\Icons\\Spell_Fire_FlameBolt", color = { 1, 0.45, 0.1 } },
	{ id = "slow", name = "Frost Nova", icon = "Interface\\Icons\\Spell_Frost_FrostNova", color = { 0.5, 0.8, 1 } },
	{ id = "save", name = "Blessing of Protection", icon = "Interface\\Icons\\Spell_Holy_SealOfProtection", color = { 1, 0.9, 0.5 } },
	{ id = "laser", name = "Arcane Missiles", icon = "Interface\\Icons\\Spell_Nature_StarFall", color = { 0.8, 0.5, 1 } },
	{ id = "multi", name = "Arcane Explosion", icon = "Interface\\Icons\\Spell_Nature_WispSplode", color = { 0.6, 0.6, 1 } },
	{ id = "long", name = "Divine Shield", icon = "Interface\\Icons\\Spell_Holy_DivineIntervention", color = { 1, 0.95, 0.6 } },
	{ id = "life", name = "Reincarnation", icon = "Interface\\Icons\\Spell_Nature_Reincarnation", color = { 0.4, 1, 0.5 } },
}

local frame, canvas, bgT, paddle, paddleTrim, brickTex, ballTex, capTex, missileTex, saveT, bossTex, boltTex
local bossBar, bossBarBack, hud, popup, msg, msg2, shade
local state, level, lives, score, popupT
local bricks, left, balls, caps, missiles, bolts, boss
local px, pw, longT, slowT, fireT, laserT, saveOn, stunT, missileT
local keyL, keyR, lastMouseX

local function Dungeon() return DUNGEONS[math.floor((level - 1) / 3) % #DUNGEONS + 1] end
local function IsBoss() return level % 3 == 0 end
local function Loop() return math.floor((level - 1) / (3 * #DUNGEONS)) end   -- after Molten Core it starts again, tougher

local function Speed()
	return (BALL_SPEED + (level - 1) * SPEED_PER_LEVEL * 0.5 + Loop() * 30) * (slowT > 0 and SLOW or 1)
end

local function Popup(text) popup:SetText(text) popupT = 1.8 end

local function AddRow(r, row, rowIndex)
	for c = 1, COLS do
		local ch = row:sub(c, c)
		local kind, hp = "plain", tonumber(ch)
		if ch == "#" then kind, hp = "iron", -1
		elseif ch == "X" then kind, hp = "keg", 1
		elseif ch == "C" then kind, hp = "curse", 2 end
		if hp then
			if hp > 0 and kind == "plain" then hp = math.min(3, hp + Loop()) end
			if hp > 0 then left = left + 1 end
			bricks[#bricks + 1] = { x = (c - 1) * (BW + GAP), y = TOP + (rowIndex - 1) * (BH + GAP), hp = hp, max = hp, kind = kind }
		end
	end
end

local function LoadLevel()
	bricks, left, bolts = {}, 0, {}
	boss = nil
	local d = Dungeon()
	if IsBoss() then
		local b = d.boss
		local hp = b.hp + Loop() * 10
		boss = { name = b.name, sx = b.x, x = W / 2 - 48, y = 6, w = 96, h = 64, vx = 60, hp = hp, max = hp, flash = 0, shotT = 2.5 }
		for r, row in ipairs(b.rows) do AddRow(r, row, r + 4) end
	else
		local rows = d.levels[(level - 1) % 3 + 1]
		for r, row in ipairs(rows) do AddRow(r, row, r) end
	end
	bgT:SetColorTexture(d.bg[1], d.bg[2], d.bg[3], 1)
end

local function ResetBall()
	balls = { { x = px + pw / 2 - BALL / 2, y = PADDLE_Y - BALL - 1, vx = 0, vy = 0, stuck = true } }
end

local function ResetPaddle()
	pw, longT, slowT, fireT, laserT, stunT, missileT = PW, 0, 0, 0, 0, 0, 0
	px = W / 2 - pw / 2
	caps, missiles = {}, {}
end

local function Launch(b)
	local a = math.rad(math.random(-35, 35))
	local s = Speed()
	b.vx, b.vy, b.stuck = math.sin(a) * s, -math.cos(a) * s, false
end

local function LevelTitle()
	local d = Dungeon()
	if IsBoss() then return string.format(L["%s: %s"], L[d.name], L[d.boss.name]) end
	return string.format(L["%s %d/2"], L[d.name], (level - 1) % 3 + 1)
end

local function Message()
	local show = state ~= "play"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "ready" then msg:SetText(L["Bricks"]) msg2:SetText(L["Space to start"])
	elseif state == "pause" then msg:SetText(L["Paused"]) msg2:SetText("")
	elseif state == "next" then msg:SetText(LevelTitle()) msg2:SetText(L["Space to start"])
	elseif state == "over" then msg:SetText(L["Game over"]) msg2:SetText(L["Space to play again"]) end
end

local function NewGame()
	level, lives, score, saveOn = 1, 3, 0, false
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

local function Catch(sp)
	Popup(L[sp.name])
	ns.Sound("PowerUp")
	if sp.id == "long" then pw = PW_LONG longT = SPELL_TIME.long px = math.max(0, math.min(W - pw, px - (PW_LONG - PW) / 2))
	elseif sp.id == "slow" then slowT = SPELL_TIME.slow for _, b in ipairs(balls) do Normalize(b) end
	elseif sp.id == "fire" then fireT = SPELL_TIME.fire
	elseif sp.id == "laser" then laserT = SPELL_TIME.laser
	elseif sp.id == "save" then saveOn = true
	elseif sp.id == "life" then lives = math.min(9, lives + 1)
	elseif sp.id == "multi" then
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

local HitBrick
local function Explode(br)
	-- a powder keg takes its neighbours with it
	for _, o in ipairs(bricks) do
		if o ~= br and o.hp > 0 and math.abs(o.x - br.x) <= BW + GAP and math.abs(o.y - br.y) <= BH + GAP then
			o.hp = 1
			HitBrick(o)
		end
	end
	ns.Sound("Boom")
end

HitBrick = function(br, burn)
	if br.hp <= 0 then return end
	br.hp = burn and 0 or br.hp - 1
	score = score + 10
	if br.hp == 0 then
		left = left - 1
		score = score + 20 * math.min(level, 10)
		-- cursed bricks grow back once
		if br.kind == "curse" and not br.regrown then br.regrow, br.regrown = REGROW, true end
		if #caps < 5 and math.random() < DROP_CHANCE then
			caps[#caps + 1] = { x = br.x + BW / 2 - 9, y = br.y, spell = SPELLS[math.random(#SPELLS)] }
		end
		if br.kind == "keg" then Explode(br) end
	end
end

local function HitBoss(dmg)
	boss.hp = boss.hp - dmg
	boss.flash = 0.12
	score = score + 25
	ns.Sound("Shoot")
	if boss.hp <= 0 then
		score = score + 1500 + 300 * math.floor(level / 3)
		Popup(string.format(L["%s defeated!"], L[boss.name]))
		ns.Sound("Win")
		boss = nil
	end
end

-- move one ball by a small step and bounce it
local function StepBall(b, dt)
	b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
	if b.x < 0 then b.x, b.vx = 0, math.abs(b.vx) end
	if b.x > W - BALL then b.x, b.vx = W - BALL, -math.abs(b.vx) end
	if b.y < 0 then b.y, b.vy = 0, math.abs(b.vy) end

	-- Blessing of Protection: one bounce off the floor
	if saveOn and b.vy > 0 and b.y + BALL >= H - 4 then
		saveOn = false
		b.y, b.vy = H - 4 - BALL, -math.abs(b.vy)
		ns.Sound("PowerUp")
	end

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

	-- the boss
	if boss and b.x + BALL > boss.x + 8 and b.x < boss.x + boss.w - 8 and b.y + BALL > boss.y and b.y < boss.y + boss.h - 4 then
		local cx, cy = boss.x + boss.w / 2, boss.y + boss.h / 2
		if math.abs((b.x - cx) / boss.w) > math.abs((b.y - cy) / boss.h) then
			b.vx = b.x < cx and -math.abs(b.vx) or math.abs(b.vx)
		else
			b.vy = b.y < cy and -math.abs(b.vy) or math.abs(b.vy)
		end
		HitBoss(fireT > 0 and 2 or 1)
		return
	end

	-- bricks: bounce on the side with the smallest overlap (a Fireball burns through)
	for _, br in ipairs(bricks) do
		if br.hp ~= 0 and b.x + BALL > br.x and b.x < br.x + BW and b.y + BALL > br.y and b.y < br.y + BH then
			if fireT > 0 and br.hp > 0 then
				HitBrick(br, true)
			else
				local ox = math.min(b.x + BALL - br.x, br.x + BW - b.x)
				local oy = math.min(b.y + BALL - br.y, br.y + BH - b.y)
				if ox < oy then
					b.vx = (b.x + BALL / 2 < br.x + BW / 2) and -math.abs(b.vx) or math.abs(b.vx)
				else
					b.vy = (b.y + BALL / 2 < br.y + BH / 2) and -math.abs(b.vy) or math.abs(b.vy)
				end
				HitBrick(br)
			end
			return
		end
	end
end

local function BrickColor(br)
	if br.kind == "iron" then return IRON end
	if br.kind == "keg" then return KEG end
	if br.kind == "curse" then return br.hp == 1 and { 0.25, 0.55, 0.25 } or CURSE end
	return Dungeon().hp[math.max(1, math.min(3, br.hp))]
end

local function Render()
	if stunT > 0 then paddle:SetColorTexture(0.5, 0.75, 1, 1) else paddle:SetColorTexture(0.75, 0.77, 0.82, 1) end
	paddle:SetSize(pw, PH)
	paddle:SetPoint("TOPLEFT", canvas, "TOPLEFT", px, -PADDLE_Y)
	paddleTrim:SetSize(pw, 2)
	paddleTrim:SetPoint("TOPLEFT", canvas, "TOPLEFT", px, -PADDLE_Y)
	paddleTrim:SetColorTexture(laserT > 0 and 0.8 or 0.95, laserT > 0 and 0.5 or 0.8, laserT > 0 and 1 or 0.3, 1)
	for i, t in ipairs(brickTex) do
		local br = bricks[i]
		if br and br.hp ~= 0 then
			local c = BrickColor(br)
			t.body:SetColorTexture(c[1], c[2], c[3], 1)
			t.shine:SetColorTexture(math.min(1, c[1] + 0.3), math.min(1, c[2] + 0.3), math.min(1, c[3] + 0.3), 1)
			t.shade:SetColorTexture(c[1] * 0.55, c[2] * 0.55, c[3] * 0.55, 1)
			t.body:SetPoint("TOPLEFT", canvas, "TOPLEFT", br.x, -br.y)
			t.mark:SetShown(br.kind == "keg")
			t.body:Show() t.shine:Show() t.shade:Show()
		else
			t.body:Hide() t.shine:Hide() t.shade:Hide() t.mark:Hide()
		end
	end
	for i, t in ipairs(ballTex) do
		local b = balls[i]
		if b then
			if fireT > 0 then t:SetVertexColor(1, 0.55, 0.15, 1) else t:SetVertexColor(1, 1, 1, 1) end
			t:SetPoint("TOPLEFT", canvas, "TOPLEFT", b.x - 1, -b.y + 1) t:Show()
		else t:Hide() end
	end
	for i, t in ipairs(capTex) do
		local c = caps[i]
		if c then
			if c.spell.icon then t.icon:SetTexture(c.spell.icon) t.icon:Show() else t.icon:Hide() end
			t.edge:SetColorTexture(c.spell.color[1], c.spell.color[2], c.spell.color[3], 1)
			t:SetPoint("TOPLEFT", canvas, "TOPLEFT", c.x, -c.y)
			t:Show()
		else
			t:Hide()
		end
	end
	for i, t in ipairs(missileTex) do
		local m = missiles[i]
		if m then t:SetPoint("TOPLEFT", canvas, "TOPLEFT", m.x - 1, -m.y) t:Show() else t:Hide() end
	end
	for i, t in ipairs(boltTex) do
		local m = bolts[i]
		if m then t:SetPoint("CENTER", canvas, "TOPLEFT", m.x, -m.y) t:Show() else t:Hide() end
	end
	saveT:SetShown(saveOn)
	if boss then
		bossTex:SetTexCoord(boss.sx / 128, (boss.sx + 24) / 128, 0, 16 / 64)
		bossTex:SetPoint("TOPLEFT", canvas, "TOPLEFT", boss.x, -boss.y)
		bossTex:SetVertexColor(1, boss.flash > 0 and 0.5 or 1, boss.flash > 0 and 0.5 or 1, 1)
		bossTex:Show()
		bossBarBack:Show() bossBar:Show()
		bossBar:SetWidth(math.max(1, 160 * boss.hp / boss.max))
	else
		bossTex:Hide() bossBarBack:Hide() bossBar:Hide()
	end
	local spells = {}
	if fireT > 0 then spells[#spells + 1] = L["Fireball"] end
	if laserT > 0 then spells[#spells + 1] = L["Arcane Missiles"] end
	if slowT > 0 then spells[#spells + 1] = L["Frost Nova"] end
	hud:SetText(string.format("%s     %s %d     %s %d", LevelTitle(), L["Lives"], lives, L["Score"], score)
		.. (#spells > 0 and ("\n" .. table.concat(spells, "  ")) or ""))
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	border:SetSize(W + 6, H + 6)
	border:SetPoint("TOP", 0, -30)
	ns.Box(border, ns.C.bg, ns.C.amber, 2)
	-- spells whose icon this client doesn't have show as a plain coloured capsule
	for _, sp in ipairs(SPELLS) do
		if GetFileIDFromPath and not GetFileIDFromPath(sp.icon) then sp.icon = nil end
	end

	canvas = CreateFrame("Frame", nil, border)
	canvas:SetSize(W, H)
	canvas:SetPoint("CENTER")
	canvas:SetFrameLevel(border:GetFrameLevel() + 2)
	if canvas.SetClipsChildren then canvas:SetClipsChildren(true) end
	bgT = canvas:CreateTexture(nil, "BACKGROUND")
	bgT:SetAllPoints()

	hud = ns.Text(frame, 10, ns.C.amber)
	hud:SetPoint("TOP", 0, -4)
	popup = ns.Text(canvas, 13, ns.C.white)
	popup:SetPoint("CENTER", canvas, "CENTER", 0, -30)

	brickTex = {}
	for i = 1, COLS * 8 do
		local body = ns.Rect(canvas, ns.C.white, "ARTWORK")
		body:SetSize(BW, BH)
		local shine = ns.Rect(canvas, ns.C.white, "ARTWORK", 1)
		shine:SetPoint("TOPLEFT", body, "TOPLEFT")
		shine:SetPoint("TOPRIGHT", body, "TOPRIGHT")
		shine:SetHeight(2)
		local sh = ns.Rect(canvas, ns.C.white, "ARTWORK", 1)
		sh:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT")
		sh:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT")
		sh:SetHeight(2)
		local mark = ns.Rect(canvas, { 1, 0.85, 0.3 }, "ARTWORK", 2)
		mark:SetSize(6, 6)
		mark:SetPoint("CENTER", body, "CENTER")
		brickTex[i] = { body = body, shine = shine, shade = sh, mark = mark }
	end

	bossTex = canvas:CreateTexture(nil, "ARTWORK", nil, 1)
	bossTex:SetTexture(BOSSES, nil, nil, "NEAREST")
	bossTex:SetSize(96, 64)
	bossTex:Hide()
	bossBarBack = ns.Rect(canvas, { 0.1, 0.1, 0.1, 0.9 }, "OVERLAY")
	bossBarBack:SetPoint("TOP", canvas, "TOP", 0, -1) bossBarBack:SetSize(164, 5)
	bossBar = ns.Rect(canvas, { 0.9, 0.2, 0.2 }, "OVERLAY", 1)
	bossBar:SetPoint("LEFT", bossBarBack, "LEFT", 2, 0) bossBar:SetHeight(2)

	paddle = ns.Rect(canvas, ns.C.white, "ARTWORK", 2)
	paddleTrim = ns.Rect(canvas, ns.C.white, "ARTWORK", 3)
	saveT = ns.Rect(canvas, { 1, 0.9, 0.5, 0.8 }, "ARTWORK", 2)
	saveT:SetPoint("BOTTOMLEFT", 0, 1) saveT:SetSize(W, 3)
	ballTex = {}
	for i = 1, MAX_BALLS do
		local b = canvas:CreateTexture(nil, "ARTWORK", nil, 4)
		b:SetTexture(ns.CIRCLE)
		b:SetSize(BALL + 2, BALL + 2)
		ballTex[i] = b
	end
	capTex = {}
	for i = 1, 5 do
		local c = CreateFrame("Frame", nil, canvas)
		c:SetSize(18, 18)
		c:SetFrameLevel(canvas:GetFrameLevel() + 3)
		c.edge = c:CreateTexture(nil, "BACKGROUND")
		c.edge:SetAllPoints()
		c.icon = c:CreateTexture(nil, "ARTWORK")
		c.icon:SetPoint("TOPLEFT", 1, -1) c.icon:SetPoint("BOTTOMRIGHT", -1, 1)
		c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		c:Hide()
		capTex[i] = c
	end
	missileTex = {}
	for i = 1, 8 do missileTex[i] = ns.Rect(canvas, { 0.85, 0.55, 1 }, "ARTWORK", 5) missileTex[i]:SetSize(3, 9) missileTex[i]:Hide() end
	boltTex = {}
	for i = 1, 6 do
		local t = canvas:CreateTexture(nil, "ARTWORK", nil, 5)
		t:SetTexture(ns.CIRCLE)
		t:SetSize(9, 9)
		t:SetVertexColor(0.6, 0.85, 1, 1)
		t:Hide()
		boltTex[i] = t
	end

	shade = ns.Rect(canvas, { 0, 0, 0, 0.7 }, "OVERLAY", -1)
	shade:SetPoint("LEFT", 0, -40) shade:SetPoint("RIGHT", 0, -40) shade:SetHeight(70)
	msg = ns.Text(canvas, 15, ns.C.pink)
	msg:SetPoint("TOP", shade, "TOP", 0, -14)
	msg2 = ns.Text(canvas, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -10)
	return frame
end

function G.Start()
	level, lives, score, saveOn = 1, 3, 0, false
	ResetPaddle()
	LoadLevel()
	ResetBall()
	keyL, keyR, lastMouseX = false, false, nil
	state = "ready"
	Render()
	Message()
end

function G.Pause()
	keyL, keyR = false, false
	if state == "play" then state = "pause" Message() end
end

function G.Stop()
	keyL, keyR = false, false
	state = "ready"
end
function G.Restart() NewGame() end
function G.IsOver() return state == "ready" or state == "over" end

local function MouseX()
	return (ns.Cursor(canvas))
end

local function ShootMissiles()
	if laserT <= 0 or missileT > 0 or #missiles > 6 then return end
	missileT = 0.3
	missiles[#missiles + 1] = { x = px + 4, y = PADDLE_Y - 8 }
	missiles[#missiles + 1] = { x = px + pw - 4, y = PADDLE_Y - 8 }
	ns.Sound("Shoot")
end

function G.Update(dt)
	if popupT and popupT > 0 then popupT = popupT - dt end
	popup:SetShown(popupT and popupT > 0)
	if state ~= "play" then return end

	-- paddle: keys, or the mouse when it moves over the board (not while stunned)
	stunT = math.max(0, stunT - dt)
	if stunT <= 0 then
		local dir = (keyR and 1 or 0) - (keyL and 1 or 0)
		if dir ~= 0 then
			px = px + dir * PADDLE_SPEED * dt
			lastMouseX = MouseX()
		else
			local mx = MouseX()
			if mx and lastMouseX and math.abs(mx - lastMouseX) > 0.5 then px = mx - pw / 2 end
			lastMouseX = mx
		end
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
	fireT, laserT, missileT = math.max(0, fireT - dt), math.max(0, laserT - dt), math.max(0, missileT - dt)

	-- cursed bricks grow back
	for _, br in ipairs(bricks) do
		if br.regrow then
			br.regrow = br.regrow - dt
			if br.regrow <= 0 then
				br.regrow = nil
				if left > 0 then br.hp = br.max left = left + 1 end
			end
		end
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

	-- Arcane Missiles
	for i = #missiles, 1, -1 do
		local m = missiles[i]
		m.y = m.y - 420 * dt
		local gone = m.y < 0
		if not gone and boss and m.x > boss.x + 8 and m.x < boss.x + boss.w - 8 and m.y < boss.y + boss.h - 4 then
			HitBoss(1) gone = true
		end
		if not gone then
			for _, br in ipairs(bricks) do
				if br.hp ~= 0 and m.x >= br.x and m.x <= br.x + BW and m.y >= br.y and m.y <= br.y + BH then
					HitBrick(br) gone = true break
				end
			end
		end
		if gone then table.remove(missiles, i) end
	end

	-- the boss walks and throws bolts that stun the paddle
	if boss then
		boss.flash = math.max(0, boss.flash - dt)
		boss.x = boss.x + boss.vx * dt
		if boss.x < 0 then boss.x, boss.vx = 0, math.abs(boss.vx) end
		if boss.x > W - boss.w then boss.x, boss.vx = W - boss.w, -math.abs(boss.vx) end
		boss.shotT = boss.shotT - dt
		if boss.shotT <= 0 and #bolts < 4 then
			boss.shotT = math.max(1.1, 2.4 - Loop() * 0.4 - (level / 3) * 0.1)
			bolts[#bolts + 1] = { x = boss.x + boss.w / 2, y = boss.y + boss.h }
			ns.Sound("Shoot")
		end
	end
	for i = #bolts, 1, -1 do
		local m = bolts[i]
		m.y = m.y + 150 * dt
		if m.y >= PADDLE_Y - 2 and m.y <= PADDLE_Y + PH + 2 and m.x >= px - 3 and m.x <= px + pw + 3 then
			stunT = 1.5
			Popup(L["Stunned!"])
			table.remove(bolts, i)
		elseif m.y > H then
			table.remove(bolts, i)
		end
	end

	-- capsules
	for i = #caps, 1, -1 do
		local c = caps[i]
		c.y = c.y + CAPSULE_SPEED * dt
		if c.y + 18 >= PADDLE_Y and c.y <= PADDLE_Y + PH and c.x + 18 >= px and c.x <= px + pw then
			Catch(c.spell)
			table.remove(caps, i)
		elseif c.y > H then
			table.remove(caps, i)
		end
	end

	local cleared = IsBoss() and not boss or (not IsBoss() and left <= 0)
	if #balls == 0 then
		lives = lives - 1
		if lives <= 0 then
			state = "over"
		else
			ResetPaddle()
			ResetBall()
		end
		Message()
	elseif cleared then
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
			local any = false
			for _, b in ipairs(balls) do if b.stuck then Launch(b) any = true end end
			if not any then ShootMissiles() end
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
