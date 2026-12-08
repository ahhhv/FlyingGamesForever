-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Solitaire (Klondike): build the four foundations from Ace to King. Draw one or
-- three cards from the stock. Click a card and then where it goes; right-click
-- or double-click sends a card to its foundation. Undo, and the game finishes
-- itself once every card is face up.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local CW, CH = 46, 62
local COLX = function(i) return 11 + (i - 1) * (CW + 6) end
local ROW1, ROW2 = -28, -98
local BOTTOM = -356
local SUITS = "Interface\\AddOns\\FlyingGamesForever\\Media\\Cards\\Suits"
local RANKS = { "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K" }
local RED = { false, true, true, false }

local G = { name = "Solitaire", desc = "Klondike: build the suits from Ace to King.",
	help = "Click a card, then where it goes   Right-click: to its foundation   Z: undo   D: draw 1/3" }

local frame, hud, drawBtn, slots, cardsF, msg, msg2, shade
local stock, waste, found, tab, sel, history, drawN, moves, time, state, autoT, lastClick

local function Message()
	local show = state == "won"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if show then msg:SetText(L["Solved!"]) msg2:SetText(string.format(L["%d moves in %d seconds   R: new game"], moves, math.floor(time))) end
end

local function Suit(tex, s)
	tex:SetTexCoord((s - 1) / 4, s / 4, 0, 1)
	if RED[s] then tex:SetVertexColor(0.85, 0.15, 0.15, 1) else tex:SetVertexColor(0.1, 0.1, 0.15, 1) end
end

local function Top(pile) return pile[#pile] end

-- where a card is: pile name, pile index, position
local function Locate(card)
	for i, c in ipairs(waste) do if c == card then return "waste", 1, i end end
	for f = 1, 4 do for i, c in ipairs(found[f]) do if c == card then return "found", f, i end end end
	for t = 1, 7 do for i, c in ipairs(tab[t]) do if c == card then return "tab", t, i end end end
	for i, c in ipairs(stock) do if c == card then return "stock", 1, i end end
end

local function Pile(kind, n)
	if kind == "waste" then return waste elseif kind == "found" then return found[n]
	elseif kind == "tab" then return tab[n] else return stock end
end

local function Snapshot()
	local s = { stock = {}, waste = {}, found = {}, tab = {}, up = {}, moves = moves }
	for i, c in ipairs(stock) do s.stock[i] = c end
	for i, c in ipairs(waste) do s.waste[i] = c end
	for f = 1, 4 do s.found[f] = {} for i, c in ipairs(found[f]) do s.found[f][i] = c end end
	for t = 1, 7 do s.tab[t] = {} for i, c in ipairs(tab[t]) do s.tab[t][i] = c s.up[c] = c.up end end
	history[#history + 1] = s
	if #history > 200 then table.remove(history, 1) end
end

local function Layout()
	-- stock
	for i, c in ipairs(stock) do
		c.up = false
		c.btn:ClearAllPoints() c.btn:SetPoint("TOPLEFT", frame, "TOPLEFT", COLX(1), ROW1)
		c.btn:SetFrameLevel(frame:GetFrameLevel() + 2 + i % 3)
	end
	-- waste: up to three fanned
	local n = #waste
	for i, c in ipairs(waste) do
		local k = math.max(0, i - (n - math.min(n, drawN == 3 and 3 or 1)))
		c.up = true
		c.btn:ClearAllPoints() c.btn:SetPoint("TOPLEFT", frame, "TOPLEFT", COLX(2) + math.max(0, k - 1) * 12, ROW1)
		c.btn:SetFrameLevel(frame:GetFrameLevel() + 2 + math.min(i, 60))
	end
	for f = 1, 4 do
		for i, c in ipairs(found[f]) do
			c.up = true
			c.btn:ClearAllPoints() c.btn:SetPoint("TOPLEFT", frame, "TOPLEFT", COLX(3 + f), ROW1)
			c.btn:SetFrameLevel(frame:GetFrameLevel() + 2 + i)
		end
	end
	for t = 1, 7 do
		local pile = tab[t]
		local downs, ups = 0, 0
		for _, c in ipairs(pile) do if c.up then ups = ups + 1 else downs = downs + 1 end end
		local avail = (ROW2 - BOTTOM) - CH - downs * 6
		local sp = ups > 1 and math.min(17, avail / (ups - 1)) or 17
		local y = ROW2
		for i, c in ipairs(pile) do
			c.btn:ClearAllPoints() c.btn:SetPoint("TOPLEFT", frame, "TOPLEFT", COLX(t), y)
			c.btn:SetFrameLevel(frame:GetFrameLevel() + 2 + i)
			y = y - (c.up and sp or 6)
		end
	end
end

local function Paint()
	for _, c in ipairs(cardsF) do
		local b = c.btn
		b.face:SetShown(c.up) b.rank:SetShown(c.up) b.small:SetShown(c.up) b.big:SetShown(c.up)
		b.back:SetShown(not c.up) b.backIn:SetShown(not c.up)
		local selected = false
		if sel then
			local pile = Pile(sel.kind, sel.n)
			for i = sel.i, #pile do if pile[i] == c then selected = true end end
		end
		b.glow:SetShown(selected)
	end
	hud:SetText(string.format("%s %d   %s %d", L["Moves"], moves, L["Time"], math.floor(time)))
	drawBtn.label:SetText(drawN == 3 and L["Draw 3"] or L["Draw 1"])
end

local function Refresh() Layout() Paint() end

local function NewGame()
	local deck = {}
	for i, c in ipairs(cardsF) do c.up = false deck[i] = c end
	for i = #deck, 2, -1 do local j = math.random(i) deck[i], deck[j] = deck[j], deck[i] end
	stock, waste, found, tab = {}, {}, { {}, {}, {}, {} }, {}
	for t = 1, 7 do
		tab[t] = {}
		for i = 1, t do
			local c = table.remove(deck)
			c.up = i == t
			tab[t][i] = c
		end
	end
	stock = deck
	sel, history, moves, time, state, autoT = nil, {}, 0, 0, "play", 0
	Message()
	Refresh()
end

local function CanFound(card, f)
	local top = Top(found[f])
	if not top then return card.rank == 1 end
	return top.suit == card.suit and card.rank == top.rank + 1
end

local function CanTab(card, t)
	local top = Top(tab[t])
	if not top then return card.rank == 13 end
	return top.up and RED[top.suit] ~= RED[card.suit] and card.rank == top.rank - 1
end

local function FlipTops()
	for t = 1, 7 do local c = Top(tab[t]) if c and not c.up then c.up = true end end
end

local function CheckWin()
	local n = 0
	for f = 1, 4 do n = n + #found[f] end
	if n == 52 then state = "won" ns.Sound("Win") Message() end
end

-- move the selected cards to a pile, if the rules allow it
local function MoveTo(kind, n)
	if not sel then return false end
	local src = Pile(sel.kind, sel.n)
	local card = src[sel.i]
	if kind == "found" then
		if sel.i ~= #src or not CanFound(card, n) then return false end
	elseif kind == "tab" then
		if (sel.kind == "tab" and sel.n == n) or not CanTab(card, n) then return false end
	else
		return false
	end
	Snapshot()
	local dest = Pile(kind, n)
	for i = sel.i, #src do dest[#dest + 1] = src[i] end
	for i = #src, sel.i, -1 do table.remove(src, i) end
	sel = nil
	moves = moves + 1
	FlipTops()
	ns.Sound("Pop")
	CheckWin()
	return true
end

local function ToFoundation(card)
	local kind, n, i = Locate(card)
	if not kind or kind == "stock" then return false end
	local pile = Pile(kind, n)
	if i ~= #pile or kind == "found" then return false end
	for f = 1, 4 do
		if CanFound(card, f) then
			sel = { kind = kind, n = n, i = i }
			return MoveTo("found", f)
		end
	end
	return false
end

local function Draw()
	sel = nil
	Snapshot()
	if #stock == 0 then
		for i = #waste, 1, -1 do stock[#stock + 1] = waste[i] end
		waste = {}
	else
		for _ = 1, drawN do
			local c = table.remove(stock)
			if not c then break end
			c.up = true
			waste[#waste + 1] = c
		end
	end
	moves = moves + 1
	Refresh()
end

local function Undo()
	local s = table.remove(history)
	if not s then return end
	stock, waste, found, tab = s.stock, s.waste, s.found, s.tab
	for c, up in pairs(s.up) do c.up = up end
	moves = s.moves
	sel = nil
	state = "play"
	Message()
	Refresh()
end

local function ClickCard(card, button)
	if state ~= "play" then return end
	local kind, n, i = Locate(card)
	if kind == "stock" then Draw() return end
	local now = GetTime and GetTime() or 0
	local double = lastClick and lastClick.card == card and now - lastClick.t < 0.35
	lastClick = { card = card, t = now }
	if button == "RightButton" or double then
		sel = nil
		if ToFoundation(card) then Refresh() return end
	end
	local pile = Pile(kind, n)
	if sel then
		-- clicking on a pile moves the selection there
		if MoveTo(kind, n) then Refresh() return end
	end
	-- select (only face-up cards; in the waste and foundations only the top one)
	if card.up and (kind == "tab" or i == #pile) then
		if sel and sel.kind == kind and sel.n == n and sel.i == i then sel = nil
		else sel = { kind = kind, n = n, i = i } end
	else
		sel = nil
	end
	Paint()
end

local function ClickSlot(kind, n)
	if state ~= "play" then return end
	if kind == "stock" then Draw() return end
	if sel and MoveTo(kind, n) then Refresh() return end
	sel = nil
	Paint()
end

local function CanAutoFinish()
	if #stock > 0 or #waste > 0 then return false end
	for t = 1, 7 do for _, c in ipairs(tab[t]) do if not c.up then return false end end end
	return true
end

local function Slot(kind, n, x, y)
	local b = CreateFrame("Button", nil, frame, "BackdropTemplate")
	b:SetSize(CW, CH)
	b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
	ns.Box(b, { 0.06, 0.12, 0.10, 0.6 }, { 0.2, 0.4, 0.3 }, 1)
	b:SetScript("OnClick", function() ClickSlot(kind, n) end)
	return b
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()
	local felt = ns.Rect(frame, { 0.04, 0.14, 0.09, 1 }, "BACKGROUND")
	felt:SetPoint("TOPLEFT", 4, -24) felt:SetPoint("BOTTOMRIGHT", -4, 0)

	hud = ns.Text(frame, 11, ns.C.amber)
	hud:SetPoint("TOPLEFT", 10, -6)
	local newBtn = ns.Button(frame, L["New"], 54, 18, function() NewGame() end, ns.C.cyan)
	newBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -2)
	local undoBtn = ns.Button(frame, L["Undo"], 62, 18, function() Undo() end, ns.C.amber)
	undoBtn:SetPoint("TOPRIGHT", newBtn, "TOPLEFT", -4, 0)
	drawBtn = ns.Button(frame, "", 66, 18, function() G.KeyDown("D") end, ns.C.pink)
	drawBtn:SetPoint("TOPRIGHT", undoBtn, "TOPLEFT", -4, 0)

	slots = {}
	slots.stock = Slot("stock", 1, COLX(1), ROW1)
	for f = 1, 4 do slots[#slots + 1] = Slot("found", f, COLX(3 + f), ROW1) end
	for t = 1, 7 do slots[#slots + 1] = Slot("tab", t, COLX(t), ROW2) end
	local recycle = ns.Text(slots.stock, 18, { 0.3, 0.6, 0.45 })
	recycle:SetPoint("CENTER")
	recycle:SetText("O")

	cardsF = {}
	for s = 1, 4 do
		for r = 1, 13 do
			local c = { suit = s, rank = r, up = false }
			local b = CreateFrame("Button", nil, frame, "BackdropTemplate")
			b:SetSize(CW, CH)
			b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			ns.Box(b, { 0.97, 0.96, 0.92 }, { 0.15, 0.15, 0.2 }, 1)
			b.face = ns.Rect(b, { 0.97, 0.96, 0.92 }, "BACKGROUND", 1)
			b.face:SetPoint("TOPLEFT", 1, -1) b.face:SetPoint("BOTTOMRIGHT", -1, 1)
			b.rank = ns.Text(b, 12, ns.C.white, "OVERLAY")
			b.rank:SetPoint("TOPLEFT", 3, -3)
			b.rank:SetText(RANKS[r])
			b.rank:SetShadowOffset(0, 0)
			if RED[s] then b.rank:SetTextColor(0.85, 0.15, 0.15) else b.rank:SetTextColor(0.1, 0.1, 0.15) end
			b.small = b:CreateTexture(nil, "ARTWORK")
			b.small:SetTexture(SUITS)
			b.small:SetSize(10, 10)
			b.small:SetPoint("TOPRIGHT", -3, -3)
			Suit(b.small, s)
			b.big = b:CreateTexture(nil, "ARTWORK")
			b.big:SetTexture(SUITS)
			b.big:SetSize(22, 22)
			b.big:SetPoint("CENTER", 2, -6)
			Suit(b.big, s)
			b.back = ns.Rect(b, { 0.20, 0.30, 0.65 }, "ARTWORK", 2)
			b.back:SetPoint("TOPLEFT", 2, -2) b.back:SetPoint("BOTTOMRIGHT", -2, 2)
			b.backIn = ns.Rect(b, { 0.30, 0.42, 0.85 }, "ARTWORK", 3)
			b.backIn:SetPoint("TOPLEFT", 6, -6) b.backIn:SetPoint("BOTTOMRIGHT", -6, 6)
			b.glow = ns.Rect(b, { 1, 0.85, 0.2, 0.35 }, "OVERLAY", 1)
			b.glow:SetAllPoints()
			b:SetScript("OnClick", function(_, button) ClickCard(c, button) end)
			c.btn = b
			cardsF[#cardsF + 1] = c
		end
	end

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 90)
	shade = ns.Rect(over, { 0, 0, 0, 0.8 }, "BACKGROUND")
	shade:SetPoint("LEFT", 0, -10) shade:SetPoint("RIGHT", 0, -10) shade:SetHeight(60)
	msg = ns.Text(over, 16, ns.C.amber)
	msg:SetPoint("TOP", shade, "TOP", 0, -10)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start()
	drawN = drawN or 1
	NewGame()
end

function G.Stop() end
function G.Restart() NewGame() end
function G.IsOver() return state == "won" end

function G.Update(dt)
	if state ~= "play" then return end
	time = time + dt
	-- once every card is face up, the cards go home on their own
	if CanAutoFinish() then
		autoT = autoT - dt
		if autoT <= 0 then
			autoT = 0.08
			for t = 1, 7 do
				local c = Top(tab[t])
				if c and ToFoundation(c) then break end
			end
			Refresh()
		end
	end
	hud:SetText(string.format("%s %d   %s %d", L["Moves"], moves, L["Time"], math.floor(time)))
end

function G.KeyDown(key)
	if (state == "won" and (key == "SPACE" or key == "ENTER")) then NewGame() return true end
	if key == "Z" then Undo() return true end
	if key == "D" then drawN = drawN == 1 and 3 or 1 NewGame() return true end
	if key == "SPACE" then if state == "play" then Draw() end return true end
	return false
end

function G.KeyUp() end

ns.RegisterGame("klondike", G)
