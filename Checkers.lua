-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Checkers (Spanish rules) against the computer, three levels.
--   Men move and capture diagonally forwards, one square.
--   Kings fly: they move and capture any distance along a diagonal.
--   Capturing is compulsory, and you must take the most pieces you can; if two
--   captures take as many, the one taking more kings; then the one made by a king.
--   Pieces taken are lifted at the end of the move and can't be jumped twice.
--   A man reaching the far row becomes a king.
-- You lose when you have no pieces or no move. A draw after the same position
-- three times, or 50 moves in a row with no capture and no man moved.
-- Play white or black; undo; a game in progress is saved.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local TEX = "Interface\\AddOns\\FlyingGamesForever\\Media\\Checkers\\Pieces"
local SQ = 40
local BX, BY = (ns.AREA_W - 8 * SQ) / 2, -30
local LEVELS = {
	{ name = "Easy", depth = 2, nodes = 3000, noise = 60 },
	{ name = "Normal", depth = 5, nodes = 20000, noise = 0 },
	{ name = "Hard", depth = 8, nodes = 70000, noise = 0 },
}
local BUDGET_MS, THINK_MIN = 7, 0.4
local WHITE, BLACK = 1, -1

local G = { name = "Checkers", desc = "Checkers (Spanish rules) against the computer, in three levels.",
	help = "Click a piece, then where it goes   Z: undo   1/2/3: level" }

--------------------------------------------------------------------------------
-- rules
--------------------------------------------------------------------------------

-- squares 1..64: r (0 = white's back row) * 8 + c + 1; only dark squares are used
local function Sq(r, c) return r * 8 + c + 1 end
local function RC(s) return math.floor((s - 1) / 8), (s - 1) % 8 end
local function On(r, c) return r >= 0 and r < 8 and c >= 0 and c < 8 end
local DIAG = { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }

local b, side   -- board: 1/-1 men, 2/-2 kings, 0 empty; side to move

local function Reset()
	b = {}
	for s = 1, 64 do b[s] = 0 end
	for r = 0, 7 do for c = 0, 7 do
		if (r + c) % 2 == 0 then
			if r <= 2 then b[Sq(r, c)] = WHITE elseif r >= 5 then b[Sq(r, c)] = BLACK end
		end
	end end
	side = WHITE
end

-- every capture sequence from square s (the piece already lifted off it)
local function Captures(s, piece, out, path, caps, taken)
	local r, c = RC(s)
	local me = piece > 0 and 1 or -1
	local king = math.abs(piece) == 2
	local found = false
	for _, d in ipairs(DIAG) do
		if king or d[1] == me then
			local rr, cc = r + d[1], c + d[2]
			if king then while On(rr, cc) and b[Sq(rr, cc)] == 0 do rr, cc = rr + d[1], cc + d[2] end end
			if On(rr, cc) then
				local mid = Sq(rr, cc)
				local v = b[mid]
				if v ~= 0 and (v > 0) ~= (me > 0) and not taken[mid] then
					local lr, lc = rr + d[1], cc + d[2]
					while On(lr, lc) and b[Sq(lr, lc)] == 0 do
						local land = Sq(lr, lc)
						found = true
						taken[mid] = true
						path[#path + 1] = land
						caps[#caps + 1] = mid
						-- a man reaching the far row stops there
						if not king and (lr == (me > 0 and 7 or 0)) or not Captures(land, piece, out, path, caps, taken) then
							local kings = 0
							for _, q in ipairs(caps) do if math.abs(b[q]) == 2 then kings = kings + 1 end end
							local p, cp = {}, {}
							for i, q in ipairs(path) do p[i] = q end
							for i, q in ipairs(caps) do cp[i] = q end
							out[#out + 1] = { from = p[1], to = land, path = p, caps = cp, kings = kings, byKing = king }
						end
						path[#path] = nil
						caps[#caps] = nil
						taken[mid] = nil
						if not king then break end
						lr, lc = lr + d[1], lc + d[2]
					end
				end
			end
		end
	end
	return found
end

local function Legal()
	local caps = {}
	for s = 1, 64 do
		local v = b[s]
		if v ~= 0 and (v > 0) == (side > 0) then
			b[s] = 0
			Captures(s, v, caps, { s }, {}, {})
			b[s] = v
		end
	end
	if #caps > 0 then
		-- the most pieces, then the most kings, then a king capturing
		local best = { 0, 0, false }
		for _, m in ipairs(caps) do
			local n = #m.caps
			if n > best[1] or (n == best[1] and (m.kings > best[2] or (m.kings == best[2] and m.byKing and not best[3]))) then
				best = { n, m.kings, m.byKing }
			end
		end
		local out = {}
		for _, m in ipairs(caps) do
			if #m.caps == best[1] and m.kings == best[2] and (m.byKing or not best[3]) then out[#out + 1] = m end
		end
		return out, true
	end
	local out = {}
	for s = 1, 64 do
		local v = b[s]
		if v ~= 0 and (v > 0) == (side > 0) then
			local r, c = RC(s)
			local king = math.abs(v) == 2
			for _, d in ipairs(DIAG) do
				if king or d[1] == side then
					local rr, cc = r + d[1], c + d[2]
					while On(rr, cc) and b[Sq(rr, cc)] == 0 do
						out[#out + 1] = { from = s, to = Sq(rr, cc), path = { s, Sq(rr, cc) }, caps = {}, kings = 0 }
						if not king then break end
						rr, cc = rr + d[1], cc + d[2]
					end
				end
			end
		end
	end
	return out, false
end

-- play a move; returns what's needed to take it back
local function Make(m)
	local piece = b[m.from]
	local u = { m = m, piece = piece, taken = {} }
	b[m.from] = 0
	for i, q in ipairs(m.caps) do u.taken[i] = b[q] b[q] = 0 end
	local r = RC(m.to)
	if math.abs(piece) == 1 and r == (piece > 0 and 7 or 0) then piece = piece * 2 end
	b[m.to] = piece
	side = -side
	return u
end

local function Unmake(u)
	local m = u.m
	side = -side
	b[m.to] = 0
	for i, q in ipairs(m.caps) do b[q] = u.taken[i] end
	b[m.from] = u.piece
end

local function Evaluate()
	local score = 0
	for s = 1, 64 do
		local v = b[s]
		if v ~= 0 then
			local r, c = RC(s)
			local val
			if math.abs(v) == 2 then val = 320
			else
				local adv = v > 0 and r or (7 - r)
				val = 100 + adv * 4 + ((c >= 2 and c <= 5) and 4 or 0) + ((adv == 0) and 6 or 0)   -- keep the back row a while
			end
			score = score + (v > 0 and val or -val)
		end
	end
	return score * side
end

-- search ----------------------------------------------------------------------

local nodes, nodeLimit, aborted

local function Search(depth, alpha, beta, ply)
	nodes = nodes + 1
	if nodes % 40 == 0 then coroutine.yield() end
	if nodes > nodeLimit then aborted = true end
	local moves, forced = Legal()
	if #moves == 0 then return -100000 + ply end           -- no move: lost
	if depth <= 0 and (not forced or ply > 14) then return Evaluate() end
	for _, m in ipairs(moves) do
		local u = Make(m)
		local s = -Search(depth - 1, -beta, -alpha, ply + 1)
		Unmake(u)
		if s >= beta then return beta end
		if s > alpha then alpha = s end
		if aborted then return alpha end
	end
	return alpha
end

local function Think(level)
	nodes, nodeLimit, aborted = 0, level.nodes, false
	local moves = Legal()
	if #moves == 0 then return nil end
	if #moves == 1 then return moves[1] end
	local best, scores = moves[1], {}
	for depth = 1, level.depth do
		table.sort(moves, function(x, y) return (scores[x] or -1e9) > (scores[y] or -1e9) end)
		local alpha, depthBest, done = -math.huge, nil, true
		for _, m in ipairs(moves) do
			local u = Make(m)
			local s = -Search(depth - 1, -math.huge, -alpha + level.noise, 1)
			Unmake(u)
			if aborted then done = false break end
			scores[m] = s
			if s > alpha then alpha, depthBest = s, m end
		end
		if done and depthBest then best = depthBest end
		if not done then break end
	end
	if level.noise > 0 then
		local top, near = scores[best] or 0, {}
		for _, m in ipairs(moves) do if scores[m] and scores[m] >= top - level.noise then near[#near + 1] = m end end
		if #near > 0 then best = near[math.random(#near)] end
	end
	return best
end

--------------------------------------------------------------------------------
-- game
--------------------------------------------------------------------------------

local frame, squares, pieces, dots, status, lvlBtns, colorBtn, undoBtn, msg, msg2, shade
local state, levelNo, playerSide, sel, targets, lastPath, history, seen, quiet, result
local thinker, thinkT, choice
local view = {}

local function DB()
	FlyingGamesForeverDB.checkers = FlyingGamesForeverDB.checkers or { level = 2, color = WHITE }
	return FlyingGamesForeverDB.checkers
end

local function PathKey(m) return table.concat(m.path, "-") end
local function PosKey() return table.concat(b, ",") .. "|" .. side end

local function Save()
	local db = DB()
	if state == "play" then
		local list = {}
		for i, h in ipairs(history) do list[i] = PathKey(h.m) end
		db.moves = list
	else
		db.moves = nil
	end
end

local function ScreenXY(s)
	local r, c = RC(s)
	if playerSide == BLACK then r, c = 7 - r, 7 - c end
	return BX + c * SQ, BY - (7 - r) * SQ
end

local function SquareAt(x, y)
	if not x then return nil end
	local c = math.floor((x - BX) / SQ)
	local row = math.floor((y + BY) / SQ)
	if c < 0 or c > 7 or row < 0 or row > 7 then return nil end
	local r = 7 - row
	if playerSide == BLACK then r, c = 7 - r, 7 - c end
	return Sq(r, c)
end

local function Paint()
	local light, dark = { 0.91, 0.83, 0.67 }, { 0.66, 0.47, 0.31 }
	local onPath = {}
	if lastPath then for _, q in ipairs(lastPath) do onPath[q] = true end end
	for s = 1, 64 do
		local r, c = RC(s)
		local t = squares[s]
		local col = (r + c) % 2 == 0 and dark or light
		if onPath[s] then col = { col[1] * 0.9 + 0.1, col[2] * 0.9 + 0.08, col[3] * 0.6 } end
		if s == sel then col = { 0.55, 0.75, 0.45 } end
		t:SetColorTexture(col[1], col[2], col[3], 1)
		local x, y = ScreenXY(s)
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
		local pc, v = pieces[s], view[s] or 0
		if v ~= 0 then
			local k = (v > 0 and 0 or 2) + (math.abs(v) == 2 and 1 or 0)
			pc:SetTexCoord(k * 0.25, (k + 1) * 0.25, 0, 1)
			pc:ClearAllPoints()
			pc:SetPoint("CENTER", t, "CENTER", 0, 1)
			pc:Show()
		else
			pc:Hide()
		end
		dots[s]:ClearAllPoints()
		dots[s]:SetPoint("CENTER", t, "CENTER")
		dots[s]:SetShown(targets and targets[s] ~= nil)
	end
	local who = ""
	if state == "play" then
		if thinker or side ~= playerSide then who = L["Thinking..."]
		else
			local _, forced = Legal()
			who = forced and L["You must capture!"] or L["Your move"]
		end
	end
	status:SetText(who)
	colorBtn.label:SetText(playerSide == WHITE and L["You: white"] or L["You: black"])
	for i, bt in ipairs(lvlBtns) do bt.label:SetTextColor(i == levelNo and 1 or 0.6, i == levelNo and 0.75 or 0.6, i == levelNo and 0.2 or 0.7) end
end

local function Snapshot() for s = 1, 64 do view[s] = b[s] end end

local function Message()
	local show = state == "over"
	shade:SetShown(show) msg:SetShown(show) msg2:SetShown(show)
	if show then msg:SetText(result or "") msg2:SetText(L["R: new game"]) end
end

local function CheckEnd()
	local moves = Legal()
	if #moves == 0 then
		state = "over"
		local lost = side == playerSide
		result = lost and L["No moves left: you lose"] or L["You win!"]
		ns.Sound(lost and "Boom" or "Win")
	elseif (seen[PosKey()] or 0) >= 3 then state, result = "over", L["Threefold repetition: draw"]
	elseif quiet >= 50 then state, result = "over", L["50 moves without progress: draw"] end
	Save()
	Message()
	return state == "over"
end

local function StartThinking()
	thinker = coroutine.create(Think)
	thinkT, choice = 0, nil
end

local function Play(m)
	local mover = b[m.from]
	local u = Make(m)
	history[#history + 1] = u
	-- for the draw rule: king moves with no capture
	if #m.caps > 0 or math.abs(mover) == 1 then quiet = 0 else quiet = quiet + 1 end
	u.quiet = quiet
	local key = PosKey()
	seen[key] = (seen[key] or 0) + 1
	lastPath, sel, targets = m.path, nil, nil
	Snapshot()
	ns.Sound(#m.caps > 0 and "Pop" or "Shoot")
	if not CheckEnd() then
		Save()
		if side ~= playerSide then StartThinking() end
	end
	Paint()
end

local function NewGame(saved)
	Reset()
	history, seen, quiet = {}, {}, 0
	seen[PosKey()] = 1
	sel, targets, lastPath, result, thinker, choice = nil, nil, nil, nil, nil, nil
	state = "play"
	if saved then
		for _, key in ipairs(saved) do
			local found
			for _, m in ipairs((Legal())) do if PathKey(m) == key then found = m break end end
			if not found then break end
			local mover = b[found.from]
			local u = Make(found)
			history[#history + 1] = u
			if #found.caps > 0 or math.abs(mover) == 1 then quiet = 0 else quiet = quiet + 1 end
			u.quiet = quiet
			local k = PosKey()
			seen[k] = (seen[k] or 0) + 1
			lastPath = found.path
		end
	end
	Snapshot()
	Message()
	if not CheckEnd() and side ~= playerSide then StartThinking() end
	Save()
	Paint()
end

-- take back moves until it's your turn again (your last move and the reply)
local function Undo()
	if state ~= "play" or thinker or #history == 0 then return end
	repeat
		local u = table.remove(history)
		local k = PosKey()
		seen[k] = math.max(0, (seen[k] or 1) - 1)
		Unmake(u)
	until #history == 0 or side == playerSide
	if side ~= playerSide then
		-- back at the start with the computer to move: it plays again
		StartThinking()
	end
	local last = history[#history]
	quiet = last and last.quiet or 0
	lastPath = last and last.m.path or nil
	sel, targets = nil, nil
	Snapshot()
	Save()
	Paint()
end

local function Click()
	if state ~= "play" or side ~= playerSide or thinker then return end
	local s = SquareAt(ns.Cursor(frame))
	if not s then return end
	if targets and targets[s] then Play(targets[s]) return end
	if b[s] ~= 0 and (b[s] > 0) == (side > 0) then
		sel, targets = s, {}
		for _, m in ipairs((Legal())) do if m.from == s then targets[m.to] = m end end
		if not next(targets) then sel, targets = nil, nil end
	else
		sel, targets = nil, nil
	end
	Paint()
end

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()
	Reset()
	Snapshot()
	squares, pieces, dots = {}, {}, {}
	local border = ns.Rect(frame, { 0.3, 0.2, 0.12 }, "BACKGROUND")
	border:SetPoint("TOPLEFT", BX - 4, BY + 4) border:SetSize(8 * SQ + 8, 8 * SQ + 8)
	for s = 1, 64 do
		local t = ns.Rect(frame, { 1, 1, 1 }, "BORDER")
		t:SetSize(SQ, SQ)
		squares[s] = t
		local pc = frame:CreateTexture(nil, "ARTWORK")
		pc:SetTexture(TEX, nil, nil, "NEAREST")
		pc:SetSize(32, 32)
		pieces[s] = pc
		local d = frame:CreateTexture(nil, "OVERLAY")
		d:SetTexture(ns.CIRCLE)
		d:SetSize(12, 12)
		d:SetVertexColor(0.2, 0.45, 0.2, 0.75)
		dots[s] = d
	end
	status = ns.Text(frame, 11, ns.C.amber)
	status:SetPoint("TOPLEFT", 8, -8)
	lvlBtns = {}
	for i, l in ipairs(LEVELS) do
		local bt = ns.Button(frame, L[l.name], 50, 18, function() G.SetLevel(i) end, ns.C.dim)
		bt:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -144 - (3 - i) * 53, -4)
		lvlBtns[i] = bt
	end
	undoBtn = ns.Button(frame, L["Undo"], 52, 18, function() Undo() end, ns.C.pink)
	undoBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -88, -4)
	colorBtn = ns.Button(frame, "", 82, 18, function() G.SwapColor() end, ns.C.cyan)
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

-- stop thinking; the search always puts the board back as it found it
local function Abort()
	if thinker and coroutine.status(thinker) ~= "dead" then
		-- the search may be half-way through a line: replay from the saved moves
		thinker, choice = nil, nil
		local keys = {}
		for i, h in ipairs(history) do keys[i] = PathKey(h.m) end
		local playerWas = playerSide
		NewGame(keys)
		playerSide = playerWas
		thinker, choice = nil, nil
		return
	end
	thinker, choice = nil, nil
end

function G.SetLevel(i)
	levelNo = i
	DB().level = i
	for j, bt in ipairs(lvlBtns) do bt.label:SetTextColor(j == i and 1 or 0.6, j == i and 0.75 or 0.6, j == i and 0.2 or 0.7) end
end

function G.SwapColor()
	thinker, choice = nil, nil
	DB().color = -(DB().color or WHITE)
	playerSide = DB().color
	DB().moves = nil
	NewGame()
end

function G.Start()
	local db = DB()
	levelNo, playerSide = db.level or 2, db.color or WHITE
	NewGame(db.moves)
end

function G.Stop() Abort() end
function G.Restart() thinker, choice = nil, nil DB().moves = nil NewGame() end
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
	if key == "Z" then Undo() return true end
	if key == "CLICK" then Click() return true end
	return false
end

function G.KeyUp() end

ns.RegisterGame("checkers", G)
