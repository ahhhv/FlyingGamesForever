-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Words: guess the five-letter World of Warcraft word in six tries (Wordle).
-- Green: right letter, right place. Yellow: in the word, elsewhere. Grey: not in it.
-- Spanish words with a Spanish client, English otherwise (WordsList.lua).
-- Any five letters count as a guess.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local LEN, TRIES = 5, 6
local TILE, TGAP = 38, 4
local KEY_W, KEY_H, KGAP = 30, 24, 3
local ROWS = { "QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM" }

local G = { name = "Words", desc = "Guess the World of Warcraft word in six tries.",
	help = "Type letters, Enter to try, Backspace to delete" }

local COL = {
	empty = { 0.10, 0.10, 0.16 }, typed = { 0.18, 0.18, 0.26 },
	green = { 0.25, 0.70, 0.30 }, yellow = { 0.85, 0.70, 0.15 }, grey = { 0.28, 0.28, 0.32 },
	key = { 0.22, 0.22, 0.30 },
}

local frame, tiles, keys, msg, msg2, shade
local list, bag, answer, guesses, marks, cur, state, keyState, shakeT, flash

local function Words()
	local loc = GetLocale and GetLocale() or "enUS"
	return (loc == "esES" or loc == "esMX") and ns.WORDS.es or ns.WORDS.en
end

local function NextWord()
	if not bag or #bag == 0 then
		bag = {}
		for i, w in ipairs(list) do bag[i] = w end
		for i = #bag, 2, -1 do local j = math.random(i) bag[i], bag[j] = bag[j], bag[i] end
	end
	return table.remove(bag)
end

-- colours of a guess, counting repeated letters properly
local function Mark(guess)
	local res, left = {}, {}
	for i = 1, LEN do
		local a, g = answer:sub(i, i), guess:sub(i, i)
		if a == g then res[i] = "green" else left[a] = (left[a] or 0) + 1 end
	end
	for i = 1, LEN do
		if not res[i] then
			local g = guess:sub(i, i)
			if (left[g] or 0) > 0 then res[i] = "yellow" left[g] = left[g] - 1 else res[i] = "grey" end
		end
	end
	return res
end

local RANK = { grey = 1, yellow = 2, green = 3 }

local function Message()
	local show = state ~= "play"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "won" then
		msg:SetText(string.format(L["Got it in %d!"], #guesses)) msg2:SetText(L["Enter or Space: another word"])
	elseif state == "lost" then
		msg:SetText(string.format(L["It was %s"], answer)) msg2:SetText(L["Enter or Space: another word"])
	end
end

local function Paint(t, c, text)
	t.bg:SetColorTexture(c[1], c[2], c[3], 1)
	if text ~= nil then t.text:SetText(text) end
end

local function Render()
	for r = 1, TRIES do
		local word = guesses[r] or (r == #guesses + 1 and state == "play" and cur) or ""
		local m = marks[r]
		for c = 1, LEN do
			local t = tiles[r][c]
			local ch = word:sub(c, c)
			local color = m and COL[m[c]] or (ch ~= "" and COL.typed or COL.empty)
			Paint(t, color, ch)
		end
	end
	-- a wrong word length shakes the row
	local row = tiles[#guesses + 1]
	if row then
		local dx = shakeT > 0 and math.sin(shakeT * 60) * 4 or 0
		for c = 1, LEN do
			row[c]:SetPoint("TOPLEFT", frame, "TOPLEFT", row[c].x + dx, row[c].y)
		end
	end
	for ch, k in pairs(keys) do
		local st = keyState[ch]
		Paint(k, st and COL[st] or COL.key)
	end
end

local function NewRound()
	answer = NextWord()
	guesses, marks, cur, keyState, shakeT = {}, {}, "", {}, 0
	state = "play"
	Message()
	Render()
end

local function Submit()
	if #cur < LEN then shakeT = 0.3 return end
	local m = Mark(cur)
	guesses[#guesses + 1] = cur
	marks[#marks + 1] = m
	for i = 1, LEN do
		local ch = cur:sub(i, i)
		if not keyState[ch] or RANK[m[i]] > RANK[keyState[ch]] then keyState[ch] = m[i] end
	end
	if cur == answer then state = "won" ns.Sound("Win")
	elseif #guesses >= TRIES then state = "lost" end
	cur = ""
	Message()
end

local function Type(ch)
	if state ~= "play" then return end
	if ch == "BACK" then cur = cur:sub(1, -2)
	elseif ch == "ENTER" then Submit()
	elseif #cur < LEN then cur = cur .. ch end
	Render()
end

local function Key(parent, label, w, value)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, KEY_H)
	b.bg = ns.Rect(b, COL.key, "BACKGROUND")
	b.bg:SetAllPoints()
	b.text = ns.Text(b, 11, ns.C.white)
	b.text:SetPoint("CENTER", 0, 0)
	b.text:SetText(label)
	b:SetScript("OnClick", function()
		if state ~= "play" then NewRound() return end
		Type(value)
	end)
	return b
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()

	tiles = {}
	local gw = LEN * TILE + (LEN - 1) * TGAP
	local x0 = (ns.AREA_W - gw) / 2
	for r = 1, TRIES do
		tiles[r] = {}
		for c = 1, LEN do
			local t = CreateFrame("Frame", nil, frame)
			t:SetSize(TILE, TILE)
			t.x, t.y = x0 + (c - 1) * (TILE + TGAP), -6 - (r - 1) * (TILE + TGAP)
			t:SetPoint("TOPLEFT", frame, "TOPLEFT", t.x, t.y)
			t.bg = ns.Rect(t, COL.empty, "BACKGROUND")
			t.bg:SetAllPoints()
			t.text = ns.Text(t, 20, ns.C.white)
			t.text:SetPoint("CENTER", 1, 0)
			tiles[r][c] = t
		end
	end

	keys = {}
	local ky = -6 - TRIES * (TILE + TGAP) - 4
	for i, row in ipairs(ROWS) do
		local n = #row
		local extra = (i == 3) and 2 * (44 + KGAP) or 0
		local rw = n * KEY_W + (n - 1) * KGAP + extra
		local x = (ns.AREA_W - rw) / 2
		if i == 3 then
			local enter = Key(frame, L["Enter"], 44, "ENTER")
			enter:SetPoint("TOPLEFT", frame, "TOPLEFT", x, ky)
			x = x + 44 + KGAP
		end
		for c = 1, n do
			local ch = row:sub(c, c)
			local k = Key(frame, ch, KEY_W, ch)
			k:SetPoint("TOPLEFT", frame, "TOPLEFT", x, ky)
			keys[ch] = k
			x = x + KEY_W + KGAP
		end
		if i == 3 then
			local back = Key(frame, "<-", 44, "BACK")
			back:SetPoint("TOPLEFT", frame, "TOPLEFT", x, ky)
		end
		ky = ky - KEY_H - KGAP
	end

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 10)
	shade = ns.Rect(over, { 0, 0, 0, 0.8 }, "BACKGROUND")
	shade:SetPoint("TOPLEFT", 0, -100) shade:SetPoint("TOPRIGHT", 0, -100) shade:SetHeight(60)
	msg = ns.Text(over, 16, ns.C.amber)
	msg:SetPoint("TOP", shade, "TOP", 0, -10)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start()
	list = Words()
	bag = nil
	NewRound()
end

function G.Stop() end

function G.Update(dt)
	if shakeT > 0 then shakeT = math.max(0, shakeT - dt) Render() end
end

function G.KeyDown(key)
	if state ~= "play" then
		if key == "ENTER" or key == "SPACE" then NewRound() return true end
		return #key == 1 or key == "BACKSPACE"
	end
	if key == "ENTER" then Type("ENTER") return true end
	if key == "BACKSPACE" or key == "DELETE" then Type("BACK") return true end
	if #key == 1 and key:match("%a") then Type(key:upper()) return true end
	return false
end

function G.KeyUp() end

ns.RegisterGame("words", G)
