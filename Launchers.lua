local addonName, Merlin = ...
local icon = C_AddOns.GetAddOnMetadata(addonName, "IconTexture")
local minimap = LibStub("LibDBIcon-1.0")
local showMinimap

function Merlin.SetMinimapShown(shown)
	if not Merlin.db or not Merlin.db.minimap then return end
	shown = shown == true
	Merlin.db.minimap.hide = not shown
	if shown then
		minimap:Show(addonName)
	else
		minimap:Hide(addonName)
		local tooltip = minimap.tooltip
		if tooltip and tooltip:GetOwner() == minimap:GetMinimapButton(addonName) then
			tooltip:Hide()
		end
	end
	if showMinimap then
		showMinimap:SetChecked(shown)
	end
	Merlin.RefreshOptions()
end

function Merlin_OnLauncherClick(source, button)
	if not Merlin.db or not Merlin.db.minimap then return end
	local isMinimap = source and source == minimap:GetMinimapButton(addonName)
	if button == "LeftButton" then
		Merlin.ToggleOptions()
	elseif button == "RightButton" then
		Merlin.SetMoversLocked(not Merlin.db.locked)
	elseif button == "MiddleButton" and isMinimap then
		Merlin.SetMinimapShown(false)
		Merlin.Print("Minimap button hidden. Restore it in Settings > AddOns > Merlin.")
	end
end

local function ShowLauncherTooltip(tooltip)
	if not Merlin.db then return end
	local isMinimap = tooltip.GetOwner and tooltip:GetOwner() == minimap:GetMinimapButton(addonName)
	tooltip:AddLine("Merlin")
	tooltip:AddLine("Left-click to toggle settings.", 1, 1, 1)
	tooltip:AddLine(Merlin.db.locked and "Right-click to unlock aura movers." or "Right-click to lock aura movers.", 1, 1, 1)
	if isMinimap then
		tooltip:AddLine("Drag to move this button.", 1, 1, 1)
		tooltip:AddLine("Middle-click to hide this button.", 1, 1, 1)
	end
end

local LABEL_WIDTH = 105

local function AddSectionHeading(panel, anchor, x, title)
	local heading = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	heading:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", x, -20)
	heading:SetText(title)

	local rule = panel:CreateTexture(nil, "ARTWORK")
	rule:SetPoint("LEFT", heading, "RIGHT", 10, 0)
	rule:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
	rule:SetHeight(1)
	rule:SetColorTexture(1, 0.82, 0.35, 0.24)
	return heading
end

local function AddHelpSection(panel, anchor, x, title, rows)
	local heading = AddSectionHeading(panel, anchor, x, title)
	local previous = heading
	for _, row in ipairs(rows) do
		local description = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		description:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", previous == heading and LABEL_WIDTH or 0, -10)
		description:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
		description:SetJustifyH("LEFT")
		description:SetTextColor(0.8, 0.8, 0.8)
		description:SetText(row[2])

		local label = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		label:SetPoint("TOPLEFT", description, "TOPLEFT", -LABEL_WIDTH, 0)
		label:SetText(row[1])
		previous = description
	end
	return previous, -LABEL_WIDTH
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
	caption:SetPoint("TOPLEFT", link, "TOPLEFT", -LABEL_WIDTH, -4)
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
	if not version or version == "" or version:sub(1, 1) == "@" then
		version = "Development build"
	end
	local versionText = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	versionText:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -5)
	versionText:SetText(version)

	local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	open:SetSize(142, 24)
	open:SetPoint("TOPLEFT", artwork, "BOTTOMLEFT", 0, -16)
	open:SetText("Open settings")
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
	panel:SetScript("OnShow", function()
		showMinimap:SetChecked(not Merlin.db.minimap.hide)
	end)

	local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	hint:SetPoint("TOPLEFT", showMinimap, "BOTTOMLEFT", 4, -3)
	hint:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
	hint:SetJustifyH("LEFT")
	hint:SetTextColor(0.72, 0.72, 0.72)
	hint:SetText("Also available in Merlin settings under |cffffd166Settings > Minimap Button|r.")

	local mouseHelp, headingOffset = AddHelpSection(panel, hint, 0, "Mouse shortcuts", {
		{ "Left-click", "Toggle settings from any launcher." },
		{ "Right-click", "Lock or unlock the aura movers from any launcher." },
		{ "Drag", "Move the Merlin button around the minimap." },
		{ "Middle-click", "Hide the minimap button. Use the checkbox above to bring it back." },
	})
	local slashHelp, slashOffset = AddHelpSection(panel, mouseHelp, headingOffset, "Slash commands", {
		{ "/merlin", "Open or close the Merlin settings window." },
		{ "/merlin unlock", "Show the aura movers." },
		{ "/merlin lock", "Lock the aura movers." },
	})

	local linksHeading = AddSectionHeading(panel, slashHelp, slashOffset, "Links")
	local website = C_AddOns.GetAddOnMetadata(addonName, "X-Website")
	local github = AddLink(panel, linksHeading, LABEL_WIDTH, "GitHub", website)
	local curseforge = AddLink(panel, github, 0, "CurseForge", "https://www.curseforge.com/wow/addons/merlin")

	local copyHint = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	copyHint:SetPoint("TOPLEFT", curseforge, "BOTTOMLEFT", -LABEL_WIDTH, -6)
	copyHint:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
	copyHint:SetJustifyH("LEFT")
	copyHint:SetTextColor(0.72, 0.72, 0.72)
	copyHint:SetText("Select a URL and press Ctrl+C (Cmd+C on Mac) to copy it.")

	local category = Settings.RegisterCanvasLayoutCategory(panel, "Merlin")
	Settings.RegisterAddOnCategory(category)
end

function Merlin.InitializeLaunchers()
	-- The TOC owns compartment registration.
	Merlin.db.minimap.showInCompartment = nil
	RegisterSettingsPage()
	local launcher = LibStub("LibDataBroker-1.1"):NewDataObject(addonName, {
		type = "launcher",
		label = "Merlin",
		icon = icon,
		OnClick = Merlin_OnLauncherClick,
		OnTooltipShow = ShowLauncherTooltip,
	})
	minimap:Register(addonName, launcher, Merlin.db.minimap)
end
