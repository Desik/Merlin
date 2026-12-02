local addonName, Merlin = ...
local icon = C_AddOns.GetAddOnMetadata(addonName, "IconTexture")
local minimap = LibStub("LibDBIcon-1.0")

function Merlin_OnLauncherClick(_, button)
	if button == "RightButton" then
		Merlin.SetMoversLocked(not Merlin.db.locked)
	else
		Merlin.OpenOptions()
	end
end

local launcher = LibStub("LibDataBroker-1.1"):NewDataObject(addonName, {
	type = "launcher",
	label = "Merlin",
	icon = icon,
	OnClick = Merlin_OnLauncherClick,
	OnTooltipShow = function(tooltip)
		tooltip:AddLine("Merlin")
		tooltip:AddLine("Left-click to open settings.", 1, 1, 1)
		tooltip:AddLine(Merlin.db.locked and "Right-click to unlock aura movers." or "Right-click to lock aura movers.", 1, 1, 1)
	end,
})

local function RegisterSettingsPage()
	local panel = CreateFrame("Frame")
	local artwork = panel:CreateTexture(nil, "ARTWORK")
	artwork:SetSize(48, 48)
	artwork:SetPoint("TOPLEFT", 16, -16)
	artwork:SetTexture(icon)

	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("LEFT", artwork, "RIGHT", 12, 0)
	title:SetText("Merlin")

	local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	open:SetSize(142, 24)
	open:SetPoint("TOPLEFT", artwork, "BOTTOMLEFT", 0, -16)
	open:SetText("Open Merlin")
	open:SetScript("OnClick", function()
		if Merlin.OpenOptions() then
			HideUIPanel(SettingsPanel)
		end
	end)

	local showMinimap = CreateFrame("CheckButton", nil, panel, "CheckboxWithLabelTemplate")
	showMinimap:SetPoint("TOPLEFT", open, "BOTTOMLEFT", -4, -12)
	showMinimap.Text:SetText("Show minimap button")
	showMinimap:SetHitRectInsets(0, -(3 + showMinimap.Text:GetStringWidth()), 0, 0)
	showMinimap:SetScript("OnClick", function(self)
		local shown = self:GetChecked()
		Merlin.db.minimap.hide = not shown
		if shown then
			minimap:Show(addonName)
		else
			minimap:Hide(addonName)
		end
	end)
	panel:SetScript("OnShow", function()
		showMinimap:SetChecked(not Merlin.db.minimap.hide)
	end)

	local category = Settings.RegisterCanvasLayoutCategory(panel, "Merlin")
	Settings.RegisterAddOnCategory(category)
end

function Merlin.InitializeLaunchers()
	minimap:Register(addonName, launcher, Merlin.db.minimap)
	RegisterSettingsPage()
end
