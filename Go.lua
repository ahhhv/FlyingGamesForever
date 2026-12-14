-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Go on a 9x9 board against the computer, three levels. Captures, no suicide,
-- the ko rule, passing; two passes in a row end the game. Area scoring with
-- 6.5 komi for white; dead stones at the end are found by the computer and
-- shown faded. Play black or white; a game in progress is saved.
--
-- The computer plays Monte Carlo: for each candidate move it plays many quick
-- random games to the end (captures and saving stones in atari are preferred,
-- own eyes are never filled) and keeps the move that wins most often, helped
-- by "all moves as first" statistics. It thinks a few milliseconds per frame.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local N, NN = 9, 81
local KOMI = 6.5
local GAP = 32
local BX, BY = (ns.AREA_W - (N - 1) * GAP - 32) / 2, -34
local LEVELS = {
	{ name = "Easy", playouts = 300, top = 3 },
	{ name = "Normal", playouts = 1200, top = 1 },
	{ name = "Hard", playouts = 3000, top = 1 },
}
local BUDGET_MS = 12
local THINK_MIN = 0.4
local BLACK, WHITE = 1, 2

local G = { name = "Go", desc = "Go on a 9x9 board against the computer.",
	help = "Click a point to place a stone   P: pass   1/2/3: level" }

--------------------------------------------------------------------------------
-- board logic (works on any board array, so playouts can use it too)
--------------------------------------------------------------------------------

local NB, DG = {}, {}
for p = 1, NN do
	local x, y = (p - 1) % N, math.floor((p - 1) / N)
	NB[p], DG[p] = {}, {}
	if x > 0 then NB[p][#NB[p] + 1] = p - 1 end
	if x < N - 1 then NB[p][#NB[p] + 1] = p + 1 end
	if y > 0 then NB[p][#NB[p] + 1] = p - N end
	if y < N - 1 then NB[p][#NB[p] + 1] = p + N end
	for _, d in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
		local xx, yy = x + d[1], y + d[2]
		if xx >= 0 and xx < N and yy >= 0 and yy < N then DG[p][#DG[p] + 1] = yy * N + xx + 1 end
	end
end

local mark, gen = {}, 0
local stack = {}

-- liberties of the group at p, counting up to max (and one liberty found)
local function Libs(bd, p, max)
	gen = gen + 1
	local c = bd[p]
	local libs, lib = 0, nil
	local top = 1
	stack[1] = p
	mark[p] = gen
	while top > 0 do
		local q = stack[top]
		top = top - 1
		for _, r in ipairs(NB[q]) do
			if mark[r] ~= gen then
				local v = bd[r]
				if v == 0 then
					mark[r] = gen
					libs = libs + 1
					lib = r
					if libs >= max then return libs, lib end
				elseif v == c then
					mark[r] = gen
					top = top + 1
					stack[top] = r
				end
			end
		end
	end
	return libs, lib
end

local function RemoveGroup(bd, p)
	local c = bd[p]
	local n, top = 0, 1
	stack[1] = p
	bd[p] = 0
	while top > 0 do
		local q = stack[top]
		top = top - 1
		n = n + 1
		for _, r in ipairs(NB[q]) do
			if bd[r] == c then bd[r] = 0 top = top + 1 stack[top] = r end
		end
	end
	return n
end

local function Legal(bd, c, p, ko)
	if bd[p] ~= 0 or p == ko then return false end
	local o = 3 - c
	for _, q in ipairs(NB[p]) do
		local v = bd[q]
		if v == 0 then return true end
		if v == c and Libs(bd, q, 2) >= 2 then return true end
		if v == o and Libs(bd, q, 2) == 1 then return true end
	end
	return false
end

-- play a legal move; returns stones captured and the new ko point
local function Play(bd, c, p)
	bd[p] = c
	local o, caught, lastCaught = 3 - c, 0, nil
	for _, q in ipairs(NB[p]) do
		if bd[q] == o and Libs(bd, q, 1) == 0 then
			local n = RemoveGroup(bd, q)
			caught = caught + n
			lastCaught = q
		end
	end
	local ko = 0
	if caught == 1 then
		local libs = Libs(bd, p, 2)
		local alone = true
		for _, q in ipairs(NB[p]) do if bd[q] == c then alone = false end end
		if alone and libs == 1 then ko = lastCaught end
	end
	return caught, ko
end

-- an eye of colour c: all neighbours c, and not too many enemy diagonals
local function Eye(bd, c, p)
	if bd[p] ~= 0 then return false end
	for _, q in ipairs(NB[p]) do if bd[q] ~= c then return false end end
	local bad = 0
	for _, q in ipairs(DG[p]) do if bd[q] == 3 - c then bad = bad + 1 end end
	if #DG[p] < 4 then return bad == 0 end
	return bad < 2
end

-- area count of a finished playout: stones plus single-point eyes
local function PlayoutScore(bd)
	local black = 0
	for p = 1, NN do
		local v = bd[p]
		if v == BLACK then black = black + 1
		elseif v == WHITE then black = black - 1
		else
			local nb, nw = 0, 0
			for _, q in ipairs(NB[p]) do if bd[q] == BLACK then nb = nb + 1 elseif bd[q] == WHITE then nw = nw + 1 end end
			if nw == 0 and nb > 0 then black = black + 1 elseif nb == 0 and nw > 0 then black = black - 1 end
		end
	end
	return black - KOMI
end

local pb, first, empties = {}, {}, {}

-- a quick random game from bd with c to move; returns black's margin
local function Playout(bd, c, ko, lastMove)
	for p = 1, NN do pb[p] = bd[p] first[p] = 0 end
	local passes, moves = 0, 0
	while passes < 2 and moves < 200 do
		local move
		-- answer the last move: capture a group in atari, or save one of ours
		if lastMove and lastMove > 0 then
			for _, q in ipairs(NB[lastMove]) do
				local v = pb[q]
				if v ~= 0 then
					local libs, lib = Libs(pb, q, 2)
					if libs == 1 and Legal(pb, c, lib, ko) and not Eye(pb, c, lib) then move = lib break end
				end
			end
			if not move and pb[lastMove] ~= 0 then
				local libs, lib = Libs(pb, lastMove, 2)
				if libs == 1 and Legal(pb, c, lib, ko) then move = lib end
			end
		end
		if not move then
			local n = 0
			for p = 1, NN do if pb[p] == 0 then n = n + 1 empties[n] = p end end
			if n > 0 then
				local start = math.random(n)
				for k = 0, n - 1 do
					local p = empties[(start + k - 1) % n + 1]
					if not Eye(pb, c, p) and Legal(pb, c, p, ko) then move = p break end
				end
			end
		end
		if move then
			local _, k = Play(pb, c, move)
			ko = k
			if first[move] == 0 then first[move] = c end
			passes = 0
		else
			ko = 0
			passes = passes + 1
		end
		lastMove = move
		c = 3 - c
		moves = moves + 1
	end
	return PlayoutScore(pb)
end

--------------------------------------------------------------------------------
-- the computer
--------------------------------------------------------------------------------

local board, toPlay, ko, passes, caps, played, lastMove, state, levelNo, playerColor
local thinker, thinkT, choice, aiPassNote

local function Think(level, bd, c, k, last)
	local cands = {}
	for p = 1, NN do if not Eye(bd, c, p) and Legal(bd, c, p, k) then cands[#cands + 1] = p end end
	if #cands == 0 then return 0, 0 end
	local n, w, an, aw = {}, {}, {}, {}
	for _, p in ipairs(cands) do n[p], w[p], an[p], aw[p] = 0, 0, 0, 0 end
	local copy = {}
	local total = 0
	for it = 1, level.playouts do
		-- pick a candidate: win rate, blended with "all moves as first", plus exploration
		local best, bestV = nil, -1
		local logT = math.log(total + 1)
		for _, p in ipairs(cands) do
			local beta = math.sqrt(600 / (3 * n[p] + 600))
			local q = n[p] > 0 and w[p] / n[p] or 0.5
			local aq = an[p] > 0 and aw[p] / an[p] or 0.5
			local v = (1 - beta) * q + beta * aq + 0.35 * math.sqrt(logT / (n[p] + 1))
			if v > bestV then best, bestV = p, v end
		end
		for p = 1, NN do copy[p] = bd[p] end
		local _, k2 = Play(copy, c, best)
		local margin = Playout(copy, 3 - c, k2, best)
		local win = ((margin > 0) == (c == BLACK)) and 1 or 0
		n[best], w[best] = n[best] + 1, w[best] + win
		an[best], aw[best] = an[best] + 1, aw[best] + win
		for _, p in ipairs(cands) do
			if p ~= best and first[p] == c then an[p], aw[p] = an[p] + 1, aw[p] + win end
		end
		total = total + 1
		if it % 4 == 0 then coroutine.yield() end
	end
	table.sort(cands, function(a, b2) return n[a] > n[b2] end)
	local pick = cands[math.random(math.min(level.top, #cands))]
	return pick, w[pick] / math.max(1, n[pick])
end

-- who owns each point at the end: many playouts from the final position
local function Ownership(bd, c)
	local own = {}
	for p = 1, NN do own[p] = 0 end
	local runs = 200
	for _ = 1, runs do
		Playout(bd, c, 0, nil)
		for p = 1, NN do
			local v = pb[p]
			if v == 0 then
				local nb, nw = 0, 0
				for _, q in ipairs(NB[p]) do if pb[q] == BLACK then nb = nb + 1 elseif pb[q] == WHITE then nw = nw + 1 end end
				v = (nw == 0 and nb > 0) and BLACK or ((nb == 0 and nw > 0) and WHITE or 0)
			end
			if v == BLACK then own[p] = own[p] + 1 elseif v == WHITE then own[p] = own[p] - 1 end
		end
	end
	for p = 1, NN do own[p] = own[p] / runs end
	return own
end

--------------------------------------------------------------------------------
-- game
--------------------------------------------------------------------------------

local frame, stonesT, shineT, lastT, terrT, ghost, status, capsText, lvlBtns, colorBtn, passBtn, msg, msg2, shade
local dead, territory, result

local function DB()
	FlyingGamesForeverDB.go = FlyingGamesForeverDB.go or { level = 2, color = BLACK }
	return FlyingGamesForeverDB.go
end

local function XY(p)
	local x, y = (p - 1) % N, math.floor((p - 1) / N)
	return BX + 16 + x * GAP, BY - 16 - y * GAP
end

local function PointAt(x, y)
	if not x then return nil end
	local gx = math.floor((x - BX - 16) / GAP + 0.5)
	local gy = math.floor((y + BY - 16) / GAP + 0.5)
	if gx < 0 or gy < 0 or gx >= N or gy >= N then return nil end
	return gy * N + gx + 1
end

local function Save()
	DB().moves = state == "play" and played or nil
end

local function Paint()
	for p = 1, NN do
		local v = board[p]
		local t, s = stonesT[p], shineT[p]
		if v ~= 0 then
			local a = (dead and dead[p]) and 0.35 or 1
			if v == BLACK then t:SetVertexColor(0.08, 0.08, 0.1, a) s:SetVertexColor(1, 1, 1, 0.18 * a)
			else t:SetVertexColor(0.95, 0.94, 0.9, a) s:SetVertexColor(1, 1, 1, 0.6 * a) end
			t:Show() s:Show()
			t.ring:SetShown(v == WHITE) t.ring:SetAlpha(a)
		else
			t:Hide() s:Hide() t.ring:Hide()
		end
		local tt = terrT[p]
		local owner = territory and territory[p]
		if owner and (v == 0 or (dead and dead[p])) then
			if owner == BLACK then tt:SetColorTexture(0.05, 0.05, 0.08, 0.9) else tt:SetColorTexture(0.97, 0.97, 0.95, 0.95) end
			tt:Show()
		else
			tt:Hide()
		end
	end
	if lastMove and lastMove > 0 and board[lastMove] ~= 0 then
		local x, y = XY(lastMove)
		lastT:ClearAllPoints()
		lastT:SetPoint("CENTER", frame, "TOPLEFT", x, y)
		lastT:Show()
	else
		lastT:Hide()
	end
	local who = ""
	if state == "play" then
		if aiPassNote then who = L["The computer passes"] .. "   " end
		who = who .. ((toPlay == playerColor and not thinker) and L["Your move"] or L["Thinking..."])
	end
	status:SetText(who)
	local cpu = 3 - playerColor
	capsText:SetText(string.format(L["Captures: you %d, CPU %d"], caps[playerColor], caps[cpu]))
	colorBtn.label:SetText(playerColor == BLACK and L["You: black"] or L["You: white"])
	for i, bt in ipairs(lvlBtns) do bt.label:SetTextColor(i == levelNo and 1 or 0.6, i == levelNo and 0.75 or 0.6, i == levelNo and 0.2 or 0.7) end
end

local function Message()
	local show = state == "over"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if show then
		msg:SetText(result or "")
		msg2:SetText(L["R: new game"])
	end
end

-- end of the game: find dead stones, count area
local function Finish()
	state = "over"
	thinker = nil
	local own = Ownership(board, toPlay)
	dead = {}
	local final = {}
	for p = 1, NN do
		local v = board[p]
		if v == BLACK and own[p] < -0.4 then dead[p] = true v = 0 end
		if v == WHITE and own[p] > 0.4 then dead[p] = true v = 0 end
		final[p] = v
	end
	-- empty regions touching only one colour belong to it
	territory = {}
	local seen = {}
	local black, white = 0, 0
	for p = 1, NN do
		if final[p] == BLACK then black = black + 1 elseif final[p] == WHITE then white = white + 1 end
	end
	for p = 1, NN do
		if final[p] == 0 and not seen[p] then
			local region, touch, top = {}, {}, 1
			local st = { p }
			seen[p] = true
			while top > 0 do
				local q = st[top]
				st[top] = nil
				top = top - 1
				region[#region + 1] = q
				for _, r in ipairs(NB[q]) do
					if final[r] == 0 then
						if not seen[r] then seen[r] = true top = top + 1 st[top] = r end
					else
						touch[final[r]] = true
					end
				end
			end
			local owner = (touch[BLACK] and not touch[WHITE]) and BLACK or ((touch[WHITE] and not touch[BLACK]) and WHITE or nil)
			if owner then
				for _, q in ipairs(region) do territory[q] = owner end
				if owner == BLACK then black = black + #region else white = white + #region end
			end
		end
	end
	local margin = black - (white + KOMI)
	local winner = margin > 0 and BLACK or WHITE
	local by = string.format("%.1f", math.abs(margin))
	result = string.format(L["Black %d   White %d (+%s)"], black, white, tostring(KOMI)) .. "\n"
		.. (winner == playerColor and string.format(L["You win by %s"], by) or string.format(L["The computer wins by %s"], by))
	ns.Sound(winner == playerColor and "Win" or "Boom")
	Save()
	Message()
	Paint()
end

local function DoMove(p)
	aiPassNote = false
	if p == 0 then
		passes = passes + 1
		ko = 0
		played[#played + 1] = 0
		lastMove = 0
		toPlay = 3 - toPlay
		if passes >= 2 then Finish() return end
	else
		passes = 0
		local caught, k = Play(board, toPlay, p)
		caps[toPlay] = caps[toPlay] + caught
		ko = k
		played[#played + 1] = p
		lastMove = p
		ns.Sound(caught > 0 and "Pop" or "Shoot")
		toPlay = 3 - toPlay
	end
	Save()
	Paint()
end

local function NewGame(moves)
	board = {}
	for p = 1, NN do board[p] = 0 end
	toPlay, ko, passes, caps, played, lastMove = BLACK, 0, 0, { [1] = 0, [2] = 0 }, {}, nil
	dead, territory, result, thinker, choice, aiPassNote = nil, nil, nil, nil, nil, false
	state = "play"
	if moves then
		for _, p in ipairs(moves) do
			if p == 0 then passes = passes + 1 ko = 0 played[#played + 1] = 0 lastMove = 0 toPlay = 3 - toPlay
			elseif Legal(board, toPlay, p, ko) then
				passes = 0
				local caught, k = Play(board, toPlay, p)
				caps[toPlay] = caps[toPlay] + caught
				ko = k
				played[#played + 1] = p
				lastMove = p
				toPlay = 3 - toPlay
			else break end
		end
	end
	Message()
	Save()
	Paint()
end

local function PlayerMove(p)
	if state ~= "play" or toPlay ~= playerColor or thinker then return end
	if p ~= 0 and not Legal(board, toPlay, p, ko) then return end
	DoMove(p)
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()
	local size = (N - 1) * GAP + 32
	local wood = ns.Rect(frame, { 0.86, 0.68, 0.40 }, "BACKGROUND")
	wood:SetPoint("TOPLEFT", BX, BY) wood:SetSize(size, size)
	local edge = ns.Rect(frame, { 0.55, 0.38, 0.18 }, "BACKGROUND", -1)
	edge:SetPoint("TOPLEFT", BX - 3, BY + 3) edge:SetSize(size + 6, size + 6)
	for i = 0, N - 1 do
		local h = ns.Rect(frame, { 0.25, 0.17, 0.08 }, "BORDER")
		h:SetPoint("TOPLEFT", BX + 16, BY - 16 - i * GAP) h:SetSize((N - 1) * GAP + 1, 1)
		local v = ns.Rect(frame, { 0.25, 0.17, 0.08 }, "BORDER")
		v:SetPoint("TOPLEFT", BX + 16 + i * GAP, BY - 16) v:SetSize(1, (N - 1) * GAP + 1)
	end
	for _, s in ipairs({ { 2, 2 }, { 6, 2 }, { 4, 4 }, { 2, 6 }, { 6, 6 } }) do
		local d = frame:CreateTexture(nil, "BORDER", nil, 1)
		d:SetTexture(ns.CIRCLE)
		d:SetSize(6, 6)
		d:SetVertexColor(0.25, 0.17, 0.08, 1)
		d:SetPoint("CENTER", frame, "TOPLEFT", BX + 16 + s[1] * GAP + 0.5, BY - 16 - s[2] * GAP - 0.5)
	end
	stonesT, shineT, terrT = {}, {}, {}
	for p = 1, NN do
		local x, y = XY(p)
		local ring = frame:CreateTexture(nil, "ARTWORK")
		ring:SetTexture(ns.CIRCLE)
		ring:SetSize(30, 30)
		ring:SetVertexColor(0.3, 0.3, 0.3, 1)
		ring:SetPoint("CENTER", frame, "TOPLEFT", x, y)
		local t = frame:CreateTexture(nil, "ARTWORK", nil, 1)
		t:SetTexture(ns.CIRCLE)
		t:SetSize(28, 28)
		t:SetPoint("CENTER", frame, "TOPLEFT", x, y)
		t.ring = ring
		local s = frame:CreateTexture(nil, "ARTWORK", nil, 2)
		s:SetTexture(ns.CIRCLE)
		s:SetSize(9, 9)
		s:SetPoint("CENTER", frame, "TOPLEFT", x - 5, y + 5)
		local tt = frame:CreateTexture(nil, "OVERLAY")
		tt:SetSize(9, 9)
		tt:SetPoint("CENTER", frame, "TOPLEFT", x, y)
		stonesT[p], shineT[p], terrT[p] = t, s, tt
		t:Hide() s:Hide() ring:Hide() tt:Hide()
	end
	lastT = frame:CreateTexture(nil, "OVERLAY", nil, 1)
	lastT:SetTexture(ns.CIRCLE)
	lastT:SetSize(8, 8)
	lastT:SetVertexColor(0.9, 0.2, 0.2, 1)
	ghost = frame:CreateTexture(nil, "ARTWORK", nil, 3)
	ghost:SetTexture(ns.CIRCLE)
	ghost:SetSize(28, 28)
	ghost:Hide()

	status = ns.Text(frame, 11, ns.C.amber)
	status:SetPoint("TOPLEFT", 8, -8)
	lvlBtns = {}
	for i, l in ipairs(LEVELS) do
		local bt = ns.Button(frame, L[l.name], 54, 18, function() G.SetLevel(i) end, ns.C.dim)
		bt:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -94 - (3 - i) * 58, -4)
		lvlBtns[i] = bt
	end
	colorBtn = ns.Button(frame, "", 86, 18, function() G.SwapColor() end, ns.C.cyan)
	colorBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
	capsText = ns.Text(frame, 10, ns.C.white)
	capsText:SetPoint("BOTTOMLEFT", 8, 10)
	passBtn = ns.Button(frame, L["Pass"], 70, 20, function() PlayerMove(0) end, ns.C.pink)
	passBtn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 6)

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 10)
	shade = ns.Rect(over, { 0, 0, 0, 0.8 }, "BACKGROUND")
	shade:SetPoint("LEFT", 0, -10) shade:SetPoint("RIGHT", 0, -10) shade:SetHeight(72)
	msg = ns.Text(over, 13, ns.C.amber)
	msg:SetPoint("TOP", shade, "TOP", 0, -10)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("BOTTOM", shade, "BOTTOM", 0, 8)
	return frame
end

function G.SetLevel(i)
	levelNo = i
	DB().level = i
	for j, bt in ipairs(lvlBtns) do bt.label:SetTextColor(j == i and 1 or 0.6, j == i and 0.75 or 0.6, j == i and 0.2 or 0.7) end
end

function G.SwapColor()
	thinker, choice = nil, nil
	DB().color = 3 - (DB().color or BLACK)
	playerColor = DB().color
	DB().moves = nil
	NewGame()
end

function G.Start()
	local db = DB()
	levelNo, playerColor = db.level or 2, db.color or BLACK
	NewGame(db.moves)
end

function G.Stop() thinker, choice = nil, nil end
function G.Restart() thinker, choice = nil, nil DB().moves = nil NewGame() end
function G.IsOver() return state ~= "play" end

function G.Update(dt)
	if state ~= "play" then ghost:Hide() return end
	-- a see-through stone where yours would go
	local p = PointAt(ns.Cursor(frame))
	if p and toPlay == playerColor and not thinker and Legal(board, toPlay, p, ko) then
		local x, y = XY(p)
		ghost:ClearAllPoints()
		ghost:SetPoint("CENTER", frame, "TOPLEFT", x, y)
		if playerColor == BLACK then ghost:SetVertexColor(0.08, 0.08, 0.1, 0.45) else ghost:SetVertexColor(1, 1, 1, 0.55) end
		ghost:Show()
	else
		ghost:Hide()
	end

	if toPlay ~= playerColor and not thinker then
		thinker = coroutine.create(Think)
		thinkT, choice = 0, nil
		Paint()
	end
	if thinker then
		thinkT = thinkT + dt
		if not choice then
			local start = debugprofilestop and debugprofilestop()
			repeat
				local ok, mv, rate = coroutine.resume(thinker, LEVELS[levelNo], board, toPlay, ko, lastMove)
				if not ok then thinker = nil error(mv) end
				if coroutine.status(thinker) == "dead" then
					-- pass when the player has passed and we're ahead (or hopelessly behind),
					-- or when there's nothing useful left to play
					if mv ~= 0 and lastMove == 0 and (rate >= 0.5 or rate < 0.15) then mv = 0 end
					choice = mv
					break
				end
			until not start or debugprofilestop() - start > BUDGET_MS
		end
		if choice and thinkT >= THINK_MIN then
			local mv = choice
			thinker, choice = nil, nil
			DoMove(mv)
			if mv == 0 and state == "play" then aiPassNote = true Paint() end
		end
	end
end

function G.KeyDown(key)
	local n = tonumber(key)
	if n and LEVELS[n] then G.SetLevel(n) return true end
	if key == "P" then PlayerMove(0) return true end
	if key == "CLICK" then
		local p = PointAt(ns.Cursor(frame))
		if p then PlayerMove(p) end
		return true
	end
	return false
end

function G.KeyUp() end

ns.RegisterGame("go", G)
