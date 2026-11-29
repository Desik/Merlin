local _, Merlin = ...

local SORT_METHOD_MAP = {
	DEFAULT = AuraContainerSortMethod and AuraContainerSortMethod.Default or 0,
	EXPIRATION = AuraContainerSortMethod and AuraContainerSortMethod.ExpirationOnly or 5,
	NAME = AuraContainerSortMethod and AuraContainerSortMethod.NameOnly or 7,
	INDEX = AuraContainerSortMethod and AuraContainerSortMethod.AuraInstanceIDOnly or 8,
}

local SORT_DIR_MAP = {
	NORMAL = AuraContainerSortDirection and AuraContainerSortDirection.Normal or 0,
	REVERSE = AuraContainerSortDirection and AuraContainerSortDirection.Reverse or 1,
}

local ENCHANT_SLOTS = AuraContainerItemEnchantmentSlot and {
	AuraContainerItemEnchantmentSlot.MainHand,
	AuraContainerItemEnchantmentSlot.OffHand,
	AuraContainerItemEnchantmentSlot.Ranged,
} or {}

local BUFF_OUTLINE_COLOR = { 169 / 255, 191 / 255, 170 / 255, 0.85 } -- Vigil sage accent
local DEBUFF_OUTLINE_COLOR = { 216 / 255, 142 / 255, 131 / 255, 0.85 } -- Vigil danger muted red
local EXTERNAL_OUTLINE_COLOR = { 229 / 255, 182 / 255, 99 / 255, 0.85 } -- Vigil warning warm gold
local ENCHANT_OUTLINE_COLOR = { 176 / 255, 118 / 255, 240 / 255, 0.85 } -- Enchant purple
local WHITE = "Interface\\Buttons\\WHITE8X8"
local scratchLayoutOpts = {}
local scratchEnchantLayoutOpts = {}

local buffsAnchor, buffsContainer
local debuffsAnchor, debuffsContainer
local externalsAnchor, externalsContainer
local enchantsAnchor, enchantsContainer
local soloEnchantItems = {}
local currentCombatAlpha = 1.0

local SOLO_ENCHANT_DEFS = AuraContainerItemEnchantmentSlot and {
	{ key = "mh", slot = AuraContainerItemEnchantmentSlot.MainHand, name = "MH", label = "MH" },
	{ key = "oh", slot = AuraContainerItemEnchantmentSlot.OffHand, name = "OH", label = "OH" },
	{ key = "ranged", slot = AuraContainerItemEnchantmentSlot.Ranged, name = "Ranged", label = "Ranged" },
} or {}

local function ResolveAnchorTarget(cfg)
	if cfg.anchorTo == "MINIMAP" and Minimap then
		return Minimap, "TOPRIGHT", "TOPLEFT"
	elseif cfg.anchorTo == "BUFFS" and buffsAnchor then
		return buffsAnchor, "TOPRIGHT", "BOTTOMRIGHT"
	end
	return UIParent, "TOPRIGHT", "TOPRIGHT"
end

local function ApplyAnchorPosition(anchor, cfg, posTable)
	local relFrame, point, relPoint = ResolveAnchorTarget(cfg)
	local pos = posTable or cfg
	anchor:ClearAllPoints()
	anchor:SetPoint(point, relFrame, relPoint, pos.x, pos.y)
end

-- Corner inside the container where ApplyFlowLayout begins placing elements.
local function GetAnchorPoint(cfg)
	local vert = (cfg.growthY == "UP") and "BOTTOM" or "TOP"
	local horiz = (cfg.growthX == "RIGHT" or cfg.growthX == "CENTER") and "LEFT" or "RIGHT"
	return vert .. horiz
end

-- Point used to attach the tightly-sized container to its anchor frame.
-- Using TOP/BOTTOM/LEFT/RIGHT/CENTER lets ApplyFlowLayout's auto-sizing grow
-- symmetrically from the center without any Lua-side layout scripts.
local function GetContainerAttachPoint(cfg)
	local cx = (cfg.growthX == "CENTER")
	local cy = (cfg.growthY == "CENTER")
	if cx and cy then
		return "CENTER"
	elseif cx then
		return (cfg.growthY == "UP") and "BOTTOM" or "TOP"
	elseif cy then
		return (cfg.growthX == "RIGHT") and "LEFT" or "RIGHT"
	end
	return GetAnchorPoint(cfg)
end

local function GetFlowDirections(cfg)
	local dir = AnchorUtil and AnchorUtil.FlowDirection
	local hx = (cfg.growthX == "RIGHT" or cfg.growthX == "CENTER")
		and (dir and dir.Right or 1) or (dir and dir.Left or -1)
	local vy = (cfg.growthY == "UP") and (dir and dir.Up or 1) or (dir and dir.Down or -1)
	return hx, vy
end

local function ComputeMaxLineSize(cfg, style)
	local s = style or cfg
	local w, h = Merlin.GetIconDimensions(s)
	if cfg.orientation == "VERTICAL" then
		return cfg.perRow * h + math.max(0, cfg.perRow - 1) * s.spacingY + 0.5
	end
	return cfg.perRow * w + math.max(0, cfg.perRow - 1) * s.spacingX + 0.5
end

-- Placeholder / mover grid showing actual icon outlines, growth, spacing,
-- and live sample timer + stack text positioning.

local function CreateSlotOutline(parent)
	local slot = CreateFrame("Frame", nil, parent)
	slot:EnableMouse(false)

	local bg = slot:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.55)
	slot.bg = bg

	local top = slot:CreateTexture(nil, "BORDER")
	local bottom = slot:CreateTexture(nil, "BORDER")
	local left = slot:CreateTexture(nil, "BORDER")
	local right = slot:CreateTexture(nil, "BORDER")
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT")
	bottom:SetPoint("BOTTOMLEFT")
	bottom:SetPoint("BOTTOMRIGHT")
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMLEFT")
	right:SetPoint("TOPRIGHT")
	right:SetPoint("BOTTOMRIGHT")

	local edges = { top, bottom, left, right }
	for _, edge in ipairs(edges) do
		edge:SetTexture(WHITE)
	end
	slot.edges = edges

	return slot
end

local function SizeAnchor(anchor, cfg, overrideCount, styleCfg)
	local style = styleCfg or cfg
	local iconW, iconH = Merlin.GetIconDimensions(style)
	local count = overrideCount or math.min(cfg.maxIcons, cfg.perRow * 2)
	local perLine = overrideCount and 1 or cfg.perRow
	local isVertical = (cfg.orientation == "VERTICAL") and not overrideCount
	local cols = isVertical and math.max(1, math.ceil(count / perLine)) or math.min(count, perLine)
	local rows = isVertical and math.min(count, perLine) or math.max(1, math.ceil(count / perLine))
	local totalW = cols * iconW + math.max(0, cols - 1) * style.spacingX
	local totalH = rows * iconH + math.max(0, rows - 1) * style.spacingY
	anchor:SetSize(math.max(totalW, 32), math.max(totalH, 24))
	return iconW, iconH
end

-- One placeholder layout group, carrying the same spacing the container receives.
local function MoverGroup(cfg, style, count, color, samples)
	local isVert = (cfg.orientation == "VERTICAL")
	local w, h = Merlin.GetIconDimensions(style)
	local elem = isVert and style.spacingY or style.spacingX
	local line = isVert and style.spacingX or style.spacingY
	return {
		count = count,
		w = w,
		h = h,
		elementSpacing = elem,
		lineSpacing = line,
		groupSpacing = elem,
		groupLineSpacing = line,
		style = style,
		color = color,
		samples = samples,
	}
end

function Merlin.GetAttachedEnchantCount()
	if not Merlin.db then
		return 0
	end
	local buffsCfg = Merlin.db.buffs
	local enchCfg = Merlin.db.enchants
	if not (buffsCfg and buffsCfg.enabled and enchCfg and enchCfg.showWeaponEnchants
		and not enchCfg.detachEnchants and #ENCHANT_SLOTS > 0)
	then
		return 0
	end
	if Merlin.IsDemoActive and (Merlin.IsDemoActive("buffs") or Merlin.IsDemoActive("enchants")) then
		return #SOLO_ENCHANT_DEFS
	end
	return Merlin.GetActiveEnchantCount and Merlin.GetActiveEnchantCount() or 0
end

-- Placeholder groups in native order: attached enchants (active slots only)
-- share the Buffs line before or after the aura group.
local function BuildMoverGroups(cfg, style, borderColor, isBuff, isEnchantGroup)
	if isEnchantGroup then
		return { MoverGroup(cfg, style, math.max(1, #SOLO_ENCHANT_DEFS), ENCHANT_OUTLINE_COLOR, false) }
	end
	local totalCap = math.min(cfg.maxIcons, cfg.perRow * 2)
	local n = isBuff and Merlin.GetAttachedEnchantCount() or 0
	if n <= 0 then
		return { MoverGroup(cfg, style, totalCap, borderColor, true) }
	end
	local auras = MoverGroup(cfg, style, math.max(0, totalCap - n), borderColor, true)
	local ench = MoverGroup(cfg, Merlin.GetEnchantStyleConfig(), n, ENCHANT_OUTLINE_COLOR, false)
	ench.groupSpacing, ench.groupLineSpacing = auras.elementSpacing, auras.lineSpacing
	if Merlin.db.enchants.enchantPlacement == "AFTER" then
		return { auras, ench }
	end
	return { ench, auras }
end

-- Follows the native flow layout rules (AnchorUtil.ApplyFlowLayout, Forever
-- 1.60.1): wrap when a line exceeds maxLine, group spacing between non-empty
-- groups (replacing element spacing at the boundary), offsets from shared anchor.
local function FlowMoverSlots(cfg, maxLine, groups)
	local isVert = (cfg.orientation == "VERTICAL")
	local xDir = (cfg.growthX == "RIGHT" or cfg.growthX == "CENTER") and 1 or -1
	local yDir = (cfg.growthY == "UP") and 1 or -1
	local pDir = isVert and yDir or xDir
	local cDir = isVert and xDir or yDir
	local cursorP, cursorC, lineP, lineC = 0, 0, 0, 0
	local placed = false
	local out, boundsW, boundsH = {}, 0, 0

	local function NextLine(gap)
		cursorP = 0
		cursorC = cursorC + (lineC + gap) * cDir
		lineP, lineC = 0, 0
	end

	for _, g in ipairs(groups) do
		if g.count > 0 then
			local pSize = isVert and g.h or g.w
			local cSize = isVert and g.w or g.h
			for i = 1, g.count do
				local gap = 0
				local lineGap = g.lineSpacing
				if lineP > 0 then
					if i == 1 and placed then
						gap = g.groupSpacing
						lineGap = g.groupLineSpacing
					else
						gap = g.elementSpacing
					end
				end
				local nextP = lineP + gap + pSize
				if lineP > 0 and nextP > maxLine then
					NextLine(lineGap)
					gap = 0
					nextP = pSize
				end
				if gap > 0 then
					cursorP = cursorP + gap * pDir
				end
				local x = isVert and cursorC or cursorP
				local y = isVert and cursorP or cursorC
				out[#out + 1] = { x = x, y = y, group = g, index = i }
				boundsW = math.max(boundsW, math.abs(x) + g.w)
				boundsH = math.max(boundsH, math.abs(y) + g.h)
				cursorP = cursorP + pSize * pDir
				lineP = nextP
				lineC = math.max(lineC, cSize)
				placed = true
			end
		end
	end
	return out, boundsW, boundsH
end

local function LayoutMoverSlots(anchor, cfg, groups, maxLine)
	local mover = anchor.mover
	if not mover then
		return
	end
	local point = GetAnchorPoint(cfg)
	local attachPoint = GetContainerAttachPoint(cfg)
	local placed, boundsW, boundsH = FlowMoverSlots(cfg, maxLine, groups)

	-- Mover covers every placeholder (attached enchants may add a line) while the
	-- anchor keeps its stable size for groups anchored to it.
	mover:ClearAllPoints()
	mover:SetPoint(attachPoint, anchor, attachPoint, 0, 0)
	mover:SetSize(math.max(anchor:GetWidth(), boundsW), math.max(anchor:GetHeight(), boundsH))

	local px = Merlin.GetPixelSize(UIParent)

	for i, info in ipairs(placed) do
		local g = info.group
		local slot = mover.slots[i]
		if not slot then
			slot = CreateSlotOutline(mover)
			mover.slots[i] = slot
		end

		slot:SetSize(g.w, g.h)
		slot:ClearAllPoints()
		slot:SetPoint(point, mover, point, info.x, info.y)

		slot.edges[1]:SetHeight(px)
		slot.edges[2]:SetHeight(px)
		slot.edges[3]:SetWidth(px)
		slot.edges[4]:SetWidth(px)
		local c = g.color
		for _, edge in ipairs(slot.edges) do
			edge:SetVertexColor(c[1], c[2], c[3], c[4])
		end

		slot:Show()
	end
	for i = #placed + 1, #mover.slots do
		mover.slots[i]:Hide()
	end
end

local function CreateMoverOverlay(anchor, labelText, cfgKey, borderColor, slotKey)
	local mover = CreateFrame("Frame", nil, anchor)
	mover:SetAllPoints(anchor)
	mover:SetFrameStrata("DIALOG")
	mover:EnableMouse(true)
	mover:RegisterForDrag("LeftButton")
	mover.slots = {}
	local isDragging = false

	local badge = CreateFrame("Frame", nil, mover)
	badge:SetPoint("BOTTOMLEFT", mover, "TOPLEFT", 0, 4)
	badge:SetHeight(18)
	local badgeBg = badge:CreateTexture(nil, "BACKGROUND")
	badgeBg:SetAllPoints()
	badgeBg:SetColorTexture(0, 0, 0, 0.85)
	local accent = badge:CreateTexture(nil, "ARTWORK")
	accent:SetPoint("TOPLEFT")
	accent:SetPoint("BOTTOMLEFT")
	accent:SetWidth(2)
	accent:SetColorTexture(borderColor[1], borderColor[2], borderColor[3], 1)

	local label = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	label:SetPoint("LEFT", 7, 0)
	label:SetTextColor(0.9, 0.9, 0.9, 1)
	label:SetText(labelText)
	badge:SetWidth(math.ceil(label:GetStringWidth()) + 14)

	mover:SetScript("OnEnter", function()
		badgeBg:SetColorTexture(0.12, 0.12, 0.12, 0.92)
		for _, slot in ipairs(mover.slots) do
			if slot:IsShown() then
				slot.bg:SetColorTexture(0.12, 0.12, 0.12, 0.65)
			end
		end
	end)
	mover:SetScript("OnLeave", function()
		badgeBg:SetColorTexture(0, 0, 0, 0.85)
		for _, slot in ipairs(mover.slots) do
			if slot:IsShown() then
				slot.bg:SetColorTexture(0, 0, 0, 0.55)
			end
		end
	end)

	mover:SetScript("OnHide", function()
		if isDragging then
			isDragging = false
			anchor:StopMovingOrSizing()
			if not Merlin.IsRestricted() then
				local cfg = Merlin.db[cfgKey]
				local pos = (slotKey and cfg.slots) and cfg.slots[slotKey] or cfg
				ApplyAnchorPosition(anchor, cfg, pos)
			else
				Merlin.RequestRefresh()
			end
		end
	end)
	mover:SetScript("OnDragStart", function()
		if Merlin.IsRestricted() then
			return
		end
		isDragging = true
		anchor:StartMoving()
	end)
	mover:SetScript("OnDragStop", function()
		isDragging = false
		anchor:StopMovingOrSizing()
		if Merlin.IsRestricted() then
			Merlin.RequestRefresh()
			return
		end
		local cfg = Merlin.db[cfgKey]
		local pos = (slotKey and cfg.slots) and cfg.slots[slotKey] or cfg
		local relFrame, _, relPoint = ResolveAnchorTarget(cfg)
		local rightPos = anchor:GetRight()
		local topPos = anchor:GetTop()
		local refX = (relPoint == "TOPLEFT") and relFrame:GetLeft() or relFrame:GetRight()
		local refY = (relPoint == "BOTTOMRIGHT") and relFrame:GetBottom() or relFrame:GetTop()
		local aScale = anchor:GetEffectiveScale()
		local rScale = relFrame:GetEffectiveScale()
		if rightPos and topPos and refX and refY and aScale and rScale and aScale > 0 then
			local ratio = rScale / aScale
			pos.x = math.floor((rightPos - refX * ratio) + 0.5)
			pos.y = math.floor((topPos - refY * ratio) + 0.5)
		end
		ApplyAnchorPosition(anchor, cfg, pos)
		if Merlin.RefreshOptions then
			Merlin.RefreshOptions()
		end
	end)

	mover:Hide()
	anchor.mover = mover
	return mover
end

local function CreateAnchor(name, labelText, cfgKey, borderColor, slotKey)
	local anchor = CreateFrame("Frame", name, UIParent)
	anchor:SetMovable(true)
	anchor:SetClampedToScreen(true)
	anchor:SetSize(240, 44)
	CreateMoverOverlay(anchor, labelText, cfgKey, borderColor, slotKey)
	return anchor
end

local function ApplyContainerConfig(anchor, container, groupKey, cfg, borderColor, isBuff)
	if not (anchor and container) then
		return
	end
	local style = (not groupKey) and Merlin.GetEnchantStyleConfig() or cfg
	local iconW, iconH = SizeAnchor(anchor, cfg, nil, style)
	if not Merlin.db.locked and not Merlin.IsRestricted() then
		local groups = BuildMoverGroups(cfg, style, borderColor, isBuff, not groupKey)
		LayoutMoverSlots(anchor, cfg, groups, ComputeMaxLineSize(cfg, style))
	end
	ApplyAnchorPosition(anchor, cfg)

	local detachedGrouped = (not groupKey) and (cfg.showWeaponEnchants and cfg.detachEnchants and cfg.grouped)
	local active = groupKey and cfg.enabled or detachedGrouped
	if not active and container._merlinEnabled == false then
		return
	end

	local point = GetAnchorPoint(cfg)
	local attachPoint = GetContainerAttachPoint(cfg)
	container:ClearAllPoints()
	container:SetPoint(attachPoint, anchor, attachPoint, 0, 0)

	local isVert = (cfg.orientation == "VERTICAL")
	if AnchorUtil and AnchorUtil.FlowLayoutAxis then
		local axis = isVert
			and AnchorUtil.FlowLayoutAxis.Vertical
			or AnchorUtil.FlowLayoutAxis.Horizontal
		container:SetFlowLayoutAxis(axis)
	end
	container:SetFlowLayoutAnchorPoint(point)
	local hx, vy = GetFlowDirections(cfg)
	container:SetFlowLayoutGrowthDirection(hx, vy)
	container:SetFlowLayoutMaximumLineSize(ComputeMaxLineSize(cfg, style))

	local elemSpacing = isVert and style.spacingY or style.spacingX
	local lineSpacing = isVert and style.spacingX or style.spacingY
	scratchLayoutOpts.elementSpacing = elemSpacing
	scratchLayoutOpts.lineSpacing = lineSpacing
	-- ApplyFlowLayout adds groupSpacing on top of the previous group's trailing
	-- elementSpacing, so 0 preserves a single elementSpacing gap between groups.
	scratchLayoutOpts.groupSpacing = 0
	scratchLayoutOpts.groupLineSpacing = lineSpacing
	scratchLayoutOpts.elementWidth = iconW
	scratchLayoutOpts.elementHeight = iconH

	if groupKey then
		local effectiveMax = cfg.maxIcons
		if isBuff then
			local attachedCount = Merlin.GetAttachedEnchantCount()
			if attachedCount > 0 then
				effectiveMax = math.max(1, cfg.maxIcons - attachedCount)
			end
		end
		container:SetAuraGroupEnabled(groupKey, cfg.enabled)
		container:SetAuraGroupMaxFrameCount(groupKey, effectiveMax)
		container:SetAuraGroupSortMethod(
			groupKey,
			SORT_METHOD_MAP[cfg.sortMethod] or SORT_METHOD_MAP.DEFAULT,
			SORT_DIR_MAP[cfg.sortDirection] or SORT_DIR_MAP.NORMAL
		)
		container:SetAuraGroupLayout(groupKey, scratchLayoutOpts)
	end

	if isBuff and #ENCHANT_SLOTS > 0 then
		local enchCfg = Merlin.db.enchants
		local enchStyle = Merlin.GetEnchantStyleConfig()
		local enchW, enchH = Merlin.GetIconDimensions(enchStyle)
		local attached = cfg.enabled and enchCfg.showWeaponEnchants and not enchCfg.detachEnchants
		scratchEnchantLayoutOpts.placement = (enchCfg.enchantPlacement == "AFTER")
			and CustomAuraContainerItemEnchantmentPlacement.AfterAuraGroups
			or CustomAuraContainerItemEnchantmentPlacement.BeforeAuraGroups
		scratchEnchantLayoutOpts.elementSpacing = isVert and enchStyle.spacingY or enchStyle.spacingX
		scratchEnchantLayoutOpts.lineSpacing = isVert and enchStyle.spacingX or enchStyle.spacingY
		scratchEnchantLayoutOpts.groupSpacing = 0
		scratchEnchantLayoutOpts.groupLineSpacing = isVert and cfg.spacingX or cfg.spacingY
		scratchEnchantLayoutOpts.elementWidth = enchW
		scratchEnchantLayoutOpts.elementHeight = enchH
		container:SetItemEnchantmentLayout(scratchEnchantLayoutOpts)
		for _, slot in ipairs(ENCHANT_SLOTS) do
			container:SetItemEnchantmentEnabled(slot, attached)
		end
	elseif not groupKey and #ENCHANT_SLOTS > 0 then
		scratchEnchantLayoutOpts.placement = CustomAuraContainerItemEnchantmentPlacement.BeforeAuraGroups
		scratchEnchantLayoutOpts.elementSpacing = elemSpacing
		scratchEnchantLayoutOpts.lineSpacing = lineSpacing
		scratchEnchantLayoutOpts.groupSpacing = 0
		scratchEnchantLayoutOpts.groupLineSpacing = lineSpacing
		scratchEnchantLayoutOpts.elementWidth = iconW
		scratchEnchantLayoutOpts.elementHeight = iconH
		container:SetItemEnchantmentLayout(scratchEnchantLayoutOpts)
		for _, slot in ipairs(ENCHANT_SLOTS) do
			container:SetItemEnchantmentEnabled(slot, detachedGrouped)
		end
		container._merlinEnabled = detachedGrouped
		container:SetEnabled(detachedGrouped)
		container:UpdateAllAuras()
		return
	end

	container._merlinEnabled = cfg.enabled
	container:SetEnabled(cfg.enabled)
	container:UpdateAllAuras()
end

local function ApplySoloEnchants(cfg)
	local style = Merlin.GetEnchantStyleConfig()
	local active = cfg.showWeaponEnchants and cfg.detachEnchants and not cfg.grouped
	local unlocked = not Merlin.db.locked and not Merlin.IsRestricted()
	local point = GetAnchorPoint(cfg)
	local hx, vy = GetFlowDirections(cfg)

	for _, item in ipairs(soloEnchantItems) do
		local pos = cfg.slots[item.key]
		local iconW, iconH = SizeAnchor(item.anchor, cfg, 1, style)
		if unlocked then
			local group = MoverGroup(cfg, style, 1, ENCHANT_OUTLINE_COLOR, false)
			LayoutMoverSlots(item.anchor, cfg, { group }, iconW + 1)
		end
		ApplyAnchorPosition(item.anchor, cfg, pos)

		local c = item.container
		if active or c._merlinEnabled ~= false then
			c:ClearAllPoints()
			c:SetPoint(point, item.anchor, point, 0, 0)
			if AnchorUtil and AnchorUtil.FlowLayoutAxis then
				c:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Horizontal)
			end
			c:SetFlowLayoutAnchorPoint(point)
			c:SetFlowLayoutGrowthDirection(hx, vy)
			c:SetFlowLayoutMaximumLineSize(iconW + 1)
			scratchEnchantLayoutOpts.placement = CustomAuraContainerItemEnchantmentPlacement.BeforeAuraGroups
			scratchEnchantLayoutOpts.elementSpacing = 0
			scratchEnchantLayoutOpts.lineSpacing = 0
			scratchEnchantLayoutOpts.groupSpacing = nil
			scratchEnchantLayoutOpts.groupLineSpacing = nil
			scratchEnchantLayoutOpts.elementWidth = iconW
			scratchEnchantLayoutOpts.elementHeight = iconH
			c:SetItemEnchantmentLayout(scratchEnchantLayoutOpts)
			c:SetItemEnchantmentEnabled(item.slot, active)
			c._merlinEnabled = active
			c:SetEnabled(active)
			c:UpdateAllAuras()
		end
	end
end

function Merlin.GetCurrentCombatAlpha()
	return currentCombatAlpha
end

function Merlin.UpdateCombatAlpha(inCombat)
	if not Merlin.db then
		return
	end
	local combat = (inCombat ~= nil) and inCombat or (UnitAffectingCombat and UnitAffectingCombat("player"))
	local alpha = combat and 1.0 or Merlin.db.oocAlpha
	currentCombatAlpha = alpha
	local isDemo = Merlin.IsDemoActive
	local enchCfg = Merlin.db.enchants
	local attached = enchCfg and enchCfg.showWeaponEnchants and not enchCfg.detachEnchants
	local buffsDemo = isDemo and (isDemo("buffs") or (attached and isDemo("enchants")))
	local debuffsDemo = isDemo and isDemo("debuffs")
	local externalsDemo = isDemo and isDemo("externals")
	local enchantsDemo = isDemo and isDemo("enchants")

	if buffsContainer then
		buffsContainer:SetAlpha(buffsDemo and 0 or alpha)
	end
	if debuffsContainer then
		debuffsContainer:SetAlpha(debuffsDemo and 0 or alpha)
	end
	if externalsContainer then
		externalsContainer:SetAlpha(externalsDemo and 0 or alpha)
	end
	if enchantsContainer then
		enchantsContainer:SetAlpha(enchantsDemo and 0 or alpha)
	end
	for _, item in ipairs(soloEnchantItems) do
		if item.container then
			item.container:SetAlpha(enchantsDemo and 0 or alpha)
		end
	end
	if Merlin.SetEnchantOverlayAlpha then
		local overlayDemo = enchantsDemo or (attached and buffsDemo)
		Merlin.SetEnchantOverlayAlpha(overlayDemo and 0 or alpha)
	end
	if isDemo and isDemo() and Merlin.SetDemoAlpha then
		Merlin.SetDemoAlpha(alpha)
	end
end

function Merlin.UpdateMovers()
	local unlocked = Merlin.db and not Merlin.db.locked and not Merlin.IsRestricted()
	if buffsAnchor and buffsAnchor.mover then
		buffsAnchor.mover:SetShown(unlocked and Merlin.db.buffs.enabled)
	end
	if debuffsAnchor and debuffsAnchor.mover then
		debuffsAnchor.mover:SetShown(unlocked and Merlin.db.debuffs.enabled)
	end
	if externalsAnchor and externalsAnchor.mover then
		externalsAnchor.mover:SetShown(unlocked and Merlin.db.externals.enabled)
	end
	local detached = unlocked and Merlin.db.enchants.showWeaponEnchants and Merlin.db.enchants.detachEnchants
	if enchantsAnchor and enchantsAnchor.mover then
		enchantsAnchor.mover:SetShown(detached and Merlin.db.enchants.grouped)
	end
	for _, item in ipairs(soloEnchantItems) do
		if item.anchor and item.anchor.mover then
			item.anchor.mover:SetShown(detached and not Merlin.db.enchants.grouped)
		end
	end
end

function Merlin.CenterGroupHorizontally(cfgKey)
	if Merlin.IsRestricted() or not Merlin.db then
		return
	end
	local cfg = Merlin.db[cfgKey]
	if not cfg then
		return
	end
	local anchor = (cfgKey == "buffs" and buffsAnchor)
		or (cfgKey == "debuffs" and debuffsAnchor)
		or (cfgKey == "externals" and externalsAnchor)
		or (cfgKey == "enchants" and enchantsAnchor)
	local screenW = UIParent and UIParent:GetWidth()
	if not (anchor and screenW and screenW > 0) then
		return
	end
	local style = (cfgKey == "enchants") and Merlin.GetEnchantStyleConfig() or cfg
	SizeAnchor(anchor, cfg, nil, style)
	local anchorW = anchor:GetWidth() or 0
	cfg.anchorTo = "SCREEN"
	cfg.x = math.floor(-(screenW - anchorW) / 2 + 0.5)
	Merlin.RequestRefresh()
end

function Merlin.RefreshContainers()
	if Merlin.IsRestricted() then
		return
	end
	-- Always update Buffs first so anchors targeting BUFFS read its current size & position.
	ApplyContainerConfig(buffsAnchor, buffsContainer, "Buffs", Merlin.db.buffs, BUFF_OUTLINE_COLOR, true)
	ApplyContainerConfig(debuffsAnchor, debuffsContainer, "Debuffs", Merlin.db.debuffs, DEBUFF_OUTLINE_COLOR, false)
	ApplyContainerConfig(externalsAnchor, externalsContainer, "Externals", Merlin.db.externals, EXTERNAL_OUTLINE_COLOR, false)
	ApplyContainerConfig(enchantsAnchor, enchantsContainer, nil, Merlin.db.enchants, ENCHANT_OUTLINE_COLOR, false)
	ApplySoloEnchants(Merlin.db.enchants)
	Merlin.UpdateCombatAlpha()
	Merlin.UpdateMovers()
	if Merlin.RefreshDemo then
		Merlin.RefreshDemo()
	end
end

function Merlin.InitContainers()
	local db = Merlin.db

	-- Buffs (+ weapon enchantments)
	buffsAnchor = CreateAnchor("MerlinBuffsAnchor", "Buffs (Drag)", "buffs", BUFF_OUTLINE_COLOR)
	buffsContainer = CreateFrame("AuraContainer", "MerlinBuffsContainer", UIParent, "CustomAuraContainerTemplate")
	buffsContainer:SetUnit("player")

	buffsContainer:AddAuraGroup("Buffs", "HELPFUL", {
		maxFrameCount = db.buffs.maxIcons,
		sortMethod = SORT_METHOD_MAP[db.buffs.sortMethod] or SORT_METHOD_MAP.DEFAULT,
		sortDirection = SORT_DIR_MAP[db.buffs.sortDirection] or SORT_DIR_MAP.NORMAL,
		layout = {
			elementSpacing = db.buffs.spacingX,
			lineSpacing = db.buffs.spacingY,
			elementWidth = db.buffs.size,
			elementHeight = db.buffs.size,
		},
		initializeFrame = function(button)
			Merlin.InitializeAuraButton("buff", button)
		end,
	})

	for _, def in ipairs(SOLO_ENCHANT_DEFS) do
		buffsContainer:AddItemEnchantment(def.slot, {
			hidePermanent = false,
			initializeFrame = function(button)
				Merlin.InitializeAuraButton("enchant", button, def.key, "attached")
			end,
		})
	end

	-- Debuffs
	debuffsAnchor = CreateAnchor("MerlinDebuffsAnchor", "Debuffs (Drag)", "debuffs", DEBUFF_OUTLINE_COLOR)
	debuffsContainer = CreateFrame("AuraContainer", "MerlinDebuffsContainer", UIParent, "CustomAuraContainerTemplate")
	debuffsContainer:SetUnit("player")

	debuffsContainer:AddAuraGroup("Debuffs", "HARMFUL", {
		maxFrameCount = db.debuffs.maxIcons,
		sortMethod = SORT_METHOD_MAP[db.debuffs.sortMethod] or SORT_METHOD_MAP.DEFAULT,
		sortDirection = SORT_DIR_MAP[db.debuffs.sortDirection] or SORT_DIR_MAP.NORMAL,
		layout = {
			elementSpacing = db.debuffs.spacingX,
			lineSpacing = db.debuffs.spacingY,
			elementWidth = db.debuffs.size,
			elementHeight = db.debuffs.size,
		},
		initializeFrame = function(button)
			Merlin.InitializeAuraButton("debuff", button)
		end,
	})

	-- External Defensives
	local externalFilter = "HELPFUL|EXTERNAL_DEFENSIVE"
	if AuraUtil and AuraUtil.CreateFilterString and AuraUtil.AuraFilters
		and AuraUtil.AuraFilters.Helpful and AuraUtil.AuraFilters.ExternalDefensive
	then
		externalFilter = AuraUtil.CreateFilterString(
			AuraUtil.AuraFilters.Helpful,
			AuraUtil.AuraFilters.ExternalDefensive
		)
	end

	externalsAnchor = CreateAnchor("MerlinExternalsAnchor", "Externals (Drag)", "externals", EXTERNAL_OUTLINE_COLOR)
	externalsContainer = CreateFrame("AuraContainer", "MerlinExternalsContainer", UIParent, "CustomAuraContainerTemplate")
	externalsContainer:SetUnit("player")

	externalsContainer:AddAuraGroup("Externals", externalFilter, {
		maxFrameCount = db.externals.maxIcons,
		sortMethod = SORT_METHOD_MAP[db.externals.sortMethod] or SORT_METHOD_MAP.DEFAULT,
		sortDirection = SORT_DIR_MAP[db.externals.sortDirection] or SORT_DIR_MAP.NORMAL,
		layout = {
			elementSpacing = db.externals.spacingX,
			lineSpacing = db.externals.spacingY,
			elementWidth = db.externals.size,
			elementHeight = db.externals.size,
		},
		initializeFrame = function(button)
			Merlin.InitializeAuraButton("external", button)
		end,
	})

	-- Detached Weapon Enchants (grouped container + 3 independent single-slot containers)
	enchantsAnchor = CreateAnchor("MerlinEnchantsAnchor", "Enchants (Drag)", "enchants", ENCHANT_OUTLINE_COLOR)
	enchantsContainer = CreateFrame("AuraContainer", "MerlinEnchantsContainer", UIParent, "CustomAuraContainerTemplate")
	enchantsContainer:SetUnit("player")

	for _, def in ipairs(SOLO_ENCHANT_DEFS) do
		enchantsContainer:AddItemEnchantment(def.slot, {
			hidePermanent = false,
			initializeFrame = function(button)
				Merlin.InitializeAuraButton("enchant_detached", button, def.key, "grouped")
			end,
		})
	end

	for _, def in ipairs(SOLO_ENCHANT_DEFS) do
		local soloAnchor = CreateAnchor(
			"MerlinEnchant" .. def.name .. "Anchor",
			def.label,
			"enchants",
			ENCHANT_OUTLINE_COLOR,
			def.key
		)
		local soloContainer = CreateFrame(
			"AuraContainer",
			"MerlinEnchant" .. def.name .. "Container",
			UIParent,
			"CustomAuraContainerTemplate"
		)
		soloContainer:SetUnit("player")
		soloContainer:AddItemEnchantment(def.slot, {
			hidePermanent = false,
			initializeFrame = function(button)
				Merlin.InitializeAuraButton("enchant_detached", button, def.key, "solo")
			end,
		})
		soloEnchantItems[#soloEnchantItems + 1] = {
			key = def.key,
			slot = def.slot,
			anchor = soloAnchor,
			container = soloContainer,
		}
	end

	Merlin.buffsContainer = buffsContainer
	Merlin.debuffsContainer = debuffsContainer
	Merlin.externalsContainer = externalsContainer
	Merlin.enchantsContainer = enchantsContainer
	Merlin.buffsAnchor = buffsAnchor
	Merlin.debuffsAnchor = debuffsAnchor
	Merlin.externalsAnchor = externalsAnchor
	Merlin.enchantsAnchor = enchantsAnchor
	Merlin.soloEnchantItems = soloEnchantItems
	Merlin.GetAnchorPoint = GetAnchorPoint
	Merlin.GetContainerAttachPoint = GetContainerAttachPoint
	Merlin.ComputeMaxLineSize = ComputeMaxLineSize
	Merlin.FlowMoverSlots = FlowMoverSlots

	Merlin.RegisterRefresh(Merlin.RefreshContainers)
end
