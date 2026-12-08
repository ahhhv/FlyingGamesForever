-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
--------------------------------------------------------------------------------
-- The addon's page in Blizzard's settings (Esc > Options > AddOns > Flying Games Forever).
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local category

function ns.SetUpOptions()
	if category or not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then return end
	local opts = FlyingGamesForeverDB.opts
	category = Settings.RegisterVerticalLayoutCategory("Flying Games Forever")

	local function Check(key, name, tooltip, onChange)
		local var, setting = "FLYINGGAMESFOREVER_" .. key, nil
		if Settings.RegisterProxySetting then
			local ok, s = pcall(Settings.RegisterProxySetting, category, var, "boolean", name, ns.DEFAULTS[key],
				function() return ns.Opt(key) end, function(v) ns.SetOpt(key, v) end)
			if ok then setting = s end
		end
		setting = setting or Settings.RegisterAddOnSetting(category, var, key, opts, "boolean", name, ns.DEFAULTS[key])
		if onChange and setting.SetValueChangedCallback then setting:SetValueChangedCallback(onChange) end
		Settings.CreateCheckbox(category, setting, tooltip)
	end

	Check("offer", L["Offer games when I take off"], L["When a flight path starts, a window asks whether you want to play."])
	Check("minimap", L["Minimap button"], L["A button on the minimap to play at any time."],
		function() ns.UpdateMinimapButton() end)
	Check("sound", L["Sounds"], L["Play the games' sounds."])

	-- window size slider (also Ctrl + mouse wheel or the corner grip)
	pcall(function()
		if not (Settings.RegisterProxySetting and Settings.CreateSlider and Settings.CreateSliderOptions) then return end
		local setting = Settings.RegisterProxySetting(category, "FLYINGGAMESFOREVER_scale", "number", L["Window size"], 1,
			function() return ns.Opt("scale") end, function(v) ns.ApplyScale(v) end)
		local o = Settings.CreateSliderOptions(0.6, 2.5, 0.05)
		if o.SetLabelFormatter and MinimalSliderWithSteppersMixin then
			o:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(v) return string.format("%d%%", v * 100 + 0.5) end)
		end
		Settings.CreateSlider(category, setting, o, L["Make the games window bigger or smaller. Also Ctrl + mouse wheel over the window, or drag its bottom-right corner."])
	end)

	local layout = SettingsPanel and SettingsPanel.GetLayout and SettingsPanel:GetLayout(category)
	local function Button(name, text, tip, fn)
		if not (layout and CreateSettingsButtonInitializer) then return end
		pcall(function() layout:AddInitializer(CreateSettingsButtonInitializer(name, text, fn, tip, true)) end)
	end

	Button(L["Games"], L["Open"], L["Open the games window."],
		function() ns.ShowMenu("button") end)
	Button(L["Window position"], L["Reset"], L["Put the window back in the middle of the screen."],
		function() ns.ResetPosition() end)

	Settings.RegisterAddOnCategory(category)
end

function ns.OpenSettings()
	if category and Settings and Settings.OpenToCategory then Settings.OpenToCategory(category:GetID()) end
end
