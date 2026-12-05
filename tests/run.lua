-- Offline tests for the Mana Insight description parser.
-- Run from the repository root with Lua 5.1 (the WoW version):
--   lua tests/run.lua
-- or, without a Lua install:
--   uv run tests/lua.py tests/run.lua
--
-- Locales in SUPPORTED must pass. The others are run too and reported as "pending" (not a
-- failure), so the list shows which languages the parser still has to learn.

local SUPPORTED = { enUS = true, frFR = true }
local LOCALE_ORDER = { "enUS", "frFR", "esES", "deDE", "ptBR", "ruRU", "koKR", "zhCN" }

local root = (arg and arg[0] and arg[0]:match("^(.*)[/\\]tests[/\\][^/\\]*$")) or "."
local function path(p) return root .. "/" .. p end

-- Minimal client API: just what ComputeStats needs, fed from the current fixture.
local current
C_Spell = {
	GetSpellDescription = function() return current.description end,
	GetSpellInfo = function() return { castTime = current.castTime } end,
	GetSpellPowerCost = function() return { { type = current.powerType or 0, cost = current.mana } } end,
}
SlashCmdList = {}

local chunk = assert(loadfile(path("ManaInsight.lua")))
local ns = {}
chunk("ManaInsight", ns)
assert(ns.ComputeStats, "ManaInsight.lua does not expose ComputeStats on its private table")

local fixtures = assert(loadfile(path("tests/fixtures.lua")))()

local function Format(s)
	if not s then return nil end
	local perSecond
	if s.directPerSecond or s.hotPerSecond then
		perSecond = string.format("%.1f", (s.directPerSecond or 0) + (s.hotPerSecond or 0))
	end
	return {
		perCast = s.perCast and string.format("%.0f", s.perCast),
		perSecond = perSecond,
		ratio = s.ratio and ns.FormatRatio(s.ratio),
	}
end

-- Returns a list of mismatch messages (empty when everything matches).
local function Check(fixture, description)
	current = { description = description, castTime = fixture.castTime, mana = fixture.mana }
	local ok, stats = pcall(ns.ComputeStats, fixture.spellID, nil, { heal = true, damage = true })
	if not ok then return { "error: " .. tostring(stats) } end
	stats = stats or {}

	local problems = {}
	for _, kind in ipairs({ "heal", "damage" }) do
		local want, got = fixture.expect[kind], Format(stats[kind])
		if want and not got then
			problems[#problems + 1] = kind .. ": not detected"
		elseif got and not want then
			problems[#problems + 1] = string.format("%s: unexpected (per cast %s)", kind, tostring(got.perCast))
		elseif want then
			for _, field in ipairs({ "perCast", "perSecond", "ratio" }) do
				if want[field] ~= got[field] then
					problems[#problems + 1] = string.format("%s.%s: expected %s, got %s",
						kind, field, tostring(want[field]), tostring(got[field]))
				end
			end
		end
	end
	return problems
end

local passed, failed, pending, newlyPassing = 0, 0, 0, {}
for _, fixture in ipairs(fixtures) do
	print(fixture.name)
	for _, locale in ipairs(LOCALE_ORDER) do
		local description = fixture.locales[locale]
		if description then
			local problems = Check(fixture, description)
			local status
			if #problems == 0 then
				if SUPPORTED[locale] then
					status, passed = "ok     ", passed + 1
				else
					status = "ok*    "
					newlyPassing[locale] = true
				end
			elseif SUPPORTED[locale] then
				status, failed = "FAIL   ", failed + 1
			else
				status, pending = "pending", pending + 1
			end
			print(string.format("  %s %s  %s", status, locale, #problems > 0 and table.concat(problems, "; ") or ""))
		end
	end
end

-- Slash command and report (not tied to a locale).
print("Slash command and report")
local function Expect(name, condition)
	if condition then
		passed = passed + 1
		print("  ok      " .. name)
	else
		failed = failed + 1
		print("  FAIL    " .. name)
	end
end

local realPrint, printed = print, {}
print = function(text) printed[#printed + 1] = tostring(text) end
ManaInsightDB = {}
ns.SlashCommand("healtooltip off")
local afterOff = ManaInsightDB.healTooltip
ns.SlashCommand("HealTooltip")
local afterToggle = ManaInsightDB.healTooltip
ns.SlashCommand("damagebook non")
local afterFrench = ManaInsightDB.damageBook
local before = #printed
ns.SlashCommand("nonsense")
local helpLines = #printed - before
ns.SlashCommand("report") -- no spell hovered yet: a hint, no error
print = realPrint

Expect("/mins healtooltip off", afterOff == false)
Expect("/mins HealTooltip toggles back on", afterToggle == true)
Expect("/mins damagebook non", afterFrench == false)
Expect("unknown command prints the help", helpLines > 0)

current = { description = "Heals a friendly target for 307 to 353.", castTime = 2500, mana = 155 }
local okReport, report = pcall(ns.BuildReport, 2054, nil)
Expect("report builds", okReport)
Expect("report has the description", okReport and report:find("Heals a friendly target", 1, true) ~= nil)
Expect("report has the shown stats", okReport and report:find("Shown heal: per cast 330, per second 132.0, per mana x2.1", 1, true) ~= nil)
if okReport and not report:find("Shown heal: per cast 330", 1, true) then print(report) end

-- Profession recipes: the description is the crafted item's text (Cooking: Carrion Surprise, 15863).
print("Profession recipes")
local carrion = "Use: Restores 294 health over 21 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 3 Stamina for 15 min. Additionally, experience gained from kills is increased by 5%."
current = { description = carrion, castTime = 3000, mana = 0 }
Expect("Use: recipe shows nothing", ns.ComputeStats(15863, nil, { heal = true, damage = true }) == nil)
current = { description = "|cff00ff00Utiliser :|r Rend 294 points de vie en 21 sec.", castTime = 3000, mana = 0 }
Expect("Utiliser : recipe shows nothing", ns.ComputeStats(15863, nil, { heal = true, damage = true }) == nil)
local food = ns.ParseDescription(carrion:gsub("^Use: ", ""))
Expect("gain 3 Stamina is not healing", food.heal.hotTotal == 294)

-- Instant spells: per second divides by the global cooldown (1.5 s, 1 s with energy).
print("Global cooldown")
local function PerSecond(stats)
	local s = stats and stats.damage
	return s and string.format("%.1f", (s.directPerSecond or 0) + (s.hotPerSecond or 0))
end
local eviscerate = "Finishing move that causes damage per combo point:\n1 point: 6-10 damage\n2 points: 12-16 damage\n3 points: 18-22 damage\n4 points: 24-28 damage\n5 points: 30-34 damage"
current = { description = eviscerate, castTime = 0, mana = 35, powerType = 3 }
Expect("energy instant uses 1 s", PerSecond(ns.ComputeStats(2098, nil, { damage = true })) == "32.0")
current = { description = "Blasts the enemy for 30 Fire damage.", castTime = 0, mana = 40 }
Expect("mana instant uses 1.5 s", PerSecond(ns.ComputeStats(1, nil, { damage = true })) == "20.0")
current = { description = "Blasts the enemy for 30 Fire damage.", castTime = 1000, mana = 40 }
Expect("1 s cast still holds the 1.5 s cooldown", PerSecond(ns.ComputeStats(1, nil, { damage = true })) == "20.0")

print(string.format("\n%d passed, %d failed, %d pending (unsupported locales)", passed, failed, pending))
for locale in pairs(newlyPassing) do
	print("ok* = " .. locale .. " passes here although it is not in SUPPORTED")
end
if failed > 0 then os.exit(1) end
