-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Tavern: a card duel in the style of the classic tavern card games.
-- Alliance against the Horde. Best of three rounds: each turn play one card
-- or pass; when both have passed the higher total wins the round. The ten
-- cards you draw must last the whole match.
-- Rows: melee, ranged, siege. Weather (Blizzard, Thick fog, Torrential rain)
-- drops a row to 1, Clear skies removes it. Heroes are immune to everything.
-- Abilities: spy (goes to the enemy's side, you draw two), medic (brings a
-- card back from your discard pile), muster (calls its companions from the
-- deck), tight bond (doubles with each copy in the row), morale (+1 to the
-- others in its row), War horn (doubles a row), Fel fire (burns the strongest
-- card on the table) and Training dummy (takes a card back into your hand).
-- Alliance draws a card when it wins a round; the Horde keeps one card on the
-- table between rounds. Each win unlocks an extra card for that side.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local W, H = ns.AREA_W, ns.AREA_H
local ROWS = { "M", "R", "S" }
local ROWNAME = { M = "Melee", R = "Ranged", S = "Siege" }
local CV = 6            -- what a card in hand is worth, in points, for the AI

--------------------------------------------------------------------------------
-- cards
--------------------------------------------------------------------------------
-- { name, row (M/R/S/A=melee or ranged/X=special), strength, ability, hero, icons }

local SPECIALS = {
	{ "Blizzard", "X", 0, "frost", nil, { "Spell_Frost_IceStorm", "Spell_Frost_FrostNova" } },
	{ "Thick fog", "X", 0, "fog", nil, { "Spell_Nature_Cyclone", "Spell_Shadow_Teleport" } },
	{ "Torrential rain", "X", 0, "rain", nil, { "Spell_Frost_SummonWaterElemental", "Spell_Nature_Lightning" } },
	{ "Clear skies", "X", 0, "clear", nil, { "Spell_Holy_SealOfWisdom", "Spell_Holy_HolyBolt" } },
	{ "Fel fire", "X", 0, "scorch", nil, { "Spell_Fire_Incinerate", "Spell_Fire_SelfDestruct", "Spell_Fire_FlameBolt" } },
	{ "War horn", "X", 0, "horn", nil, { "INV_Misc_Horn_01", "Ability_Warrior_BattleShout" } },
	{ "Training dummy", "X", 0, "decoy", nil, { "INV_Misc_Bag_08", "INV_Fabric_Linen_01" } },
	{ "Training dummy", "X", 0, "decoy", nil, { "INV_Misc_Bag_08", "INV_Fabric_Linen_01" } },
}

local FACTIONS = {
	alliance = {
		name = "Alliance", color = { 0.35, 0.6, 1 }, banner = { "INV_BannerPVP_02", "Spell_Arcane_PortalStormwind" },
		leader = { name = "Varian Wrynn", text = "Leader: War horn on your melee row.", ab = "lhorn" },
		perk = "Draws a card after winning a round.",
		cards = {
			{ "Anduin Lothar", "M", 10, nil, true, { "INV_Sword_39", "INV_Sword_04" } },
			{ "Jaina Proudmoore", "R", 10, nil, true, { "Spell_Frost_FrostBolt02" } },
			{ "Muradin Bronzebeard", "M", 8, nil, true, { "INV_Hammer_04", "INV_Mace_01" } },
			{ "Footman", "M", 4, "bond", nil, { "INV_Shield_06", "INV_Shield_04" } },
			{ "Footman", "M", 4, "bond", nil, { "INV_Shield_06", "INV_Shield_04" } },
			{ "Footman", "M", 4, "bond", nil, { "INV_Shield_06", "INV_Shield_04" } },
			{ "Knight of Stormwind", "M", 6, nil, nil, { "Ability_Mount_RidingHorse" } },
			{ "Knight of Stormwind", "M", 6, nil, nil, { "Ability_Mount_RidingHorse" } },
			{ "Stormwind Captain", "M", 4, "morale", nil, { "Ability_Warrior_BattleShout", "INV_Helmet_03" } },
			{ "SI:7 Agent", "M", 4, "spy", nil, { "Ability_Stealth", "Ability_Rogue_Sprint" } },
			{ "Dwarven Rifleman", "R", 3, "muster", nil, { "INV_Weapon_Rifle_01", "Ability_Marksmanship" }, "rifle" },
			{ "Dwarven Rifleman", "R", 3, "muster", nil, { "INV_Weapon_Rifle_01", "Ability_Marksmanship" }, "rifle" },
			{ "Dwarven Rifleman", "R", 3, "muster", nil, { "INV_Weapon_Rifle_01", "Ability_Marksmanship" }, "rifle" },
			{ "Night Elf Archer", "R", 5, nil, nil, { "INV_Weapon_Bow_07", "INV_Weapon_Bow_02" } },
			{ "Night Elf Archer", "R", 5, nil, nil, { "INV_Weapon_Bow_07", "INV_Weapon_Bow_02" } },
			{ "Mage of Dalaran", "R", 6, nil, nil, { "Spell_Fire_Fireball02", "INV_Staff_08" } },
			{ "Priest of the Light", "R", 3, "medic", nil, { "Spell_Holy_Renew", "Spell_Holy_Heal" } },
			{ "Gryphon Rider", "A", 5, nil, nil, { "Ability_Mount_Gryphon_01", "Ability_Hunter_Pet_Owl" } },
			{ "Gnomish Infiltrator", "S", 1, "spy", nil, { "INV_Misc_Gear_01", "INV_Gizmo_02" } },
			{ "Dwarven Mortar Team", "S", 5, "bond", nil, { "INV_Misc_Bomb_04", "INV_Misc_Bomb_01" } },
			{ "Dwarven Mortar Team", "S", 5, "bond", nil, { "INV_Misc_Bomb_04", "INV_Misc_Bomb_01" } },
			{ "Siege Engine", "S", 8, nil, nil, { "INV_Gizmo_02", "INV_Misc_Gear_01" } },
			{ "Ballista", "S", 6, nil, nil, { "INV_Weapon_Crossbow_02", "INV_Weapon_Bow_02" } },
			{ "Field Surgeon", "S", 5, "medic", nil, { "INV_Misc_Bandage_15", "Spell_Holy_Heal" } },
		},
		extra = {
			{ "Footman", "M", 4, "bond", nil, { "INV_Shield_06", "INV_Shield_04" } },
			{ "Priestess of the Moon", "R", 6, "morale", nil, { "Spell_Nature_StarFall", "Ability_Mount_WhiteTiger" } },
			{ "Steam Tank", "S", 9, nil, nil, { "INV_Gizmo_02", "INV_Misc_Gear_01" } },
			{ "Uther the Lightbringer", "M", 10, "medic", true, { "Spell_Holy_SealOfMight", "Spell_Holy_HolyBolt" } },
			{ "War horn", "X", 0, "horn", nil, { "INV_Misc_Horn_01", "Ability_Warrior_BattleShout" } },
			{ "Tyrande Whisperwind", "R", 10, nil, true, { "Ability_Mount_WhiteTiger", "Spell_Nature_StarFall" } },
		},
	},
	horde = {
		name = "Horde", color = { 1, 0.35, 0.3 }, banner = { "INV_BannerPVP_01", "Spell_Arcane_TeleportOrgrimmar" },
		leader = { name = "Orgrim Doomhammer", text = "Leader: burns the enemy's strongest melee card(s) if their melee row totals 10 or more.", ab = "lscorch" },
		perk = "Keeps one random card on the table after each round.",
		cards = {
			{ "Thrall", "R", 10, nil, true, { "Spell_Nature_Lightning", "Spell_Nature_EarthBindTotem" } },
			{ "Grom Hellscream", "M", 10, nil, true, { "INV_Axe_09", "INV_Axe_01" } },
			{ "Cairne Bloodhoof", "M", 8, nil, true, { "INV_Hammer_04", "INV_Mace_01" } },
			{ "Grunt", "M", 4, "bond", nil, { "INV_Axe_01", "INV_Axe_09" } },
			{ "Grunt", "M", 4, "bond", nil, { "INV_Axe_01", "INV_Axe_09" } },
			{ "Grunt", "M", 4, "bond", nil, { "INV_Axe_01", "INV_Axe_09" } },
			{ "Wolf Rider", "M", 6, nil, nil, { "Ability_Mount_BlackDireWolf", "Ability_Hunter_Pet_Wolf" } },
			{ "Wolf Rider", "M", 6, nil, nil, { "Ability_Mount_BlackDireWolf", "Ability_Hunter_Pet_Wolf" } },
			{ "Kor'kron Captain", "M", 4, "morale", nil, { "Ability_Warrior_WarCry", "Ability_Warrior_BattleShout" } },
			{ "Goblin Spy", "M", 4, "spy", nil, { "INV_Misc_Spyglass_02", "Ability_Stealth" } },
			{ "Troll Axe Thrower", "R", 3, "muster", nil, { "INV_ThrowingAxe_01", "INV_Axe_01" }, "axes" },
			{ "Troll Axe Thrower", "R", 3, "muster", nil, { "INV_ThrowingAxe_01", "INV_Axe_01" }, "axes" },
			{ "Troll Axe Thrower", "R", 3, "muster", nil, { "INV_ThrowingAxe_01", "INV_Axe_01" }, "axes" },
			{ "Darkspear Hunter", "R", 5, nil, nil, { "INV_Weapon_Bow_02", "Ability_Marksmanship" } },
			{ "Darkspear Hunter", "R", 5, nil, nil, { "INV_Weapon_Bow_02", "Ability_Marksmanship" } },
			{ "Warlock", "R", 6, nil, nil, { "Spell_Shadow_ShadowBolt", "Spell_Shadow_DeathCoil" } },
			{ "Witch Doctor", "R", 3, "medic", nil, { "Spell_Nature_HealingWaveGreater", "Spell_Nature_HealingTouch" } },
			{ "Wind Rider", "A", 5, nil, nil, { "Ability_Mount_Wyvern_01", "Ability_Hunter_Pet_Owl" } },
			{ "Goblin Sapper", "S", 1, "spy", nil, { "INV_Misc_Bomb_01", "INV_Misc_Bomb_04" } },
			{ "Catapult", "S", 5, "bond", nil, { "INV_Misc_Gear_01", "INV_Gizmo_02" } },
			{ "Catapult", "S", 5, "bond", nil, { "INV_Misc_Gear_01", "INV_Gizmo_02" } },
			{ "Demolisher", "S", 8, nil, nil, { "INV_Gizmo_02", "INV_Misc_Gear_01" } },
			{ "Kodo War Drummer", "S", 6, nil, nil, { "Ability_Mount_Kodo_01", "Ability_Mount_MountainRam" } },
			{ "Spirit Walker", "S", 5, "medic", nil, { "Spell_Nature_Reincarnation", "Spell_Nature_Rejuvenation" } },
		},
		extra = {
			{ "Grunt", "M", 4, "bond", nil, { "INV_Axe_01", "INV_Axe_09" } },
			{ "Tauren Drummer", "S", 5, "morale", nil, { "Ability_Mount_Kodo_01", "Spell_Nature_StoneSkinTotem" } },
			{ "Meat Wagon", "S", 9, nil, nil, { "Spell_Shadow_RaiseDead", "INV_Misc_Bone_HumanSkull_01" } },
			{ "Vol'jin", "R", 10, "medic", true, { "Spell_Shadow_ShadowWordPain", "Spell_Nature_HealingWaveGreater" } },
			{ "War horn", "X", 0, "horn", nil, { "INV_Misc_Horn_01", "Ability_Warrior_BattleShout" } },
			{ "Rexxar", "A", 10, nil, true, { "Ability_Hunter_Pet_Bear", "Ability_Racial_BearForm" } },
		},
	},
}

local ABTEXT = {
	spy = "Spy: goes to the enemy's side; you draw two cards.",
	medic = "Medic: play a card back from your discard pile (not heroes).",
	muster = "Muster: calls every card with the same name from your deck.",
	bond = "Tight bond: doubled for each copy of it in the row.",
	morale = "Morale: +1 to the other cards in its row.",
	frost = "Weather: the melee rows of both sides drop to 1.",
	fog = "Weather: the ranged rows of both sides drop to 1.",
	rain = "Weather: the siege rows of both sides drop to 1.",
	clear = "Clears all weather.",
	scorch = "Burns the strongest card(s) on the table, on both sides. Heroes are safe.",
	horn = "Doubles the cards in one of your rows (not heroes).",
	decoy = "Swap it with one of your cards on the table: that card goes back to your hand.",
}
local WEATHER = { frost = "M", fog = "R", rain = "S" }

local iconOK = {}
local function Icon(list)
	local key = table.concat(list, ",")
	if iconOK[key] then return iconOK[key] end
	local found = "Interface\\Icons\\INV_Misc_QuestionMark"
	for _, name in ipairs(list) do
		local p = "Interface\\Icons\\" .. name
		if not GetFileIDFromPath or GetFileIDFromPath(p) then found = p break end
	end
	iconOK[key] = found
	return found
end

local function MakeDef(t)
	return { name = t[1], row = t[2], str = t[3], ab = t[4], hero = t[5] and true or nil, icons = t[6], group = t[7],
		special = t[2] == "X" or nil }
end

--------------------------------------------------------------------------------
-- state
--------------------------------------------------------------------------------

local G = { name = "Tavern", desc = "Alliance against the Horde in a duel of cards, best of three rounds.",
	help = "Click a card, then where to play it   Right click: cancel   Space: pass   L: leader" }

local frame, rowF, cardPool, handPool, pickPool, leftT, info1, info2, msgT, passBtn, leaderBtn, doneBtn, wIcons
local shade, over1, over2, sideBtns, oppLeaderT, pickShade, pickTitle
local S, state, side, selected, hovered, rects, aiT, roundT, roundMsg, swaps, flash, pickList, pending, unlockedName

local function DB()
	local db = FlyingGamesForeverDB.tavern or {}
	FlyingGamesForeverDB.tavern = db
	db.wins = db.wins or { alliance = 0, horde = 0 }
	db.side = db.side or "alliance"
	return db
end

local function NewPlayer(fac, unlocked)
	local F = FACTIONS[fac]
	local P = { fac = fac, F = F, deck = {}, hand = {}, discard = {}, rows = { M = {}, R = {}, S = {} }, horn = {}, gems = 2, leaderUsed = false }
	for _, t in ipairs(F.cards) do P.deck[#P.deck + 1] = { def = MakeDef(t) } end
	for _, t in ipairs(SPECIALS) do P.deck[#P.deck + 1] = { def = MakeDef(t) } end
	for i = 1, math.min(unlocked, #F.extra) do P.deck[#P.deck + 1] = { def = MakeDef(F.extra[i]) } end
	for i = #P.deck, 2, -1 do local j = math.random(i) P.deck[i], P.deck[j] = P.deck[j], P.deck[i] end
	return P
end

local function Draw(P, n)
	for _ = 1, n do
		local c = table.remove(P.deck, 1)
		if not c then return end
		P.hand[#P.hand + 1] = c
	end
end

local function Remove(list, c)
	for i, o in ipairs(list) do if o == c then table.remove(list, i) return true end end
end

local function Clone(s)
	local n = { weather = { M = s.weather.M, R = s.weather.R, S = s.weather.S }, cur = s.cur, round = s.round, p = {} }
	for i = 1, 2 do
		local P = s.p[i]
		local Q = { fac = P.fac, F = P.F, gems = P.gems, passed = P.passed, leaderUsed = P.leaderUsed, deck = {}, hand = {}, discard = {},
			rows = { M = {}, R = {}, S = {} }, horn = { M = P.horn.M, R = P.horn.R, S = P.horn.S } }
		for k, c in ipairs(P.deck) do Q.deck[k] = c end
		for k, c in ipairs(P.hand) do Q.hand[k] = c end
		for k, c in ipairs(P.discard) do Q.discard[k] = c end
		for _, r in ipairs(ROWS) do for k, c in ipairs(P.rows[r]) do Q.rows[r][k] = c end end
		n.p[i] = Q
	end
	return n
end

--------------------------------------------------------------------------------
-- strength
--------------------------------------------------------------------------------

local function Str(s, P, row, c)
	local d = c.def
	if d.hero then return d.str end
	if d.special then return 0 end
	local v = d.str
	if s.weather[row] and v > 0 then v = 1 end
	local list = P.rows[row]
	if d.ab == "bond" then
		local n = 0
		for _, o in ipairs(list) do if o.def.name == d.name then n = n + 1 end end
		v = v * n
	end
	for _, o in ipairs(list) do if o ~= c and o.def.ab == "morale" then v = v + 1 end end
	if P.horn[row] then v = v * 2 end
	return v
end

local function RowTotal(s, P, row)
	local t = 0
	for _, c in ipairs(P.rows[row]) do t = t + Str(s, P, row, c) end
	return t
end

local function Total(s, i)
	local P = s.p[i]
	return RowTotal(s, P, "M") + RowTotal(s, P, "R") + RowTotal(s, P, "S")
end

--------------------------------------------------------------------------------
-- playing cards
--------------------------------------------------------------------------------

local Play

local function BestRevive(s, P)
	local best, bv
	for _, c in ipairs(P.discard) do
		local d = c.def
		if not d.special and not d.hero then
			local v = d.str + (d.ab == "spy" and 20 or 0) + (d.ab == "medic" and 15 or 0) + (d.ab == "muster" and 6 or 0)
			if not bv or v > bv then best, bv = c, v end
		end
	end
	return best
end

local function AutoRow(s, d)
	if d.row ~= "A" then return d.row end
	if s.weather.M and not s.weather.R then return "R" end
	return "M"
end

-- burn the strongest non-hero units in the given places
local function Burn(s, places)
	local top = 0
	for _, pl in ipairs(places) do
		local P = s.p[pl[1]]
		for _, c in ipairs(P.rows[pl[2]]) do
			if not c.def.hero and not c.def.special then top = math.max(top, Str(s, P, pl[2], c)) end
		end
	end
	if top <= 0 then return 0 end
	local burned = 0
	-- strengths first, then remove, so a burned bond card doesn't change the others
	local kill = {}
	for _, pl in ipairs(places) do
		local P = s.p[pl[1]]
		for _, c in ipairs(P.rows[pl[2]]) do
			if not c.def.hero and not c.def.special and Str(s, P, pl[2], c) == top then kill[#kill + 1] = { P, pl[2], c } end
		end
	end
	for _, k in ipairs(kill) do
		Remove(k[1].rows[k[2]], k[3])
		k[1].discard[#k[1].discard + 1] = k[3]
		burned = burned + 1
	end
	return burned
end

-- the human picks medic targets himself; everybody else (and the AI's look-ahead) picks the best
Play = function(s, pi, c, opt, fromDiscard)
	local P, O = s.p[pi], s.p[3 - pi]
	if fromDiscard then Remove(P.discard, c) else Remove(P.hand, c) end
	local d = c.def
	opt = opt or {}
	s.last = { pi = pi, c = c }
	if not d.special then
		local row = d.row == "A" and (opt.row or AutoRow(s, d)) or d.row
		if d.ab == "spy" then
			table.insert(O.rows[row], c)
			Draw(P, 2)
		else
			table.insert(P.rows[row], c)
		end
		if d.ab == "muster" and d.group then
			for k = #P.deck, 1, -1 do
				local o = P.deck[k]
				if o.def.group == d.group then
					table.remove(P.deck, k)
					table.insert(P.rows[o.def.row], o)
				end
			end
		end
		if d.ab == "medic" then
			if s.sim or pi == 2 then
				local r = BestRevive(s, P)
				if r then Play(s, pi, r, { row = AutoRow(s, r.def) }, true) end
			else
				s.wantMedic = BestRevive(s, P) and true or nil
			end
		end
		return
	end
	local ab = d.ab
	if WEATHER[ab] then
		s.weather[WEATHER[ab]] = true
		P.discard[#P.discard + 1] = c
	elseif ab == "clear" then
		s.weather.M, s.weather.R, s.weather.S = nil, nil, nil
		P.discard[#P.discard + 1] = c
	elseif ab == "scorch" then
		Burn(s, { { 1, "M" }, { 1, "R" }, { 1, "S" }, { 2, "M" }, { 2, "R" }, { 2, "S" } })
		P.discard[#P.discard + 1] = c
	elseif ab == "horn" then
		local row = opt.row or "M"
		if P.horn[row] then P.discard[#P.discard + 1] = c else P.horn[row] = c end
	elseif ab == "decoy" then
		local t, row = opt.target, opt.row
		if t and row then
			for k, o in ipairs(P.rows[row]) do
				if o == t then P.rows[row][k] = c break end
			end
			P.hand[#P.hand + 1] = t
		else
			P.discard[#P.discard + 1] = c
		end
	end
end

local function UseLeader(s, pi)
	local P, O = s.p[pi], s.p[3 - pi]
	P.leaderUsed = true
	s.last = { pi = pi, leader = true }
	if P.F.leader.ab == "lhorn" then
		if not P.horn.M then P.horn.M = true end
	elseif P.F.leader.ab == "lscorch" then
		if RowTotal(s, O, "M") >= 10 then Burn(s, { { 3 - pi, "M" } }) end
	end
end

local function LeaderUseful(s, pi)
	local P, O = s.p[pi], s.p[3 - pi]
	if P.leaderUsed then return false end
	if P.F.leader.ab == "lhorn" then return not P.horn.M end
	return RowTotal(s, O, "M") >= 10
end

-- every way a card can be played: list of opts
local function Options(s, pi, c)
	local d, P = c.def, s.p[pi]
	if not d.special then
		if d.row == "A" then return { { row = "M" }, { row = "R" } } end
		return { {} }
	end
	if d.ab == "horn" then
		local o = {}
		for _, r in ipairs(ROWS) do if not P.horn[r] then o[#o + 1] = { row = r } end end
		return o
	end
	if d.ab == "decoy" then
		local o = {}
		for _, r in ipairs(ROWS) do
			for _, t in ipairs(P.rows[r]) do
				if not t.def.hero and not t.def.special then o[#o + 1] = { row = r, target = t } end
			end
		end
		return o
	end
	return { {} }
end

--------------------------------------------------------------------------------
-- the AI
--------------------------------------------------------------------------------

local function Moves(s, pi)
	local list, seen = {}, {}
	for _, c in ipairs(s.p[pi].hand) do
		local key = c.def.name .. (c.def.str or 0)
		if not seen[key] then
			seen[key] = true
			for _, o in ipairs(Options(s, pi, c)) do list[#list + 1] = { c = c, opt = o } end
		end
	end
	if LeaderUseful(s, pi) then list[#list + 1] = { leader = true } end
	return list
end

local function Score(s, pi, m)
	local before = Total(s, pi) - Total(s, 3 - pi)
	local hand = #s.p[pi].hand
	local n = Clone(s)
	n.sim = true
	if m.leader then UseLeader(n, pi) else Play(n, pi, m.c, m.opt) end
	local gain = (Total(n, pi) - Total(n, 3 - pi)) - before
	local cards = #n.p[pi].hand - hand + (m.leader and 0 or 1)
	-- a little less keen on spending heroes and big cards early
	local cost = (not m.leader and m.c.def.hero and 2 or 0)
	return gain + CV * cards - cost, gain
end

local function AIChoose(s, pi)
	local P, O = s.p[pi], s.p[3 - pi]
	local diff = Total(s, pi) - Total(s, 3 - pi)
	local moves = Moves(s, pi)
	if #moves == 0 then return nil end
	for _, m in ipairs(moves) do m.score, m.gain = Score(s, pi, m) end
	table.sort(moves, function(a, b) return a.score > b.score end)
	local best = moves[1]
	local mustWin = P.gems == 1
	local roundOne = P.gems == 2 and O.gems == 2

	if O.passed then
		if diff > 0 then return nil end
		-- the cheapest card that takes the round
		local function Cost(m) return m.leader and 0 or (m.c.def.str + (m.c.def.hero and 5 or 0) - m.score * 0.01) end
		local pick
		for _, m in ipairs(moves) do
			if m.gain > -diff and (not pick or Cost(m) < Cost(pick)) then pick = m end
		end
		if pick then return pick end
		-- several cards needed: worth it only if it can be done
		local need, sum, k = -diff, 0, 0
		for _, m in ipairs(moves) do
			if m.gain > 0 then sum = sum + m.gain k = k + 1 end
			if sum > need then break end
		end
		if sum <= need then return nil end
		if mustWin or k <= 2 or (#P.hand - k > #O.hand) then return best end
		return nil
	end

	-- a spy or another free card is always worth playing first
	if best.score >= CV + 2 and best.gain < 0 then return best end
	if roundOne then
		if diff > 0 and #P.hand > #O.hand then return nil end
		if diff < -15 and #P.hand <= #O.hand + 1 and best.gain + diff < 0 then return nil end
	end
	if best.score <= 0 and diff > 0 then return nil end
	return best
end

--------------------------------------------------------------------------------
-- turns
--------------------------------------------------------------------------------

local function Say(t) msgT:SetText(t) flash = 2.5 end

local NextTurn

local function EndRound()
	local t1, t2 = Total(S, 1), Total(S, 2)
	local winner = t1 > t2 and 1 or (t2 > t1 and 2 or 0)
	if winner ~= 2 then S.p[2].gems = S.p[2].gems - 1 end
	if winner ~= 1 then S.p[1].gems = S.p[1].gems - 1 end
	if winner == 0 then
		roundMsg = L["Round drawn"]
	else
		roundMsg = winner == 1 and L["You win the round!"] or L["The enemy wins the round"]
		if S.p[winner].fac == "alliance" then Draw(S.p[winner], 1) end
	end
	ns.Sound(winner == 1 and "Win" or "Pop")
	state = "roundend"
	roundT = 2.2
	S.winner = winner
end

local function Cleanup()
	for i = 1, 2 do
		local P = S.p[i]
		local keep
		if P.fac == "horde" then
			local units = {}
			for _, r in ipairs(ROWS) do for _, c in ipairs(P.rows[r]) do if not c.def.special and c.def.ab ~= "spy" then units[#units + 1] = { r, c } end end end
			if #units > 0 then keep = units[math.random(#units)] end
		end
		for _, r in ipairs(ROWS) do
			for _, c in ipairs(P.rows[r]) do
				if not keep or keep[2] ~= c then P.discard[#P.discard + 1] = c end
			end
			P.rows[r] = {}
			if type(P.horn[r]) == "table" then P.discard[#P.discard + 1] = P.horn[r] end
			P.horn[r] = nil
		end
		if keep then P.rows[keep[1]][1] = keep[2] end
		P.passed = nil
	end
	S.weather = {}
	S.round = S.round + 1
	local over = S.p[1].gems == 0 or S.p[2].gems == 0
	if over then
		local db = DB()
		local won = S.p[2].gems == 0 and S.p[1].gems > 0
		state = "over"
		unlockedName = nil
		if won then
			local n = db.wins[side] + 1
			db.wins[side] = n
			local ex = FACTIONS[side].extra[n]
			if ex then unlockedName = ex[1] end
			ns.Sound("Win")
		end
		S.result = won and "won" or ((S.p[1].gems == 0 and S.p[2].gems == 0) and "draw" or "lost")
		return
	end
	-- the round's winner starts the next one
	if S.winner ~= 0 then S.cur = S.winner end
	state = "play"
	NextTurn(true)
end

local function Pass(pi)
	local P = S.p[pi]
	P.passed = true
	if pi == 2 then Say(L["The enemy passes"]) end
	if S.p[3 - pi].passed then EndRound() return end
	S.cur = 3 - pi
	NextTurn(true)
end

-- move on to whoever plays next
NextTurn = function(fresh)
	if state ~= "play" then return end
	if S.p[1].passed and S.p[2].passed then EndRound() return end
	if not fresh then
		local o = 3 - S.cur
		if not S.p[o].passed then S.cur = o end
	end
	local P = S.p[S.cur]
	if #P.hand == 0 and not LeaderUseful(S, S.cur) then Pass(S.cur) return end
	if S.cur == 2 then aiT = 0.9 end
end

local function AfterHumanPlay()
	if S.wantMedic then
		S.wantMedic = nil
		pickList = {}
		for _, c in ipairs(S.p[1].discard) do if not c.def.special and not c.def.hero then pickList[#pickList + 1] = c end end
		if #pickList > 0 then state = "medic" return end
	end
	state = "play"
	NextTurn()
end

local function HumanPlay(c, opt, fromDiscard)
	selected, pending = nil, nil
	Play(S, 1, c, opt, fromDiscard)
	ns.Sound(c.def.special and "PowerUp" or "Shoot")
	AfterHumanPlay()
end

local function AITurn()
	local m = AIChoose(S, 2)
	if not m then Pass(2) return end
	if m.leader then
		UseLeader(S, 2)
		Say(string.format(L["%s uses the leader ability"], S.p[2].F.leader.name))
	else
		Play(S, 2, m.c, m.opt)
		Say(string.format(L["The enemy plays %s"], L[m.c.def.name]))
	end
	ns.Sound(m.leader and "PowerUp" or "Shoot")
	NextTurn()
end

local function NewMatch(fac)
	side = fac
	DB().side = fac
	local foe = fac == "alliance" and "horde" or "alliance"
	local wins = DB().wins
	-- the enemy gets the extra cards its side would have after as many wins as you
	S = { weather = {}, round = 1, p = { NewPlayer(fac, wins[fac]), NewPlayer(foe, math.min(6, wins[fac])) } }
	Draw(S.p[1], 10) Draw(S.p[2], 10)
	S.cur = math.random(2)
	swaps = 0
	selected, pending = nil, nil
	state = "redraw"
	msgT:SetText(L["Swap up to two cards (click them), then Done"])
	flash = nil
end

--------------------------------------------------------------------------------
-- drawing
--------------------------------------------------------------------------------

local BX, SCX, HORNX, CX, CW = 74, 74, 98, 124, 254
local ROWY = { [2] = { S = 2, R = 33, M = 64 }, [1] = { M = 104, R = 135, S = 166 } }
local RH, HANDY = 30, 202

local function CardFace(f, c, w, h, strength, base)
	local d = c.def
	f:SetSize(w, h)
	f.icon:SetTexture(Icon(d.icons))
	f.edge:SetColorTexture(d.hero and 0.95 or 0.2, d.hero and 0.78 or 0.2, d.hero and 0.25 or 0.24, 1)
	if d.special and not strength then
		f.str:SetText("")
	else
		local v = strength or d.str
		f.str:SetText(d.special and "" or tostring(v))
		if d.hero then f.str:SetTextColor(1, 0.85, 0.3)
		elseif base and v > base then f.str:SetTextColor(0.4, 1, 0.4)
		elseif base and v < base then f.str:SetTextColor(1, 0.4, 0.4)
		else f.str:SetTextColor(1, 1, 1) end
	end
	f.tag:SetText(d.special and "" or (d.row == "A" and "A" or ""))
	f:Show()
end

local function NewCard(parent, big)
	local f = CreateFrame("Frame", nil, parent)
	f:SetFrameLevel(parent:GetFrameLevel() + 3)
	f.edge = f:CreateTexture(nil, "BACKGROUND")
	f.edge:SetAllPoints()
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetPoint("TOPLEFT", 1, -1) f.icon:SetPoint("BOTTOMRIGHT", -1, big and 10 or 9)
	f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.bot = f:CreateTexture(nil, "BORDER")
	f.bot:SetColorTexture(0.05, 0.05, 0.08, 1)
	f.bot:SetPoint("BOTTOMLEFT", 1, 1) f.bot:SetPoint("BOTTOMRIGHT", -1, 1) f.bot:SetHeight(big and 9 or 8)
	f.str = ns.Text(f, big and 9 or 8, ns.C.white)
	f.str:SetPoint("BOTTOM", 0, 1)
	f.tag = ns.Text(f, 7, ns.C.cyan)
	f.tag:SetPoint("BOTTOMRIGHT", -1, 1)
	f.sel = f:CreateTexture(nil, "OVERLAY")
	f.sel:SetColorTexture(1, 1, 0.4, 0.3)
	f.sel:SetAllPoints()
	f.sel:Hide()
	return f
end

local function Pool(make) return { list = {}, used = 0, make = make } end
local function Take(p)
	p.used = p.used + 1
	local f = p.list[p.used]
	if not f then f = p.make() p.list[p.used] = f end
	return f
end
local function Release(p) for i = p.used + 1, #p.list do p.list[i]:Hide() end p.used = 0 end

local function Describe(c)
	local d = c.def
	local name = L[d.name] .. (d.hero and (" (" .. L["hero"] .. ")") or "")
	local row
	if d.special then row = L["Special"]
	elseif d.row == "A" then row = L["Melee"] .. "/" .. L["Ranged"]
	else row = L[ROWNAME[d.row]] end
	local line1 = d.special and string.format("%s · %s", name, row) or string.format("%s · %s · %d", name, row, d.str)
	local line2 = d.ab and L[ABTEXT[d.ab]] or (d.row == "A" and L["Agile: melee or ranged row."] or (d.hero and L["Heroes are immune to weather and abilities."] or ""))
	if d.ab and d.hero then line2 = line2 .. " " .. L["Heroes are immune to weather and abilities."] end
	return line1, line2
end

-- which of your rows the selected card could go to
local function TargetRows(c)
	if not c then return {} end
	local d = c.def
	local t = {}
	if not d.special then
		if d.row == "A" then t.M, t.R = true, true
		elseif d.ab == "spy" then t["e" .. d.row] = true
		else t[d.row] = true end
	elseif d.ab == "horn" then
		for _, r in ipairs(ROWS) do if not S.p[1].horn[r] then t[r] = true end end
	elseif d.ab ~= "decoy" then
		t.M, t.R, t.S = true, true, true
	end
	return t
end

local function Draw_()
	rects = {}
	Release(cardPool)
	local mx, my = ns.Cursor(frame)
	hovered = nil
	local inMatch = S and state ~= "title"
	local targets = (state == "play" and S and S.cur == 1) and TargetRows(selected) or {}
	for pi = 1, 2 do
		local P = S and S.p[pi]
		for _, r in ipairs(ROWS) do
			local rf = rowF[pi][r]
			rf:SetShown(inMatch)
			if inMatch then
				rf.score:SetText(RowTotal(S, P, r))
				rf.weather:SetShown(S.weather[r] and true or false)
				local horn = P.horn[r]
				if horn then
					rf.horn:SetTexture(Icon(type(horn) == "table" and horn.def.icons or { "INV_Misc_Horn_01", "Ability_Warrior_BattleShout" }))
					rf.horn:SetAlpha(1)
				else
					rf.horn:SetTexture(nil)
				end
				local lit = (pi == 1 and targets[r]) or (pi == 2 and targets["e" .. r])
				rf.lit:SetShown(lit and true or false)
				rects[#rects + 1] = { x = BX, y = ROWY[pi][r], w = W - BX - 2, h = RH, row = r, side = pi }
				-- the cards in the row
				local list = P.rows[r]
				local n = #list
				local step = n > 1 and math.min(23, (CW - 22) / (n - 1)) or 23
				for k, c in ipairs(list) do
					local f = Take(cardPool)
					local x, y = CX + (k - 1) * step, ROWY[pi][r] + 1
					f:ClearAllPoints()
					f:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
					f:SetFrameLevel(frame:GetFrameLevel() + 3 + k)
					CardFace(f, c, 22, 28, Str(S, P, r, c), c.def.str)
					local decoyTarget = selected and selected.def.ab == "decoy" and pi == 1 and not c.def.hero and not c.def.special
					f.sel:SetShown(decoyTarget and true or false)
					rects[#rects + 1] = { x = x, y = y, w = (k == n) and 22 or step, h = 28, card = c, row = r, side = pi }
				end
			end
		end
	end
	-- the hand
	Release(handPool)
	if inMatch then
		local hand = S.p[1].hand
		local n = #hand
		local step = n > 1 and math.min(30, (W - BX - 30) / (n - 1)) or 30
		for k, c in ipairs(hand) do
			local f = Take(handPool)
			local x = BX + (k - 1) * step
			local y = HANDY - ((c == selected) and 4 or 0)
			f:ClearAllPoints()
			f:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
			f:SetFrameLevel(frame:GetFrameLevel() + 3 + k)
			CardFace(f, c, 28, 40)
			f.sel:SetShown(c == selected)
			rects[#rects + 1] = { x = x, y = y, w = (k == n) and 28 or step, h = 40, card = c, hand = true }
		end
	end
	-- the medic's pick
	Release(pickPool)
	local picking = state == "medic"
	pickShade:SetShown(picking) pickTitle:SetShown(picking)
	if picking then
		for k, c in ipairs(pickList) do
			local f = Take(pickPool)
			local x = (W - math.min(#pickList, 10) * 30) / 2 + ((k - 1) % 10) * 30
			local y = 120 + math.floor((k - 1) / 10) * 44
			f:ClearAllPoints()
			f:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
			CardFace(f, c, 28, 40)
			f.sel:SetShown(c == pending)
			rects[#rects + 1] = { x = x, y = y, w = 28, h = 40, card = c, pick = true }
		end
	end
	-- what's under the mouse (topmost last)
	if mx then
		for k = #rects, 1, -1 do
			local r = rects[k]
			if r.card and mx >= r.x and mx < r.x + r.w and my >= r.y and my < r.y + r.h then
				if picking == (r.pick or false) then hovered = r break end
			end
		end
	end
	local show = (hovered and hovered.card) or selected or pending
	if inMatch and show then
		local a, b = Describe(show)
		info1:SetText(a) info2:SetText(b)
	elseif inMatch then
		info1:SetText("") info2:SetText(L[S.p[1].F.perk])
	else
		info1:SetText("") info2:SetText("")
	end

	-- the left panel
	for pi = 1, 2 do
		local T = leftT[pi]
		local show2 = inMatch
		for _, t in pairs(T) do t:SetShown(show2) end
		if show2 then
			local P = S.p[pi]
			T.fac:SetText(L[P.F.name])
			T.fac:SetTextColor(P.F.color[1], P.F.color[2], P.F.color[3])
			T.total:SetText(Total(S, pi))
			T.hand:SetText(string.format(L["Hand %d"], #P.hand))
			T.gem1:SetVertexColor(P.gems >= 1 and 1 or 0.2, P.gems >= 1 and 0.2 or 0.2, P.gems >= 1 and 0.25 or 0.22, 1)
			T.gem2:SetVertexColor(P.gems >= 2 and 1 or 0.2, P.gems >= 2 and 0.2 or 0.2, P.gems >= 2 and 0.25 or 0.22, 1)
			T.passed:SetText(P.passed and L["Passed"] or (state == "play" and S.cur == pi and (pi == 1 and L["Your turn"] or L["Thinking..."]) or ""))
		end
	end
	if inMatch then
		oppLeaderT:SetText(S.p[2].leaderUsed and L["Leader used"] or L["Leader ready"])
		for k, r in ipairs(ROWS) do wIcons[k]:SetShown(S.weather[r] and true or false) end
	else
		for k = 1, 3 do wIcons[k]:Hide() end
	end
	oppLeaderT:SetShown(inMatch)

	local myTurn = state == "play" and S.cur == 1
	passBtn:SetShown(inMatch and state ~= "redraw")
	passBtn:SetAlpha(myTurn and 1 or 0.4)
	leaderBtn:SetShown(inMatch and state ~= "redraw")
	if inMatch then
		leaderBtn.label:SetText(L[S.p[1].F.leader.name])
		leaderBtn:SetAlpha((myTurn and LeaderUseful(S, 1)) and 1 or 0.35)
		if leaderBtn.IsMouseOver and leaderBtn:IsMouseOver() then info1:SetText(L[S.p[1].F.leader.name]) info2:SetText(L[S.p[1].F.leader.text]) end
	end
	doneBtn:SetShown(state == "redraw")

	-- overlays
	local ov = state == "title" or state == "over" or state == "roundend"
	shade:SetShown(ov) over1:SetShown(ov) over2:SetShown(ov)
	for _, b in pairs(sideBtns) do b:SetShown(state == "title") end
	if state == "title" then
		over1:SetText(L["Tavern"])
		over2:SetText(L["Choose your side"])
		local wins = DB().wins
		for fac, b in pairs(sideBtns) do
			b.label:SetText(string.format("%s  (%d/%d)", L[FACTIONS[fac].name], math.min(6, wins[fac]), 6))
		end
	elseif state == "roundend" then
		over1:SetText(roundMsg)
		over2:SetText(string.format("%d - %d", Total(S, 1), Total(S, 2)))
	elseif state == "over" then
		over1:SetText(S.result == "won" and L["Victory!"] or (S.result == "draw" and L["A draw"] or L["Defeat"]))
		over2:SetText((unlockedName and string.format(L["New card: %s"], L[unlockedName]) .. "   " or "") .. L["Space: play again"])
	end
end

--------------------------------------------------------------------------------

function G.Create(area)
	frame = CreateFrame("Frame", nil, area)
	frame:SetAllPoints()
	local bg = ns.Rect(frame, { 0.09, 0.07, 0.05 }, "BACKGROUND")
	bg:SetAllPoints()
	local div = ns.Rect(frame, { 0.45, 0.35, 0.18, 0.6 }, "BACKGROUND", 1)
	div:SetPoint("TOPLEFT", BX, -97) div:SetSize(W - BX - 2, 2)

	rowF = { {}, {} }
	for pi = 1, 2 do
		for _, r in ipairs(ROWS) do
			local f = CreateFrame("Frame", nil, frame)
			f:SetPoint("TOPLEFT", BX, -ROWY[pi][r])
			f:SetSize(W - BX - 2, RH - 1)
			f.bg = ns.Rect(f, pi == 1 and { 0.16, 0.12, 0.08 } or { 0.13, 0.1, 0.08 }, "BACKGROUND")
			f.bg:SetAllPoints()
			f.weather = ns.Rect(f, { 0.4, 0.6, 1, 0.22 }, "BORDER")
			f.weather:SetAllPoints()
			f.lit = ns.Rect(f, { 1, 0.85, 0.3, 0.18 }, "BORDER", 1)
			f.lit:SetAllPoints()
			local sb = ns.Rect(f, { 0.05, 0.04, 0.03 }, "BORDER", 2)
			sb:SetPoint("TOPLEFT", 1, -4) sb:SetSize(20, RH - 9)
			f.score = ns.Text(f, 10, ns.C.amber)
			f.score:SetPoint("CENTER", sb, "CENTER", 0, 0)
			local hb = ns.Rect(f, { 0.05, 0.04, 0.03 }, "BORDER", 2)
			hb:SetPoint("TOPLEFT", HORNX - BX, -4) hb:SetSize(21, RH - 9)
			f.horn = f:CreateTexture(nil, "ARTWORK")
			f.horn:SetPoint("TOPLEFT", hb, "TOPLEFT", 1, -1) f.horn:SetPoint("BOTTOMRIGHT", hb, "BOTTOMRIGHT", -1, 1)
			f.horn:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			local tag = ns.Text(f, 7, ns.C.dim, "BORDER")
			tag:SetPoint("RIGHT", -3, 0)
			tag:SetText(r == "M" and L["MEL"] or (r == "R" and L["RNG"] or L["SIE"]))
			rowF[pi][r] = f
		end
	end
	cardPool = Pool(function() return NewCard(frame, false) end)
	handPool = Pool(function() return NewCard(frame, true) end)

	leftT = {}
	for pi = 1, 2 do
		local T = {}
		local y0 = pi == 2 and 4 or 106
		T.fac = ns.Text(frame, 10, ns.C.white)
		T.total = ns.Text(frame, 18, ns.C.amber)
		T.hand = ns.Text(frame, 9, ns.C.white)
		T.passed = ns.Text(frame, 8, ns.C.cyan)
		T.gem1 = ns.Disc(frame, 10, { 1, 0.2, 0.25 })
		T.gem2 = ns.Disc(frame, 10, { 1, 0.2, 0.25 })
		if pi == 2 then
			T.fac:SetPoint("TOPLEFT", 4, -y0)
			T.gem1:SetPoint("TOPLEFT", 4, -y0 - 14) T.gem2:SetPoint("TOPLEFT", 16, -y0 - 14)
			T.hand:SetPoint("TOPLEFT", 4, -y0 - 28)
			T.total:SetPoint("TOPLEFT", 4, -y0 - 42)
			T.passed:SetPoint("TOPLEFT", 4, -y0 - 60)
		else
			T.passed:SetPoint("TOPLEFT", 4, -y0)
			T.total:SetPoint("TOPLEFT", 4, -y0 - 12)
			T.hand:SetPoint("TOPLEFT", 4, -y0 - 36)
			T.gem1:SetPoint("TOPLEFT", 4, -y0 - 50) T.gem2:SetPoint("TOPLEFT", 16, -y0 - 50)
			T.fac:SetPoint("TOPLEFT", 4, -y0 - 64)
		end
		leftT[pi] = T
	end
	oppLeaderT = ns.Text(frame, 7, ns.C.dim)
	oppLeaderT:SetPoint("TOPLEFT", 4, -74)
	wIcons = {}
	local wic = { { "Spell_Frost_IceStorm", "Spell_Frost_FrostNova" }, { "Spell_Nature_Cyclone", "Spell_Shadow_Teleport" }, { "Spell_Frost_SummonWaterElemental", "Spell_Nature_Lightning" } }
	for k = 1, 3 do
		local t = frame:CreateTexture(nil, "ARTWORK")
		t:SetSize(16, 16)
		t:SetPoint("TOPLEFT", 4 + (k - 1) * 20, -86)
		t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		t.list = wic[k]
		t:Hide()
		wIcons[k] = t
	end

	info1 = ns.Text(frame, 10, ns.C.amber)
	info1:SetPoint("TOPLEFT", 6, -250)
	info1:SetWidth(W - 12) info1:SetJustifyH("LEFT")
	info2 = ns.Text(frame, 9, ns.C.white)
	info2:SetPoint("TOPLEFT", 6, -264)
	info2:SetWidth(W - 12) info2:SetJustifyH("LEFT")
	if info2.SetWordWrap then info2:SetWordWrap(true) end
	msgT = ns.Text(frame, 10, ns.C.cyan)
	msgT:SetPoint("TOPLEFT", 6, -300)
	msgT:SetWidth(W - 12) msgT:SetJustifyH("LEFT")

	passBtn = ns.Button(frame, L["Pass"], 70, 20, function() G.KeyDown("SPACE") end, ns.C.pink)
	passBtn:SetPoint("BOTTOMRIGHT", -4, 6)
	leaderBtn = ns.Button(frame, "", 150, 20, function() G.KeyDown("L") end, ns.C.amber)
	leaderBtn:SetPoint("BOTTOMRIGHT", -80, 6)
	doneBtn = ns.Button(frame, L["Done"], 70, 20, function() G.KeyDown("ENTER") end, ns.C.cyan)
	doneBtn:SetPoint("BOTTOMRIGHT", -4, 6)

	local top = CreateFrame("Frame", nil, frame)
	top:SetAllPoints()
	top:SetFrameLevel(frame:GetFrameLevel() + 30)
	pickShade = ns.Rect(top, { 0, 0, 0, 0.85 }, "BACKGROUND")
	pickShade:SetAllPoints()
	pickTitle = ns.Text(top, 11, ns.C.amber)
	pickTitle:SetPoint("TOP", 0, -96)
	pickTitle:SetText(L["Medic: choose a card to bring back"])
	pickPool = Pool(function() return NewCard(top, true) end)
	shade = ns.Rect(top, { 0, 0, 0, 0.82 }, "BACKGROUND", 1)
	shade:SetPoint("LEFT", 0, 30) shade:SetPoint("RIGHT", 0, 30) shade:SetHeight(110)
	over1 = ns.Text(top, 16, ns.C.pink)
	over1:SetPoint("TOP", shade, "TOP", 0, -14)
	over2 = ns.Text(top, 10, ns.C.white)
	over2:SetPoint("TOP", over1, "BOTTOM", 0, -8)
	sideBtns = {}
	for k, fac in ipairs({ "alliance", "horde" }) do
		local F = FACTIONS[fac]
		local b = ns.Button(top, "", 150, 24, function() NewMatch(fac) end, F.color)
		b:SetPoint("TOP", shade, "TOP", (k == 1) and -80 or 80, -66)
		sideBtns[fac] = b
	end
	return frame
end

function G.Start()
	state = "title"
	S = nil
	selected, pending, hovered = nil, nil, nil
	msgT:SetText("")
	for k = 1, 3 do wIcons[k]:SetTexture(Icon(wIcons[k].list)) end
	Draw_()
end

function G.Stop() end
function G.Restart() G.Start() end
function G.IsOver() return state == "title" or state == "over" end

function G.Update(dt)
	if flash then
		flash = flash - dt
		if flash <= 0 then flash = nil if state == "play" then msgT:SetText("") end end
	end
	if state == "play" and S.cur == 2 and aiT then
		aiT = aiT - dt
		if aiT <= 0 then aiT = nil AITurn() end
	elseif state == "roundend" then
		roundT = roundT - dt
		if roundT <= 0 then Cleanup() end
	end
	Draw_()
end

-- the card you clicked on, and where
local function HitAt()
	local mx, my = ns.Cursor(frame)
	if not mx then return nil end
	local row
	for k = #rects, 1, -1 do
		local r = rects[k]
		if mx >= r.x and mx < r.x + r.w and my >= r.y and my < r.y + r.h then
			if r.card then return r end
			row = row or r
		end
	end
	return row
end

-- a click on a row or card while a card is selected
local function TryPlay(hit)
	local c = selected
	local d = c.def
	if d.ab == "decoy" then
		if hit and hit.card and hit.side == 1 and not hit.hand and not hit.card.def.hero and not hit.card.def.special then
			HumanPlay(c, { row = hit.row, target = hit.card })
		end
		return
	end
	local t = TargetRows(c)
	if not hit then return end
	if d.special and d.ab ~= "horn" then
		if (hit.hand and hit.card == c) or (hit.side and not hit.hand) then HumanPlay(c, {}) end
		return
	end
	local r
	if hit.side == 1 and t[hit.row] then r = hit.row
	elseif hit.side == 2 and t["e" .. hit.row] then r = hit.row end
	if hit.hand and hit.card == c then
		-- clicking it again plays it, when there's only one place for it
		local n, only = 0, nil
		for k in pairs(t) do n = n + 1 only = k end
		if n == 1 then r = only:gsub("^e", "") end
	end
	if not r then return end
	HumanPlay(c, { row = r })
end

local function Click()
	local hit = HitAt()
	if state == "redraw" then
		if hit and hit.hand and swaps < 2 then
			local P = S.p[1]
			Remove(P.hand, hit.card)
			table.insert(P.deck, math.random(#P.deck + 1), hit.card)
			Draw(P, 1)
			swaps = swaps + 1
			ns.Sound("Pop")
			if swaps >= 2 then state = "play" msgT:SetText("") NextTurn(true) end
		end
		return
	end
	if state == "medic" then
		if not (hit and hit.pick) then return end
		local c = hit.card
		if c.def.row == "A" then
			pending = c
			state = "medicrow"
			msgT:SetText(L["Choose the melee or ranged row"])
			return
		end
		HumanPlay(c, {}, true)
		return
	end
	if state == "medicrow" then
		if hit and hit.side == 1 and (hit.row == "M" or hit.row == "R") then
			local c = pending
			msgT:SetText("")
			HumanPlay(c, { row = hit.row }, true)
		end
		return
	end
	if state ~= "play" or S.cur ~= 1 then return end
	if hit and hit.hand and hit.card ~= selected then
		selected = hit.card
		ns.Sound("Pop")
		return
	end
	if selected then TryPlay(hit) end
end

function G.KeyDown(key)
	if state == "title" then
		if key == "SPACE" or key == "ENTER" then NewMatch(DB().side) return true end
		if key == "CLICK" then return true end
		return false
	end
	if state == "over" then
		if key == "SPACE" or key == "ENTER" then NewMatch(side) return true end
		return key == "CLICK"
	end
	if key == "CLICK" then Click() return true end
	if key == "RCLICK" then
		if state == "medicrow" then state = "medic" pending = nil msgT:SetText("") return true end
		selected = nil
		return true
	end
	if state == "redraw" then
		if key == "SPACE" or key == "ENTER" then state = "play" msgT:SetText("") NextTurn(true) return true end
		return false
	end
	if state ~= "play" or S.cur ~= 1 then return false end
	if key == "SPACE" then selected = nil Pass(1) return true end
	if key == "L" then
		if LeaderUseful(S, 1) then
			selected = nil
			UseLeader(S, 1)
			ns.Sound("PowerUp")
			NextTurn()
		end
		return true
	end
	return false
end

function G.KeyUp() end

-- for tests
G._S = function() return S end
G._state = function() return state end
G._AIChoose = function(s, pi) return AIChoose(s, pi) end
G._Play = function(s, pi, c, o, fd) return Play(s, pi, c, o, fd) end
G._Total = function(s, i) return Total(s, i) end
G._Clone = Clone
G._Str = Str
G._Burn = Burn
G._HumanPlay = function(c, o, fd) return HumanPlay(c, o, fd) end
G._pick = function() return pickList end

ns.RegisterGame("tavern", G)
