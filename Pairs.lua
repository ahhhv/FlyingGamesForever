-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Pairs: turn the cards over two at a time and find the matching game icons.
-- Three sizes: 4x4, 6x4 and 6x6.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local SIZES = { { 4, 4 }, { 6, 4 }, { 6, 6 } }
local GAP = 6
local TOP = -30
local FLIP_TIME, SHOW_TIME = 0.14, 0.8

local G = { name = "Pairs", desc = "Find the matching pairs of game icons.",
	help = "Click two cards to turn them over   1/2/3: size" }

local frame, cards, hud, sizeBtns, msg, msg2, shade
local size, deck, open, matched, moves, time, state, waitT

local function Message()
	local show = state == "won"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if show then
		msg:SetText(L["All pairs found!"])
		msg2:SetText(string.format(L["%d moves in %d seconds   R: new game"], moves, math.floor(time)))
	end
end

-- a card shows its back, its face, or half of a flip
local function Paint(c)
	local faceUp = c.faceUp
	local k = 1
	if c.flipT and c.flipT > 0 then
		k = math.abs(c.flipT / FLIP_TIME * 2 - 1)        -- 1 -> 0 -> 1 during the flip
		faceUp = (c.flipT < FLIP_TIME / 2) == c.faceUp
	end
	c:SetWidth(math.max(1, c.full * k))
	c.icon:SetShown(faceUp)
	c.back:SetShown(not faceUp)
	c.mark:SetShown(not faceUp)
	local col = c.done and { 0.3, 0.85, 0.4 } or (faceUp and ns.C.amber or ns.C.cyan)
	if c.SetBackdropBorderColor then c:SetBackdropBorderColor(col[1], col[2], col[3], 1) end
end

local function Flip(c, show)
	c.faceUp = show
	c.flipT = FLIP_TIME
end

local function Layout()
	local cols, rows = SIZES[size][1], SIZES[size][2]
	local cw = math.floor(math.min((ns.AREA_W - 20 - (cols - 1) * GAP) / cols, (330 - (rows - 1) * GAP) / rows, 72))
	local x0 = (ns.AREA_W - (cols * cw + (cols - 1) * GAP)) / 2
	for i, c in ipairs(cards) do
		if i <= cols * rows then
			local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
			c.full = cw
			c:SetSize(cw, cw)
			c:ClearAllPoints()
			c:SetPoint("TOP", frame, "TOPLEFT", x0 + col * (cw + GAP) + cw / 2, TOP - row * (cw + GAP))
			c.icon:SetSize(cw - 8, cw - 8)
			c:Show()
		else
			c:Hide()
		end
	end
end

local function NewGame(n)
	size = n or size or 2
	local cols, rows = SIZES[size][1], SIZES[size][2]
	local count = cols * rows
	local icons = ns.PickIcons(count / 2)
	deck = {}
	for i = 1, count / 2 do deck[#deck + 1] = icons[i] deck[#deck + 1] = icons[i] end
	for i = #deck, 2, -1 do local j = math.random(i) deck[i], deck[j] = deck[j], deck[i] end
	for i, c in ipairs(cards) do
		c.face = deck[i]
		if c.face then c.icon:SetTexture(c.face) end
		c.faceUp, c.done, c.flipT = false, false, 0
	end
	open, matched, moves, time, waitT = {}, 0, 0, 0, 0
	state = "play"
	for i, b in ipairs(sizeBtns) do b.label:SetTextColor(i == size and 1 or 0.6, i == size and 0.75 or 0.6, i == size and 0.2 or 0.7) end
	Layout()
	Message()
end

local function Click(c)
	if state ~= "play" or c.faceUp or c.done or waitT > 0 or #open >= 2 then return end
	Flip(c, true)
	open[#open + 1] = c
	if #open == 2 then
		moves = moves + 1
		if open[1].face == open[2].face then
			open[1].done, open[2].done = true, true
			matched = matched + 2
			open = {}
			ns.Sound("Pop")
			if matched >= #deck then state = "won" ns.Sound("Win") Message() end
		else
			waitT = SHOW_TIME
		end
	end
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	hud = ns.Text(frame, 11, ns.C.amber)
	hud:SetPoint("TOPLEFT", 10, -8)

	sizeBtns = {}
	for i, s in ipairs(SIZES) do
		local b = ns.Button(frame, s[1] .. "x" .. s[2], 44, 18, function() NewGame(i) end, ns.C.dim)
		b:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10 - (3 - i) * 48, -4)
		sizeBtns[i] = b
	end

	cards = {}
	for i = 1, 36 do
		local c = CreateFrame("Button", nil, frame, "BackdropTemplate")
		ns.Box(c, { 0.12, 0.14, 0.28 }, ns.C.cyan, 2)
		c.back = ns.Rect(c, { 0.16, 0.20, 0.42 }, "ARTWORK")
		c.back:SetPoint("TOPLEFT", 4, -4) c.back:SetPoint("BOTTOMRIGHT", -4, 4)
		c.mark = ns.Text(c, 16, { 0.35, 0.45, 0.8 })
		c.mark:SetPoint("CENTER")
		c.mark:SetText("?")
		c.icon = c:CreateTexture(nil, "ARTWORK", nil, 1)
		c.icon:SetPoint("CENTER")
		c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		c:SetScript("OnClick", function(self) Click(self) end)
		cards[i] = c
	end

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 20)
	shade = ns.Rect(over, { 0, 0, 0, 0.8 }, "BACKGROUND")
	shade:SetPoint("LEFT", 0, -10) shade:SetPoint("RIGHT", 0, -10) shade:SetHeight(60)
	msg = ns.Text(over, 16, ns.C.amber)
	msg:SetPoint("TOP", shade, "TOP", 0, -10)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start() NewGame(size or 2) end

function G.Stop() end
function G.Restart() NewGame() end
function G.IsOver() return state == "won" end

function G.Update(dt)
	if state == "play" then time = time + dt end
	if waitT > 0 then
		waitT = waitT - dt
		if waitT <= 0 then
			for _, c in ipairs(open) do Flip(c, false) end
			open = {}
		end
	end
	for _, c in ipairs(cards) do
		if c.flipT and c.flipT > 0 then c.flipT = math.max(0, c.flipT - dt) end
		if c:IsShown() then Paint(c) end
	end
	hud:SetText(string.format("%s %d   %s %d", L["Moves"], moves, L["Time"], math.floor(time)))
end

function G.KeyDown(key)
	local n = tonumber(key)
	if n and SIZES[n] then NewGame(n) return true end
	if (state == "won" and (key == "SPACE" or key == "ENTER")) then NewGame() return true end
	return false
end

function G.KeyUp() end

ns.RegisterGame("pairs", G)
