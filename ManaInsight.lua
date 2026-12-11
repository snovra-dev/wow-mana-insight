-- Mana Insight
-- Adds to spell tooltips and to the spellbook, for healing spells and for damage spells:
--   * per second of the direct part (direct amount / cast time, or / global cooldown for an
--     instant spell: 1.5 s, 1 s for energy abilities)
--   * per second of the periodic part (amount over time / duration)
--   * per mana ((direct + over time) / mana cost), shown as "x2.5"
--   * per cast (direct + over time), spellbook only
--
-- The client has no API for heal or damage amounts, so they are read from the spell description
-- text. The parser understands the English and French wordings.
--
-- Four options (infobulles / grimoire, soins / dégâts): /manainsight, or the AddOns options panel.
-- /manainsight <option> [on|off] toggles one from chat; /manainsight report opens a copyable
-- report of the last spell shown in a tooltip, for bug reports.

local addonName, ns = ...

local L = {
	title = "Mana Insight",
	healPerSecond = "Healing/s",
	healPerMana = "Healing per mana",
	healPerCast = "Healing per cast",
	damagePerCast = "Damage per cast",
	damagePerSecond = "Damage/s",
	damagePerMana = "Damage per mana",
	healTooltip = "Extended healing tooltips",
	healBook = "Healing stats in the spellbook",
	damageTooltip = "Extended damage tooltips",
	damageBook = "Damage stats in the spellbook",
	help = {
		"/mins: options panel",
		"/mins <option> [on|off]: turns an option on or off",
		"/mins report: details of the last spell shown in a tooltip, to copy into a bug report",
	},
	state = "Current state:",
	noSpell = "Hover a spell first (a tooltip option must be on).",
	reportReady = "Report opened: Ctrl+C copies it.",
	reportTitle = "Mana Insight report",
}
if GetLocale and GetLocale() == "frFR" then
	L.healPerSecond = "Soins/s"
	L.healPerMana = "Soins par mana"
	L.healPerCast = "Soins par lancer"
	L.damagePerCast = "D\195\169g\195\162ts par lancer"
	L.damagePerSecond = "D\195\169g\195\162ts/s"
	L.damagePerMana = "D\195\169g\195\162ts par mana"
	L.healTooltip = "Infobulles de soins \195\169tendues"
	L.healBook = "Stats de soins dans le grimoire"
	L.damageTooltip = "Infobulles de d\195\169g\195\162ts \195\169tendues"
	L.damageBook = "Stats de d\195\169g\195\162ts dans le grimoire"
	L.help = {
		"/mins : panneau d'options",
		"/mins <option> [on|off] : active ou d\195\169sactive une option",
		"/mins report : d\195\169tails du dernier sort affich\195\169 dans une infobulle, \195\160 copier dans un rapport de bug",
	}
	L.state = "\195\137tat actuel :"
	L.noSpell = "Survolez d'abord un sort (une option d'infobulle doit \195\170tre active)."
	L.reportReady = "Rapport ouvert : Ctrl+C le copie."
	L.reportTitle = "Rapport Mana Insight"
end

local MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0
local ENERGY = (Enum and Enum.PowerType and Enum.PowerType.Energy) or 3

local function IsSecret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

local function Debug(err)
	if ManaInsight_Debug then
		print("|cffff6060ManaInsight:|r " .. tostring(err))
	end
end

---------------------------------------------------------------------------------------------------
-- Options
---------------------------------------------------------------------------------------------------

local DEFAULTS = {
	healTooltip = true,
	healBook = true,
	damageTooltip = true,
	damageBook = true,
}
local OPTION_ORDER = { "healTooltip", "healBook", "damageTooltip", "damageBook" }

local refreshBook -- defined with the spellbook code
local ensureHooks -- defined after the hooks: installs only what the options ask for

local function Opt(key)
	local db = ManaInsightDB
	if type(db) == "table" and db[key] ~= nil then return db[key] end
	return DEFAULTS[key]
end

local function SetOpt(key, value)
	if type(ManaInsightDB) ~= "table" then ManaInsightDB = {} end
	ManaInsightDB[key] = value and true or false
	if ensureHooks then ensureHooks() end
	if refreshBook then refreshBook() end
end

---------------------------------------------------------------------------------------------------
-- Description parser
---------------------------------------------------------------------------------------------------

-- All patterns run against the lowercased text. Accented letters are written as UTF-8 bytes.
local RANGE = { -- "43 to 53", "43 à 53", "43-53", "43–53"
	"^%s+to%s+()%d",
	"^%s+\195\160%s+()%d",
	"^%s*%-%s*()%d",
	"^%s*\226\128\147%s*()%d",
}
local TIME = { -- unit that follows a number -> seconds
	{ "^%s*sec", 1 },
	{ "^%s*min", 60 },
	{ "^%s*s%f[%A]", 1 },
	{ "^%s*hour", 3600 },
	{ "^%s*heure", 3600 },
}
local NOT_AMOUNT_AFTER = { -- number followed by one of these is not an amount
	"^%s*%%",
	"^%s*yd", "^%s*yard", "^%s*m\195\168tre", "^%s*metre", "^%s*m%f[%A]",
	"^%s*total%s", "^%s*targets?%f[%A]", "^%s*cibles?%f[%A]", "^%s*charges?%f[%A]",
	"^%s*fois%f[%A]", "^%s*times?%f[%A]", "^%s*jumps?%f[%A]", "^%s*rebonds?%f[%A]",
	"^%s*party", "^%s*alli", "^%s*membres?%f[%A]", "^%s*members?%f[%A]",
	"^%s*stacks?%f[%A]", "^%s*applications?%f[%A]", "^%s*enem", "^%s*ennemi",
	"^%s*points? de combo", "^%s*combo%s*points?", "^%s*points? d'?combo",
	"^%s*nearby", "^%s*friendly", "^%s*autres?%f[%A]", "^%s*other",
}
local NOT_AMOUNT_BEFORE = {
	"rank%s*$", "rang%s*$", "level%s*$", "niveau%s*$",
	"level of%s*$", "skill of%s*$", "niveau de%s*$", "comp\195\169tence de%s*$", -- "skill level of 75"
}
local INTERVAL_BEFORE = { "every%s+$", "toutes les%s+$", "tous les%s+$", "chaque%s+$" }
-- A tick period with no number: "26 damage each second for 3 sec" is 26 per tick, 1 tick a second.
local EVERY_SECOND = {
	"every second", "each second", "per second",
	"toutes les secondes", "chaque seconde", "par seconde",
}

-- An amount counts only when the text says explicitly what it is. Two kinds of markers do:
--   * a verb before it, in the same sentence: "Heals the target for 45", "inflige 26",
--     "absorbing 48 damage", "Transfers 10 health" (a drain is both damage and healing);
--   * a noun right behind it: "26 Arcane damage", "180 to 194 healing", "rend 50 points de vie".
-- The verb wins ("Heals the target of 45 damage" is a heal); the nearest verb wins over earlier
-- ones. A number with no marker is not an amount ("and Health by 560", "the first 4 enemies"),
-- except "and another 91 over 21 sec", which continues the previous amount.
-- %f frontiers keep "heal" out of "health" and "rend" out of "apprend", "prend"...
local HEAL_VERB = {
	"%f[%a]heal%f[%A]", "%f[%a]heals%f[%A]", "%f[%a]healing%f[%A]", "%f[%a]healed%f[%A]",
	"%f[%a]restor", "%f[%a]regenerat",
	"%f[%a]soign", "%f[%a]rend%f[%A]", "%f[%a]rendant", "%f[%a]restaur", "r\195\169g\195\169n",
	-- A damage absorb (Power Word: Shield, Shadow Ward...) counts as healing: it saves that much health.
	"%f[%a]absorb", -- also the French "absorbe"
}
local DAMAGE_VERB = {
	"%f[%a]caus", "%f[%a]inflict", "%f[%a]inflig", "%f[%a]deal", "%f[%a]doing%f[%A]", "%f[%a]bleed",
	"%f[%a]perd", "%f[%a]los[et]", -- "perd 15 points de vie", "loses 15 health"
}
-- Verbs that take health from the target and give it to the caster: both damage and healing.
local DRAIN_VERB = {
	"%f[%a]transf", "%f[%a]drain", "%f[%a]steals?%f[%A]", "%f[%a]vole%f[%A]", -- "Transfers 10 health ... from the target"
}
-- Verbs that make the amount neither: a modifier, a conversion, damage the caster takes.
local NEITHER_VERB = {
	"%f[%a]increas", "%f[%a]augment", "%f[%a]reduc", "r\195\169dui", "%f[%a]bonus",
	"%f[%a]conver", "%f[%a]il subit", "%f[%a]elle subit",
}
local HEAL_NOUN = { "%f[%a]healing%f[%A]", "%f[%a]health%f[%A]", "points? de vie", "%f[%a]soins?%f[%A]" }
local DAMAGE_NOUN = { "damage", "d\195\169g\195\162t" }
local SELF_AFTER = { "to himself", "to herself", "to yourself", "to themselves" }
local CONTINUE = {
	"%f[%a]another%f[%A]", "%f[%a]additional", "%f[%a]then%f[%A]", "%f[%a]puis%f[%A]", "suppl\195\169mentaire",
}
-- "every 1 sec. Lasts 15 sec.": a duration given in its own sentence.
local LASTS_BEFORE = { "lasts%s+$", "dure%s+$" }
-- Number followed by a resource or a stat: "gain 3 Stamina", "+10 Intelligence" is not an amount.
local RESOURCE_AFTER = {
	"mana", "rage", "energy", "\195\169nergie", "armor", "armure",
	"stamina", "strength", "agility", "intellect", "spirit", "attack power", "spell power", "resistance",
	"endurance", "%f[%a]force", "agilit\195\169", "intelligence", "esprit", "puissance", "r\195\169sistance",
}
local MODIFIER = { "increas", "augment", "reduc", "r\195\169dui", "bonus" }
local RESURRECT = { "resurrect", "to life", "\195\160 la vie", "la vie un", "ressuscit" }

local KINDS = { "heal", "damage" }

local function FindAny(text, patterns, init)
	for i = 1, #patterns do
		if text:find(patterns[i], init) then return true end
	end
	return false
end

-- Position of the last match of any pattern, 0 when none matches.
local function LastMatch(text, patterns)
	local best = 0
	for i = 1, #patterns do
		local init = 1
		while true do
			local from, to = text:find(patterns[i], init)
			if not from then break end
			if from > best then best = from end
			init = to + 1
		end
	end
	return best
end

local function Normalize(text)
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	text = text:gsub("\194\160", " "):gsub("\226\128\175", " ")
	for _ = 1, 2 do -- thousands separators: "1,146" / "1 146"
		text = text:gsub("(%d)[ ,](%d%d%d)%f[%D]", "%1%2")
	end
	text = text:gsub("(%d),(%d)", "%1.%2") -- French decimal comma
	return text
end

-- Reads the number starting at `from`. A trailing sentence period is left alone.
local function ReadNumber(text, from)
	local _, to = text:find("^%d+", from)
	local _, fracEnd = text:find("^%.%d+", to + 1)
	to = fracEnd or to
	return tonumber(text:sub(from, to)), to
end

-- Splits the description into number tokens: { from, to, value, kind }
-- kind: "amount" (candidate heal/damage amount), "time" (duration), "interval" (tick period),
-- "skip".
local function Tokenize(text, lower)
	local tokens = {}
	local pos = 1
	while true do
		local from = text:find("%d", pos)
		if not from then break end
		local value, to = ReadNumber(text, from)

		for i = 1, #RANGE do
			local _, _, highFrom = lower:find(RANGE[i], to + 1)
			if highFrom then
				local high, highTo = ReadNumber(text, highFrom)
				value, to = (value + high) / 2, highTo
				break
			end
		end

		local before = lower:sub(math.max(1, from - 16), from - 1)
		local kind = "amount"
		for i = 1, #TIME do
			if lower:find(TIME[i][1], to + 1) then
				value = value * TIME[i][2]
				kind = FindAny(before, INTERVAL_BEFORE) and "interval" or "time"
				break
			end
		end
		if kind == "amount" and (FindAny(lower, NOT_AMOUNT_AFTER, to + 1) or FindAny(before, NOT_AMOUNT_BEFORE)) then
			kind = "skip"
		end

		tokens[#tokens + 1] = { from = from, to = to, value = value, kind = kind }
		pos = to + 1
	end
	return tokens
end

-- Position of the first match of any pattern, nil when none matches.
local function FirstMatch(text, patterns)
	local best
	for i = 1, #patterns do
		local from = text:find(patterns[i])
		if from and (not best or from < best) then best = from end
	end
	return best
end

-- What an amount is: "heal" (absorbs included), "damage", "drain" (both), or nil (see the markers above).
-- `before` is the text since the previous amount in the same sentence, `after` the text right
-- behind this one, up to the next number or the end of the clause.
local function Classify(before, after, previousKind)
	if FindAny(after:sub(1, 20), RESOURCE_AFTER) or FindAny(after, SELF_AFTER) then return nil end

	local heal, damage, neither = LastMatch(before, HEAL_VERB), LastMatch(before, DAMAGE_VERB), LastMatch(before, NEITHER_VERB)
	local drain = LastMatch(before, DRAIN_VERB)
	local nearest = math.max(heal, damage, neither, drain)
	if nearest > 0 then
		if nearest == neither then return nil end
		if nearest == drain then return "drain" end
		return nearest == heal and "heal" or "damage"
	end

	local healNoun, damageNoun = FirstMatch(after, HEAL_NOUN), FirstMatch(after, DAMAGE_NOUN)
	if healNoun and (not damageNoun or healNoun < damageNoun) then return "heal" end
	if damageNoun then return "damage" end

	if previousKind and FindAny(before, CONTINUE) then return previousKind end
	return nil
end

local function NewTotals()
	return { direct = 0, hotTotal = 0, hotPerSecond = 0 }
end

-- Weapon damage: "75% of weapon damage", "25 points de dégâts en plus des dégâts normaux de votre arme".
-- The apostrophe may be straight or curly (UTF-8 bytes 226 128 153).
local WEAPON_PHRASE = {
	"weapon damage",
	"damage of your weapons?",
	"damage from your weapons?",
	"d\195\169g\195\162ts normaux de votre arme",
	"d\195\169g\195\162ts normaux de l['\226\128\153]+arme",
	"d\195\169g\195\162ts de l['\226\128\153]+arme",
	"d\195\169g\195\162ts d['\226\128\153]+arme",
	"d\195\169g\195\162ts de votre arme",
	"d\195\169g\195\162ts de vos armes",
	"d\195\169g\195\162ts des armes",
}
local BOTH_HANDS = { "deux armes", "both weapons", "your weapons", "vos armes", "des armes", "weapons" }
local OFF_HAND = { "main gauche", "off%-?%s?hand" }
local EACH_HAND = { "chacune", "chaque arme", "chaque main", "with each", "each weapon", "each hand" }

-- Returns { mult = fraction of the weapon damage, hand = "main" | "off" | "both", each = flat
-- amounts are given per weapon }, or nil when the spell does not deal weapon damage.
local function ParseWeapon(lower)
	local start
	for i = 1, #WEAPON_PHRASE do
		local from = lower:find(WEAPON_PHRASE[i])
		if from and (not start or from < start) then start = from end
	end
	if not start then return end

	local window = lower:sub(math.max(1, start - 40), start - 1)
	window = window:match("^.*%.%s(.*)$") or window -- stay in the same sentence
	if FindAny(window, MODIFIER) then return end -- "increases weapon damage by..." is not an attack

	local percent = window:match("(%d+%.?%d*)%s*%%[^%d]*$")
	local weapon = { mult = percent and tonumber(percent) / 100 or 1, each = FindAny(lower, EACH_HAND) }
	if FindAny(lower, BOTH_HANDS) then
		weapon.hand = "both"
	elseif FindAny(lower, OFF_HAND) then
		weapon.hand = "off"
	else
		weapon.hand = "main"
	end
	return weapon
end

-- Returns { heal = totals, damage = totals }, totals = direct amount, total amount over time,
-- amount over time per second.
-- Finishers list one row per combo point count ("3 points: 324-385 damage"). Only the highest
-- row (max combo points) is kept, without its "N points:" prefix.
local function KeepMaxComboRow(text)
	local rows, best, bestN = {}, nil, -1
	for line in (text .. "\n"):gmatch("(.-)\r?\n") do
		local n, rest = line:match("^%s*(%d+)%s*points?%s*:%s*(.*)$")
		if n then
			n = tonumber(n)
			if n > bestN then best, bestN = rest, n end
			rows[#rows + 1] = false
		else
			rows[#rows + 1] = line
		end
	end
	if not best then return text end
	local out, placed = {}, false
	for _, line in ipairs(rows) do
		if line then
			out[#out + 1] = line
		elseif not placed then
			out[#out + 1] = "\1" .. best -- \1 marks where the row starts (see ParseDescription)
			placed = true
		end
	end
	return table.concat(out, "\n")
end

local function ParseDescription(description)
	local text = KeepMaxComboRow(Normalize(description))
	-- ASCII-only lowercase: string.lower can mangle UTF-8 bytes depending on the C locale.
	local lower = text:gsub("[A-Z]", function(c) return string.char(c:byte() + 32) end)
	local tokens = Tokenize(text, lower)

	local totals = { heal = NewTotals(), damage = NewTotals() }
	local previousEnd = 0 -- end of the previous amount
	local previousKind

	for i = 1, #tokens do
		local token = tokens[i]
		if token.kind == "amount" then
			local nextToken = tokens[i + 1]
			-- The intro of a combo-point table ("damage is increased by attack power:") is not a modifier of its rows.
			local before = lower:sub(previousEnd + 1, token.from - 1):match("[^\1]*$")
			before = before:match("^.*%.%s(.*)$") or before -- same sentence only
			local after = lower:sub(token.to + 1, math.min(token.to + 48, nextToken and nextToken.from - 1 or #lower))
			after = after:match("^[^%.,;]*") -- same clause only

			local kind = Classify(before, after, previousKind)
			if kind then
				-- A duration in the same sentence, before the next amount, makes it an amount over time.
				local interval, duration, durationFrom
				for j = i + 1, #tokens do
					local follower = tokens[j]
					if follower.kind == "amount" then break end
					if text:sub(token.to + 1, follower.from - 1):find("%.%s+%u") then break end
					if follower.kind == "interval" then
						interval = interval or follower.value
					elseif follower.kind == "time" and not duration then
						duration, durationFrom = follower.value, follower.from
					end
				end
				if interval and interval <= 0 then interval = nil end
				-- "each second" between the amount and the duration (or right after the amount).
				local between = durationFrom and lower:sub(token.to + 1, durationFrom - 1) or after
				if not interval and FindAny(between, EVERY_SECOND) then interval = 1 end
				-- "86 damage every 1 sec. Lasts 15 sec.": the duration has its own sentence.
				if interval and not duration then
					for j = i + 1, #tokens do
						local follower = tokens[j]
						if follower.kind == "amount" then break end
						if follower.kind == "time"
							and FindAny(lower:sub(math.max(1, follower.from - 12), follower.from - 1), LASTS_BEFORE) then
							duration = follower.value
							break
						end
					end
				end

				local targets = kind == "drain" and KINDS or { kind } -- a drain counts on both sides
				for k = 1, #targets do
					local t = totals[targets[k]]
					if duration and duration > 0 then
						-- "94 every 2 seconds for 10 sec" is a per-tick amount.
						local total = interval and token.value * duration / interval or token.value
						t.hotTotal = t.hotTotal + total
						t.hotPerSecond = t.hotPerSecond + total / duration
					elseif interval then
						t.hotPerSecond = t.hotPerSecond + token.value / interval -- unknown duration: no total
					else
						t.direct = t.direct + token.value
					end
				end
			end

			previousEnd, previousKind = token.to, kind
		end
	end

	-- Resurrections bring a player back "with N health": not a heal.
	if FindAny(lower, RESURRECT) then totals.heal = NewTotals() end

	totals.weapon = ParseWeapon(lower)
	return totals
end

-- Average damage of one swing of each hand, from the character sheet (gear, attack power and
-- damage modifiers included). Returns mainHand, offHand; a hand without weapon is nil.
local function GetWeaponAverages()
	if not UnitDamage then return end
	local minMain, maxMain, minOff, maxOff = UnitDamage("player")
	if type(minMain) ~= "number" or type(maxMain) ~= "number" or IsSecret(minMain) or IsSecret(maxMain) then return end
	local main = (minMain + maxMain) / 2

	local off
	local hasOff
	if OffhandHasWeapon then
		hasOff = OffhandHasWeapon()
	else
		hasOff = select(2, UnitAttackSpeed("player")) ~= nil
	end
	if hasOff and type(minOff) == "number" and type(maxOff) == "number" and not IsSecret(minOff) and not IsSecret(maxOff) then
		off = (minOff + maxOff) / 2
	end
	return main, off
end

-- Adds the weapon part to the direct damage.
local function ApplyWeapon(totals, weapon)
	local main, off = GetWeaponAverages()
	if not main then return end

	local amount, hits
	if weapon.hand == "main" then
		amount, hits = main, 1
	elseif weapon.hand == "off" then
		amount, hits = off, off and 1 or 0
	else
		amount = main + (off or 0)
		hits = off and 2 or 1
	end
	if not amount or hits == 0 then return end

	local t = totals.damage
	if weapon.each then t.direct = t.direct * hits end -- "plus 36 with each weapon"
	t.direct = t.direct + weapon.mult * amount
end

---------------------------------------------------------------------------------------------------
-- Spell data
---------------------------------------------------------------------------------------------------

local function GetDescription(spellID, data)
	local description
	if C_Spell and C_Spell.GetSpellDescription then
		description = C_Spell.GetSpellDescription(spellID)
	elseif GetSpellDescription then
		description = GetSpellDescription(spellID)
	end
	if type(description) == "string" and not IsSecret(description) and description ~= "" then
		return description
	end

	-- Description not loaded yet: use the longest line of the tooltip itself.
	local lines = data and data.lines
	if type(lines) ~= "table" or IsSecret(lines) then return nil end
	local longest
	for i = 2, #lines do
		local line = lines[i]
		local left = type(line) == "table" and line.leftText
		if type(left) == "string" and not IsSecret(left) and (not longest or #left > #longest) then
			longest = left
		end
	end
	return longest
end

local function GetCastSeconds(spellID)
	local castTime
	if C_Spell and C_Spell.GetSpellInfo then
		local info = C_Spell.GetSpellInfo(spellID)
		castTime = info and info.castTime
	elseif GetSpellInfo then
		castTime = select(4, GetSpellInfo(spellID))
	end
	if type(castTime) ~= "number" or IsSecret(castTime) then return 0 end
	return castTime / 1000
end

-- Cost of the spell in the given power type, 0 when it costs none.
local function GetPowerCost(spellID, powerType)
	local costs
	if C_Spell and C_Spell.GetSpellPowerCost then
		costs = C_Spell.GetSpellPowerCost(spellID)
	elseif GetSpellPowerCost then
		costs = GetSpellPowerCost(spellID)
	end
	if type(costs) ~= "table" then return 0 end
	for i = 1, #costs do
		local entry = costs[i]
		if entry.type == powerType and type(entry.cost) == "number" and entry.cost > 0 then
			return entry.cost
		end
	end
	return 0
end

local function GetManaCost(spellID)
	return GetPowerCost(spellID, MANA)
end

-- A spell holds the global cooldown for at least this long, so a cast never takes less: 1 s for
-- energy abilities (rogues, cat form), 1.5 s for the others. Instant spells divide by it.
local function GetCastOrCooldownSeconds(spellID)
	local gcd = GetPowerCost(spellID, ENERGY) > 0 and 1 or 1.5
	return math.max(GetCastSeconds(spellID), gcd)
end

-- Profession recipes (trainer, profession window) are spells whose description is the crafted
-- item's text: "Use: Restores 294 health over 21 sec." That is the item's effect, not something
-- the spell does, so recipes get no stats. Compared without spaces or ASCII case: "Utiliser :".
local function Squash(text)
	return (text:gsub("%s", ""):gsub("[A-Z]", function(c) return string.char(c:byte() + 32) end))
end
local ITEM_TRIGGERS = {}
for _, trigger in ipairs({
	"Use:", "Equip:", "Chance on hit:",
	"Utiliser :", "\195\137quip\195\169 :", "Chances quand vous touchez :",
}) do
	ITEM_TRIGGERS[#ITEM_TRIGGERS + 1] = Squash(trigger)
end
for _, name in ipairs({ "ITEM_SPELL_TRIGGER_ONUSE", "ITEM_SPELL_TRIGGER_ONEQUIP", "ITEM_SPELL_TRIGGER_ONPROC" }) do
	local trigger = _G[name] -- the client's own words, in its language
	if type(trigger) == "string" and trigger ~= "" then ITEM_TRIGGERS[#ITEM_TRIGGERS + 1] = Squash(trigger) end
end

local function IsItemText(description)
	local head = Squash(Normalize(description):sub(1, 60))
	for i = 1, #ITEM_TRIGGERS do
		local trigger = ITEM_TRIGGERS[i]
		if head:sub(1, #trigger) == trigger then return true end
	end
	return false
end

-- `wanted` = { heal = boolean, damage = boolean }.
-- Returns { heal = stats, damage = stats } (only the wanted kinds the spell has), or nil.
-- stats = { directPerSecond, hotPerSecond, ratio, perCast }; each is nil when it does not apply.
local function ComputeStats(spellID, data, wanted)
	if type(spellID) ~= "number" or IsSecret(spellID) then return end
	if not (wanted.heal or wanted.damage) then return end

	local description = GetDescription(spellID, data)
	if not description or IsItemText(description) then return end

	local totals = ParseDescription(description)
	if totals.weapon and wanted.damage then
		local ok, err = pcall(ApplyWeapon, totals, totals.weapon)
		if not ok then Debug(err) end
	end
	local castSeconds, mana = GetCastOrCooldownSeconds(spellID), GetManaCost(spellID)

	local result
	for _, kind in ipairs(KINDS) do
		local t = totals[kind]
		local total = t.direct + t.hotTotal
		if wanted[kind] and (t.direct > 0 or total > 0 or t.hotPerSecond > 0) then
			result = result or {}
			result[kind] = {
				directPerSecond = (t.direct > 0 and castSeconds > 0) and t.direct / castSeconds or nil,
				hotPerSecond = t.hotPerSecond > 0 and t.hotPerSecond or nil,
				ratio = (mana > 0 and total > 0) and total / mana or nil,
				perCast = total > 0 and total or nil,
			}
		end
	end
	return result
end

local function FormatRatio(ratio)
	return string.format(ratio < 1 and "x%.2f" or "x%.1f", ratio)
end

-- Exposed on the addon's private table for the offline tests (tests/run.lua).
if type(ns) == "table" then
	ns.ParseDescription = ParseDescription
	ns.ComputeStats = ComputeStats
	ns.FormatRatio = FormatRatio
end

---------------------------------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------------------------------

local TOOLTIP_STYLE = {
	heal = { cast = "healPerCast", second = "healPerSecond", ratio = "healPerMana", r = 0.4, g = 1, b = 0.6 },
	damage = { cast = "damagePerCast", second = "damagePerSecond", ratio = "damagePerMana", r = 1, g = 0.6, b = 0.4 },
}

local function AddStats(tooltip, spellID, data)
	local stats = ComputeStats(spellID, data, { heal = Opt("healTooltip"), damage = Opt("damageTooltip") })
	if not stats then return end

	for _, kind in ipairs(KINDS) do
		local s, style = stats[kind], TOOLTIP_STYLE[kind]
		if s then
			if s.perCast then
				tooltip:AddDoubleLine(L[style.cast], string.format("%.0f", s.perCast), style.r, style.g, style.b, 1, 1, 1)
			end
			if s.directPerSecond or s.hotPerSecond then
				local perSecond = (s.directPerSecond or 0) + (s.hotPerSecond or 0)
				tooltip:AddDoubleLine(L[style.second], string.format("%.1f", perSecond), style.r, style.g, style.b, 1, 1, 1)
			end
			if s.ratio then
				tooltip:AddDoubleLine(L[style.ratio], FormatRatio(s.ratio), style.r, style.g, style.b, 1, 1, 1)
			end
		end
	end
end

-- Inside instances and in combat the client can hand out secret values; any operation on one
-- raises an error. The tooltip is then simply left untouched.
local lastSpellID, lastSpellData -- last spell shown in a tooltip, for /manainsight report

local function SafeAddStats(tooltip, spellID, data)
	if not tooltip or not tooltip.AddDoubleLine then return end
	if tooltip.IsForbidden and tooltip:IsForbidden() then return end
	if type(spellID) == "number" and not IsSecret(spellID) then
		lastSpellID, lastSpellData = spellID, data
	end
	local ok, err = pcall(AddStats, tooltip, spellID, data)
	if not ok then Debug(err) end
end

-- Hooks run our code inside Blizzard's call chains, so they are installed only when an option
-- needs them (a disabled feature leaves no hook behind after a /reload).
local tooltipHooked = false

local function HookTooltips()
if tooltipHooked then return end
tooltipHooked = true
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
	and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Spell
	and type(GameTooltip.GetPrimaryTooltipData) == "function" then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell, function(tooltip, data)
		if type(data) ~= "table" or IsSecret(data) then return end
		SafeAddStats(tooltip, data.id, data)
	end)
else
	-- Clients that still build spell tooltips through the legacy script.
	local function OnTooltipSetSpell(tooltip)
		local _, spellID = tooltip:GetSpell()
		SafeAddStats(tooltip, spellID)
	end
	for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
		if tooltip and tooltip:HasScript("OnTooltipSetSpell") then
			tooltip:HookScript("OnTooltipSetSpell", OnTooltipSetSpell)
		end
	end
end
end

---------------------------------------------------------------------------------------------------
-- Spellbook
---------------------------------------------------------------------------------------------------

-- Where the stats text sits on a spellbook entry: point, relative point, x, y.
-- Anchored by the bottom so the last lines stay put whatever the number of lines.
-- The text is left-justified from the left edge, so widening the block never moves the text.
local BOOK_ANCHOR = { "BOTTOMLEFT", "RIGHT", -70, -30 } -- modern spellbook (entry = icon + name)
local LEGACY_BOOK_ANCHOR = { "BOTTOMLEFT", "RIGHT", 52, -16 } -- classic spellbook (entry = icon button only)
local BOOK_TEXT_WIDTH = 120 -- width of the text block: wide enough that a line never wraps
local BOOK_FONT = "GameFontHighlightSmall"
local BOOK_STYLE = {
	heal = { color = "|cff66ff99", prefix = "H" },
	damage = { color = "|cffff9966", prefix = "D" }, -- light orange, lifted by the outline
}

-- Kept in our own tables so nothing is written onto Blizzard's frames.
local bookTexts = setmetatable({}, { __mode = "k" })
local bookSpells = setmetatable({}, { __mode = "k" })
local bookAnchors = setmetatable({}, { __mode = "k" })

local function UpdateBookEntry(frame, spellID, anchor)
	bookAnchors[frame] = anchor
	bookSpells[frame] = type(spellID) == "number" and not IsSecret(spellID) and spellID or nil

	local ok, stats = pcall(ComputeStats, spellID, nil, { heal = Opt("healBook"), damage = Opt("damageBook") })
	local text = bookTexts[frame]
	if not ok or not stats then
		if text then text:Hide() end
		return
	end

	if not text then
		text = frame:CreateFontString(nil, "OVERLAY", BOOK_FONT)
		-- Fixed width + left justification: the right edge stays where it was and the lines
		-- start at the same x on every entry.
		-- Thin black outline: readable on both the light centre and the dark edges of the parchment.
		local fontObject = _G[BOOK_FONT]
		if fontObject and fontObject.GetFont then
			local fontPath, fontSize = fontObject:GetFont()
			if fontPath then text:SetFont(fontPath, fontSize, "OUTLINE") end
		end
		text:SetWidth(BOOK_TEXT_WIDTH)
		text:SetJustifyH("LEFT")
		text:SetPoint(anchor[1], frame, anchor[2], anchor[3], anchor[4])
		bookTexts[frame] = text
	end

	local lines = {}
	for _, kind in ipairs(KINDS) do
		local s, style = stats[kind], BOOK_STYLE[kind]
		if s then
			local c, p = style.color, style.prefix
			if s.perCast then
				lines[#lines + 1] = c .. p .. "PC :|r " .. string.format("%.0f", s.perCast)
			end
			if s.directPerSecond or s.hotPerSecond then
				lines[#lines + 1] = c .. p .. "PS :|r " .. string.format("%.1f", (s.directPerSecond or 0) + (s.hotPerSecond or 0))
			end
			if s.ratio then
				lines[#lines + 1] = c .. p .. "PM :|r " .. FormatRatio(s.ratio)
			end
		end
	end
	text:SetText(table.concat(lines, "\n"))
	text:Show()
end

refreshBook = function()
	for frame, spellID in pairs(bookSpells) do
		if frame:IsVisible() then
			UpdateBookEntry(frame, spellID, bookAnchors[frame] or BOOK_ANCHOR)
		end
	end
end

-- Modern spellbook (PlayerSpellsFrame): every entry is a SpellBookItemMixin frame.
local function UpdateModernEntry(frame)
	local info = frame.spellBookItemInfo
	if type(info) ~= "table" and frame.slotIndex and C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
		info = C_SpellBook.GetSpellBookItemInfo(frame.slotIndex, frame.spellBank)
	end
	UpdateBookEntry(frame, type(info) == "table" and info.spellID or nil, BOOK_ANCHOR)
end

local function RefreshModernBook()
	local book = PlayerSpellsFrame and PlayerSpellsFrame.SpellBookFrame
	if book and book.ForEachDisplayedSpell then
		book:ForEachDisplayedSpell(function(frame) pcall(UpdateModernEntry, frame) end)
	end
end

-- Classic spellbook (SpellBookFrame): SpellButton1..12.
local function UpdateLegacyEntry(button)
	local bookType = SpellBookFrame and SpellBookFrame.bookType
	if bookType and bookType ~= "spell" then
		UpdateBookEntry(button, nil, LEGACY_BOOK_ANCHOR)
		return
	end
	local slot = SpellBook_GetSpellBookSlot and SpellBook_GetSpellBookSlot(button)
	local spellID
	if slot and GetSpellBookItemInfo then
		local _, id = GetSpellBookItemInfo(slot, bookType or "spell")
		spellID = id
	elseif slot and C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
		local info = C_SpellBook.GetSpellBookItemInfo(slot, Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0)
		spellID = info and info.spellID
	end
	UpdateBookEntry(button, spellID, LEGACY_BOOK_ANCHOR)
end

local modernHooked, legacyHooked = false, false

local function HookSpellbook()
	if not hooksecurefunc then return end

	if not modernHooked and type(SpellBookItemMixin) == "table" and SpellBookItemMixin.UpdateVisuals then
		modernHooked = true
		-- Entries are created from this mixin after the hook, so they all carry it.
		hooksecurefunc(SpellBookItemMixin, "UpdateVisuals", function(frame) pcall(UpdateModernEntry, frame) end)
		-- Entries that already existed are refreshed whenever the page is rebuilt or shown.
		pcall(function()
			local book = PlayerSpellsFrame.SpellBookFrame
			book:HookScript("OnShow", RefreshModernBook)
			book.PagedSpellsFrame:RegisterCallback(PagedContentFrameBaseMixin.Event.OnUpdate, RefreshModernBook, bookTexts)
		end)
		pcall(RefreshModernBook)
	end

	if not legacyHooked and type(SpellButton_UpdateButton) == "function" then
		legacyHooked = true
		hooksecurefunc("SpellButton_UpdateButton", function(button) pcall(UpdateLegacyEntry, button) end)
	end
end

-- Saved variables are only known once our ADDON_LOADED has fired.
local dbReady = false

ensureHooks = function()
	if not dbReady then return end
	if Opt("healTooltip") or Opt("damageTooltip") then HookTooltips() end
	if Opt("healBook") or Opt("damageBook") then HookSpellbook() end
end

---------------------------------------------------------------------------------------------------
-- Options panel and slash command
---------------------------------------------------------------------------------------------------

local optionsPanel, settingsCategory
local checkboxes = {}

local function BuildOptions()
	if optionsPanel then return end
	local panel = CreateFrame("Frame")
	panel.name = L.title

	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText(L.title)

	for i, key in ipairs(OPTION_ORDER) do
		local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
		check:SetPoint("TOPLEFT", 16, -44 - (i - 1) * 30)
		check:SetScript("OnClick", function(self) SetOpt(key, self:GetChecked()) end)
		local label = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		label:SetPoint("LEFT", check, "RIGHT", 4, 0)
		label:SetText(L[key])
		checkboxes[key] = check
	end

	panel:SetScript("OnShow", function()
		for key, check in pairs(checkboxes) do check:SetChecked(Opt(key)) end
	end)
	optionsPanel = panel

	if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
		settingsCategory = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
		Settings.RegisterAddOnCategory(settingsCategory)
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(panel)
	end
end

local function OpenOptions()
	if not optionsPanel then return false end
	if settingsCategory and Settings and Settings.OpenToCategory then
		local id = settingsCategory.GetID and settingsCategory:GetID() or settingsCategory
		return pcall(Settings.OpenToCategory, id)
	elseif InterfaceOptionsFrame_OpenToCategory then
		InterfaceOptionsFrame_OpenToCategory(optionsPanel)
		InterfaceOptionsFrame_OpenToCategory(optionsPanel) -- first call only opens the frame
		return true
	end
	return false
end

---------------------------------------------------------------------------------------------------
-- Report (/manainsight report): everything needed to turn a wrong number into a test fixture
---------------------------------------------------------------------------------------------------

local function StripColors(text)
	return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function BuildReport(spellID, data)
	local out = {}
	local function Add(...) out[#out + 1] = string.format(...) end

	local name, version
	if C_Spell and C_Spell.GetSpellName then
		name = C_Spell.GetSpellName(spellID)
	elseif GetSpellInfo then
		name = GetSpellInfo(spellID)
	end
	local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	if getMetadata then version = getMetadata(addonName, "Version") end

	Add("Mana Insight %s, %s", tostring(version), GetLocale and GetLocale() or "?")
	Add("Spell: %s (spell=%d)", tostring(name), spellID)
	Add("Cast time: %.2f s (per second uses %.2f s), mana: %d", GetCastSeconds(spellID),
		GetCastOrCooldownSeconds(spellID), GetManaCost(spellID))

	local description = GetDescription(spellID, data)
	Add("")
	Add("Description:")
	Add("%s", description and StripColors(description) or "(none)")
	Add("")

	if description then
		local totals = ParseDescription(description)
		for _, kind in ipairs(KINDS) do
			local t = totals[kind]
			Add("Parsed %s: direct %.1f, over time %.1f (%.1f/s)", kind, t.direct, t.hotTotal, t.hotPerSecond)
		end
		local weapon = totals.weapon
		if weapon then
			local main, off = GetWeaponAverages()
			Add("Weapon: %.0f%% of %s hand%s, averages main %s, off %s", weapon.mult * 100, weapon.hand,
				weapon.each and " (each)" or "", tostring(main), tostring(off))
		end
	end

	local stats = ComputeStats(spellID, data, { heal = true, damage = true })
	for _, kind in ipairs(KINDS) do
		local s = stats and stats[kind]
		if s then
			local perSecond = (s.directPerSecond or s.hotPerSecond) and (s.directPerSecond or 0) + (s.hotPerSecond or 0)
			Add("Shown %s: per cast %s, per second %s, per mana %s", kind,
				s.perCast and string.format("%.0f", s.perCast) or "-",
				perSecond and string.format("%.1f", perSecond) or "-",
				s.ratio and FormatRatio(s.ratio) or "-")
		end
	end
	if not stats then Add("Shown: nothing") end
	return table.concat(out, "\n")
end

local REPORT_FRAME_NAME = "ManaInsightReportFrame"
local reportFrame

-- A movable window with the report in a multi-line edit box, selected so Ctrl+C copies it
-- (chat text cannot be copied).
local function ShowReportWindow(text)
	if not reportFrame then
		local frame = CreateFrame("Frame", REPORT_FRAME_NAME, UIParent, "BasicFrameTemplateWithInset")
		frame:SetSize(520, 360)
		frame:SetPoint("CENTER")
		frame:SetFrameStrata("DIALOG")
		frame:SetMovable(true)
		frame:EnableMouse(true)
		frame:RegisterForDrag("LeftButton")
		frame:SetScript("OnDragStart", frame.StartMoving)
		frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
		if frame.TitleText then frame.TitleText:SetText(L.reportTitle) end

		local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
		scroll:SetPoint("TOPLEFT", 12, -32)
		scroll:SetPoint("BOTTOMRIGHT", -32, 12)

		local edit = CreateFrame("EditBox", nil, scroll)
		edit:SetMultiLine(true)
		edit:SetAutoFocus(false)
		edit:SetFontObject(ChatFontNormal)
		edit:SetWidth(470)
		edit:SetScript("OnEscapePressed", function() frame:Hide() end)
		scroll:SetScrollChild(edit)

		frame.edit = edit
		if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, REPORT_FRAME_NAME) end
		reportFrame = frame
	end
	reportFrame.edit:SetText(text)
	reportFrame:Show()
	reportFrame.edit:SetFocus()
	reportFrame.edit:HighlightText()
end

local function Report()
	if not lastSpellID then
		print("|cff66ff99" .. L.title .. "|r " .. L.noSpell)
		return
	end
	local ok, text = pcall(BuildReport, lastSpellID, lastSpellData)
	if not ok then
		print("|cffff6060ManaInsight:|r " .. tostring(text))
		return
	end
	if pcall(ShowReportWindow, text) then
		print("|cff66ff99" .. L.title .. "|r " .. L.reportReady)
	else
		for line in (text .. "\n"):gmatch("(.-)\n") do print(line) end -- no window: chat it is
	end
end

---------------------------------------------------------------------------------------------------
-- Slash command
---------------------------------------------------------------------------------------------------

local OPTION_BY_NAME = {} -- "healtooltip" -> "healTooltip"
for _, key in ipairs(OPTION_ORDER) do OPTION_BY_NAME[key:lower()] = key end
local ON_WORDS = { on = true, ["1"] = true, ["true"] = true, oui = true }
local OFF_WORDS = { off = true, ["0"] = true, ["false"] = true, non = true }

local function PrintOption(key)
	print(string.format("  %s (%s): %s", L[key], key:lower(), Opt(key) and "ON" or "OFF"))
end

local function PrintHelp()
	print("|cff66ff99" .. L.title .. "|r")
	for _, line in ipairs(L.help) do print("  " .. line) end
	print(L.state)
	for _, key in ipairs(OPTION_ORDER) do PrintOption(key) end
end

local function SlashCommand(msg)
	local command, value = (msg or ""):lower():match("^%s*(%S*)%s*(%S*)")
	if command == "" then
		if not OpenOptions() then PrintHelp() end
		return
	end
	if command == "report" then
		Report()
		return
	end

	local key = OPTION_BY_NAME[command]
	local enabled
	if key and value == "" then
		enabled = not Opt(key)
	elseif key and ON_WORDS[value] then
		enabled = true
	elseif key and OFF_WORDS[value] then
		enabled = false
	else
		PrintHelp()
		return
	end
	SetOpt(key, enabled)
	if optionsPanel and optionsPanel:IsShown() and checkboxes[key] then checkboxes[key]:SetChecked(enabled) end
	PrintOption(key)
end

SLASH_MANAINSIGHT1 = "/manainsight"
SLASH_MANAINSIGHT2 = "/mins"
SlashCmdList["MANAINSIGHT"] = SlashCommand

if type(ns) == "table" then
	ns.SlashCommand = SlashCommand
	ns.BuildReport = BuildReport
end

---------------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------------

if CreateFrame then
	local events = CreateFrame("Frame")
	events:RegisterEvent("ADDON_LOADED")
	events:RegisterEvent("PLAYER_LOGIN")
	-- Descriptions load asynchronously: refresh the visible entries when one arrives.
	pcall(events.RegisterEvent, events, "SPELL_TEXT_UPDATE")
	-- Diagnostics: the client names the protected function behind an "action blocked" popup.
	pcall(events.RegisterEvent, events, "ADDON_ACTION_FORBIDDEN")
	pcall(events.RegisterEvent, events, "ADDON_ACTION_BLOCKED")
	events:SetScript("OnEvent", function(_, event, arg1, arg2)
		if event == "ADDON_ACTION_FORBIDDEN" or event == "ADDON_ACTION_BLOCKED" then
			if arg1 == addonName then
				local okStack, stack = pcall(debugstack)
				stack = okStack and tostring(stack) or "?"
				print(string.format("|cffff6060ManaInsight:|r %s -> %s", event, tostring(arg2)))
				print(stack)
				-- Also kept in the saved variables (written at /reload or logout).
				if type(ManaInsightDB) ~= "table" then ManaInsightDB = {} end
				ManaInsightDB.lastBlocked = { event = event, func = tostring(arg2), stack = stack }
			end
			return
		end
		if event == "SPELL_TEXT_UPDATE" then
			refreshBook()
			return
		end
		if event == "ADDON_LOADED" and arg1 == addonName then
			if type(ManaInsightDB) ~= "table" then ManaInsightDB = {} end
			local ok, err = pcall(BuildOptions)
			if not ok then Debug(err) end
			dbReady = true
		end
		ensureHooks() -- other addons (Blizzard_PlayerSpells...) may load later
	end)
end
