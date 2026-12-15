local _, Merlin = ...

local ROUND_NEAREST = Enum.NumericRuleFormatRounding and Enum.NumericRuleFormatRounding.Nearest
local ROUND_UP = Enum.NumericRuleFormatRounding and Enum.NumericRuleFormatRounding.Up
local ROUND_DOWN = Enum.NumericRuleFormatRounding and Enum.NumericRuleFormatRounding.Down
local PRESERVE_ASSET = Enum.CustomAuraButtonDispelTypeTextureStyle
	and Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset
local DISPEL_ICON_STYLE = Enum.CustomAuraButtonDispelTypeTextureStyle
	and Enum.CustomAuraButtonDispelTypeTextureStyle.Icon
local DISPEL_ASSET_STYLE = Enum.CustomAuraButtonDispelTypeTextureStyle
	and Enum.CustomAuraButtonDispelTypeTextureStyle.CustomAsset
local DURATION_PROP_REMAINING = Enum.DurationTextBindingProperty
	and Enum.DurationTextBindingProperty.RemainingDuration

local WHITE_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local DISPEL_ICON_OPTS = DISPEL_ICON_STYLE and {
	style = DISPEL_ICON_STYLE,
	showWhenHarmful = true,
	showWhenHelpful = false,
} or nil

-- Blizzard dispel-type icons (icons_64x64_* atlases; present in the Forever
-- atlas list, Ketho BlizzardInterfaceResources forever e230342a). Drawn by the
-- native CustomAsset style; a white color map keeps the art untinted.
local DISPEL_ATLAS = {
	Magic = "icons_64x64_magic",
	Curse = "icons_64x64_curse",
	Disease = "icons_64x64_disease",
	Poison = "icons_64x64_poison",
	Bleed = "icons_64x64_bleed",
	Enrage = "icons_64x64_enrage",
}
Merlin.DISPEL_ATLAS = DISPEL_ATLAS

local DISPEL_ATLAS_OPTS
if DISPEL_ASSET_STYLE and CreateColor then
	local assets, colors = {}, { None = CreateColor(1, 1, 1, 1) }
	for dispelType, atlas in pairs(DISPEL_ATLAS) do
		assets[dispelType] = { asset = atlas, useAtlasSize = false }
		colors[dispelType] = CreateColor(1, 1, 1, 1)
	end
	DISPEL_ATLAS_OPTS = {
		style = DISPEL_ASSET_STYLE,
		showWhenHarmful = true,
		showWhenHelpful = false,
		customDispelAssetMap = assets,
		customDispelColorMap = colors,
	}
end

local function GetDispelIconOptions(cfg)
	if cfg.dispelIconStyle == "BLIZZARD" and DISPEL_ATLAS_OPTS then
		return DISPEL_ATLAS_OPTS, "blizzard"
	end
	return DISPEL_ICON_OPTS, "diamond"
end

-- Keep the 2px inset from the chosen corner as the zero-offset position.
local function PositionDispelBadge(badge, button, cfg)
	local corner = cfg.dispelIconAnchor or "TOPLEFT"
	local x = (corner:find("LEFT") and 2 or -2) + cfg.dispelIconOffsetX
	local y = (corner:find("TOP") and -2 or 2) + cfg.dispelIconOffsetY
	local size = cfg.dispelIconSize or 14
	badge:SetSize(size, size)
	badge:ClearAllPoints()
	badge:SetPoint("CENTER", button, corner, x, y)
end
Merlin.PositionDispelBadge = PositionDispelBadge

local function GetDispelBadgePositionSignature(cfg)
	return cfg.dispelIconAnchor .. "|" .. cfg.dispelIconSize .. "|" .. cfg.dispelIconOffsetX .. "|" .. cfg.dispelIconOffsetY
end

-- Custom dispel type color map (ColorMixin values expected by CustomAuraButton).
local cachedDispelColors
local cachedDispelSig = ""

local function EnsureDispelColorMap()
	local cols = Merlin.db and Merlin.db.colors or Merlin.defaults.colors
	local n = cols.dispelNone
	local m = cols.dispelMagic
	local cu = cols.dispelCurse
	local d = cols.dispelDisease
	local p = cols.dispelPoison
	local b = cols.dispelBleed
	local sig = ("%.2f,%.2f,%.2f|%.2f,%.2f,%.2f|%.2f,%.2f,%.2f|%.2f,%.2f,%.2f|%.2f,%.2f,%.2f|%.2f,%.2f,%.2f"):format(
		n[1], n[2], n[3], m[1], m[2], m[3], cu[1], cu[2], cu[3],
		d[1], d[2], d[3], p[1], p[2], p[3], b[1], b[2], b[3]
	)
	if sig ~= cachedDispelSig or not cachedDispelColors then
		cachedDispelSig = sig
		cachedDispelColors = {
			None = CreateColor(n[1], n[2], n[3], 1),
			Magic = CreateColor(m[1], m[2], m[3], 1),
			Curse = CreateColor(cu[1], cu[2], cu[3], 1),
			Disease = CreateColor(d[1], d[2], d[3], 1),
			Poison = CreateColor(p[1], p[2], p[3], 1),
			Bleed = CreateColor(b[1], b[2], b[3], 1),
		}
	end
	return cachedDispelColors, cachedDispelSig
end

local DURATION_ANCHORS = {
	BELOW = { point = "TOP", relPoint = "BOTTOM" },
	BOTTOM = { point = "BOTTOM", relPoint = "BOTTOM" },
	CENTER = { point = "CENTER", relPoint = "CENTER" },
	TOP = { point = "TOP", relPoint = "TOP" },
	ABOVE = { point = "BOTTOM", relPoint = "TOP" },
}

local COUNT_ANCHORS = {
	TOPRIGHT = { point = "TOPRIGHT", relPoint = "TOPRIGHT", justify = "RIGHT" },
	BOTTOMRIGHT = { point = "BOTTOMRIGHT", relPoint = "BOTTOMRIGHT", justify = "RIGHT" },
	TOPLEFT = { point = "TOPLEFT", relPoint = "TOPLEFT", justify = "LEFT" },
	BOTTOMLEFT = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", justify = "LEFT" },
	CENTER = { point = "CENTER", relPoint = "CENTER", justify = "CENTER" },
}

-- Vigil-style timer presets. Group profiles store the expanded fields so the
-- picker can show a custom combination without a separate preset key.
local TIME_PRESETS = {
	smart = { decimals = 1, decimalBelow = 5, mmssBelow = 120, hours = "tenth", rounding = "auto" },
	compact = { decimals = 0, decimalBelow = 5, mmssBelow = 60, hours = "whole", rounding = "auto" },
	precise = { decimals = 1, decimalBelow = 0, mmssBelow = 600, hours = "tenth", rounding = "auto" },
}
Merlin.TimePresets = TIME_PRESETS

local TIME_FORMAT_STRINGS = { [0] = "%.0f", "%.1f", "%.2f" }
local VALID_TIME_DECIMAL_BELOW = { [0] = true, [3] = true, [5] = true, [10] = true }
local VALID_TIME_MMSS_BELOW = { [60] = true, [120] = true, [300] = true, [600] = true }
local VALID_TIME_HOURS = { whole = true, tenth = true, half = true }
local VALID_TIME_ROUNDING = { auto = true, up = true, down = true, nearest = true }

local function GetDurationFormat(source)
	source = type(source) == "table" and source or {}
	local decimals = source.durationDecimals
	if type(decimals) ~= "number" then
		decimals = source.decimals
	end
	if type(decimals) ~= "number" or decimals ~= decimals then
		decimals = TIME_PRESETS.smart.decimals
	else
		decimals = math.max(0, math.min(2, math.floor(decimals + 0.5)))
	end
	local decimalBelowValue = source.durationDecimalBelow
	if decimalBelowValue == nil then
		decimalBelowValue = source.decimalBelow
	end
	local mmssBelowValue = source.durationMMSSBelow
	if mmssBelowValue == nil then
		mmssBelowValue = source.mmssBelow
	end
	local hoursValue = source.durationHours or source.hours
	local roundingValue = source.durationRounding or source.rounding
	local decimalBelow = VALID_TIME_DECIMAL_BELOW[decimalBelowValue]
		and decimalBelowValue or TIME_PRESETS.smart.decimalBelow
	local mmssBelow = VALID_TIME_MMSS_BELOW[mmssBelowValue]
		and mmssBelowValue or TIME_PRESETS.smart.mmssBelow
	local hours = VALID_TIME_HOURS[hoursValue] and hoursValue or TIME_PRESETS.smart.hours
	local rounding = VALID_TIME_ROUNDING[roundingValue] and roundingValue or "auto"
	return {
		decimals = decimals,
		decimalBelow = decimalBelow,
		mmssBelow = mmssBelow,
		hours = hours,
		rounding = rounding,
	}
end
Merlin.GetDurationFormat = GetDurationFormat

local function GetDurationFormatKey(source)
	local fmt = GetDurationFormat(source)
	return fmt.decimals .. ":" .. (fmt.decimals == 0 and 0 or fmt.decimalBelow)
		.. ":" .. fmt.mmssBelow .. ":" .. fmt.hours .. ":" .. fmt.rounding
end
Merlin.GetDurationFormatKey = GetDurationFormatKey

function Merlin.GetDurationFormatPreset(source)
	local fmt = GetDurationFormat(source)
	for _, id in ipairs({ "smart", "compact", "precise" }) do
		local preset = TIME_PRESETS[id]
		if fmt.decimals == preset.decimals
			and (preset.decimals == 0 or fmt.decimalBelow == preset.decimalBelow)
			and fmt.mmssBelow == preset.mmssBelow
			and fmt.hours == preset.hours
			and fmt.rounding == preset.rounding then
			return id
		end
	end
	return "custom"
end

function Merlin.ApplyDurationFormatPatch(cfg, patch)
	if type(cfg) ~= "table" or type(patch) ~= "table" then
		return
	end
	local fmt = GetDurationFormat(cfg)
	for key, value in pairs(patch) do
		fmt[key] = value
	end
	local normalized = GetDurationFormat({
		durationDecimals = fmt.decimals,
		durationDecimalBelow = fmt.decimalBelow,
		durationMMSSBelow = fmt.mmssBelow,
		durationHours = fmt.hours,
		durationRounding = fmt.rounding,
	})
	cfg.durationDecimals = normalized.decimals
	cfg.durationDecimalBelow = normalized.decimalBelow
	cfg.durationMMSSBelow = normalized.mmssBelow
	cfg.durationHours = normalized.hours
	cfg.durationRounding = normalized.rounding
end

local function RoundDurationStep(value, step, mode)
	local scaled = value / step
	if mode == "up" then
		return math.ceil(scaled - 1e-9) * step
	elseif mode == "down" then
		return math.floor(scaled + 1e-9) * step
	end
	return math.floor(scaled + 0.5) * step
end

-- Known-value formatter for Demo and the settings preview. Live aura values
-- stay with the native NumericRuleFormatter below.
function Merlin.FormatDuration(seconds, source)
	if type(seconds) ~= "number" or seconds ~= seconds or seconds == math.huge or seconds == -math.huge then
		return ""
	end
	if issecretvalue and issecretvalue(seconds) then
		return ""
	end
	local sec = math.max(0, seconds)
	if sec <= 0 then
		return ""
	end
	local fmt = GetDurationFormat(source)
	local mode = fmt.rounding == "auto" and "up" or fmt.rounding
	local longMode = fmt.rounding == "auto" and "nearest" or fmt.rounding
	if sec >= SECONDS_PER_DAY then
		local days = math.max(1, math.floor(RoundDurationStep(sec / SECONDS_PER_DAY, 1, longMode) + 0.5))
		return ("%dd"):format(days)
	end
	if sec >= SECONDS_PER_HOUR then
		local hours = sec / SECONDS_PER_HOUR
		if (fmt.hours == "tenth" or fmt.hours == "half") and sec < 10 * SECONDS_PER_HOUR then
			local step = fmt.hours == "half" and 0.5 or 0.1
			local value = math.max(1, RoundDurationStep(hours, step, longMode))
			return ("%.1fh"):format(value)
		end
		local whole = math.max(1, math.floor(RoundDurationStep(hours, 1, longMode) + 0.5))
		return ("%dh"):format(whole)
	end
	if sec >= fmt.mmssBelow then
		local mins = math.max(1, math.floor(RoundDurationStep(sec / SECONDS_PER_MIN, 1, longMode) + 0.5))
		return ("%dm"):format(mins)
	end
	if sec >= SECONDS_PER_MIN then
		local whole = math.max(SECONDS_PER_MIN, math.floor(RoundDurationStep(sec, 1, mode) + 0.5))
		return ("%d:%02d"):format(math.floor(whole / SECONDS_PER_MIN), whole % SECONDS_PER_MIN)
	end
	if fmt.decimals > 0 and (fmt.decimalBelow == 0 or sec < fmt.decimalBelow) then
		local step = fmt.decimals == 2 and 0.01 or 0.1
		local value = math.max(step, RoundDurationStep(sec, step, mode))
		return TIME_FORMAT_STRINGS[fmt.decimals]:format(value)
	end
	local whole = math.max(1, math.floor(RoundDurationStep(sec, 1, mode) + 0.5))
	return ("%d"):format(whole)
end

local durationFormatters = {}
local durationColorCurve
local curveSig = ""

local masqueGroups = {}
local masqueSkins = {}
local masqueSkinByHost = {}
local masqueSkinsByGroup = {}
local styledButtons = {}
local enchantButtons = {}

-- Duration formatters & expire color curve (native Forever objects)

local function BuildDurationBreakpoints(fmt, rounding, longRounding)
	local rules = {}
	if fmt.decimals > 0 then
		local step = fmt.decimals == 2 and 0.01 or 0.1
		rules[#rules + 1] = {
			threshold = 0,
			step = step,
			min = step,
			rounding = rounding,
			format = TIME_FORMAT_STRINGS[fmt.decimals],
		}
		if fmt.decimalBelow > 0 and fmt.decimalBelow < SECONDS_PER_MIN then
			rules[#rules + 1] = {
				threshold = fmt.decimalBelow,
				step = 1,
				min = 1,
				rounding = rounding,
				format = "%d",
			}
		end
	else
		rules[#rules + 1] = {
			threshold = 0,
			step = 1,
			min = 1,
			rounding = rounding,
			format = "%d",
		}
	end
	if fmt.mmssBelow > SECONDS_PER_MIN then
		rules[#rules + 1] = {
			threshold = SECONDS_PER_MIN,
			step = 1,
			rounding = rounding,
			format = "%d:%02d",
			components = { { div = SECONDS_PER_MIN }, { mod = SECONDS_PER_MIN } },
		}
	end
	rules[#rules + 1] = {
		threshold = fmt.mmssBelow,
		format = "%dm",
		components = { { div = SECONDS_PER_MIN, step = 1, rounding = longRounding } },
	}
	if fmt.hours == "tenth" or fmt.hours == "half" then
		local hourStep = fmt.hours == "half" and 0.5 or 0.1
		rules[#rules + 1] = {
			threshold = SECONDS_PER_HOUR,
			format = "%.1fh",
			components = { { div = SECONDS_PER_HOUR, step = hourStep, rounding = longRounding } },
		}
		rules[#rules + 1] = {
			threshold = 10 * SECONDS_PER_HOUR,
			format = "%dh",
			components = { { div = SECONDS_PER_HOUR, step = 1, rounding = longRounding } },
		}
	else
		rules[#rules + 1] = {
			threshold = SECONDS_PER_HOUR,
			format = "%dh",
			components = { { div = SECONDS_PER_HOUR, step = 1, rounding = longRounding } },
		}
	end
	rules[#rules + 1] = {
		threshold = SECONDS_PER_DAY,
		format = "%dd",
		components = { { div = SECONDS_PER_DAY, step = 1, rounding = longRounding } },
	}
	return rules
end

local function BuildDurationFormatter(source)
	if not (C_StringUtil and C_StringUtil.CreateNumericRuleFormatter
		and ROUND_NEAREST and ROUND_UP and ROUND_DOWN)
	then
		return nil
	end
	local fmt = GetDurationFormat(source)
	local rounding = fmt.rounding == "down" and ROUND_DOWN
		or fmt.rounding == "nearest" and ROUND_NEAREST or ROUND_UP
	local longRounding = fmt.rounding == "down" and ROUND_DOWN
		or fmt.rounding == "up" and ROUND_UP or ROUND_NEAREST
	if not rounding then
		rounding = ROUND_UP
	end
	if not longRounding then
		longRounding = ROUND_DOWN
	end
	local formatter = C_StringUtil.CreateNumericRuleFormatter()
	local ok = pcall(formatter.SetBreakpoints, formatter, BuildDurationBreakpoints(fmt, rounding, longRounding))
	if not ok and (rounding ~= ROUND_UP or longRounding ~= ROUND_DOWN) then
		ok = pcall(formatter.SetBreakpoints, formatter, BuildDurationBreakpoints(fmt, ROUND_UP, ROUND_DOWN))
	end
	return ok and formatter or nil
end

local function GetDurationFormatter(source)
	local key = GetDurationFormatKey(source)
	if durationFormatters[key] == nil then
		durationFormatters[key] = BuildDurationFormatter(source) or false
	end
	return durationFormatters[key] or nil
end

local durationBindings = {}
local function GetDurationBinding(fmt)
	if fmt.decimals <= 0 or not (C_DurationUtil and C_DurationUtil.CreateDurationTextBinding) then
		return nil
	end
	local key = GetDurationFormatKey(fmt)
	if durationBindings[key] == nil then
		local binding = C_DurationUtil.CreateDurationTextBinding()
		if binding and binding.SetUpdateInterval then
			pcall(binding.SetUpdateInterval, binding, fmt.decimals == 2 and 0.02 or 0.05)
		end
		durationBindings[key] = binding or false
	end
	return durationBindings[key] or nil
end

local function EnsureDurationColorCurve()
	if not (C_CurveUtil and C_CurveUtil.CreateColorCurve and Enum.LuaCurveType) then
		return nil, ""
	end
	local db = Merlin.db
	local w = db.colors.timerWarn
	local u = db.colors.timerUrgent
	local warnAt = math.max(db.urgentThreshold + 1, db.warnThreshold)
	local sig = ("%.2f,%.2f,%.2f|%.2f,%.2f,%.2f|%d|%d"):format(
		u[1], u[2], u[3], w[1], w[2], w[3], db.urgentThreshold, warnAt
	)
	if sig ~= curveSig or not durationColorCurve then
		curveSig = sig
		local curve = C_CurveUtil.CreateColorCurve()
		curve:SetType(Enum.LuaCurveType.Step)
		curve:AddPoint(0, CreateColor(u[1], u[2], u[3], 1))
		curve:AddPoint(db.urgentThreshold, CreateColor(w[1], w[2], w[3], 1))
		curve:AddPoint(warnAt, CreateColor(1.0, 1.0, 1.0, 1))
		durationColorCurve = curve
	end
	return durationColorCurve, curveSig
end

local function BuildDurationOptions(cfg)
	local opts = {}
	local format = GetDurationFormat(cfg)
	local fmt = GetDurationFormatter(format)
	if fmt then
		opts.textFormatter = fmt
	end
	local binding = fmt and GetDurationBinding(format)
	if binding then
		opts.binding = binding
	end
	local curve = EnsureDurationColorCurve()
	if cfg.colorDurationByTime and curve and DURATION_PROP_REMAINING then
		opts.textColor = {
			curve = curve,
			property = DURATION_PROP_REMAINING,
		}
	end
	return opts
end

-- Shared anchor & crop helpers (also used by Containers.lua & Options.lua)

function Merlin.PositionDurationText(fs, relativeTo, cfg)
	local a = DURATION_ANCHORS[cfg.durationAnchor] or DURATION_ANCHORS.BELOW
	fs:ClearAllPoints()
	fs:SetPoint(a.point, relativeTo, a.relPoint, cfg.durationOffsetX, cfg.durationOffsetY)
	fs:SetJustifyH("CENTER")
end

function Merlin.PositionCountText(fs, relativeTo, cfg)
	local a = COUNT_ANCHORS[cfg.countAnchor] or COUNT_ANCHORS.TOPRIGHT
	fs:ClearAllPoints()
	fs:SetPoint(a.point, relativeTo, a.relPoint, cfg.countOffsetX, cfg.countOffsetY)
	fs:SetJustifyH(a.justify)
end

function Merlin.ApplyIconTexCoord(texture)
	local zoom = Merlin.db and Merlin.db.iconZoom or Merlin.defaults.iconZoom
	texture:SetTexCoord(zoom, 1 - zoom, zoom, 1 - zoom)
end

-- Optional Masque integration

local function GetMasqueGroup(groupName)
	if not (Merlin.db and Merlin.db.useMasque and LibStub) then
		return nil
	end
	local Masque = LibStub("Masque", true)
	if not Masque then
		return nil
	end
	if not masqueGroups[groupName] then
		local group = Masque:Group("Merlin", groupName)
		masqueGroups[groupName] = group
		masqueSkinsByGroup[group] = {}

		hooksecurefunc(group, "ReSkin", function(_, target)
			local targeted = target and masqueSkinByHost[target]
			if targeted and targeted.group == group then
				if not targeted.applying then
					if targeted.registered and not targeted.blocked then
						targeted.needsPostSync = true
					else
						targeted.dirty = true
					end
					Merlin.RequestRefresh()
				end
				return
			end
			local changed
			for _, skin in ipairs(masqueSkinsByGroup[group]) do
				if not skin.applying then
					if skin.registered and not skin.blocked then
						skin.needsPostSync = true
					else
						skin.dirty = true
					end
					changed = true
				end
			end
			if changed then
				Merlin.RequestRefresh()
			end
		end)

		if group.RegisterCallback then
			group:RegisterCallback(function()
				local dirty
				for _, skin in ipairs(masqueSkinsByGroup[group]) do
					if not skin.applying then
						skin.dirty = true
						dirty = true
					end
				end
				if dirty then
					Merlin.RequestRefresh()
				end
			end)
		end
	end
	return masqueGroups[groupName]
end

function Merlin.IsMasqueActive()
	if not (Merlin.db and Merlin.db.useMasque and LibStub) then
		return false
	end
	if not LibStub("Masque", true) then
		return false
	end
	local hasGroup = false
	for _, group in pairs(masqueGroups) do
		hasGroup = true
		if not (group.db and group.db.Disabled) then
			return true
		end
	end
	return not hasGroup
end

local function GetStaticBorderColor(kind)
	local c = Merlin.db.colors
	if kind == "enchant" or kind == "enchant_detached" then
		return c.enchantBorder
	elseif kind == "external" then
		return c.externalBorder
	end
	return c.buffBorder
end

local function ApplyMasqueBorderColor(skin)
	if not (skin and skin.border and Merlin.CanAccessObject(skin.border)) then
		return
	end
	if skin.customBorderColor then
		local c = skin.customBorderColor
		skin.border:SetVertexColor(c[1], c[2], c[3], 1)
		skin.border:Show()
		return
	end
	if skin.kind == "debuff" then
		return
	end
	local c = GetStaticBorderColor(skin.kind)
	skin.border:SetVertexColor(c[1], c[2], c[3], 1)
	skin.border:Show()
end

local function GetMasqueButtonType(kind)
	if kind == "debuff" then
		return "Debuff"
	elseif kind == "enchant" or kind == "enchant_detached" then
		return "Enchant"
	elseif kind == "buff" then
		return "Buff"
	end
	return "Aura"
end

local function ApplyMasqueSkin(skin, width, height)
	skin.width, skin.height = width, height
	skin.applying = true
	local ok, err = pcall(function()
		local group = skin.group
		if not group then
			return
		end
		if group.db and (group.db.Disabled or group.Queued) then
			skin.blocked = true
			return
		end
		skin.host:SetSize(width, height)
		local wasRegistered = skin.registered
		if not wasRegistered then
			local regions = {
				Icon = skin.icon,
				Cooldown = skin.cooldown,
				Count = false,
				Duration = false,
			}
			if skin.border then
				if skin.kind == "debuff" then
					regions.DebuffBorder = skin.border
				elseif skin.kind == "enchant" or skin.kind == "enchant_detached" then
					regions.EnchantBorder = skin.border
				else
					regions.Border = skin.border
				end
			end
			group:AddButton(skin.host, regions, GetMasqueButtonType(skin.kind), true)
			skin.registered = true
		end
		if group.SetFrameSize then
			group:SetFrameSize(width, height, skin.host, false, true)
		end
		if wasRegistered then
			group:ReSkin(skin.host)
		end
		ApplyMasqueBorderColor(skin)
		skin.blocked = nil
	end)
	skin.applying = nil
	if not ok then
		skin.blocked = true
		if not skin.reportedError then
			skin.reportedError = true
			geterrorhandler()(err)
		end
		return
	end
	if not skin.blocked then
		skin.dirty = false
		skin.needsPostSync = false
	end
end

local function GetMasqueGroupName(kind)
	if kind == "debuff" then
		return "Debuffs"
	elseif kind == "external" then
		return "External Defensives"
	elseif kind == "enchant" or kind == "enchant_detached" then
		return "Weapon Enchants"
	end
	return "Buffs"
end

function Merlin.RegisterDemoMasqueButton(kind, button, host, icon, cooldown, width, height)
	local group = GetMasqueGroup(GetMasqueGroupName(kind))
	if not (group and not (group.db and group.db.Disabled)) then
		return nil
	end
	local masqueBorder
	if kind == "debuff" or kind == "enchant" or kind == "enchant_detached" or kind == "external" then
		masqueBorder = host:CreateTexture(nil, "OVERLAY")
		masqueBorder:SetAllPoints(host)
	end
	local skin = {
		host = host,
		button = button,
		group = group,
		icon = icon,
		cooldown = cooldown,
		border = masqueBorder,
		kind = kind,
		width = width,
		height = height,
		dirty = true,
	}
	host.GetSize = function()
		return skin.width, skin.height
	end
	masqueSkins[#masqueSkins + 1] = skin
	masqueSkinByHost[host] = skin
	local groupList = masqueSkinsByGroup[group]
	groupList[#groupList + 1] = skin
	ApplyMasqueSkin(skin, width, height)
	return skin
end

function Merlin.UpdateDemoMasqueButton(skin, width, height, borderColor)
	if not skin then
		return
	end
	skin.customBorderColor = borderColor
	if width ~= skin.width or height ~= skin.height then
		skin.dirty = true
	end
	if skin.dirty and not Merlin.IsRestricted() then
		ApplyMasqueSkin(skin, width, height)
	elseif skin.needsPostSync then
		skin.needsPostSync = false
		ApplyMasqueBorderColor(skin)
	else
		ApplyMasqueBorderColor(skin)
	end
end

-- Icon border (used when Masque is absent or disabled): crisp N-pixel strips
-- for "Solid", or an 8-piece LibSharedMedia border built from Merlin-owned
-- textures. No BackdropTemplate, so no size scripts run on frames parented to
-- the native aura button; geometry is recomputed on every style refresh.

-- Edge-file strip layout from Blizzard_SharedXML/Backdrop.lua textureUVs
-- (Gethe wow-ui-source bd2470ae, Forever 1.60.1 build 70009): eight 1/8-wide
-- cells (left, right, top, bottom, TL, TR, BL, BR), V inset by 1/16.
local EDGE_V0, EDGE_V1 = 0.0625, 0.9375
local EDGE_CELLS = {
	TL = { 0.5078125, 0.6171875 },
	TR = { 0.6328125, 0.7421875 },
	BL = { 0.7578125, 0.8671875 },
	BR = { 0.8828125, 0.9921875 },
	L = { 0.0078125, 0.1171875 },
	R = { 0.1328125, 0.2421875 },
	T = { 0.2578125, 0.3671875 },
	B = { 0.3828125, 0.4921875 },
}
local CORNER_KEYS = { "TL", "TR", "BL", "BR" }
local SIDE_KEYS = { "T", "B", "L", "R" }

local function CreateBorderEdges(parent, frameLevel, r, g, b, a)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetAllPoints(parent)
	holder:SetFrameLevel(frameLevel)
	holder.target = parent

	local top = holder:CreateTexture(nil, "OVERLAY", nil, 1)
	local bottom = holder:CreateTexture(nil, "OVERLAY", nil, 1)
	local left = holder:CreateTexture(nil, "OVERLAY", nil, 1)
	local right = holder:CreateTexture(nil, "OVERLAY", nil, 1)

	top:SetPoint("TOPLEFT", holder, "TOPLEFT")
	top:SetPoint("TOPRIGHT", holder, "TOPRIGHT")
	bottom:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT")
	bottom:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT")
	left:SetPoint("TOPLEFT", holder, "TOPLEFT")
	left:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT")
	right:SetPoint("TOPRIGHT", holder, "TOPRIGHT")
	right:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT")

	local edges = { top, bottom, left, right }
	for _, edge in ipairs(edges) do
		edge:SetTexture(WHITE_TEXTURE)
		edge:SetVertexColor(r, g, b, a or 1)
	end
	holder.edges = edges

	local P = {}
	local pieceList = {}
	for _, list in ipairs({ CORNER_KEYS, SIDE_KEYS }) do
		for _, key in ipairs(list) do
			local piece = holder:CreateTexture(nil, "OVERLAY", nil, 1)
			piece:SetVertexColor(r, g, b, a or 1)
			piece:Hide()
			P[key] = piece
			pieceList[#pieceList + 1] = piece
		end
	end
	P.TL:SetPoint("TOPLEFT", holder, "TOPLEFT")
	P.TR:SetPoint("TOPRIGHT", holder, "TOPRIGHT")
	P.BL:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT")
	P.BR:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT")
	P.T:SetPoint("TOPLEFT", P.TL, "TOPRIGHT")
	P.T:SetPoint("TOPRIGHT", P.TR, "TOPLEFT")
	P.B:SetPoint("BOTTOMLEFT", P.BL, "BOTTOMRIGHT")
	P.B:SetPoint("BOTTOMRIGHT", P.BR, "BOTTOMLEFT")
	P.L:SetPoint("TOPLEFT", P.TL, "BOTTOMLEFT")
	P.L:SetPoint("BOTTOMLEFT", P.BL, "TOPLEFT")
	P.R:SetPoint("TOPRIGHT", P.TR, "BOTTOMRIGHT")
	P.R:SetPoint("BOTTOMRIGHT", P.BR, "TOPRIGHT")
	holder.pieces = P
	holder.pieceList = pieceList

	holder.active = edges
	holder.activeKey = "solid"
	return holder
end

local function LayoutTexturedBorder(holder, path, edge, innerW, innerH)
	local P = holder.pieces
	if holder.texPath ~= path then
		for _, piece in ipairs(holder.pieceList) do
			piece:SetTexture(path, "REPEAT", "REPEAT")
		end
		holder.texPath = path
	end
	local cornerEdge = math.max(1, math.min(edge, innerW * 0.5, innerH * 0.5))
	for _, key in ipairs(CORNER_KEYS) do
		local c = EDGE_CELLS[key]
		P[key]:SetSize(cornerEdge, cornerEdge)
		P[key]:SetTexCoord(c[1], c[2], EDGE_V0, EDGE_V1)
		P[key]:Show()
	end
	P.T:SetHeight(cornerEdge)
	P.B:SetHeight(cornerEdge)
	P.L:SetWidth(cornerEdge)
	P.R:SetWidth(cornerEdge)
	-- Side cells tile along V; horizontal sides use the cells rotated.
	local repX = EDGE_V0 + math.max(0.01, (innerW - 2 * cornerEdge) / cornerEdge)
	local repY = EDGE_V0 + math.max(0.01, (innerH - 2 * cornerEdge) / cornerEdge)
	local c = EDGE_CELLS.L
	P.L:SetTexCoord(c[1], EDGE_V0, c[1], repY, c[2], EDGE_V0, c[2], repY)
	c = EDGE_CELLS.R
	P.R:SetTexCoord(c[1], EDGE_V0, c[1], repY, c[2], EDGE_V0, c[2], repY)
	c = EDGE_CELLS.T
	P.T:SetTexCoord(c[1], repX, c[2], repX, c[1], EDGE_V0, c[2], EDGE_V0)
	c = EDGE_CELLS.B
	P.B:SetTexCoord(c[1], repX, c[2], repX, c[1], EDGE_V0, c[2], EDGE_V0)
	local showSides = innerW > 2 * cornerEdge and innerH > 2 * cornerEdge
	for _, key in ipairs(SIDE_KEYS) do
		P[key]:SetShown(showSides)
	end
end

-- color: static RGB, or nil to leave vertex colors to native dispel coloring.
-- width/height: size of the bordered region (icon) in UI units.
local function UpdateBorderVisuals(holder, color, pixelSize, width, height)
	if not (holder and holder.edges and Merlin.CanAccessObject(holder)) then
		return
	end
	local db = Merlin.db
	local sizePx = db and db.borderSize or 1
	if sizePx <= 0 then
		holder:Hide()
		return
	end
	local px = pixelSize or Merlin.GetPixelSize(UIParent)
	local inset = (db and db.borderInset or 0) * px
	local target = holder.target
	holder:ClearAllPoints()
	holder:SetPoint("TOPLEFT", target, "TOPLEFT", inset, -inset)
	holder:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", -inset, inset)
	holder:SetAlpha(db and db.borderAlpha or 1)
	holder:Show()

	local edge = px * sizePx
	local path = db and Merlin.GetBorderTexturePath(db.borderTexture)
	if path then
		for _, e in ipairs(holder.edges) do
			e:Hide()
		end
		local w = (width or target:GetWidth() or 0) - 2 * inset
		local h = (height or target:GetHeight() or 0) - 2 * inset
		LayoutTexturedBorder(holder, path, edge, w, h)
		holder.active = holder.pieceList
		holder.activeKey = path
	else
		for _, piece in ipairs(holder.pieceList) do
			piece:Hide()
		end
		holder.edges[1]:SetHeight(edge)
		holder.edges[2]:SetHeight(edge)
		holder.edges[3]:SetWidth(edge)
		holder.edges[4]:SetWidth(edge)
		for _, e in ipairs(holder.edges) do
			e:Show()
		end
		holder.active = holder.edges
		holder.activeKey = "solid"
	end
	if color then
		for _, tex in ipairs(holder.active) do
			tex:SetVertexColor(color[1], color[2], color[3], 1)
		end
	end
end

-- Shared with the options preview so it renders the same border.
Merlin.CreateIconBorder = CreateBorderEdges
Merlin.UpdateIconBorder = UpdateBorderVisuals

-- Weapon enchant icon resolution (shows enchant spell/item art instead of weapon texture)

local WEAPON_SLOTS = Enum.WeaponSlot and {
	mh = Enum.WeaponSlot.MainHand,
	oh = Enum.WeaponSlot.OffHand,
	ranged = Enum.WeaponSlot.Ranged,
} or {}

local ENCHANT_INV_SLOT = (AuraContainerItemEnchantmentSlot and AuraContainerItemEnchantmentToInventorySlot) and {
	mh = AuraContainerItemEnchantmentToInventorySlot[AuraContainerItemEnchantmentSlot.MainHand],
	oh = AuraContainerItemEnchantmentToInventorySlot[AuraContainerItemEnchantmentSlot.OffHand],
	ranged = AuraContainerItemEnchantmentToInventorySlot[AuraContainerItemEnchantmentSlot.Ranged],
} or {}

local ENCHANT_ART = {
	-- Wizard & Mana Oils
	[2623] = { item = 20744 }, [2626] = { item = 20746 }, [2627] = { item = 20750 },
	[2628] = { item = 20749 }, [2685] = { item = 23123 },
	[2624] = { item = 20745 }, [2625] = { item = 20747 }, [2629] = { item = 20748 },
	-- Warlock Spellstone & Firestone
	[3597] = { item = 5522 }, [3615] = { item = 5522 }, [3616] = { item = 5522 },
	[3617] = { item = 5522 }, [3618] = { item = 5522 }, [3619] = { item = 5522 },
	[3598] = { item = 1254 }, [3609] = { item = 1254 }, [3610] = { item = 1254 },
	[3611] = { item = 1254 }, [3612] = { item = 1254 }, [3613] = { item = 1254 }, [3614] = { item = 1254 },
	-- Sharpening Stones
	[40] = { item = 2862 }, [13] = { item = 2863 }, [14] = { item = 2871 },
	[483] = { item = 7964 }, [1643] = { item = 12404 }, [2506] = { item = 18262 }, [2684] = { item = 23122 },
	-- Weightstones
	[19] = { item = 3239 }, [20] = { item = 3240 }, [21] = { item = 3241 },
	[484] = { item = 7965 }, [1703] = { item = 12643 },
	-- Shaman Imbues
	[29] = { spell = 8017 }, [6] = { spell = 8017 }, [1] = { spell = 8017 },
	[503] = { spell = 8017 }, [1663] = { spell = 8017 }, [683] = { spell = 8017 }, [1664] = { spell = 8017 },
	[5] = { spell = 8024 }, [4] = { spell = 8024 }, [3] = { spell = 8024 },
	[523] = { spell = 8024 }, [1665] = { spell = 8024 }, [1666] = { spell = 8024 },
	[2] = { spell = 8033 }, [12] = { spell = 8033 }, [524] = { spell = 8033 },
	[1667] = { spell = 8033 }, [1668] = { spell = 8033 },
	[283] = { spell = 8232 }, [284] = { spell = 8232 }, [525] = { spell = 8232 }, [1669] = { spell = 8232 },
	-- Rogue Poisons
	[323] = { item = 6947 }, [324] = { item = 6947 }, [325] = { item = 6947 },
	[623] = { item = 6947 }, [624] = { item = 6947 }, [625] = { item = 6947 },
	[7] = { item = 2892 }, [8] = { item = 2892 }, [626] = { item = 2892 },
	[627] = { item = 2892 }, [2630] = { item = 2892 },
	[22] = { item = 3775 }, [603] = { item = 3775 },
	[35] = { item = 5237 }, [23] = { item = 5237 }, [643] = { item = 5237 },
	[703] = { item = 10918 }, [704] = { item = 10918 }, [705] = { item = 10918 }, [706] = { item = 10918 },
}

local activeEnchantArt = {}

local function SafeValue(val)
	if val == nil then
		return nil
	end
	if issecretvalue and issecretvalue(val) then
		return nil
	end
	if canaccessvalue and not canaccessvalue(val) then
		return nil
	end
	return val
end

local function ResolveEnchantIcon(enchantID, enchantIconID)
	if enchantIconID and enchantIconID ~= 0 then
		return enchantIconID
	end
	local ref = enchantID and ENCHANT_ART[enchantID]
	if ref then
		if ref.spell and C_Spell and C_Spell.GetSpellTexture then
			local tex = SafeValue(C_Spell.GetSpellTexture(ref.spell))
			if tex then
				return tex
			end
		elseif ref.item and C_Item and C_Item.GetItemIconByID then
			local tex = SafeValue(C_Item.GetItemIconByID(ref.item))
			if tex then
				return tex
			end
		end
	end
	return nil
end

local function QueryEnchantArt(slotKey)
	local ws = WEAPON_SLOTS[slotKey]
	if not (ws and C_Item and C_Item.GetWeaponEnchantInfo and Enum.ItemEnchantType) then
		return activeEnchantArt[slotKey]
	end
	local uncertain = false
	local ok, list = pcall(C_Item.GetWeaponEnchantInfo, ws)
	if not ok or not SafeValue(list) or type(list) ~= "table" then
		uncertain = true
	else
		for _, info in pairs(list) do
			if not SafeValue(info) or type(info) ~= "table" then
				uncertain = true
			else
				local etype = SafeValue(info.enchantType)
				local present = SafeValue(info.hasEnchant)
				if etype == nil or present == nil then
					uncertain = true
				elseif present and (etype == Enum.ItemEnchantType.Temporary or etype == Enum.ItemEnchantType.Imbue) then
					local art = ResolveEnchantIcon(SafeValue(info.enchantID), SafeValue(info.enchantIconID))
					activeEnchantArt[slotKey] = art
					return art
				end
			end
		end
	end
	if not uncertain then
		activeEnchantArt[slotKey] = nil
	else
		-- Cross-check with GetTemporaryEnchantmentInfo: if it definitively
		-- returns nil (non-secret), the temporary enchant is gone even if
		-- GetWeaponEnchantInfo had secret fields in combat.
		local invSlot = ENCHANT_INV_SLOT[slotKey]
		local query = C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo
		if invSlot and query then
			local qOk, info = pcall(query, invSlot)
			if qOk and (not issecretvalue or not issecretvalue(info)) and info == nil then
				activeEnchantArt[slotKey] = nil
			end
		end
	end
	return activeEnchantArt[slotKey]
end

-- Number of item-enchantment buttons the native container shows: it asks
-- C_PaperDollInfo.GetTemporaryEnchantmentInfo per slot (temporary enchants only;
-- permanent enchants never get a button). A secret result still means "present".
function Merlin.GetActiveEnchantCount()
	local slotMap = AuraContainerItemEnchantmentToInventorySlot
	local query = C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo
	if not (slotMap and query) then
		return 0
	end
	local n = 0
	for _, invSlot in pairs(slotMap) do
		local ok, info = pcall(query, invSlot)
		if ok and ((issecretvalue and issecretvalue(info)) or info ~= nil) then
			n = n + 1
		end
	end
	return n
end

local function IsEnchantModeActive(mode)
	local db = Merlin.db
	if not (db and db.enchants and db.enchants.showWeaponEnchants) then
		return false
	end
	if mode == "attached" then
		return db.buffs.enabled and not db.enchants.detachEnchants
	elseif mode == "grouped" then
		return db.enchants.detachEnchants and db.enchants.grouped
	elseif mode == "solo" then
		return db.enchants.detachEnchants and not db.enchants.grouped
	end
	return false
end

local function SyncEnchantTexCoord(entry)
	if entry.skin and not Merlin.IsRestricted() and Merlin.CanAccessObject(entry.icon) then
		local ulx, uly, llx, lly, urx, ury, lrx, lry = entry.icon:GetTexCoord()
		if ulx and lry then
			entry.enchantIcon:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
			return
		end
	end
	Merlin.ApplyIconTexCoord(entry.enchantIcon)
end

local function ApplyEnchantIcon(entry, forceTexCoord)
	if not (entry.enchantOverlay and entry.enchantIcon and entry.enchantSlot) then
		return
	end
	if Merlin.IsRestricted()
		or not Merlin.CanAccessObject(entry.enchantOverlay)
		or not Merlin.CanAccessObject(entry.enchantIcon)
	then
		return
	end
	local useEnchant = Merlin.db and Merlin.db.enchants and Merlin.db.enchants.useEnchantIcon
	local art = (useEnchant and IsEnchantModeActive(entry.enchantMode)) and activeEnchantArt[entry.enchantSlot] or nil
	if art then
		if entry.lastEnchantArt ~= art then
			entry.enchantIcon:SetTexture(art)
			entry.lastEnchantArt = art
			forceTexCoord = true
		end
		if forceTexCoord then
			SyncEnchantTexCoord(entry)
		end
		if entry.lastEnchantShown ~= true then
			entry.enchantOverlay:Show()
			entry.lastEnchantShown = true
		end
	else
		if entry.lastEnchantShown ~= false then
			entry.enchantOverlay:Hide()
			entry.lastEnchantShown = false
		end
	end
end

function Merlin.RefreshEnchantIcons()
	if Merlin.IsRestricted() then
		return
	end
	local enchCfg = Merlin.db and Merlin.db.enchants
	if not (enchCfg and enchCfg.showWeaponEnchants and enchCfg.useEnchantIcon) then
		for i = 1, #enchantButtons do
			local entry = enchantButtons[i]
			if entry.enchantOverlay and entry.lastEnchantShown ~= false and Merlin.CanAccessObject(entry.enchantOverlay) then
				entry.enchantOverlay:Hide()
				entry.lastEnchantShown = false
			end
		end
		return
	end
	for slotKey in pairs(WEAPON_SLOTS) do
		QueryEnchantArt(slotKey)
	end
	for i = 1, #enchantButtons do
		ApplyEnchantIcon(enchantButtons[i])
	end
end

local function SyncDebuffDispelTextures(entry, cfg, dMap, dSig, restricted)
	local masqueBorder = entry.skin and entry.skin.border or nil
	if not (entry.kind == "debuff" and PRESERVE_ASSET and (masqueBorder or entry.border)) then
		return
	end
	if not dMap then
		dMap, dSig = EnsureDispelColorMap()
	end
	local badgeOpts, badgeKey = GetDispelIconOptions(cfg)
	local sig = masqueBorder
		and (dSig .. "|" .. badgeKey .. "|masque")
		or (dSig .. "|" .. badgeKey .. "|" .. tostring(entry.border.activeKey))
	if entry.dispelSig == sig then
		return
	end
	if restricted == nil then
		restricted = Merlin.IsRestricted()
	end
	if restricted or not Merlin.CanAccessObject(entry.button) then
		return
	end
	if masqueBorder and not Merlin.CanAccessObject(masqueBorder) then
		return
	end
	if entry.dispelRegistered then
		if not entry.button.ClearDispelTypeTextures then
			return
		end
		local cleared = pcall(entry.button.ClearDispelTypeTextures, entry.button)
		if not cleared then
			return
		end
		entry.dispelRegistered = false
		entry.dispelSig = nil
	end
	local dispelOptions = {
		style = PRESERVE_ASSET,
		showWhenHarmful = true,
		showWhenHelpful = false,
		showWithoutDispelType = true,
		customDispelColorMap = dMap,
	}
	local added = true
	if masqueBorder then
		if not pcall(entry.button.AddDispelTypeTexture, entry.button, masqueBorder, dispelOptions) then
			added = false
		end
	else
		for _, tex in ipairs(entry.border.active) do
			if not pcall(entry.button.AddDispelTypeTexture, entry.button, tex, dispelOptions) then
				added = false
				break
			end
		end
	end
	if added and entry.dispelBadge and badgeOpts then
		if not pcall(entry.button.AddDispelTypeTexture, entry.button, entry.dispelBadge, badgeOpts) then
			added = false
		end
	end
	if added then
		entry.dispelRegistered = true
		entry.dispelSig = sig
	else
		if entry.button.ClearDispelTypeTextures then
			pcall(entry.button.ClearDispelTypeTextures, entry.button)
		end
		entry.dispelRegistered = false
		entry.dispelSig = nil
	end
end

local function ApplyButtonDisplay(entry, cfg, font, dMap, dSig, cSig, restricted)
	font = font or Merlin.GetFontPath(cfg.fontName)
	local outline = cfg.fontOutline

	if entry.duration and Merlin.CanAccessObject(entry.duration) then
		local durFontSig = font .. "|" .. cfg.durationFontSize .. "|" .. outline
		if entry.durFontSig ~= durFontSig then
			Merlin.SafeSetFont(entry.duration, font, cfg.durationFontSize, outline)
			entry.durFontSig = durFontSig
		end
		local durPosSig = cfg.durationAnchor .. "|" .. cfg.durationOffsetX .. "|" .. cfg.durationOffsetY
		if entry.durPosSig ~= durPosSig then
			Merlin.PositionDurationText(entry.duration, entry.button, cfg)
			entry.durPosSig = durPosSig
		end
		entry.duration:SetAlpha(cfg.showDuration and 1 or 0)
		if not cfg.colorDurationByTime then
			entry.duration:SetTextColor(1, 1, 1, 1)
		end
	end
	if entry.count and Merlin.CanAccessObject(entry.count) then
		local cntFontSig = font .. "|" .. cfg.countFontSize .. "|" .. outline
		if entry.cntFontSig ~= cntFontSig then
			Merlin.SafeSetFont(entry.count, font, cfg.countFontSize, outline)
			entry.cntFontSig = cntFontSig
		end
		local cntPosSig = cfg.countAnchor .. "|" .. cfg.countOffsetX .. "|" .. cfg.countOffsetY
		if entry.cntPosSig ~= cntPosSig then
			Merlin.PositionCountText(entry.count, entry.button, cfg)
			entry.cntPosSig = cntPosSig
		end
		entry.count:SetAlpha(cfg.showCount and 1 or 0)
	end
	if entry.cooldown and Merlin.CanAccessObject(entry.cooldown) then
		entry.cooldown:SetDrawSwipe(cfg.showCooldownSwipe)
		entry.cooldown:SetReverse(cfg.reverseCooldownSwipe)
	end
	if entry.dispelHost and Merlin.CanAccessObject(entry.dispelHost) then
		entry.dispelHost:SetShown(cfg.showDispelIcon == true)
		if entry.dispelBadge and Merlin.CanAccessObject(entry.dispelBadge) then
			local badgePosSig = GetDispelBadgePositionSignature(cfg)
			if entry.badgePosSig ~= badgePosSig then
				PositionDispelBadge(entry.dispelBadge, entry.button, cfg)
				entry.badgePosSig = badgePosSig
			end
		end
	end

	SyncDebuffDispelTextures(entry, cfg, dMap, dSig, restricted)

	if not cSig then
		_, cSig = EnsureDurationColorCurve()
	end
	local sig = Merlin.GetDurationFormatKey(cfg)
		.. ":" .. tostring(cfg.colorDurationByTime) .. ":" .. cSig
	if entry.durationSig ~= sig then
		if restricted == nil then
			restricted = Merlin.IsRestricted()
		end
		if not restricted and Merlin.CanAccessObject(entry.button) and Merlin.CanAccessObject(entry.duration) then
			entry.durationSig = sig
			entry.button:SetDurationText(entry.duration, BuildDurationOptions(cfg))
		end
	end
end

-- Public initializer passed to CustomAuraContainer's initializeFrame callback.
-- kind: "buff" | "debuff" | "enchant" | "enchant_detached" | "external"
local function GetGroupConfig(kind)
	if kind == "debuff" then
		return Merlin.db.debuffs
	elseif kind == "external" then
		return Merlin.db.externals
	elseif kind == "enchant" or kind == "enchant_detached" then
		return Merlin.GetEnchantStyleConfig()
	end
	return Merlin.db.buffs
end

function Merlin.InitializeAuraButton(kind, button, enchantSlot, enchantMode)
	local db = Merlin.db
	local cfg = GetGroupConfig(kind)
	local width, height = Merlin.GetIconDimensions(cfg)

	button:SetSize(width, height)
	button:EnableMouse(true)
	button:SetTooltipAnchorPoint(db.tooltipAnchor, 0, -2)
	button:SetHideTooltipInCombat(db.hideTooltipInCombat)

	if kind == "buff" or kind == "enchant" or kind == "enchant_detached" then
		-- Cancel on the down edge: AuraButton has AlwaysPropagateInput, so
		-- WorldFrame can claim RightButtonDown for freelook (especially when
		-- CursorFreelookStartDelta is 0) and swallow RightButtonUp.
		button:SetCancelAuraButtons(db.allowCancel and "RightButtonDown" or nil)
	end

	local masqueGroupName = (kind == "debuff") and "Debuffs"
		or (kind == "external" and "External Defensives"
			or ((kind == "enchant" or kind == "enchant_detached") and "Weapon Enchants" or "Buffs"))
	local masqueGroup = GetMasqueGroup(masqueGroupName)

	local host = CreateFrame("Frame", nil, button)
	host:SetSize(width, height)
	host:SetPoint("CENTER", button, "CENTER")

	local cooldown = CreateFrame("Cooldown", nil, host, "CooldownFrameTemplate")
	cooldown:SetAllPoints(host)
	cooldown:SetReverse(cfg.reverseCooldownSwipe)
	cooldown:SetDrawEdge(false)
	cooldown:SetHideCountdownNumbers(true)
	cooldown:SetDrawSwipe(cfg.showCooldownSwipe)

	local icon = host:CreateTexture(nil, "BORDER")
	icon:SetAllPoints(host)
	Merlin.ApplyIconTexCoord(icon)

	local skin
	if masqueGroup and not (masqueGroup.db and masqueGroup.db.Disabled) then
		local masqueBorder
		if kind == "debuff" or kind == "enchant" or kind == "enchant_detached" or kind == "external" then
			masqueBorder = host:CreateTexture(nil, "OVERLAY")
			masqueBorder:SetAllPoints(host)
		end
		skin = {
			host = host,
			button = button,
			group = masqueGroup,
			icon = icon,
			cooldown = cooldown,
			border = masqueBorder,
			kind = kind,
			width = width,
			height = height,
			dirty = true,
		}
		host.GetSize = function()
			return skin.width, skin.height
		end
		masqueSkins[#masqueSkins + 1] = skin
		masqueSkinByHost[host] = skin
		local groupList = masqueSkinsByGroup[masqueGroup]
		groupList[#groupList + 1] = skin

		if Merlin.CanAccessObject(button) and Merlin.CanAccessObject(host)
			and Merlin.CanAccessObject(icon) and Merlin.CanAccessObject(cooldown)
			and (not masqueBorder or Merlin.CanAccessObject(masqueBorder))
		then
			ApplyMasqueSkin(skin, width, height)
		end
	end

	-- Child of host so hiding the native CustomAuraButton in combat hides the
	-- overlay automatically; texture updates run whenever auras are not restricted.
	local enchantOverlay, enchantIcon
	if (kind == "enchant" or kind == "enchant_detached") and enchantSlot then
		enchantOverlay = CreateFrame("Frame", nil, host)
		enchantOverlay:SetFrameLevel(host:GetFrameLevel() + 1)
		enchantOverlay:SetAllPoints(icon)
		enchantOverlay:EnableMouse(false)
		enchantIcon = enchantOverlay:CreateTexture(nil, "ARTWORK")
		enchantIcon:SetAllPoints(enchantOverlay)
		if skin and Merlin.CanAccessObject(icon) then
			local ulx, uly, llx, lly, urx, ury, lrx, lry = icon:GetTexCoord()
			if ulx and lry then
				enchantIcon:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
			else
				Merlin.ApplyIconTexCoord(enchantIcon)
			end
		else
			Merlin.ApplyIconTexCoord(enchantIcon)
		end
		enchantOverlay:Hide()
		cooldown:SetFrameLevel(host:GetFrameLevel() + 2)
	end

	-- Adopt icon & cooldown natively AFTER Masque registration
	button:SetDurationCooldown(cooldown)
	button:SetIcon(icon)

	local borderLevel = cooldown:GetFrameLevel() + 1
	local borderHolder
	local dispelHost
	local dispelBadge
	if kind == "debuff" then
		if not skin then
			borderHolder = CreateBorderEdges(host, borderLevel, 1, 1, 1, 1)
			UpdateBorderVisuals(borderHolder, nil, nil, width, height)
		end
		if DISPEL_ICON_STYLE then
			dispelHost = CreateFrame("Frame", nil, button)
			dispelHost:SetAllPoints(button)
			dispelHost:SetFrameLevel(borderLevel + 2)
			dispelBadge = dispelHost:CreateTexture(nil, "OVERLAY", nil, 2)
			PositionDispelBadge(dispelBadge, button, cfg)
			dispelHost:SetShown(cfg.showDispelIcon == true)
		end
	elseif not skin then
		local c = GetStaticBorderColor(kind)
		borderHolder = CreateBorderEdges(host, borderLevel, c[1], c[2], c[3], 1)
		UpdateBorderVisuals(borderHolder, c, nil, width, height)
	end

	local textParent = CreateFrame("Frame", nil, button)
	textParent:SetAllPoints(button)
	textParent:SetFrameLevel(borderLevel + 1)

	local font = Merlin.GetFontPath(cfg.fontName)
	local count = textParent:CreateFontString(nil, "OVERLAY")
	Merlin.SafeSetFont(count, font, cfg.countFontSize, cfg.fontOutline)
	count:SetWordWrap(false)
	count:SetTextColor(1, 0.92, 0.3, 1)
	button:SetApplicationCount(count)

	local duration = textParent:CreateFontString(nil, "OVERLAY")
	Merlin.SafeSetFont(duration, font, cfg.durationFontSize, cfg.fontOutline)
	duration:SetWordWrap(false)

	local entry = {
		button = button,
		host = host,
		icon = icon,
		enchantOverlay = enchantOverlay,
		enchantIcon = enchantIcon,
		enchantSlot = enchantSlot,
		enchantMode = enchantMode,
		kind = kind,
		skin = skin,
		border = borderHolder,
		dispelHost = dispelHost,
		dispelBadge = dispelBadge,
		dispelRegistered = false,
		dispelSig = nil,
		cooldown = cooldown,
		count = count,
		duration = duration,
		durationSig = nil,
		durFontSig = font .. "|" .. cfg.durationFontSize .. "|" .. cfg.fontOutline,
		cntFontSig = font .. "|" .. cfg.countFontSize .. "|" .. cfg.fontOutline,
		badgePosSig = dispelBadge and GetDispelBadgePositionSignature(cfg),
		lastEnchantShown = false,
	}
	styledButtons[#styledButtons + 1] = entry
	if enchantOverlay then
		enchantButtons[#enchantButtons + 1] = entry
	end
	if enchantSlot then
		if db.enchants.showWeaponEnchants and db.enchants.useEnchantIcon then
			QueryEnchantArt(enchantSlot)
		end
		ApplyEnchantIcon(entry, true)
	end
	ApplyButtonDisplay(entry, cfg, font)
end

function Merlin.MarkMasqueDirty()
	for _, skin in ipairs(masqueSkins) do
		skin.dirty = true
	end
end

function Merlin.RefreshStyles()
	local db = Merlin.db
	local px = Merlin.GetPixelSize(UIParent)
	local restricted = Merlin.IsRestricted()
	local dMap, dSig = EnsureDispelColorMap()
	local _, cSig = EnsureDurationColorCurve()
	local fontCache = {}
	local borderBaseSig = tostring(db.borderTexture) .. "|" .. tostring(db.borderSize)
		.. "|" .. tostring(db.borderInset) .. "|" .. ("%.2f"):format(db.borderAlpha or 1)
		.. "|" .. ("%.4f"):format(px)

	for _, entry in ipairs(styledButtons) do
		local cfg = GetGroupConfig(entry.kind)
		local width, height = Merlin.GetIconDimensions(cfg)

		if Merlin.CanAccessObject(entry.button) then
			entry.button:SetSize(width, height)
			entry.button:SetTooltipAnchorPoint(db.tooltipAnchor, 0, -2)
			entry.button:SetHideTooltipInCombat(db.hideTooltipInCombat)
			if entry.kind == "buff" or entry.kind == "enchant" or entry.kind == "enchant_detached" then
				entry.button:SetCancelAuraButtons(db.allowCancel and "RightButtonDown" or nil)
			end
		end
		if Merlin.CanAccessObject(entry.host) then
			entry.host:SetSize(width, height)
		end
		if not entry.skin and entry.icon and Merlin.CanAccessObject(entry.icon) then
			Merlin.ApplyIconTexCoord(entry.icon)
		end
		if entry.border then
			local staticColor = (entry.kind ~= "debuff") and GetStaticBorderColor(entry.kind) or nil
			local bSig = borderBaseSig .. "|" .. width .. "x" .. height
			if staticColor then
				bSig = bSig .. ("|%.2f,%.2f,%.2f"):format(staticColor[1], staticColor[2], staticColor[3])
			end
			if entry.borderSig ~= bSig then
				UpdateBorderVisuals(entry.border, staticColor, px, width, height)
				entry.borderSig = bSig
			end
		end
		if entry.skin then
			if width ~= entry.skin.width or height ~= entry.skin.height then
				entry.skin.dirty = true
			end
			if entry.skin.dirty and not restricted
				and Merlin.CanAccessObject(entry.button)
				and Merlin.CanAccessObject(entry.host)
				and Merlin.CanAccessObject(entry.skin.icon)
				and Merlin.CanAccessObject(entry.skin.cooldown)
				and (not entry.skin.border or Merlin.CanAccessObject(entry.skin.border))
			then
				ApplyMasqueSkin(entry.skin, width, height)
				if entry.kind == "debuff" and not entry.skin.blocked then
					entry.dispelSig = nil
				end
			elseif entry.skin.needsPostSync then
				entry.skin.needsPostSync = false
				if entry.kind == "debuff" then
					entry.dispelSig = nil
				else
					ApplyMasqueBorderColor(entry.skin)
				end
			else
				ApplyMasqueBorderColor(entry.skin)
			end
		end
		local fontName = cfg.fontName
		local font = fontCache[fontName]
		if not font then
			font = Merlin.GetFontPath(fontName)
			fontCache[fontName] = font
		end
		ApplyButtonDisplay(entry, cfg, font, dMap, dSig, cSig, restricted)
		if entry.enchantOverlay then
			ApplyEnchantIcon(entry, true)
		end
	end
end

function Merlin.InitStyle()
	EnsureDurationColorCurve()
	Merlin.RegisterRefresh(Merlin.RefreshStyles)
end
