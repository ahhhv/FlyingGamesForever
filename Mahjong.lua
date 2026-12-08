-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Mahjong: remove the tiles in matching pairs. A tile is free when nothing lies
-- on top of it and its left or right side is open. Two layouts (72 and 144
-- tiles); every deal is solvable (built by removing free pairs backwards).
-- Faces are game icons (Icons.lua).
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local TW, TH, LIFT = 24, 30, 4
local TOP = -30
local ROOM_H = 326 -- height left for the board under the buttons

local G = { name = "Mahjong", desc = "Clear the pyramid by removing matching free tiles.",
	help = "Click two free matching tiles   H: hint   S: shuffle   Z: undo   1/2: layout" }

-- layouts: layers of { cols, rows, first col, first row } on a common grid;
-- tw/th: tile size, as big as the area allows
local LAYOUTS = {
	{ name = "Small pyramid", tw = 40, th = 50, layers = { { 8, 6, 0, 0 }, { 6, 3, 1, 1 }, { 3, 2, 2, 2 } } },
	{ name = "Big pyramid", tw = 29, th = 36, layers = { { 12, 8, 0, 0 }, { 8, 4, 2, 2 }, { 4, 3, 4, 2 }, { 2, 2, 5, 3 } } },
}

local frame, board, tilesF, hud, layoutBtns, msg, msg2, shade
local layoutNo, tiles, index, sel, history, hint, hintT, state, time

local function Message()
	local show = state ~= "play"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if state == "won" then msg:SetText(L["Board cleared!"]) msg2:SetText(string.format(L["In %d seconds   R: new game"], math.floor(time)))
	elseif state == "stuck" then msg:SetText(L["No moves left"]) msg2:SetText(L["S: shuffle   Z: undo   R: new game"]) end
end

local function At(gx, gy, layer)
	local t = index[layer * 10000 + gy * 100 + gx]
	if t and not t.gone then return t end
end

local function Free(t)
	if t.gone then return false end
	if At(t.gx, t.gy, t.layer + 1) then return false end
	return not At(t.gx - 1, t.gy, t.layer) or not At(t.gx + 1, t.gy, t.layer)
end

local function Remaining()
	local list = {}
	for _, t in ipairs(tiles) do if not t.gone then list[#list + 1] = t end end
	return list
end

-- give the remaining tiles faces so that they can all be removed: take free pairs
-- away one by one (backwards play) and give each pair the same face
local function DealFaces(list)
	local kinds = ns.PickIcons(math.min(36, #ns.IconList()))
	for attempt = 1, 50 do
		local saved = {}
		for _, t in ipairs(list) do saved[t] = t.gone end
		local ok, pairNo = true, 0
		local left = #list
		while left > 0 do
			local free = {}
			for _, t in ipairs(list) do if not t.gone and Free(t) then free[#free + 1] = t end end
			if #free < 2 then ok = false break end
			local a = table.remove(free, math.random(#free))
			local b = table.remove(free, math.random(#free))
			pairNo = pairNo + 1
			local face = kinds[(pairNo - 1) % #kinds + 1]
			a.face, b.face = face, face
			a.gone, b.gone = true, true
			left = left - 2
		end
		for _, t in ipairs(list) do t.gone = saved[t] end
		if ok then return true end
	end
	return false
end

local function HasMove()
	local free = {}
	for _, t in ipairs(tiles) do if Free(t) then free[#free + 1] = t end end
	for i = 1, #free do
		for j = i + 1, #free do
			if free[i].face == free[j].face then return free[i], free[j] end
		end
	end
end

local function Paint()
	for _, t in ipairs(tiles) do
		local b = t.btn
		if t.gone then b:Hide() else
			b:Show()
			b.icon:SetTexture(t.face)
			local free = Free(t)
			local k = free and 1 or 0.55
			b.icon:SetVertexColor(k, k, k, 1)
			b.face:SetColorTexture(0.95 * k, 0.92 * k, 0.82 * k, 1)
			local lit = sel == t or (hintT > 0 and hint and (hint[1] == t or hint[2] == t))
			b.glow:SetShown(lit)
		end
	end
	hud:SetText(string.format("%s %d   %s %d", L["Tiles"], #Remaining(), L["Time"], math.floor(time)))
end

local function SizeTile(b)
	b:SetSize(TW + LIFT, TH + LIFT)
	b.side:SetSize(TW, TH)
	b.side:SetPoint("TOPLEFT", LIFT, -LIFT)
	b.edge:SetSize(TW, TH)
	b.face:SetSize(TW - 2, TH - 2)
	local isz = TW - 6
	b.icon:SetSize(isz, isz)
	b.icon:SetPoint("TOP", b.face, "TOP", 0, -math.floor((TH - 2 - isz) / 2))
	b.glow:SetSize(TW, TH)
end

local function Build()
	for _, b in ipairs(tilesF) do b:Hide() end
	tiles, index = {}, {}
	local lay = LAYOUTS[layoutNo]
	TW, TH = lay.tw, lay.th
	for _, b in ipairs(tilesF) do SizeTile(b) end
	local base = lay.layers[1]
	local x0 = (ns.AREA_W - base[1] * TW) / 2 + #lay.layers * LIFT / 2
	local nl = #lay.layers
	local y0 = TOP - math.max(0, (ROOM_H - base[2] * TH - nl * LIFT) / 2) - (nl - 1) * LIFT
	local n = 0
	for li, l in ipairs(lay.layers) do
		for row = 0, l[2] - 1 do
			for col = 0, l[1] - 1 do
				n = n + 1
				local t = { gx = l[3] + col, gy = l[4] + row, layer = li - 1, btn = tilesF[n] }
				local b = t.btn
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", frame, "TOPLEFT", x0 + t.gx * TW - t.layer * LIFT, y0 - t.gy * TH + t.layer * LIFT)
				b:SetFrameLevel(board:GetFrameLevel() + 1 + t.layer * 12 + t.gy)
				b.tile = t
				tiles[#tiles + 1] = t
				index[t.layer * 10000 + t.gy * 100 + t.gx] = t
			end
		end
	end
end

local function NewGame(n)
	layoutNo = n or layoutNo or 1
	Build()
	DealFaces(tiles)
	sel, history, hint, hintT, time = nil, {}, nil, 0, 0
	state = "play"
	for i, b in ipairs(layoutBtns) do b.label:SetTextColor(i == layoutNo and 1 or 0.6, i == layoutNo and 0.75 or 0.6, i == layoutNo and 0.2 or 0.7) end
	Message()
	Paint()
end

local function CheckEnd()
	if #Remaining() == 0 then state = "won" ns.Sound("Win")
	elseif not HasMove() then state = "stuck" end
	Message()
end

local function Click(t)
	if state ~= "play" or t.gone or not Free(t) then return end
	if sel == t then sel = nil
	elseif sel and sel.face == t.face then
		sel.gone, t.gone = true, true
		history[#history + 1] = { sel, t }
		sel = nil
		ns.Sound("Pop")
		CheckEnd()
	else
		sel = t
	end
	Paint()
end

local function Shuffle()
	local list = Remaining()
	if #list == 0 then return end
	DealFaces(list)
	sel, hint = nil, nil
	if state == "stuck" then state = "play" end
	CheckEnd()
	Paint()
end

local function Undo()
	local h = table.remove(history)
	if not h then return end
	h[1].gone, h[2].gone = false, false
	sel = nil
	state = "play"
	Message()
	Paint()
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()
	board = CreateFrame("Frame", nil, frame)
	board:SetAllPoints()

	hud = ns.Text(frame, 11, ns.C.amber)
	hud:SetPoint("TOPLEFT", 10, -8)
	layoutBtns = {}
	for i = 1, #LAYOUTS do
		local b = ns.Button(frame, i == 1 and "72" or "144", 40, 18, function() NewGame(i) end, ns.C.dim)
		b:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10 - (#LAYOUTS - i) * 44 - 120, -4)
		layoutBtns[i] = b
	end
	local hintBtn = ns.Button(frame, L["Hint"], 56, 18, function() G.KeyDown("H") end, ns.C.amber)
	hintBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -70, -4)
	local shuf = ns.Button(frame, L["Shuffle"], 56, 18, function() Shuffle() end, ns.C.pink)
	shuf:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -4)

	tilesF = {}
	for i = 1, 144 do
		local b = CreateFrame("Button", nil, board)
		b:SetSize(TW + LIFT, TH + LIFT)
		b.side = ns.Rect(b, { 0.55, 0.48, 0.35 }, "BACKGROUND")
		b.edge = ns.Rect(b, { 0.15, 0.12, 0.08 }, "BORDER")
		b.edge:SetPoint("TOPLEFT", 0, 0)
		b.face = ns.Rect(b, { 0.95, 0.92, 0.82 }, "ARTWORK")
		b.face:SetPoint("TOPLEFT", 1, -1)
		b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1)
		b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		b.glow = ns.Rect(b, { 1, 0.85, 0.2, 0.45 }, "OVERLAY")
		b.glow:SetPoint("TOPLEFT", 0, 0)
		SizeTile(b)
		b:SetScript("OnClick", function(self) Click(self.tile) end)
		b:Hide()
		tilesF[i] = b
	end

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 80)
	shade = ns.Rect(over, { 0, 0, 0, 0.8 }, "BACKGROUND")
	shade:SetPoint("LEFT", 0, -10) shade:SetPoint("RIGHT", 0, -10) shade:SetHeight(60)
	msg = ns.Text(over, 16, ns.C.amber)
	msg:SetPoint("TOP", shade, "TOP", 0, -10)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

function G.Start() NewGame(layoutNo or 1) end
function G.Restart() NewGame() end
function G.IsOver() return state == "won" end

function G.Stop() end

function G.Update(dt)
	if state == "play" then time = time + dt end
	if hintT > 0 then hintT = hintT - dt if hintT <= 0 then Paint() end end
	hud:SetText(string.format("%s %d   %s %d", L["Tiles"], #Remaining(), L["Time"], math.floor(time)))
end

function G.KeyDown(key)
	local n = tonumber(key)
	if n and LAYOUTS[n] then NewGame(n) return true end
	if key == "S" then Shuffle() return true end
	if key == "Z" then Undo() return true end
	if key == "H" then
		local a, b = HasMove()
		if a then hint, hintT = { a, b }, 2 Paint() end
		return true
	end
	return false
end

function G.KeyUp() end

ns.RegisterGame("mahjong", G)
