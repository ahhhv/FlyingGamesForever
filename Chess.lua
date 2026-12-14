-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Chess against the computer, three levels. Full rules: castling, en passant,
-- promotion (always to a queen), check, mate, stalemate, the fifty-move rule,
-- threefold repetition and not enough material. Play white or black; a game
-- in progress is saved and picked up next time.
--
-- The engine: a 10x12 mailbox board, alpha-beta search with quiescence (it keeps
-- looking at captures past the depth limit), captures tried first, and a
-- material + piece-square evaluation. It runs as a coroutine a few milliseconds
-- per frame, so the game never stutters while it thinks.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local TEX = "Interface\\AddOns\\FlyingGamesForever\\Media\\Chess\\Pieces"
local SQ = 40
local BX, BY = (ns.AREA_W - 8 * SQ) / 2, -30
local LEVELS = {
	{ name = "Easy", depth = 1, nodes = 3000, noise = 90 },
	{ name = "Normal", depth = 3, nodes = 20000, noise = 0 },
	{ name = "Hard", depth = 5, nodes = 60000, noise = 0 },
}
local BUDGET_MS = 7          -- thinking time per frame
local THINK_MIN = 0.4

local G = { name = "Chess", desc = "Chess against the computer, in three levels.",
	help = "Click a piece, then where it goes   1/2/3: level" }

--------------------------------------------------------------------------------
-- engine
--------------------------------------------------------------------------------

local P, N, B, R, Q, K = 1, 2, 3, 4, 5, 6
local OFF = 7
local VALUE = { 100, 320, 330, 500, 900, 20000 }

-- piece-square tables (white's view, a8..h1 as written, i.e. rank 8 first)
local PST_SRC = {
	[P] = { 0,0,0,0,0,0,0,0, 50,50,50,50,50,50,50,50, 10,10,20,30,30,20,10,10, 5,5,10,25,25,10,5,5,
		0,0,0,20,20,0,0,0, 5,-5,-10,0,0,-10,-5,5, 5,10,10,-20,-20,10,10,5, 0,0,0,0,0,0,0,0 },
	[N] = { -50,-40,-30,-30,-30,-30,-40,-50, -40,-20,0,0,0,0,-20,-40, -30,0,10,15,15,10,0,-30, -30,5,15,20,20,15,5,-30,
		-30,0,15,20,20,15,0,-30, -30,5,10,15,15,10,5,-30, -40,-20,0,5,5,0,-20,-40, -50,-40,-30,-30,-30,-30,-40,-50 },
	[B] = { -20,-10,-10,-10,-10,-10,-10,-20, -10,0,0,0,0,0,0,-10, -10,0,5,10,10,5,0,-10, -10,5,5,10,10,5,5,-10,
		-10,0,10,10,10,10,0,-10, -10,10,10,10,10,10,10,-10, -10,5,0,0,0,0,5,-10, -20,-10,-10,-10,-10,-10,-10,-20 },
	[R] = { 0,0,0,0,0,0,0,0, 5,10,10,10,10,10,10,5, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5,
		-5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, 0,0,0,5,5,0,0,0 },
	[Q] = { -20,-10,-10,-5,-5,-10,-10,-20, -10,0,0,0,0,0,0,-10, -10,0,5,5,5,5,0,-10, -5,0,5,5,5,5,0,-5,
		0,0,5,5,5,5,0,-5, -10,5,5,5,5,5,0,-10, -10,0,5,0,0,0,0,-10, -20,-10,-10,-5,-5,-10,-10,-20 },
	[K] = { -30,-40,-40,-50,-50,-40,-40,-30, -30,-40,-40,-50,-50,-40,-40,-30, -30,-40,-40,-50,-50,-40,-40,-30, -30,-40,-40,-50,-50,-40,-40,-30,
		-20,-30,-30,-40,-40,-30,-30,-20, -10,-20,-20,-20,-20,-20,-20,-10, 20,20,0,0,0,0,20,20, 20,30,10,0,0,10,30,20 },
}
-- PST[piece][sq] for white; black uses the mirrored square
local PST_W, PST_B = {}, {}
local function Sq(file, rank) return 21 + file + rank * 10 end    -- file, rank 0..7
for p = 1, 6 do
	PST_W[p], PST_B[p] = {}, {}
	for rank = 0, 7 do
		for file = 0, 7 do
			local idx = (7 - rank) * 8 + file + 1
			PST_W[p][Sq(file, rank)] = PST_SRC[p][idx]
			PST_B[p][Sq(file, 7 - rank)] = PST_SRC[p][idx]
		end
	end
end

local KNIGHT = { -21, -19, -12, -8, 8, 12, 19, 21 }
local KING = { -11, -10, -9, -1, 1, 9, 10, 11 }
local DIAG = { -11, -9, 9, 11 }
local ORTH = { -10, -1, 1, 10 }

-- position
local b, side, castle, ep, half, kingSq
-- undo stack
local uMove, uCap, uCastle, uEp, uHalf = {}, {}, {}, {}, {}
local uTop = 0

-- castle rights as 4 flags in one number: 1 white short, 2 white long, 4 black short, 8 black long
local function HasC(f) return math.floor(castle / f) % 2 == 1 end

local function Reset()
	b = {}
	for i = 0, 121 do b[i] = OFF end
	local back = { R, N, B, Q, K, B, N, R }
	for f = 0, 7 do
		for r = 0, 7 do b[Sq(f, r)] = 0 end
		b[Sq(f, 0)] = back[f + 1]
		b[Sq(f, 1)] = P
		b[Sq(f, 6)] = -P
		b[Sq(f, 7)] = -back[f + 1]
	end
	side, castle, ep, half = 1, 15, 0, 0
	kingSq = { [1] = Sq(4, 0), [-1] = Sq(4, 7) }
	uTop = 0
end

local function Attacked(sq, by)
	-- pawns
	if by == 1 then
		if b[sq - 9] == P or b[sq - 11] == P then return true end
	else
		if b[sq + 9] == -P or b[sq + 11] == -P then return true end
	end
	for _, d in ipairs(KNIGHT) do if b[sq + d] == N * by then return true end end
	for _, d in ipairs(KING) do if b[sq + d] == K * by then return true end end
	for _, d in ipairs(DIAG) do
		local t = sq + d
		while b[t] == 0 do t = t + d end
		if b[t] == B * by or b[t] == Q * by then return true end
	end
	for _, d in ipairs(ORTH) do
		local t = sq + d
		while b[t] == 0 do t = t + d end
		if b[t] == R * by or b[t] == Q * by then return true end
	end
	return false
end

-- moves are numbers: from + to*128 + promo*16384 + flag*131072
-- flag: 1 en passant, 2 castle, 3 double pawn push
local function Enc(f, t, promo, flag) return f + t * 128 + (promo or 0) * 16384 + (flag or 0) * 131072 end
local function Dec(m)
	local f = m % 128
	local t = math.floor(m / 128) % 128
	local promo = math.floor(m / 16384) % 8
	local flag = math.floor(m / 131072)
	return f, t, promo, flag
end

local function Gen(list, capsOnly)
	local n = 0
	local s = side
	for sq = 21, 98 do
		local p = b[sq] * s
		if p > 0 and p < OFF then
			if p == P then
				local fwd = 10 * s
				local lastRank = s == 1 and 9 or 2     -- tens digit of the promotion rank
				local startRank = s == 1 and 3 or 8
				local t = sq + fwd
				if b[t] == 0 and not capsOnly then
					local promo = math.floor(t / 10) == lastRank and Q or 0
					n = n + 1 list[n] = Enc(sq, t, promo)
					if math.floor(sq / 10) == startRank and b[t + fwd] == 0 then n = n + 1 list[n] = Enc(sq, t + fwd, 0, 3) end
				elseif b[t] == 0 and capsOnly and math.floor(t / 10) == lastRank then
					n = n + 1 list[n] = Enc(sq, t, Q)
				end
				for _, d in ipairs({ fwd - 1, fwd + 1 }) do
					local c = sq + d
					local v = b[c]
					if v ~= OFF and v * s < 0 then
						local promo = math.floor(c / 10) == lastRank and Q or 0
						n = n + 1 list[n] = Enc(sq, c, promo)
					elseif c == ep and ep ~= 0 then
						n = n + 1 list[n] = Enc(sq, c, 0, 1)
					end
				end
			elseif p == N or p == K then
				for _, d in ipairs(p == N and KNIGHT or KING) do
					local t = sq + d
					local v = b[t]
					if v ~= OFF and (v * s < 0 or (v == 0 and not capsOnly)) then n = n + 1 list[n] = Enc(sq, t) end
				end
				if p == K and not capsOnly then
					local home = s == 1 and Sq(4, 0) or Sq(4, 7)
					if sq == home and not Attacked(sq, -s) then
						local short, long = s == 1 and 1 or 4, s == 1 and 2 or 8
						if HasC(short) and b[sq + 1] == 0 and b[sq + 2] == 0 and b[sq + 3] == R * s
							and not Attacked(sq + 1, -s) and not Attacked(sq + 2, -s) then
							n = n + 1 list[n] = Enc(sq, sq + 2, 0, 2)
						end
						if HasC(long) and b[sq - 1] == 0 and b[sq - 2] == 0 and b[sq - 3] == 0 and b[sq - 4] == R * s
							and not Attacked(sq - 1, -s) and not Attacked(sq - 2, -s) then
							n = n + 1 list[n] = Enc(sq, sq - 2, 0, 2)
						end
					end
				end
			else
				local dirs = p == B and DIAG or (p == R and ORTH or KING)
				for _, d in ipairs(dirs) do
					local t = sq + d
					while true do
						local v = b[t]
						if v == OFF then break end
						if v == 0 then
							if not capsOnly then n = n + 1 list[n] = Enc(sq, t) end
						else
							if v * s < 0 then n = n + 1 list[n] = Enc(sq, t) end
							break
						end
						t = t + d
					end
				end
			end
		end
	end
	return n
end

-- castling rights lost when these squares move or are captured
local CASTLE_MASK = {}
for i = 1, 120 do CASTLE_MASK[i] = 15 end
CASTLE_MASK[Sq(4, 0)] = 15 - 3 CASTLE_MASK[Sq(7, 0)] = 15 - 1 CASTLE_MASK[Sq(0, 0)] = 15 - 2
CASTLE_MASK[Sq(4, 7)] = 15 - 12 CASTLE_MASK[Sq(7, 7)] = 15 - 4 CASTLE_MASK[Sq(0, 7)] = 15 - 8

-- bitwise "and" of two 4-bit numbers
local function And4(a, c)
	local r, bit = 0, 1
	for _ = 1, 4 do
		if a % 2 == 1 and c % 2 == 1 then r = r + bit end
		a, c, bit = math.floor(a / 2), math.floor(c / 2), bit * 2
	end
	return r
end

local function Make(m)
	local f, t, promo, flag = Dec(m)
	uTop = uTop + 1
	uMove[uTop], uCastle[uTop], uEp[uTop], uHalf[uTop] = m, castle, ep, half
	local piece = b[f]
	local cap = b[t]
	if flag == 1 then
		local capSq = t - 10 * side
		cap = b[capSq]
		b[capSq] = 0
	end
	uCap[uTop] = cap
	b[t] = promo > 0 and promo * side or piece
	b[f] = 0
	if flag == 2 then
		if t > f then b[f + 1] = b[f + 3] b[f + 3] = 0 else b[f - 1] = b[f - 4] b[f - 4] = 0 end
	end
	if piece * side == K then kingSq[side] = t end
	ep = flag == 3 and (f + t) / 2 or 0
	half = (cap ~= 0 or piece * side == P) and 0 or half + 1
	castle = And4(And4(castle, CASTLE_MASK[f]), CASTLE_MASK[t])
	side = -side
end

local function Unmake()
	local m = uMove[uTop]
	local f, t, promo, flag = Dec(m)
	side = -side
	local piece = promo > 0 and P * side or b[t]
	b[f] = piece
	if flag == 1 then
		b[t] = 0
		b[t - 10 * side] = uCap[uTop]
	else
		b[t] = uCap[uTop]
	end
	if flag == 2 then
		if t > f then b[f + 3] = b[f + 1] b[f + 1] = 0 else b[f - 4] = b[f - 1] b[f - 1] = 0 end
	end
	if piece * side == K then kingSq[side] = f end
	castle, ep, half = uCastle[uTop], uEp[uTop], uHalf[uTop]
	uTop = uTop - 1
end

local function InCheck(s) return Attacked(kingSq[s], -s) end

-- legal moves for the side to move
local function Legal()
	local list, out = {}, {}
	local n = Gen(list, false)
	for i = 1, n do
		Make(list[i])
		if not InCheck(-side) then out[#out + 1] = list[i] end
		Unmake()
	end
	return out
end

local function Evaluate()
	local score = 0
	for sq = 21, 98 do
		local v = b[sq]
		if v ~= 0 and v ~= OFF then
			if v > 0 then score = score + VALUE[v] + PST_W[v][sq]
			else score = score - VALUE[-v] - PST_B[-v][sq] end
		end
	end
	return score * side
end

-- search ----------------------------------------------------------------------

local nodes, nodeLimit, aborted
local yieldEvery = 200

local function Order(list, n)
	-- captures first, most valuable victim / least valuable attacker
	local keys = {}
	for i = 1, n do
		local f, t, promo = Dec(list[i])
		local v = b[t]
		local k = 0
		if v ~= 0 then k = 10 * VALUE[math.abs(v)] - VALUE[math.abs(b[f])] / 10 + 100000 end
		if promo > 0 then k = k + 90000 end
		keys[list[i]] = k
	end
	local arr = {}
	for i = 1, n do arr[i] = list[i] end
	table.sort(arr, function(x, y) return keys[x] > keys[y] end)
	return arr
end

local function Tick()
	nodes = nodes + 1
	if nodes % yieldEvery == 0 then coroutine.yield() end
	if nodes > nodeLimit then aborted = true end
end

local function Quiesce(alpha, beta, qdepth)
	Tick()
	local stand = Evaluate()
	if stand >= beta then return beta end
	if stand > alpha then alpha = stand end
	if qdepth > 6 or aborted then return alpha end
	local list = {}
	local n = Gen(list, true)
	local arr = Order(list, n)
	for _, m in ipairs(arr) do
		Make(m)
		if not InCheck(-side) then
			local score = -Quiesce(-beta, -alpha, qdepth + 1)
			Unmake()
			if score >= beta then return beta end
			if score > alpha then alpha = score end
		else
			Unmake()
		end
		if aborted then break end
	end
	return alpha
end

local function Search(depth, alpha, beta, ply)
	if depth <= 0 then return Quiesce(alpha, beta, 0) end
	Tick()
	if half >= 100 then return 0 end
	local list = {}
	local n = Gen(list, false)
	local arr = Order(list, n)
	local any = false
	for _, m in ipairs(arr) do
		Make(m)
		if not InCheck(-side) then
			any = true
			local score = -Search(depth - 1, -beta, -alpha, ply + 1)
			Unmake()
			if score >= beta then return beta end
			if score > alpha then alpha = score end
		else
			Unmake()
		end
		if aborted then return alpha end
	end
	if not any then
		if InCheck(side) then return -100000 + ply end   -- mated: the sooner the worse
		return 0                                         -- stalemate
	end
	return alpha
end

-- the computer's move (coroutine)
local function Think(level)
	nodes, nodeLimit, aborted = 0, level.nodes, false
	local moves = Legal()
	if #moves == 0 then return nil end
	local best, scores = moves[1], {}
	for depth = 1, level.depth do
		local alpha = -math.huge
		local depthBest, done = nil, true
		-- try last iteration's best first
		table.sort(moves, function(x, y) return (scores[x] or -1e9) > (scores[y] or -1e9) end)
		for _, m in ipairs(moves) do
			Make(m)
			local s = -Search(depth - 1, -math.huge, -alpha + (level.noise > 0 and level.noise or 0), 1)
			Unmake()
			if aborted then done = false break end
			scores[m] = s
			if s > alpha then alpha, depthBest = s, m end
		end
		if done and depthBest then best = depthBest end
		if not done then break end
	end
	-- the easy level picks at random among the moves close to the best
	if level.noise > 0 then
		local top = scores[best] or 0
		local near = {}
		for _, m in ipairs(moves) do if scores[m] and scores[m] >= top - level.noise then near[#near + 1] = m end end
		if #near > 0 then best = near[math.random(#near)] end
	end
	return best
end

--------------------------------------------------------------------------------
-- game
--------------------------------------------------------------------------------

local frame, squares, pieces, dots, hud, status, lvlBtns, colorBtn, msg, msg2, shade
local state, levelNo, playerSide, sel, targets, lastF, lastT, played, keysSeen, result
local thinker, thinkT, choice, rootTop
local view, viewCheck = {}, nil   -- what's on screen: the engine's board changes while it thinks

local function DB()
	FlyingGamesForeverDB.chess = FlyingGamesForeverDB.chess or { level = 2, color = 1 }
	return FlyingGamesForeverDB.chess
end

local function MoveText(m)
	local f, t = Dec(m)
	local function S(i) return string.char(97 + (i % 10) - 1) .. tostring(math.floor(i / 10) - 1) end
	return S(f) .. S(t)
end

local function PosKey()
	local t = {}
	for sq = 21, 98 do if b[sq] ~= OFF then t[#t + 1] = b[sq] + 7 end end
	return table.concat(t, ",") .. "|" .. side .. castle .. ep
end

local function Save()
	local db = DB()
	if state == "play" then db.moves = played else db.moves = nil end
end

-- screen square for a board square (flipped when playing black)
local function ScreenXY(sq)
	local file, rank = sq % 10 - 1, math.floor(sq / 10) - 2
	if playerSide == -1 then file, rank = 7 - file, 7 - rank end
	return BX + file * SQ, BY - (7 - rank) * SQ
end

local function SquareAt(x, y)
	if not x then return nil end
	local file = math.floor((x - BX) / SQ)
	local row = math.floor((y + BY) / SQ)
	if file < 0 or file > 7 or row < 0 or row > 7 then return nil end
	local rank = 7 - row
	if playerSide == -1 then file, rank = 7 - file, 7 - rank end
	return Sq(file, rank)
end

local function InsufficientMaterial()
	local minors, other = 0, 0
	for sq = 21, 98 do
		local v = math.abs(b[sq])
		if v == N or v == B then minors = minors + 1 elseif v ~= 0 and v ~= OFF and v ~= K then other = other + 1 end
	end
	return other == 0 and minors <= 1
end

local function Snapshot()
	for i = 1, 120 do view[i] = b[i] end
	viewCheck = InCheck(side) and kingSq[side] or nil
end

local function Paint()
	local light, dark = { 0.91, 0.83, 0.67 }, { 0.66, 0.47, 0.31 }
	for sq, t in pairs(squares) do
		local file, rank = sq % 10 - 1, math.floor(sq / 10) - 2
		local c = (file + rank) % 2 == 1 and light or dark
		if sq == lastF or sq == lastT then c = { c[1] * 0.9 + 0.1, c[2] * 0.9 + 0.08, c[3] * 0.6 } end
		if sq == sel then c = { 0.55, 0.75, 0.45 } end
		if state ~= "over" and sq == viewCheck then c = { 0.85, 0.3, 0.25 } end
		t:SetColorTexture(c[1], c[2], c[3], 1)
		local x, y = ScreenXY(sq)
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
		local pc = pieces[sq]
		local v = view[sq] or 0
		if v ~= 0 then
			local col = v > 0 and 0 or 1
			local k = math.abs(v) - 1
			pc:SetTexCoord(k * 16 / 128, (k + 1) * 16 / 128, col * 0.5, col * 0.5 + 0.5)
			pc:ClearAllPoints()
			pc:SetPoint("CENTER", t, "CENTER", 0, 1)
			pc:Show()
		else
			pc:Hide()
		end
		local d = dots[sq]
		d:ClearAllPoints()
		d:SetPoint("CENTER", t, "CENTER")
		d:SetShown(targets and targets[sq] ~= nil)
	end
	local who
	if state == "play" then
		if not thinker and side == playerSide then who = viewCheck and L["Check! Your move"] or L["Your move"] else who = L["Thinking..."] end
	else
		who = ""
	end
	status:SetText(who)
	colorBtn.label:SetText(playerSide == 1 and L["You: white"] or L["You: black"])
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

local function CheckEnd()
	local legal = Legal()
	if #legal == 0 then
		state = "over"
		if InCheck(side) then
			result = side == playerSide and L["Checkmate: you lose"] or L["Checkmate: you win!"]
			ns.Sound(side == playerSide and "Boom" or "Win")
		else
			result = L["Stalemate: draw"]
		end
	elseif half >= 100 then state, result = "over", L["Fifty-move rule: draw"]
	elseif (keysSeen[PosKey()] or 0) >= 3 then state, result = "over", L["Threefold repetition: draw"]
	elseif InsufficientMaterial() then state, result = "over", L["Not enough material: draw"] end
	Save()
	Message()
	return state == "over"
end

local function StartThinking()
	rootTop = uTop
	thinker = coroutine.create(Think)
	thinkT, choice = 0, nil
end

local function Play(m)
	local f, t = Dec(m)
	local capture = b[t] ~= 0
	Make(m)
	lastF, lastT = f, t
	played[#played + 1] = MoveText(m)
	local key = PosKey()
	keysSeen[key] = (keysSeen[key] or 0) + 1
	sel, targets = nil, nil
	Snapshot()
	ns.Sound(capture and "Pop" or "Shoot")
	if not CheckEnd() then
		Save()
		if side ~= playerSide then StartThinking() end
	end
	Paint()
end

local function NewGame(keepMoves)
	Reset()
	played, keysSeen = {}, {}
	keysSeen[PosKey()] = 1
	sel, targets, lastF, lastT, result, thinker, choice = nil, nil, nil, nil, nil, nil, nil
	state = "play"
	-- replay a saved game
	if keepMoves then
		for _, text in ipairs(keepMoves) do
			local found
			for _, m in ipairs(Legal()) do if MoveText(m) == text then found = m break end end
			if not found then break end
			local f, t = Dec(found)
			Make(found)
			lastF, lastT = f, t
			played[#played + 1] = text
			local key = PosKey()
			keysSeen[key] = (keysSeen[key] or 0) + 1
		end
	end
	Snapshot()
	Message()
	if not CheckEnd() and side ~= playerSide then StartThinking() end
	Save()
	Paint()
end

local function Click()
	if state ~= "play" or side ~= playerSide or thinker then return end
	local sq = SquareAt(ns.Cursor(frame))
	if not sq then return end
	if targets and targets[sq] then Play(targets[sq]) return end
	if b[sq] ~= 0 and b[sq] * side > 0 then
		sel, targets = sq, {}
		for _, m in ipairs(Legal()) do
			local f, t = Dec(m)
			if f == sq then targets[t] = m end
		end
	else
		sel, targets = nil, nil
	end
	Paint()
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()
	Reset()
	squares, pieces, dots = {}, {}, {}
	local border = ns.Rect(frame, { 0.3, 0.2, 0.12 }, "BACKGROUND")
	border:SetPoint("TOPLEFT", BX - 4, BY + 4) border:SetSize(8 * SQ + 8, 8 * SQ + 8)
	for f = 0, 7 do
		for r = 0, 7 do
			local sq = Sq(f, r)
			local t = ns.Rect(frame, { 1, 1, 1 }, "BORDER")
			t:SetSize(SQ, SQ)
			squares[sq] = t
			local pc = frame:CreateTexture(nil, "ARTWORK")
			pc:SetTexture(TEX, nil, nil, "NEAREST")
			pc:SetSize(32, 32)
			pieces[sq] = pc
			local d = frame:CreateTexture(nil, "OVERLAY")
			d:SetTexture(ns.CIRCLE)
			d:SetSize(12, 12)
			d:SetVertexColor(0.2, 0.45, 0.2, 0.7)
			dots[sq] = d
		end
	end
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

	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 10)
	shade = ns.Rect(over, { 0, 0, 0, 0.8 }, "BACKGROUND")
	shade:SetPoint("LEFT", 0, -10) shade:SetPoint("RIGHT", 0, -10) shade:SetHeight(60)
	msg = ns.Text(over, 15, ns.C.amber)
	msg:SetPoint("TOP", shade, "TOP", 0, -12)
	msg2 = ns.Text(over, 10, ns.C.white)
	msg2:SetPoint("TOP", msg, "BOTTOM", 0, -8)
	return frame
end

-- stop thinking, putting the board back the way it was before the search
local function Abort()
	if thinker then
		while uTop > (rootTop or 0) do Unmake() end
	end
	thinker, choice = nil, nil
end

function G.SetLevel(i)
	levelNo = i
	DB().level = i
	for j, bt in ipairs(lvlBtns) do bt.label:SetTextColor(j == i and 1 or 0.6, j == i and 0.75 or 0.6, j == i and 0.2 or 0.7) end
end

function G.SwapColor()
	Abort()
	DB().color = -(DB().color or 1)
	playerSide = DB().color
	DB().moves = nil
	NewGame()
end

function G.Start()
	local db = DB()
	levelNo, playerSide = db.level or 2, db.color or 1
	NewGame(db.moves)
end

function G.Stop() Abort() end
function G.Restart() Abort() DB().moves = nil NewGame() end
function G.IsOver() return state ~= "play" end

function G.Update(dt)
	if state ~= "play" then return end
	if not thinker and side ~= playerSide then StartThinking() end
	if thinker then
		thinkT = thinkT + dt
		if not choice then
			local start = debugprofilestop and debugprofilestop()
			repeat
				local ok, res = coroutine.resume(thinker, LEVELS[levelNo])
				if not ok then thinker = nil error(res) end
				if coroutine.status(thinker) == "dead" then choice = res or false break end
			until not start or debugprofilestop() - start > BUDGET_MS
		end
		if choice ~= nil and thinkT >= THINK_MIN then
			local m = choice
			thinker, choice = nil, nil
			if m then Play(m) end
		end
	end
end

function G.KeyDown(key)
	local n = tonumber(key)
	if n and LEVELS[n] then G.SetLevel(n) return true end
	if key == "CLICK" then Click() return true end
	return false
end

function G.KeyUp() end

ns.RegisterGame("chess", G)
