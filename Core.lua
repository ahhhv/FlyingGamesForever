-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Saved settings and flight detection: offers the games when a flight path
-- starts and closes everything when it ends.
--------------------------------------------------------------------------------

local ADDON, ns = ...
local L = ns.L

ns.DEFAULTS = { offer = true }
ns.games = {}      -- id -> game module (Blocks.lua, Flap.lua, Paddle.lua)
ns.gameOrder = {}  -- ids in menu order

function ns.RegisterGame(id, module)
	ns.games[id] = module
	table.insert(ns.gameOrder, id)
end

function ns.Opt(key)
	local v = FlyingGamesForeverDB and FlyingGamesForeverDB.opts[key]
	if v == nil then return ns.DEFAULTS[key] end
	return v
end

function ns.SetOpt(key, value)
	if value == ns.DEFAULTS[key] then value = nil end
	FlyingGamesForeverDB.opts[key] = value
end

function ns.Flying()
	return UnitOnTaxi("player") and true or false
end

function ns.Print(msg)
	print("|cff33e6e6Flying Games Forever|r: " .. msg)
end

-- Called from the settings button: only opens while on a flight path
function ns.OpenIfFlying()
	if ns.Flying() then ns.ShowMenu() else ns.Print(L["The games are only available while you're on a flight path."]) end
end

local offered = false -- one offer per flight
local function TakeOff()
	if offered or not ns.Flying() then return end
	offered = true
	if ns.Opt("offer") then
		ns.ShowMenu()
		if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN then PlaySound(SOUNDKIT.IG_MAINMENU_OPEN) end
	end
end

local function Landed()
	if ns.Flying() then return end
	offered = false
	ns.CloseWindow()
end
ns.Landed = Landed

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_CONTROL_LOST")
ev:RegisterEvent("PLAYER_CONTROL_GAINED")
ev:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON then return end
		FlyingGamesForeverDB = FlyingGamesForeverDB or {}
		FlyingGamesForeverDB.opts = FlyingGamesForeverDB.opts or {}
		if ns.SetUpOptions then ns.SetUpOptions() end
	elseif event == "PLAYER_CONTROL_LOST" then
		-- UnitOnTaxi turns true a moment after control is lost
		C_Timer.After(0.5, TakeOff)
		C_Timer.After(2, TakeOff)
	elseif event == "PLAYER_CONTROL_GAINED" then
		C_Timer.After(0.2, Landed)
	elseif event == "PLAYER_ENTERING_WORLD" then
		-- a /reload or loading screen in the middle of a flight
		C_Timer.After(2, function() if ns.Flying() then TakeOff() else Landed() end end)
	end
end)
