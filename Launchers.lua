local addonName, Merlin = ...
local icon = C_AddOns.GetAddOnMetadata(addonName, "IconTexture")
local minimap = LibStub("LibDBIcon-1.0")
local showMinimap

function Merlin.SetMinimapShown(shown)
	Merlin.db.minimap.hide = not shown
	showMinimap:SetChecked(shown)
	if shown then
		minimap:Show(addonName)
	else
		minimap:Hide(addonName)
	end
	Merlin.RefreshOptions()
end

function Merlin_OnLauncherClick(source, button)
	if button == "MiddleButton" and source == minimap:GetMinimapButton(addonName) then
		Merlin.SetMinimapShown(false)
		Merlin.Print("Minimap button hidden. To show it again, go to Settings > AddOns > Merlin.")
	elseif button == "RightButton" then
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
		if tooltip.GetOwner and tooltip:GetOwner() == minimap:GetMinimapButton(addonName) then
			tooltip:AddLine("Middle-click to hide the minimap button.", 1, 1, 1)
		end
	end,
})

local function AddHelpSection(panel, anchor, x, y, title, text)
	local heading = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	heading:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", x, y)
	heading:SetText(title)

	local body = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	body:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -8)
	body:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
	body:SetJustifyH("LEFT")
	body:SetSpacing(6)
	body:SetText(text)
	return body
end

local function AddLink(panel, anchor, x, label, url)
	local link = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
	link:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", x, -8)
	link:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
	link:SetHeight(22)
	link:SetAutoFocus(false)
	link:SetText(url)
	link:SetCursorPosition(0)
	link:SetScript("OnTextChanged", function(self, userInput)
		if userInput then
			self:SetText(url)
			self:HighlightText()
		end
	end)
	link:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)

	local caption = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	caption:SetPoint("TOPLEFT", link, "TOPLEFT", -76, -4)
	caption:SetText(label)
	return link
end

local function RegisterSettingsPage()
	local panel = CreateFrame("Frame")
	local artwork = panel:CreateTexture(nil, "ARTWORK")
	artwork:SetSize(48, 48)
	artwork:SetPoint("TOPLEFT", 16, -16)
	artwork:SetTexture(icon)

	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", artwork, "TOPRIGHT", 12, -5)
	title:SetText("Merlin")

	local version = C_AddOns.GetAddOnMetadata(addonName, "Version")
	if not version or version == "" or version == "@project-version@" then
		version = "Development build"
	end
	local versionText = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	versionText:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -5)
	versionText:SetText(version)

	local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	open:SetSize(142, 24)
	open:SetPoint("TOPLEFT", artwork, "BOTTOMLEFT", 0, -16)
	open:SetText("Open Merlin")
	open:SetScript("OnClick", function()
		if Merlin.OpenOptions() then
			HideUIPanel(SettingsPanel)
		end
	end)

	showMinimap = CreateFrame("CheckButton", nil, panel, "CheckboxWithLabelTemplate")
	showMinimap:SetPoint("TOPLEFT", open, "BOTTOMLEFT", -4, -12)
	showMinimap.Text:SetText("Show Minimap Button")
	showMinimap:SetHitRectInsets(0, -(3 + showMinimap.Text:GetStringWidth()), 0, 0)
	showMinimap:SetScript("OnClick", function(self)
		Merlin.SetMinimapShown(self:GetChecked())
	end)

	local mouseHelp = AddHelpSection(panel, showMinimap, 4, -18, "Mouse shortcuts",
		"|cffffd100Right-click|r the minimap button, Data Broker block, or AddOn Compartment entry to lock or unlock the aura movers.\n"
		.. "|cffffd100Middle-click|r the minimap button to hide it.")
	local slashHelp = AddHelpSection(panel, mouseHelp, 0, -22, "Slash commands",
		"|cffffd100/merlin|r — Open or close Merlin settings.\n"
		.. "|cffffd100/merlin unlock|r — Show the aura movers.\n"
		.. "|cffffd100/merlin lock|r — Lock the aura movers.")

	local links = AddHelpSection(panel, slashHelp, 0, -22, "Links",
		"Select a URL and press Ctrl+C (Cmd+C on Mac) to copy it.")
	local website = C_AddOns.GetAddOnMetadata(addonName, "X-Website")
	local github = AddLink(panel, links, 76, "GitHub", website)
	AddLink(panel, github, 0, "CurseForge", "https://www.curseforge.com/wow/addons/merlin")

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
