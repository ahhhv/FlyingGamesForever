-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Battleship: the Booty Bay fleet against the Defias, on two 10x10 seas.
-- Place your ships (at random, or move and turn them yourself), then take turns
-- firing at the enemy's sea. Each ship but the smallest has a special shot it
-- can fire once while it's afloat:
--   Battleship: broadside (a cross of five shots)   Galleon: flare (shows any
--   ship in a 3x3 area)   Gnomish submarine: torpedo (runs along a row until it
--   hits something)   Frigate: double shot (two shots this turn).
-- The enemy fleet does the same. Three levels for the enemy admiral.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local N, CELL = 10, 15
local LX, RX, GY = 14, 216, -48          -- the two seas
local SHIPS = {
	{ name = "Battleship", len = 5, special = "broadside" },
	{ name = "Galleon", len = 4, special = "flare" },
	{ name = "Gnomish submarine", len = 3, special = "torpedo" },
	{ name = "Frigate", len = 3, special = "double" },
	{ name = "Sloop", len = 2 },
}
local SPECIALS = { "broadside", "flare", "torpedo", "double" }
local LEVELS = { { name = "Easy" }, { name = "Normal" }, { name = "Hard" } }
local AI_DELAY = 0.7

local G = { name = "Battleship", desc = "The Booty Bay fleet against the Defias, with special shots.",
	help = "Click the enemy sea to fire   Specials: buttons or 1-4   Placing: click a ship, then a square; right-click turns it" }

local frame, seaT, status, btns, levelBtns, randomBtn, startBtn, msg, msg2, shade
local state, levelNo, sea, turn, mode, aiT, selected, doubleLeft, lastNote

local function DB()
	FlyingGamesForeverDB.battleship = FlyingGamesForeverDB.battleship or { level = 2 }
	return FlyingGamesForeverDB.battleship
end

local function K(x, y) return y * N + x end

--------------------------------------------------------------------------------
-- fleets
--------------------------------------------------------------------------------

-- a side: ships with their cells, what's been shot, what the other side knows
local function NewSide()
	return { ships = {}, at = {}, shot = {}, spotted = {}, used = {} }
end

local function ShipCells(x, y, len, vert)
	local cells = {}
	for i = 0, len - 1 do
		local cx, cy = x + (vert and 0 or i), y + (vert and i or 0)
		if cx < 0 or cy < 0 or cx >= N or cy >= N then return nil end
		cells[#cells + 1] = K(cx, cy)
	end
	return cells
end

local function Fits(side, cells, ignore)
	if not cells then return false end
	for _, k in ipairs(cells) do
		local s = side.at[k]
		if s and s ~= ignore then return false end
	end
	return true
end

local function PlaceShip(side, i, x, y, vert)
	local def = SHIPS[i]
	local ship = side.ships[i]
	local cells = ShipCells(x, y, def.len, vert)
	if not Fits(side, cells, ship) then return false end
	if ship then for _, k in ipairs(ship.cells) do side.at[k] = nil end
	else ship = { def = def, i = i } side.ships[i] = ship end
	ship.cells, ship.x, ship.y, ship.vert = cells, x, y, vert
	for _, k in ipairs(cells) do side.at[k] = ship end
	return true
end

local function RandomFleet(side)
	side.ships, side.at = {}, {}
	for i = 1, #SHIPS do
		repeat until PlaceShip(side, i, math.random(0, N - 1), math.random(0, N - 1), math.random() < 0.5)
	end
end

local function Sunk(side, ship)
	for _, k in ipairs(ship.cells) do if not side.shot[k] then return false end end
	return true
end

local function AllSunk(side)
	for _, s in ipairs(side.ships) do if not Sunk(side, s) then return false end end
	return true
end

local function Afloat(side, special)
	for _, s in ipairs(side.ships) do
		if s.def.special == special then return not Sunk(side, s) end
	end
	return false
end

--------------------------------------------------------------------------------
-- shooting
--------------------------------------------------------------------------------

local function Note(text) lastNote = text end

-- fire at one square of side; returns "hit", "miss" or nil (already shot)
local function Fire(side, k, byPlayer)
	if side.shot[k] then return nil end
	side.shot[k] = true
	local ship = side.at[k]
	if ship then
		if Sunk(side, ship) then
			Note(string.format(byPlayer and L["You sank their %s!"] or L["They sank your %s!"], L[ship.def.name]))
			ns.Sound("Boom")
		else
			ns.Sound("Pop")
		end
		return "hit"
	end
	return "miss"
end

local function Special(side, kind, x, y, byPlayer)
	if kind == "broadside" then
		for _, d in ipairs({ { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
			local cx, cy = x + d[1], y + d[2]
			if cx >= 0 and cy >= 0 and cx < N and cy < N then Fire(side, K(cx, cy), byPlayer) end
		end
	elseif kind == "flare" then
		for dy = -1, 1 do for dx = -1, 1 do
			local cx, cy = x + dx, y + dy
			if cx >= 0 and cy >= 0 and cx < N and cy < N then
				local k = K(cx, cy)
				side.spotted[k] = side.at[k] and "ship" or "water"
			end
		end end
		ns.Sound("PowerUp")
	elseif kind == "torpedo" then
		-- from the left edge along the row, until it hits a ship
		for cx = 0, N - 1 do
			local k = K(cx, y)
			if side.at[k] and not side.shot[k] then Fire(side, k, byPlayer) return end
			if not side.at[k] then side.spotted[k] = side.spotted[k] or "water" end
		end
		ns.Sound("Shoot")
	end
end

--------------------------------------------------------------------------------
-- the enemy admiral
--------------------------------------------------------------------------------

-- how likely each square is to hold a ship, given what's known (for Hard)
local function Density(side)
	local d = {}
	for k = 0, N * N - 1 do d[k] = 0 end
	local hitOpen = {}
	for k in pairs(side.shot) do
		local s = side.at[k]
		if s and not Sunk(side, s) then hitOpen[k] = true end
	end
	for _, s in ipairs(side.ships) do
		if not Sunk(side, s) then
			for y = 0, N - 1 do for x = 0, N - 1 do
				for _, vert in ipairs({ false, true }) do
					local cells = ShipCells(x, y, s.def.len, vert)
					if cells then
						local ok, hits = true, 0
						for _, k in ipairs(cells) do
							local known = side.shot[k] or side.spotted[k] == "water"
							if known and not hitOpen[k] then ok = false break end
							if hitOpen[k] then hits = hits + 1 end
						end
						if ok then
							local w = 1 + hits * 8
							for _, k in ipairs(cells) do if not side.shot[k] then d[k] = d[k] + w end end
						end
					end
				end
			end end
		end
	end
	for k, v in pairs(side.spotted) do if v == "ship" and not side.shot[k] then d[k] = d[k] + 50 end end
	return d
end

-- squares next to hits on ships not yet sunk (for Normal)
local function Targets(side)
	local list = {}
	for k in pairs(side.shot) do
		local s = side.at[k]
		if s and not Sunk(side, s) then
			local x, y = k % N, math.floor(k / N)
			for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
				local cx, cy = x + d[1], y + d[2]
				if cx >= 0 and cy >= 0 and cx < N and cy < N and not side.shot[K(cx, cy)] then list[#list + 1] = K(cx, cy) end
			end
		end
	end
	for k, v in pairs(side.spotted) do if v == "ship" and not side.shot[k] then list[#list + 1] = k end end
	return list
end

local function Untried(side, parity)
	local list = {}
	for k = 0, N * N - 1 do
		if not side.shot[k] and side.spotted[k] ~= "water" and (not parity or ((k % N) + math.floor(k / N)) % 2 == 0) then
			list[#list + 1] = k
		end
	end
	if #list == 0 and parity then return Untried(side, false) end
	return list
end

local function AIPick(side)
	local lvl = levelNo
	if lvl == 1 then
		local t = math.random() < 0.5 and Targets(side) or {}
		if #t > 0 then return t[math.random(#t)] end
		local u = Untried(side)
		return u[math.random(#u)]
	elseif lvl == 2 then
		local t = Targets(side)
		if #t > 0 then return t[math.random(#t)] end
		local u = Untried(side, true)
		return u[math.random(#u)]
	end
	local d = Density(side)
	local best, bestV = nil, -1
	for k = 0, N * N - 1 do
		if not side.shot[k] and d[k] + math.random() > bestV then best, bestV = k, d[k] + math.random() end
	end
	return best
end

local function AITurn()
	local side, me = sea.player, sea.ai
	-- specials: Normal and Hard use them when they're worth it, Easy now and then
	local useChance = levelNo == 1 and 0.15 or 0.6
	local k = AIPick(side)
	local x, y = k % N, math.floor(k / N)
	local hunting = #Targets(side) == 0
	for _, sp in ipairs(SPECIALS) do
		if not me.used[sp] and Afloat(me, sp) and math.random() < useChance then
			local good = (sp == "flare" and hunting) or (sp == "broadside") or (sp == "double" and not hunting) or (sp == "torpedo" and hunting)
			if good then
				me.used[sp] = true
				Note(string.format(L["The Defias use %s!"], L[sp]))
				if sp == "double" then
					Fire(side, k, false)
					if not AllSunk(side) then local k2 = AIPick(side) if k2 then Fire(side, k2, false) end end
				else
					Special(side, sp, x, y, false)
				end
				return
			end
		end
	end
	Fire(side, k, false)
end

--------------------------------------------------------------------------------
-- screen
--------------------------------------------------------------------------------

local function Message()
	local show = state == "won" or state == "lost"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "won" then msg:SetText(L["Victory! The Defias fleet is sunk"]) msg2:SetText(L["R: new game"])
	elseif state == "lost" then msg:SetText(L["Defeat: your fleet is sunk"]) msg2:SetText(L["R: new game"]) end
end

local function PaintSea(t, side, k, own)
	local ship = side.at[k]
	local shot = side.shot[k]
	local spotted = side.spotted[k]
	local c = { 0.10, 0.25, 0.45 }
	if own and ship then c = (selected == ship) and { 0.55, 0.75, 0.45 } or { 0.55, 0.55, 0.6 } end
	if shot and ship then
		c = Sunk(side, ship) and { 0.35, 0.08, 0.08 } or { 0.85, 0.25, 0.15 }
	elseif shot then
		c = { 0.07, 0.17, 0.32 }
	elseif not own and spotted == "ship" then
		c = { 0.75, 0.6, 0.15 }
	elseif not own and spotted == "water" then
		c = { 0.08, 0.2, 0.36 }
	end
	t.bg:SetColorTexture(c[1], c[2], c[3], 1)
	t.dot:SetShown(shot and not ship and true or false)
end

local function Paint()
	for k = 0, N * N - 1 do
		PaintSea(seaT.player[k], sea.player, k, true)
		PaintSea(seaT.ai[k], sea.ai, k, false)
	end
	local me = sea.player
	for i, sp in ipairs(SPECIALS) do
		local b = btns[i]
		local ok = state == "play" and turn == "player" and not me.used[sp] and Afloat(me, sp)
		b:SetAlpha(ok and 1 or 0.35)
		b.label:SetTextColor(mode == sp and 1 or 0.8, mode == sp and 0.85 or 0.8, mode == sp and 0.2 or 0.8)
	end
	randomBtn:SetShown(state == "place")
	startBtn:SetShown(state == "place")
	for i, b in ipairs(levelBtns) do
		b:SetShown(state == "place")
		b.label:SetTextColor(i == levelNo and 1 or 0.6, i == levelNo and 0.75 or 0.6, i == levelNo and 0.2 or 0.7)
	end
	local s
	if state == "place" then s = L["Place your fleet, then press Battle!"]
	elseif state == "play" then
		if turn == "player" then
			s = doubleLeft and L["Double shot: fire again"] or (mode and string.format(L["Special: %s, pick a square"], L[mode]) or L["Your turn: fire at the enemy sea"])
		else s = L["The Defias are aiming..."] end
	else s = "" end
	status:SetText((lastNote and (lastNote .. "\n") or "") .. s)
end

local function CheckEnd()
	if AllSunk(sea.ai) then state = "won" ns.Sound("Win")
	elseif AllSunk(sea.player) then state = "lost" ns.Sound("Boom") end
	Message()
	return state ~= "play"
end

local function NewGame()
	sea = { player = NewSide(), ai = NewSide() }
	RandomFleet(sea.player)
	RandomFleet(sea.ai)
	state, turn, mode, selected, doubleLeft, lastNote = "place", "player", nil, nil, nil, nil
	Message()
	Paint()
end

local function CellAt(ox)
	local x, y = ns.Cursor(frame)
	if not x then return nil end
	local cx, cy = math.floor((x - ox) / CELL), math.floor((y + GY) / CELL)
	if cx < 0 or cy < 0 or cx >= N or cy >= N then return nil end
	return cx, cy
end

local function PlayerFire(cx, cy)
	local side = sea.ai
	local k = K(cx, cy)
	lastNote = nil
	if mode then
		local sp = mode
		mode = nil
		sea.player.used[sp] = true
		if sp == "double" then
			if not Fire(side, k, true) then sea.player.used[sp] = nil return end
			doubleLeft = true
			if CheckEnd() then Paint() return end
			Paint()
			return
		end
		Special(side, sp, cx, cy, true)
	else
		if not Fire(side, k, true) then return end
		doubleLeft = nil
	end
	if CheckEnd() then Paint() return end
	turn, aiT = "ai", 0
	Paint()
end

local function Click(button)
	if state == "place" then
		local cx, cy = CellAt(LX)
		if not cx then return end
		local here = sea.player.at[K(cx, cy)]
		if button == "RCLICK" then
			local s = selected or here
			if s then PlaceShip(sea.player, s.i, s.x, s.y, not s.vert) end
		elseif selected and not here then
			-- move the chosen ship so it starts on this square
			if PlaceShip(sea.player, selected.i, cx, cy, selected.vert) then selected = nil end
		elseif here == selected then
			selected = nil
		else
			selected = here
		end
		Paint()
	elseif state == "play" and turn == "player" then
		local cx, cy = CellAt(RX)
		if cx then PlayerFire(cx, cy) end
	end
end

local function UseSpecial(i)
	local sp = SPECIALS[i]
	if state ~= "play" or turn ~= "player" or doubleLeft then return end
	if sea.player.used[sp] or not Afloat(sea.player, sp) then return end
	mode = (mode == sp) and nil or sp
	Paint()
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()
	seaT = { player = {}, ai = {} }
	for _, which in ipairs({ "player", "ai" }) do
		local ox = which == "player" and LX or RX
		local label = ns.Text(frame, 11, which == "player" and ns.C.cyan or ns.C.pink)
		label:SetPoint("TOPLEFT", ox, GY + 16)
		label:SetText(which == "player" and L["Your fleet (Booty Bay)"] or L["The Defias fleet"])
		for y = 0, N - 1 do for x = 0, N - 1 do
			local t = {}
			t.bg = ns.Rect(frame, { 0.1, 0.25, 0.45 }, "BORDER")
			t.bg:SetSize(CELL - 1, CELL - 1)
			t.bg:SetPoint("TOPLEFT", ox + x * CELL, GY - y * CELL)
			t.dot = frame:CreateTexture(nil, "ARTWORK")
			t.dot:SetTexture(ns.CIRCLE)
			t.dot:SetSize(5, 5)
			t.dot:SetVertexColor(0.85, 0.9, 1, 0.9)
			t.dot:SetPoint("CENTER", t.bg, "CENTER")
			t.dot:Hide()
			seaT[which][K(x, y)] = t
		end end
	end
	status = ns.Text(frame, 11, ns.C.amber)
	status:SetPoint("TOP", frame, "TOP", 0, GY - N * CELL - 10)
	status:SetWidth(360)
	btns = {}
	for i, sp in ipairs(SPECIALS) do
		local b = ns.Button(frame, L[sp], 86, 20, function() UseSpecial(i) end, ns.C.cyan)
		b:SetPoint("TOPLEFT", 14 + (i - 1) * 90, GY - N * CELL - 52)
		btns[i] = b
	end
	randomBtn = ns.Button(frame, L["At random"], 100, 20, function() RandomFleet(sea.player) selected = nil Paint() end, ns.C.dim)
	randomBtn:SetPoint("TOPLEFT", 14, GY - N * CELL - 82)
	startBtn = ns.Button(frame, L["Battle!"], 100, 20, function() state = "play" selected = nil Paint() end, ns.C.pink)
	startBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -14, GY - N * CELL - 82)
	levelBtns = {}
	for i, l in ipairs(LEVELS) do
		local b = ns.Button(frame, L[l.name], 50, 20, function() levelNo = i DB().level = i Paint() end, ns.C.dim)
		b:SetPoint("TOP", frame, "TOP", (i - 2) * 54, GY - N * CELL - 82)
		levelBtns[i] = b
	end

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 10)
	shade = ns.Rect(over, { 0, 0, 0, 0.8 }, "BACKGROUND")
	shade:SetPoint("LEFT", 0, 0) shade:SetPoint("RIGHT", 0, 0) shade:SetHeight(60)
	msg = ns.Text(over, 14, ns.C.amber)
	msg:SetPoint("TOP", shade, "TOP", 0, -12)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start()
	levelNo = DB().level or 2
	NewGame()
end

function G.Stop() end
function G.Restart() NewGame() end
function G.IsOver() return state ~= "play" end

function G.Update(dt)
	if state == "play" and turn == "ai" then
		aiT = aiT + dt
		if aiT >= AI_DELAY then
			AITurn()
			if not CheckEnd() then turn = "player" end
			Paint()
		end
	end
end

function G.KeyDown(key)
	local n = tonumber(key)
	if n and state == "play" and SPECIALS[n] then UseSpecial(n) return true end
	if key == "CLICK" or key == "RCLICK" then Click(key) return true end
	if key == "SPACE" and state == "place" then state = "play" selected = nil Paint() return true end
	return false
end

function G.KeyUp() end

ns.RegisterGame("battleship", G)
