-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- Game icons used as faces for Pairs and Mahjong. Only classic icons are listed,
-- and on first use the list is filtered to the ones this client really has
-- (GetFileIDFromPath), so a missing file can never show up as a blank tile.
--------------------------------------------------------------------------------

local _, ns = ...

local CANDIDATES = {
	-- spells
	"Spell_Fire_FlameBolt", "Spell_Frost_FrostBolt02", "Spell_Nature_Lightning", "Spell_Holy_HolyBolt",
	"Spell_Shadow_ShadowBolt", "Spell_Nature_HealingTouch", "Spell_Holy_PowerWordShield", "Spell_Fire_Fireball02",
	"Spell_Frost_FrostNova", "Spell_Nature_StarFall", "Spell_Nature_Polymorph", "Spell_Holy_Renew",
	"Spell_Shadow_DeathCoil", "Spell_Nature_Rejuvenation", "Spell_Fire_SelfDestruct", "Spell_Frost_IceStorm",
	"Spell_Holy_SealOfMight", "Spell_Shadow_Teleport", "Spell_Nature_EarthBindTotem", "Spell_Fire_SearingTotem",
	"Spell_Nature_InvisibilityTotem", "Spell_Holy_DivineIntervention", "Spell_Shadow_RaiseDead", "Spell_Arcane_PortalStormwind",
	"Spell_Arcane_TeleportOrgrimmar", "Spell_Nature_StoneSkinTotem",
	-- abilities and mounts
	"Ability_Warrior_Charge", "Ability_Rogue_Sprint", "Ability_Marksmanship", "Ability_Stealth",
	"Ability_Druid_CatForm", "Ability_Racial_BearForm", "Ability_Hunter_Pet_Wolf", "Ability_Hunter_Pet_Owl",
	"Ability_Mount_RidingHorse", "Ability_Mount_WhiteTiger", "Ability_Mount_Raptor", "Ability_Mount_Kodo_01",
	"Ability_Mount_MountainRam", "Ability_Mount_Undeadhorse", "Ability_Mount_BlackDireWolf", "Ability_Mount_JungleTiger",
	-- items
	"INV_Sword_04", "INV_Axe_01", "INV_Shield_04", "INV_Helmet_03", "INV_Potion_51", "INV_Misc_Bag_08",
	"INV_Misc_Coin_01", "INV_Misc_Fish_02", "INV_Misc_Book_09", "INV_Misc_Key_03", "INV_Misc_Rune_01",
	"INV_Misc_Head_Dragon_01", "INV_Misc_Bone_HumanSkull_01", "INV_Ore_Copper_01", "INV_Fabric_Linen_01",
	"INV_Misc_Gear_01", "INV_Drink_05", "INV_Misc_Food_15", "INV_Staff_08", "INV_Wand_01", "INV_Mace_01",
	"INV_Misc_Bomb_01", "INV_Misc_Herb_10", "INV_Chest_Plate06", "INV_Boots_01", "INV_Jewelry_Ring_01",
	"INV_Misc_Orb_01", "INV_Misc_Ticket_Tarot_01",
}

local available

-- the icons this client can show, as full texture paths
function ns.IconList()
	if available then return available end
	available = {}
	for _, name in ipairs(CANDIDATES) do
		local path = "Interface\\Icons\\" .. name
		local ok = true
		if GetFileIDFromPath then ok = GetFileIDFromPath(path) ~= nil end
		if ok then available[#available + 1] = path end
	end
	return available
end

-- n different icons, shuffled
function ns.PickIcons(n)
	local list = {}
	for i, p in ipairs(ns.IconList()) do list[i] = p end
	for i = #list, 2, -1 do local j = math.random(i) list[i], list[j] = list[j], list[i] end
	local out = {}
	for i = 1, n do out[i] = list[(i - 1) % #list + 1] end
	return out
end
