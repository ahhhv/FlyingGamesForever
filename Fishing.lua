-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Fishing: cast, wait for the bite, strike in time, then reel the fish in by
-- keeping it inside your bar. Every species you land goes into the fish book
-- (FlyingGamesForeverDB.fish).
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local W, H = 356, 236             -- the scene
local SX, SY = (ns.AREA_W - W) / 2, -6
local WATER_Y = 84                -- where the water starts (from the top of the scene)
local ROD = { 44, 70 }            -- rod tip
local BAR_H, BAR_W = 190, 24      -- the reel bar
local CAST_TIME = 0.6

local G = { name = "Fishing", desc = "Cast, strike in time and reel it in.",
	help = "Space or click: cast, strike and hold to reel   B: fish book" }

-- rarity: chance (weight), strike window, reel bar size, how lively the fish is, colour
local RARITY = {
	common    = { w = 60,  window = 1.00, zone = 66, speed = 0.8, gain = 0.42, color = { 0.92, 0.92, 0.92 } },
	uncommon  = { w = 27,  window = 0.85, zone = 56, speed = 1.15, gain = 0.36, color = { 0.12, 1.00, 0.00 } },
	rare      = { w = 10,  window = 0.70, zone = 48, speed = 1.55, gain = 0.30, color = { 0.00, 0.44, 0.87 } },
	epic      = { w = 2.4, window = 0.60, zone = 40, speed = 1.95, gain = 0.26, color = { 0.64, 0.21, 0.93 } },
	legendary = { w = 0.6, window = 0.50, zone = 34, speed = 2.35, gain = 0.22, color = { 1.00, 0.50, 0.00 } },
}

-- the species (id, name, rarity, weight range in kg, colour of the fish)
local FISH = {
	{ "smallfish", "Brilliant Smallfish", "common", 0.1, 0.4, { 0.95, 0.85, 0.40 } },
	{ "mudsnapper", "Longjaw Mud Snapper", "common", 0.3, 1.2, { 0.55, 0.45, 0.30 } },
	{ "catfish", "Bristle Whisker Catfish", "common", 0.5, 2.0, { 0.50, 0.55, 0.45 } },
	{ "albacore", "Rainbow Fin Albacore", "common", 0.8, 3.0, { 0.45, 0.80, 0.95 } },
	{ "cod", "Rockscale Cod", "common", 1.0, 4.0, { 0.60, 0.60, 0.65 } },
	{ "yellowtail", "Spotted Yellowtail", "uncommon", 1.0, 3.5, { 1.00, 0.85, 0.20 } },
	{ "trout", "Mithril Head Trout", "uncommon", 0.8, 2.5, { 0.70, 0.80, 0.90 } },
	{ "blackmouth", "Oily Blackmouth", "uncommon", 0.6, 2.0, { 0.25, 0.25, 0.30 } },
	{ "firefin", "Firefin Snapper", "uncommon", 0.6, 2.2, { 1.00, 0.40, 0.20 } },
	{ "deviate", "Deviate Fish", "uncommon", 0.4, 1.5, { 0.55, 0.90, 0.40 } },
	{ "eel", "Stonescale Eel", "rare", 1.5, 5.0, { 0.45, 0.50, 0.45 } },
	{ "nightfin", "Nightfin Snapper", "rare", 1.0, 3.5, { 0.30, 0.30, 0.70 } },
	{ "salmon", "Sunscale Salmon", "rare", 2.0, 6.0, { 1.00, 0.60, 0.45 } },
	{ "lobster", "Darkclaw Lobster", "rare", 0.8, 2.5, { 0.75, 0.15, 0.15 } },
	{ "pinchy", "Mr. Pinchy", "epic", 1.2, 1.2, { 0.95, 0.30, 0.25 } },
	{ "ironjaw", "Old Ironjaw", "legendary", 8.0, 14.0, { 0.55, 0.58, 0.62 } },
}

local frame, scene, line, bobber, ripple, statusText, sessionText, bar, zone, fishMark, progBg, prog
local card, cardFish, cardName, cardInfo, cardNew, book, bookCells
local state, timer, target, nibbleT, fish, hold, zoneY, zoneV, fishY, fishTarget, fishT, progress, caughtThisTrip, clock

local function Book()
	FlyingGamesForeverDB.fish = FlyingGamesForeverDB.fish or {}
	return FlyingGamesForeverDB.fish
end

local function PickFish()
	-- weight per species = rarity weight shared among the species of that rarity
	local count = {}
	for _, f in ipairs(FISH) do count[f[3]] = (count[f[3]] or 0) + 1 end
	local roll = math.random() * 100
	local acc = 0
	for _, f in ipairs(FISH) do
		acc = acc + RARITY[f[3]].w / count[f[3]]
		if roll <= acc then return f end
	end
	return FISH[1]
end

-- a fish drawn with an oval body, a tail and an eye
local function FishIcon(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size * 1.6, size)
	f.body = ns.Disc(f, size, ns.C.white, "ARTWORK")
	f.body:SetSize(size * 1.25, size * 0.75)
	f.body:SetPoint("RIGHT", 0, 0)
	f.tail1 = ns.Rect(f, ns.C.white, "ARTWORK")
	f.tail1:SetSize(size * 0.3, size * 0.25) f.tail1:SetPoint("LEFT", 0, size * 0.18)
	f.tail2 = ns.Rect(f, ns.C.white, "ARTWORK")
	f.tail2:SetSize(size * 0.3, size * 0.25) f.tail2:SetPoint("LEFT", 0, -size * 0.18)
	f.joint = ns.Rect(f, ns.C.white, "ARTWORK")
	f.joint:SetSize(size * 0.2, size * 0.25) f.joint:SetPoint("LEFT", size * 0.25, 0)
	f.eye = ns.Rect(f, { 1, 1, 1 }, "ARTWORK", 1)
	f.eye:SetSize(math.max(2, size * 0.14), math.max(2, size * 0.14))
	f.eye:SetPoint("RIGHT", -size * 0.22, size * 0.08)
	function f:Paint(c, a)
		a = a or 1
		self.body:SetVertexColor(c[1], c[2], c[3], a)
		for _, t in ipairs({ self.tail1, self.tail2, self.joint }) do t:SetColorTexture(c[1] * 0.8, c[2] * 0.8, c[3] * 0.8, a) end
		self.eye:SetShown(a > 0.5)
	end
	return f
end

local function Status(text) statusText:SetText(text) end

local function ToIdle(text)
	state, timer = "idle", 0
	bobber:Hide() ripple:Hide()
	if line then line:Hide() end
	bar:Hide()
	Status(text or L["Space or click to cast"])
end

local function Cast()
	state, timer = "cast", 0
	target = { math.random(130, W - 70), math.random(WATER_Y + 30, H - 24) }
	bobber:Show()
	if line then line:Show() end
	Status("")
end

local function Strike()
	state = "reel"
	hold = false
	zoneY, zoneV = BAR_H - RARITY[fish[3]].zone, 0
	fishY, fishTarget, fishT = BAR_H * 0.5, BAR_H * 0.5, 0
	progress = 0.3
	bar:Show()
	Status(L["Reel it in! Keep the fish inside the bar."])
end

local function Caught()
	local id = fish[1]
	local b = Book()
	local new = not b[id]
	b[id] = (b[id] or 0) + 1
	caughtThisTrip = caughtThisTrip + 1
	local r = RARITY[fish[3]]
	cardFish:Paint(fish[6])
	cardName:SetText(L[fish[2]])
	cardName:SetTextColor(r.color[1], r.color[2], r.color[3])
	local kg = fish[4] + (fish[5] - fish[4]) * math.random()
	cardInfo:SetText(string.format("%s  ·  %.1f kg", L["RARITY_" .. fish[3]], kg))
	cardNew:SetShown(new)
	card:Show()
	ns.Sound("FishCatch")
	state, timer = "caught", 3
	bar:Hide()
	bobber:Hide()
	if line then line:Hide() end
	Status("")
end

local function Escaped(text)
	ToIdle(text)
	state, timer = "missed", 1.6
end

local function RenderBook()
	local b = Book()
	local have = 0
	for i, f in ipairs(FISH) do
		local c = bookCells[i]
		local n = b[f[1]]
		local r = RARITY[f[3]]
		if n then
			have = have + 1
			c.icon:Paint(f[6])
			c.name:SetText(L[f[2]])
			c.name:SetTextColor(r.color[1], r.color[2], r.color[3])
			c.count:SetText("x" .. n)
		else
			c.icon:Paint({ 0.25, 0.25, 0.32 }, 0.4)
			c.name:SetText("???")
			c.name:SetTextColor(0.45, 0.45, 0.55)
			c.count:SetText("")
		end
	end
	book.title:SetText(string.format(L["Fish book: %d / %d"], have, #FISH))
end

local function ToggleBook()
	if book:IsShown() then book:Hide() else RenderBook() book:Show() end
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	border:SetPoint("TOPLEFT", SX - 3, SY + 3)
	border:SetSize(W + 6, H + 6)
	ns.Box(border, ns.C.bg, ns.C.cyan, 2)

	scene = CreateFrame("Frame", nil, frame)
	scene:SetPoint("TOPLEFT", SX, SY)
	scene:SetSize(W, H)
	scene:SetFrameLevel(border:GetFrameLevel() + 2)
	if scene.SetClipsChildren then scene:SetClipsChildren(true) end

	-- night sky, moon, far shore, water with shimmer, a dock and the fisher
	for i = 0, 5 do
		local k = i / 5
		local s = ns.Rect(scene, { 0.04 + 0.04 * k, 0.05 + 0.05 * k, 0.14 + 0.10 * k }, "BACKGROUND")
		s:SetPoint("TOPLEFT", 0, -i * WATER_Y / 6) s:SetSize(W, WATER_Y / 6 + 1)
	end
	local moon = ns.Disc(scene, 26, { 0.95, 0.92, 0.80 }, "BACKGROUND", 1)
	moon:SetPoint("TOPLEFT", W - 70, -14)
	for i = 1, 14 do
		local st = ns.Rect(scene, { 0.8, 0.8, 0.95, 0.6 }, "BACKGROUND", 1)
		st:SetSize(2, 2) st:SetPoint("TOPLEFT", math.random(70, W - 10), -math.random(4, WATER_Y - 30))
	end
	for i, hgt in ipairs({ 10, 16, 12, 20, 14, 9, 18, 12 }) do
		local hill = ns.Rect(scene, { 0.06, 0.10, 0.12 }, "BACKGROUND", 2)
		hill:SetSize(W / 8 + 2, hgt) hill:SetPoint("TOPLEFT", (i - 1) * W / 8, -(WATER_Y - hgt))
	end
	local water = ns.Rect(scene, { 0.06, 0.18, 0.38 }, "BACKGROUND", 3)
	water:SetPoint("TOPLEFT", 0, -WATER_Y) water:SetSize(W, H - WATER_Y)
	for i = 1, 12 do
		local sh = ns.Rect(scene, { 0.35, 0.55, 0.85, 0.35 }, "BACKGROUND", 4)
		sh:SetSize(math.random(10, 26), 2)
		sh:SetPoint("TOPLEFT", math.random(60, W - 30), -math.random(WATER_Y + 8, H - 8))
	end
	local dock = ns.Rect(scene, { 0.45, 0.30, 0.16 }, "ARTWORK")
	dock:SetPoint("TOPLEFT", 0, -(WATER_Y + 26)) dock:SetSize(58, 8)
	for _, px in ipairs({ 6, 30, 50 }) do
		local post = ns.Rect(scene, { 0.35, 0.22, 0.12 }, "ARTWORK")
		post:SetPoint("TOPLEFT", px, -(WATER_Y + 34)) post:SetSize(5, 26)
	end
	-- the fisher: a little murloc, of course
	local fisher = ns.Disc(scene, 18, { 0.30, 0.80, 0.45 }, "ARTWORK", 1)
	fisher:SetPoint("BOTTOMLEFT", scene, "TOPLEFT", 16, -(WATER_Y + 26))
	local fin = ns.Rect(scene, { 1, 0.35, 0.3 }, "ARTWORK", 2)
	fin:SetSize(8, 3) fin:SetPoint("BOTTOM", fisher, "TOP", 0, -2)
	local eye = ns.Rect(scene, { 1, 1, 1 }, "ARTWORK", 2)
	eye:SetSize(4, 4) eye:SetPoint("CENTER", fisher, "CENTER", 4, 3)
	local rod = ns.Rect(scene, { 0.55, 0.40, 0.22 }, "ARTWORK", 1)
	rod:SetSize(2, 30) rod:SetPoint("BOTTOMLEFT", scene, "TOPLEFT", 31, -(WATER_Y + 18))
	if rod.SetRotation then pcall(rod.SetRotation, rod, -0.45) end

	if scene.CreateLine then
		line = scene:CreateLine(nil, "ARTWORK", nil, 3)
		if line then
			line:SetColorTexture(0.85, 0.85, 0.85, 0.7)
			line:SetThickness(1)
			line:SetStartPoint("TOPLEFT", scene, ROD[1], -ROD[2])
			line:Hide()
		end
	end

	ripple = ns.Disc(scene, 20, { 0.7, 0.85, 1.0, 0.4 }, "ARTWORK", 2)
	ripple:Hide()
	bobber = CreateFrame("Frame", nil, scene)
	bobber:SetSize(10, 10)
	bobber:SetFrameLevel(scene:GetFrameLevel() + 3)
	local bw = ns.Disc(bobber, 10, { 1, 1, 1 }, "ARTWORK") bw:SetAllPoints()
	local br = ns.Disc(bobber, 7, { 0.9, 0.15, 0.15 }, "ARTWORK", 1) br:SetPoint("TOP", 0, 0)
	bobber:Hide()

	-- reel bar (right side of the scene)
	bar = CreateFrame("Frame", nil, scene, "BackdropTemplate")
	bar:SetSize(BAR_W + 4, BAR_H + 4)
	bar:SetPoint("TOPRIGHT", scene, "TOPRIGHT", -10, -22)
	bar:SetFrameLevel(scene:GetFrameLevel() + 5)
	ns.Box(bar, { 0.03, 0.05, 0.12 }, ns.C.amber, 2)
	zone = ns.Rect(bar, { 0.3, 0.9, 0.4, 0.45 }, "ARTWORK")
	zone:SetWidth(BAR_W)
	fishMark = FishIcon(bar, 12)
	fishMark:SetFrameLevel(bar:GetFrameLevel() + 2)
	progBg = ns.Rect(bar, { 0.15, 0.15, 0.2 }, "ARTWORK")
	progBg:SetSize(5, BAR_H) progBg:SetPoint("TOPRIGHT", bar, "TOPLEFT", -3, -2)
	prog = ns.Rect(bar, { 1, 0.75, 0.2 }, "ARTWORK", 1)
	prog:SetWidth(5) prog:SetPoint("BOTTOMRIGHT", bar, "BOTTOMLEFT", -3, 2)
	bar:Hide()

	statusText = ns.Text(frame, 12, ns.C.amber)
	statusText:SetPoint("TOP", 0, SY - H - 14)
	sessionText = ns.Text(frame, 10, ns.C.dim)
	sessionText:SetPoint("TOPLEFT", SX, SY - H - 40)
	local bookBtn = ns.Button(frame, L["Fish book"], 120, 22, function() ToggleBook() end, ns.C.cyan)
	bookBtn:SetPoint("TOPRIGHT", frame, "TOPLEFT", SX + W, SY - H - 34)

	-- the catch
	card = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	card:SetSize(250, 110)
	card:SetPoint("TOP", 0, -50)
	card:SetFrameLevel(scene:GetFrameLevel() + 10)
	ns.Box(card, ns.C.panel, ns.C.amber, 2)
	cardFish = FishIcon(card, 34)
	cardFish:SetPoint("TOP", 0, -14)
	cardName = ns.Text(card, 14, ns.C.white)
	cardName:SetPoint("TOP", 0, -56)
	cardInfo = ns.Text(card, 10, ns.C.dim)
	cardInfo:SetPoint("TOP", cardName, "BOTTOM", 0, -6)
	cardNew = ns.Text(card, 12, ns.C.pink)
	cardNew:SetPoint("TOPRIGHT", -10, -10)
	cardNew:SetText(L["New!"])
	card:Hide()

	-- the fish book
	book = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	book:SetAllPoints()
	book:SetFrameLevel(scene:GetFrameLevel() + 20)
	ns.Box(book, ns.C.bg, ns.C.cyan, 2)
	book:EnableMouse(true)
	book.title = ns.Text(book, 14, ns.C.amber)
	book.title:SetPoint("TOP", 0, -10)
	bookCells = {}
	for i = 1, #FISH do
		local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
		local c = CreateFrame("Frame", nil, book)
		c:SetSize(176, 34)
		c:SetPoint("TOPLEFT", 10 + col * 184, -34 - row * 36)
		c.icon = FishIcon(c, 18)
		c.icon:SetPoint("LEFT", 2, 0)
		c.name = ns.Text(c, 10, ns.C.white)
		c.name:SetPoint("LEFT", 36, 4)
		c.name:SetPoint("RIGHT", -2, 4)
		c.name:SetJustifyH("LEFT")
		c.count = ns.Text(c, 9, ns.C.dim)
		c.count:SetPoint("LEFT", 36, -9)
		bookCells[i] = c
	end
	local close = ns.Button(book, L["Close"], 100, 20, function() book:Hide() end, ns.C.dim)
	close:SetPoint("BOTTOM", 0, 8)
	book:Hide()
	return frame
end

function G.Start()
	clock, caughtThisTrip = 0, 0
	card:Hide() book:Hide()
	ToIdle()
end

function G.Pause()
	hold = false
	if state ~= "idle" and state ~= "caught" then Escaped(L["The fish got away."]) end
end

function G.Stop()
	hold = false
	state = "idle"
end

function G.Update(dt)
	clock = clock + dt
	sessionText:SetText(string.format(L["Caught on this trip: %d"], caughtThisTrip or 0))
	local bx, by = target and target[1] or 0, target and target[2] or 0
	local dip = 0

	if state == "cast" then
		timer = timer + dt
		local k = math.min(1, timer / CAST_TIME)
		local x = ROD[1] + (bx - ROD[1]) * k
		local y = ROD[2] + (by - ROD[2]) * k - math.sin(k * math.pi) * 50
		bobber:SetPoint("CENTER", scene, "TOPLEFT", x, -y)
		if line then line:SetEndPoint("TOPLEFT", scene, x, -y) end
		if k >= 1 then
			state, timer, nibbleT = "wait", 2.5 + math.random() * 4.5, 0
			ns.Sound("FishSplash")
			ripple:Show() ripple:SetAlpha(0.6)
			Status(L["Wait for the bite..."])
		end
		return
	elseif state == "wait" then
		timer = timer - dt
		nibbleT = nibbleT - dt
		-- small nibbles that aren't the real thing
		if nibbleT < -0.25 and math.random() < dt * 0.6 then nibbleT = 0.15 end
		if nibbleT > 0 then dip = 2 end
		if timer <= 0 then
			fish = PickFish()
			state, timer = "bite", RARITY[fish[3]].window
			ns.Sound("FishSplash")
			Status(L["It's biting! Strike now!"])
		end
	elseif state == "bite" then
		timer = timer - dt
		dip = 6
		if timer <= 0 then Escaped(L["Too late, it got away."]) return end
	elseif state == "reel" then
		local r = RARITY[fish[3]]
		dip = 3 + math.sin(clock * 20) * 2
		-- your bar: up while holding, falls otherwise
		zoneV = zoneV + (hold and -520 or 420) * dt
		zoneV = math.max(-260, math.min(300, zoneV))
		zoneY = zoneY + zoneV * dt
		if zoneY < 0 then zoneY, zoneV = 0, 0 end
		if zoneY > BAR_H - r.zone then zoneY, zoneV = BAR_H - r.zone, -zoneV * 0.25 end
		-- the fish darts to new spots, livelier the rarer it is
		fishT = fishT - dt
		if fishT <= 0 then
			fishTarget = math.random(6, BAR_H - 6)
			fishT = (0.5 + math.random() * 1.2) / r.speed
		end
		fishY = fishY + (fishTarget - fishY) * math.min(1, dt * 2.2 * r.speed)
		local inside = fishY >= zoneY and fishY <= zoneY + r.zone
		progress = progress + (inside and r.gain or -0.24) * dt
		zone:SetPoint("TOPLEFT", bar, "TOPLEFT", 2, -(2 + zoneY))
		zone:SetHeight(r.zone)
		zone:SetColorTexture(inside and 0.3 or 0.9, inside and 0.9 or 0.4, 0.35, 0.45)
		fishMark:SetPoint("CENTER", bar, "TOPLEFT", 2 + BAR_W / 2, -(2 + fishY))
		fishMark:Paint(fish[6])
		prog:SetHeight(math.max(1, (BAR_H) * math.max(0, math.min(1, progress))))
		if progress >= 1 then Caught() return end
		if progress <= 0 then Escaped(L["The line went slack, it got away."]) return end
	elseif state == "caught" or state == "missed" then
		timer = timer - dt
		if state == "caught" and timer <= 0 then card:Hide() ToIdle() return end
		if state == "missed" and timer <= 0 then state = "idle" Status(L["Space or click to cast"]) end
		return
	end

	if state == "wait" or state == "bite" or state == "reel" then
		bobber:SetPoint("CENTER", scene, "TOPLEFT", bx, -(by + dip))
		bobber:SetAlpha(state == "bite" and 0.6 or 1)
		ripple:SetPoint("CENTER", scene, "TOPLEFT", bx, -(by + 4))
		local rs = 16 + (clock * 20) % 18
		ripple:SetSize(rs, rs * 0.45)
		ripple:SetAlpha(0.5 - ((clock * 20) % 18) / 40)
		if line then line:SetEndPoint("TOPLEFT", scene, bx, -(by + dip)) end
	end
end

local ACTION = { SPACE = true, UP = true, W = true, CLICK = true, ENTER = true }

function G.KeyDown(key)
	if key == "B" then ToggleBook() return true end
	if not ACTION[key] then return false end
	if book:IsShown() then if key ~= "CLICK" then book:Hide() end return key ~= "CLICK" end
	if state == "idle" then Cast()
	elseif state == "wait" then Escaped(L["Too soon! You scared it off."])
	elseif state == "bite" then Strike() hold = true
	elseif state == "reel" then hold = true
	elseif state == "caught" then card:Hide() ToIdle() end
	return key ~= "CLICK"
end

function G.KeyUp(key)
	if ACTION[key] then hold = false end
end

ns.RegisterGame("fishing", G)
