local _, Merlin = ...

local WHITE = "Interface\\Buttons\\WHITE8X8"

local demoGroups = {
	buffs = false,
	debuffs = false,
	externals = false,
	enchants = false,
}
local DEMO_GROUP_KEYS = { "buffs", "debuffs", "externals", "enchants" }
local demoContainers = {}
local activeButtons = {}
local tickerFrame
local tickerElapsed = 0

local function HasAnyDemoActive()
	return demoGroups.buffs or demoGroups.debuffs or demoGroups.externals or demoGroups.enchants
end

-- Fake aura definitions for every group and weapon enchant slot.
-- `dur` = total duration (seconds), `rem` = initial remaining time (nil = permanent).
local DEMO_BUFFS = {
	{ name = "Flask of Supreme Power", icon = "INV_Potion_97", dur = 7200, rem = 6720 },
	{ name = "Power Word: Fortitude", icon = "Spell_Holy_WordFortitude", dur = 3600, rem = 3180 },
	{ name = "Arcane Intellect", icon = "Spell_Holy_MagicalSentry", dur = 3600, rem = 2890 },
	{ name = "Mark of the Wild", icon = "Spell_Nature_Regeneration", dur = 1800, rem = 1640 },
	{ name = "Well Fed", icon = "Spell_Misc_Food", dur = 1800, rem = 1420 },
	{ name = "Blessing of Wisdom", icon = "Spell_Holy_SealOfWisdom", dur = 900, rem = 740 },
	{ name = "Arcane Brilliance", icon = "Spell_Arcane_Arcane01", dur = 600, rem = 255, stacks = 3 },
	{ name = "Battle Shout", icon = "Ability_Warrior_BattleShout", dur = 120, rem = 95 },
	{ name = "Renew", icon = "Spell_Holy_Renew", dur = 30, rem = 24 },
	{ name = "Power Infusion", icon = "Spell_Holy_PowerInfusion", dur = 20, rem = 14, stacks = 5 },
	{ name = "Power Word: Shield", icon = "Spell_Holy_PowerWordShield", dur = 15, rem = 4.5 },
	{ name = "Nature's Swiftness", icon = "Spell_Nature_Swiftness" },
	{ name = "Mage Armor", icon = "Spell_Magic_MageArmor", dur = 1800, rem = 1120 },
	{ name = "Abolish Magic", icon = "Spell_Nature_AbolishMagic", dur = 45, rem = 19, stacks = 2 },
}

local DEMO_DEBUFFS = {
	{ name = "Gouge", icon = "Ability_Gouge", dur = 30, rem = 18, stacks = 2, dispel = "None" },
	{ name = "Shadow Word: Pain", icon = "Spell_Shadow_ShadowWordPain", dur = 24, rem = 4.5, dispel = "Magic" },
	{ name = "Curse of Agony", icon = "Spell_Shadow_CurseOfSargeras", dur = 120, rem = 105, dispel = "Curse" },
	{ name = "Deadly Poison", icon = "Ability_Creature_Poison_02", dur = 30, rem = 12, stacks = 5, dispel = "Poison" },
	{ name = "Plague", icon = "Spell_Nature_NullifyDisease", dur = 180, rem = 128, dispel = "Disease" },
	{ name = "Deep Wounds", icon = "Ability_Warrior_Riposte", dur = 20, rem = 8.5, stacks = 3, dispel = "Bleed" },
	{ name = "Frostbolt", icon = "Spell_Arcane_Arcane01", dur = 15, rem = 7, dispel = "Magic" },
	{ name = "Mortal Strike", icon = "Ability_Gouge", dur = 10, rem = 3.5, dispel = "None" },
}

local DEMO_EXTERNALS = {
	{ name = "Blessing of Protection", icon = "Spell_Holy_SealOfProtection", dur = 12, rem = 8.5 },
	{ name = "Stoneclaw Ward", icon = "Spell_Nature_StoneClawTotem", dur = 12, rem = 3.8 },
	{ name = "Divine Intervention", icon = "Spell_Holy_DivineIntervention", dur = 20, rem = 14, stacks = 2 },
	{ name = "Power Infusion", icon = "Spell_Holy_PowerInfusion", dur = 15, rem = 11 },
}

local DEMO_ENCHANTS = {
	{
		slotKey = "mh",
		name = "Main Hand: Instant Poison",
		icon = "Ability_Poisons",
		weaponIcon = "INV_Sword_04",
		dur = 1800,
		rem = 1680,
		stacks = 45,
	},
	{
		slotKey = "oh",
		name = "Off Hand: Deadly Poison",
		icon = "Ability_Rogue_DualWeild",
		weaponIcon = "INV_Weapon_ShortBlade_05",
		dur = 1800,
		rem = 720,
		stacks = 20,
	},
	{
		slotKey = "ranged",
		name = "Ranged: Scope Oil",
		icon = "INV_Ammo_Arrow_02",
		weaponIcon = "INV_Weapon_Bow_07",
		dur = 30,
		rem = 4.5,
	},
}

local DISPEL_COLOR_KEY = {
	None = "dispelNone",
	Magic = "dispelMagic",
	Curse = "dispelCurse",
	Disease = "dispelDisease",
	Poison = "dispelPoison",
	Bleed = "dispelBleed",
}

local function RoundValue(val, mode)
	if mode == "NEAREST" then
		return math.floor(val + 0.5)
	end
	return math.ceil(val)
end

local function FormatDemoDuration(rem, formatKey, showDecimals, roundingMode)
	if not rem or rem <= 0 then
		return ""
	end
	local isNearest = (roundingMode == "NEAREST")
	local isCeil90 = (roundingMode == "CEIL90")
	local secSuffix = (formatKey == "COMPACT") and "s" or ""

	if formatKey == "BLIZZARD" then
		if rem >= SECONDS_PER_DAY then
			return ("%d d"):format(math.ceil(rem / SECONDS_PER_DAY))
		elseif rem >= SECONDS_PER_HOUR then
			return ("%d h"):format(math.ceil(rem / SECONDS_PER_HOUR))
		elseif rem >= SECONDS_PER_MIN then
			return ("%d m"):format(math.ceil(rem / SECONDS_PER_MIN))
		end
		return ("%d s"):format(math.max(1, math.ceil(rem)))
	end

	if showDecimals and rem < 10 then
		local tenths = math.max(0.1, math.ceil(rem * 10) / 10)
		return ("%.1f%s"):format(tenths, secSuffix)
	end

	local mSecAt = isNearest and 59.5 or SECONDS_PER_MIN
	local min5At = isNearest and (5 * SECONDS_PER_MIN - 0.5) or (5 * SECONDS_PER_MIN)
	local hourAt = isNearest and (SECONDS_PER_HOUR - 30) or SECONDS_PER_HOUR
	local dayAt = isNearest and (SECONDS_PER_DAY - 1800) or SECONDS_PER_DAY

	if formatKey == "COMPACT" then
		local minAt = isCeil90 and 90 or mSecAt
		local cHourAt = isCeil90 and (90 * SECONDS_PER_MIN) or hourAt
		local cDayAt = isCeil90 and (36 * SECONDS_PER_HOUR) or dayAt
		if rem >= cDayAt then
			return ("%dd"):format(RoundValue(rem / SECONDS_PER_DAY, roundingMode))
		elseif rem >= cHourAt then
			return ("%dh"):format(RoundValue(rem / SECONDS_PER_HOUR, roundingMode))
		elseif rem >= minAt then
			return ("%dm"):format(RoundValue(rem / SECONDS_PER_MIN, roundingMode))
		end
		return ("%d%s"):format(math.max(1, RoundValue(rem, roundingMode)), secSuffix)
	elseif formatKey == "CLOCK" then
		local clockHourAt = isNearest and (SECONDS_PER_HOUR - 0.5) or SECONDS_PER_HOUR
		local clockDayAt = isNearest and (SECONDS_PER_DAY - 30) or SECONDS_PER_DAY
		if rem >= clockDayAt then
			return ("%dd"):format(RoundValue(rem / SECONDS_PER_DAY, roundingMode))
		elseif rem >= clockHourAt then
			local totalMin = RoundValue(rem / SECONDS_PER_MIN, roundingMode)
			return ("%d:%02d"):format(math.floor(totalMin / 60), totalMin % 60)
		elseif rem >= mSecAt then
			local totalSec = RoundValue(rem, roundingMode)
			return ("%d:%02d"):format(math.floor(totalSec / 60), totalSec % 60)
		end
		return ("%d"):format(math.max(1, RoundValue(rem, roundingMode)))
	end

	-- SMART, DETAILED, DECIMAL
	if rem < mSecAt then
		return ("%d"):format(math.max(1, RoundValue(rem, roundingMode)))
	elseif rem < min5At then
		local totalSec = RoundValue(rem, roundingMode)
		return ("%d:%02d"):format(math.floor(totalSec / 60), totalSec % 60)
	end

	if formatKey == "DETAILED" then
		local detDayAt = isNearest and (SECONDS_PER_DAY - 30) or SECONDS_PER_DAY
		local twoDayAt = isNearest and (2 * SECONDS_PER_DAY - 1800) or (2 * SECONDS_PER_DAY)
		if rem >= twoDayAt then
			return ("%dd"):format(RoundValue(rem / SECONDS_PER_DAY, roundingMode))
		elseif rem >= detDayAt then
			local totalHours = RoundValue(rem / SECONDS_PER_HOUR, roundingMode)
			return ("%dd %dh"):format(math.floor(totalHours / 24), totalHours % 24)
		elseif rem >= hourAt then
			local totalMin = RoundValue(rem / SECONDS_PER_MIN, roundingMode)
			return ("%dh %dm"):format(math.floor(totalMin / 60), totalMin % 60)
		end
		return ("%dm"):format(RoundValue(rem / SECONDS_PER_MIN, roundingMode))
	elseif formatKey == "DECIMAL" then
		if rem >= dayAt then
			return ("%dd"):format(RoundValue(rem / SECONDS_PER_DAY, roundingMode))
		elseif rem >= hourAt then
			local tenths = RoundValue((rem / SECONDS_PER_HOUR) * 10, roundingMode) / 10
			return ("%.1fh"):format(tenths)
		end
		return ("%dm"):format(RoundValue(rem / SECONDS_PER_MIN, roundingMode))
	end

	local sHourAt = isCeil90 and (90 * SECONDS_PER_MIN) or hourAt
	local sDayAt = isCeil90 and (36 * SECONDS_PER_HOUR) or dayAt
	if rem >= sDayAt then
		return ("%dd"):format(RoundValue(rem / SECONDS_PER_DAY, roundingMode))
	elseif rem >= sHourAt then
		return ("%dh"):format(RoundValue(rem / SECONDS_PER_HOUR, roundingMode))
	end
	return ("%dm"):format(RoundValue(rem / SECONDS_PER_MIN, roundingMode))
end

local function GetSortedItems(source, cfg, maxCount)
	local list = {}
	local cap = maxCount or cfg.maxIcons or #source
	local limit = math.min(#source, math.max(0, cap))
	for i = 1, limit do
		list[i] = source[i]
	end
	local method = cfg.sortMethod or "DEFAULT"
	local reverse = (cfg.sortDirection == "REVERSE")
	if method == "EXPIRATION" then
		table.sort(list, function(a, b)
			local ar = a.rem or math.huge
			local br = b.rem or math.huge
			if ar == br then
				return a.name < b.name
			end
			return reverse and (ar > br) or (ar < br)
		end)
	elseif method == "NAME" then
		table.sort(list, function(a, b)
			return reverse and (a.name > b.name) or (a.name < b.name)
		end)
	elseif reverse then
		for i = 1, math.floor(#list / 2) do
			local j = #list - i + 1
			list[i], list[j] = list[j], list[i]
		end
	end
	return list
end

local function CreateDemoButton(parent, kind, width, height)
	local btn = CreateFrame("Frame", nil, parent)
	btn:SetSize(width, height)
	btn:EnableMouse(true)

	local host = CreateFrame("Frame", nil, btn)
	host:SetSize(width, height)
	host:SetPoint("CENTER", btn, "CENTER")
	btn.host = host

	local cd = CreateFrame("Cooldown", nil, host, "CooldownFrameTemplate")
	cd:SetAllPoints(host)
	cd:SetDrawEdge(false)
	cd:SetHideCountdownNumbers(true)
	btn.cooldown = cd

	local icon = host:CreateTexture(nil, "BORDER")
	icon:SetAllPoints(host)
	btn.icon = icon

	local skin = Merlin.RegisterDemoMasqueButton
		and Merlin.RegisterDemoMasqueButton(kind, btn, host, icon, cd, width, height)
	btn.skin = skin

	local borderLevel = cd:GetFrameLevel() + 1
	if not skin then
		btn.borderFrame = Merlin.CreateIconBorder(host, borderLevel, 1, 1, 1, 1)
	end

	local textHost = CreateFrame("Frame", nil, btn)
	textHost:SetAllPoints(btn)
	textHost:SetFrameLevel(borderLevel + 1)

	btn.duration = textHost:CreateFontString(nil, "OVERLAY")
	btn.duration:SetWordWrap(false)

	btn.count = textHost:CreateFontString(nil, "OVERLAY")
	btn.count:SetWordWrap(false)
	btn.count:SetTextColor(1, 0.92, 0.3, 1)

	local badgeHost = CreateFrame("Frame", nil, btn)
	badgeHost:SetAllPoints(btn)
	badgeHost:SetFrameLevel(borderLevel + 2)
	local badge = badgeHost:CreateTexture(nil, "OVERLAY", nil, 2)
	badge:Hide()
	btn.dispelBadge = badge

	btn:SetScript("OnEnter", function(self)
		if not self.demoItem or not GameTooltip then
			return
		end
		if Merlin.db and Merlin.db.hideTooltipInCombat and UnitAffectingCombat and UnitAffectingCombat("player") then
			return
		end
		local anchor = (Merlin.db and Merlin.db.tooltipAnchor) or "ANCHOR_BOTTOMLEFT"
		GameTooltip:SetOwner(self, anchor, 0, -2)
		GameTooltip:SetText(self.demoItem.name, 1, 1, 1)
		local kindLabel = self.demoKindLabel or "Demo Aura"
		if self.demoItem.dispel and self.demoItem.dispel ~= "None" then
			kindLabel = kindLabel .. " (" .. self.demoItem.dispel .. ")"
		end
		GameTooltip:AddLine(kindLabel, 0.65, 0.65, 0.65)
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", function(self)
		if GameTooltip and GameTooltip:IsOwned(self) then
			GameTooltip:Hide()
		end
	end)

	return btn
end

local function EnsureDemoContainer(key, anchor)
	local c = demoContainers[key]
	if not c then
		c = CreateFrame("Frame", nil, UIParent)
		c:SetFrameStrata("LOW")
		c.buttonsByKind = {}
		demoContainers[key] = c
	end
	c.anchor = anchor
	return c
end

local function GetBorderColorForItem(kind, item)
	local colors = Merlin.db.colors
	if kind == "debuff" then
		local key = DISPEL_COLOR_KEY[item.dispel or "None"] or "dispelNone"
		return colors[key] or colors.dispelNone
	elseif kind == "external" then
		return colors.externalBorder
	elseif kind == "enchant" then
		return colors.enchantBorder
	end
	return colors.buffBorder
end

local function UpdateButtonTimer(btn, now)
	local item = btn.demoItem
	local style = btn.demoStyle
	if not (item and style and item.dur and item.expire) then
		btn.duration:Hide()
		return
	end
	local rem = item.expire - now
	if rem <= 0 then
		item.expire = now + item.dur
		rem = item.dur
		if style.showCooldownSwipe then
			btn.cooldown:SetCooldown(now, item.dur)
		end
	end
	if not style.showDuration then
		btn.duration:Hide()
		return
	end
	local db = Merlin.db
	local txt = FormatDemoDuration(rem, style.durationFormat, style.showDecimals, db.durationRounding)
	btn.duration:SetText(txt)
	if style.colorDurationByTime then
		local warnAt = math.max(db.urgentThreshold + 1, db.warnThreshold)
		if rem <= db.urgentThreshold then
			local u = db.colors.timerUrgent
			btn.duration:SetTextColor(u[1], u[2], u[3], 1)
		elseif rem <= warnAt then
			local w = db.colors.timerWarn
			btn.duration:SetTextColor(w[1], w[2], w[3], 1)
		else
			btn.duration:SetTextColor(1, 1, 1, 1)
		end
	else
		btn.duration:SetTextColor(1, 1, 1, 1)
	end
	btn.duration:Show()
end

local function ApplyDemoButton(btn, item, kind, style, px, now)
	local w, h = Merlin.GetIconDimensions(style)
	btn:SetSize(w, h)
	if btn.host then
		btn.host:SetSize(w, h)
	end
	btn.demoItem = item
	btn.demoStyle = style
	btn.demoKindLabel = (kind == "debuff" and "Demo Debuff")
		or (kind == "external" and "Demo External Defensive")
		or (kind == "enchant" and "Demo Weapon Enchant")
		or "Demo Buff"

	local art = item.icon
	if kind == "enchant" and Merlin.db.enchants and not Merlin.db.enchants.useEnchantIcon and item.weaponIcon then
		art = item.weaponIcon
	end
	btn.icon:SetTexture("Interface\\Icons\\" .. art)

	local bCol = GetBorderColorForItem(kind, item)
	if btn.skin then
		if Merlin.UpdateDemoMasqueButton then
			Merlin.UpdateDemoMasqueButton(btn.skin, w, h, (kind == "debuff") and bCol or nil)
		end
	else
		Merlin.ApplyIconTexCoord(btn.icon)
		if btn.borderFrame then
			Merlin.UpdateIconBorder(btn.borderFrame, bCol, px, w, h)
		end
	end

	if kind == "debuff" and style.showDispelIcon and item.dispel and item.dispel ~= "None" then
		local badge = btn.dispelBadge
		local atlas = Merlin.DISPEL_ATLAS and Merlin.DISPEL_ATLAS[item.dispel]
		if style.dispelIconStyle == "BLIZZARD" and atlas then
			badge:SetRotation(0)
			badge:SetAtlas(atlas)
			badge:SetVertexColor(1, 1, 1, 1)
			Merlin.PositionDispelBadge(badge, btn, style)
		else
			local diamondCfg = {
				dispelIconAnchor = style.dispelIconAnchor,
				dispelIconOffsetX = style.dispelIconOffsetX,
				dispelIconOffsetY = style.dispelIconOffsetY,
				dispelIconSize = math.max(4, math.floor((style.dispelIconSize or 14) * 0.55 + 0.5)),
			}
			badge:SetTexture(WHITE)
			badge:SetTexCoord(0, 1, 0, 1)
			badge:SetRotation(math.rad(45))
			badge:SetVertexColor(bCol[1], bCol[2], bCol[3], 1)
			Merlin.PositionDispelBadge(badge, btn, diamondCfg)
		end
		badge:Show()
	else
		btn.dispelBadge:Hide()
	end

	local font = Merlin.GetFontPath(style.fontName)
	local outline = style.fontOutline
	Merlin.SafeSetFont(btn.duration, font, style.durationFontSize, outline)
	Merlin.PositionDurationText(btn.duration, btn, style)

	if style.showCount and item.stacks then
		Merlin.SafeSetFont(btn.count, font, style.countFontSize, outline)
		Merlin.PositionCountText(btn.count, btn, style)
		btn.count:SetText(tostring(item.stacks))
		btn.count:Show()
	else
		btn.count:Hide()
	end

	if item.dur and item.rem then
		if not item.expire or item.expire <= now or item.expire > now + item.dur then
			item.expire = now + item.rem
		end
		local elapsed = item.dur - (item.expire - now)
		if style.showCooldownSwipe then
			btn.cooldown:SetDrawSwipe(true)
			btn.cooldown:SetReverse(style.reverseCooldownSwipe)
			btn.cooldown:SetCooldown(now - elapsed, item.dur)
			btn.cooldown:Show()
		else
			btn.cooldown:Clear()
			btn.cooldown:Hide()
		end
	else
		item.expire = nil
		btn.cooldown:Clear()
		btn.cooldown:Hide()
	end

	UpdateButtonTimer(btn, now)
	btn:Show()
	activeButtons[#activeButtons + 1] = btn
end

local function MakeFlowGroup(cfg, style, items, kind)
	local isVert = (cfg.orientation == "VERTICAL")
	local w, h = Merlin.GetIconDimensions(style)
	local elem = isVert and style.spacingY or style.spacingX
	local line = isVert and style.spacingX or style.spacingY
	return {
		count = #items,
		w = w,
		h = h,
		elementSpacing = elem,
		lineSpacing = line,
		groupSpacing = elem,
		groupLineSpacing = line,
		style = style,
		items = items,
		kind = kind,
	}
end

local function LayoutDemoContainer(key, anchor, cfg, groups, maxLine, alpha, px, now)
	if not anchor then
		return
	end
	local c = EnsureDemoContainer(key, anchor)
	local point = Merlin.GetAnchorPoint(cfg)
	local attachPoint = Merlin.GetContainerAttachPoint and Merlin.GetContainerAttachPoint(cfg) or point
	local placed, boundsW, boundsH = Merlin.FlowMoverSlots(cfg, maxLine, groups)

	c:ClearAllPoints()
	c:SetPoint(attachPoint, anchor, attachPoint, 0, 0)
	c:SetSize(math.max(1, boundsW), math.max(1, boundsH))
	c:SetAlpha(alpha)

	local usedByKind = {}
	for _, info in ipairs(placed) do
		local g = info.group
		local pool = c.buttonsByKind[g.kind]
		if not pool then
			pool = {}
			c.buttonsByKind[g.kind] = pool
		end
		local idx = (usedByKind[g.kind] or 0) + 1
		usedByKind[g.kind] = idx
		local btn = pool[idx]
		if not btn then
			btn = CreateDemoButton(c, g.kind, g.w, g.h)
			pool[idx] = btn
		end
		btn:ClearAllPoints()
		btn:SetPoint(point, c, point, info.x, info.y)
		ApplyDemoButton(btn, g.items[info.index], g.kind, g.style, px, now)
	end
	for kind, pool in pairs(c.buttonsByKind) do
		local used = usedByKind[kind] or 0
		for i = used + 1, #pool do
			pool[i]:Hide()
		end
	end
	c:SetShown(#placed > 0)
end

local function HideAllDemo()
	for i = #activeButtons, 1, -1 do
		activeButtons[i] = nil
	end
	for _, c in pairs(demoContainers) do
		c:Hide()
	end
	if tickerFrame then
		tickerFrame:SetScript("OnUpdate", nil)
	end
end

local function OnTickerUpdate(_, elapsed)
	tickerElapsed = tickerElapsed + elapsed
	if tickerElapsed < 0.1 then
		return
	end
	tickerElapsed = 0
	if not HasAnyDemoActive() then
		if tickerFrame then
			tickerFrame:SetScript("OnUpdate", nil)
		end
		return
	end
	local now = GetTime()
	for i = 1, #activeButtons do
		UpdateButtonTimer(activeButtons[i], now)
	end
end

function Merlin.IsDemoActive(groupKey)
	if groupKey then
		return demoGroups[groupKey] == true
	end
	return HasAnyDemoActive()
end

function Merlin.SetDemoAlpha(alpha)
	for _, c in pairs(demoContainers) do
		c:SetAlpha(alpha)
	end
end

function Merlin.RefreshDemo()
	if not HasAnyDemoActive() or not Merlin.db or Merlin.IsRestricted() then
		HideAllDemo()
		return
	end
	if not (Merlin.GetAnchorPoint and Merlin.ComputeMaxLineSize and Merlin.FlowMoverSlots) then
		return
	end

	for i = #activeButtons, 1, -1 do
		activeButtons[i] = nil
	end

	local db = Merlin.db
	local px = Merlin.GetPixelSize(UIParent)
	local now = GetTime()
	local alpha = Merlin.GetCurrentCombatAlpha and Merlin.GetCurrentCombatAlpha() or 1
	local enchCfg = db.enchants
	local enchStyle = Merlin.GetEnchantStyleConfig()
	local attached = enchCfg.showWeaponEnchants and not enchCfg.detachEnchants

	-- Buffs (+ attached weapon enchants when configured)
	if db.buffs.enabled and Merlin.buffsAnchor and (demoGroups.buffs or (attached and demoGroups.enchants)) then
		local attachedCount = attached and #DEMO_ENCHANTS or 0
		local buffItems = GetSortedItems(DEMO_BUFFS, db.buffs, math.max(0, db.buffs.maxIcons - attachedCount))
		local buffGroup = MakeFlowGroup(db.buffs, db.buffs, buffItems, "buff")
		local groups = { buffGroup }
		if attached then
			local enchGroup = MakeFlowGroup(db.buffs, enchStyle, DEMO_ENCHANTS, "enchant")
			enchGroup.groupSpacing = buffGroup.elementSpacing
			enchGroup.groupLineSpacing = buffGroup.lineSpacing
			if enchCfg.enchantPlacement == "AFTER" then
				groups = { buffGroup, enchGroup }
			else
				groups = { enchGroup, buffGroup }
			end
		end
		LayoutDemoContainer(
			"buffs",
			Merlin.buffsAnchor,
			db.buffs,
			groups,
			Merlin.ComputeMaxLineSize(db.buffs, db.buffs),
			alpha,
			px,
			now
		)
	elseif demoContainers.buffs then
		demoContainers.buffs:Hide()
	end

	-- Debuffs
	if db.debuffs.enabled and Merlin.debuffsAnchor and demoGroups.debuffs then
		local debuffItems = GetSortedItems(DEMO_DEBUFFS, db.debuffs)
		local groups = { MakeFlowGroup(db.debuffs, db.debuffs, debuffItems, "debuff") }
		LayoutDemoContainer(
			"debuffs",
			Merlin.debuffsAnchor,
			db.debuffs,
			groups,
			Merlin.ComputeMaxLineSize(db.debuffs, db.debuffs),
			alpha,
			px,
			now
		)
	elseif demoContainers.debuffs then
		demoContainers.debuffs:Hide()
	end

	-- External Defensives
	if db.externals.enabled and Merlin.externalsAnchor and demoGroups.externals then
		local extItems = GetSortedItems(DEMO_EXTERNALS, db.externals)
		local groups = { MakeFlowGroup(db.externals, db.externals, extItems, "external") }
		LayoutDemoContainer(
			"externals",
			Merlin.externalsAnchor,
			db.externals,
			groups,
			Merlin.ComputeMaxLineSize(db.externals, db.externals),
			alpha,
			px,
			now
		)
	elseif demoContainers.externals then
		demoContainers.externals:Hide()
	end

	-- Detached Grouped Enchants
	local detachedGrouped = enchCfg.showWeaponEnchants and enchCfg.detachEnchants and enchCfg.grouped
	if detachedGrouped and Merlin.enchantsAnchor and demoGroups.enchants then
		local groups = { MakeFlowGroup(enchCfg, enchStyle, DEMO_ENCHANTS, "enchant") }
		LayoutDemoContainer(
			"enchants",
			Merlin.enchantsAnchor,
			enchCfg,
			groups,
			Merlin.ComputeMaxLineSize(enchCfg, enchStyle),
			alpha,
			px,
			now
		)
	elseif demoContainers.enchants then
		demoContainers.enchants:Hide()
	end

	-- Detached Solo Enchants (MH, OH, Ranged)
	local detachedSolo = enchCfg.showWeaponEnchants and enchCfg.detachEnchants and not enchCfg.grouped
	local enchW = Merlin.GetIconDimensions(enchStyle)
	if Merlin.soloEnchantItems then
		for idx, slotItem in ipairs(Merlin.soloEnchantItems) do
			local containerKey = "enchant_" .. slotItem.key
			local demoItem = DEMO_ENCHANTS[idx]
			if detachedSolo and demoGroups.enchants and demoItem and slotItem.anchor then
				local groups = { MakeFlowGroup(enchCfg, enchStyle, { demoItem }, "enchant") }
				LayoutDemoContainer(containerKey, slotItem.anchor, enchCfg, groups, enchW + 1, alpha, px, now)
			elseif demoContainers[containerKey] then
				demoContainers[containerKey]:Hide()
			end
		end
	end

	if not tickerFrame then
		tickerFrame = CreateFrame("Frame")
	end
	tickerElapsed = 0
	tickerFrame:SetScript("OnUpdate", OnTickerUpdate)
end

local function ResetDemoTimers(groupKey)
	if not groupKey or groupKey == "buffs" then
		for i = 1, #DEMO_BUFFS do
			DEMO_BUFFS[i].expire = nil
		end
	end
	if not groupKey or groupKey == "debuffs" then
		for i = 1, #DEMO_DEBUFFS do
			DEMO_DEBUFFS[i].expire = nil
		end
	end
	if not groupKey or groupKey == "externals" then
		for i = 1, #DEMO_EXTERNALS do
			DEMO_EXTERNALS[i].expire = nil
		end
	end
	if not groupKey or groupKey == "enchants" or groupKey == "buffs" then
		for i = 1, #DEMO_ENCHANTS do
			DEMO_ENCHANTS[i].expire = nil
		end
	end
end

function Merlin.SetDemoMode(enabled, silent, groupKey)
	enabled = enabled and true or false
	if enabled and Merlin.IsRestricted() then
		if not silent then
			Merlin.Print("Cannot enable demo mode in combat or restricted instance.")
		end
		return
	end
	local changed = false
	if groupKey then
		if demoGroups[groupKey] == nil then
			return
		end
		if demoGroups[groupKey] ~= enabled then
			demoGroups[groupKey] = enabled
			changed = true
		end
	else
		for i = 1, #DEMO_GROUP_KEYS do
			local k = DEMO_GROUP_KEYS[i]
			if demoGroups[k] ~= enabled then
				demoGroups[k] = enabled
				changed = true
			end
		end
	end
	if not changed then
		return
	end
	if enabled then
		ResetDemoTimers(groupKey)
	end
	if not HasAnyDemoActive() then
		HideAllDemo()
	end
	if Merlin.UpdateCombatAlpha then
		Merlin.UpdateCombatAlpha()
	end
	if HasAnyDemoActive() then
		Merlin.RefreshDemo()
	end
	if Merlin.db and not Merlin.db.locked then
		Merlin.RequestRefresh()
	elseif Merlin.RefreshOptions then
		Merlin.RefreshOptions()
	end
	if not silent then
		Merlin.Print(enabled and "Demo mode enabled. Type /merlin demo to exit." or "Demo mode disabled.")
	end
end

function Merlin.ToggleDemo(groupKey)
	if groupKey then
		Merlin.SetDemoMode(not Merlin.IsDemoActive(groupKey), true, groupKey)
	else
		Merlin.SetDemoMode(not HasAnyDemoActive())
	end
end
