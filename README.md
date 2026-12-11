# Mana Insight

Adds healing/damage per cast, per second and per mana to spell tooltips and the spellbook.

See at a glance how much each spell is worth. Mana Insight adds extra lines to spell tooltips and to the spellbook, so you can compare spells without a calculator.

## Features

- **Per cast:** total healing or damage of one cast (direct plus over time).
- **Per second:** direct amount divided by cast time, plus the periodic part (HoT/DoT) per second. Instant spells divide by the global cooldown instead: 1.5 sec, or 1 sec for energy abilities.
- **Per mana:** total amount divided by mana cost, shown as a ratio (e.g. `x2.5`).
- **Healing and damage:** both are supported, each with its own colour. Damage absorbs (Power Word: Shield, Shadow Ward...) count as healing.
- **Weapon damage:** abilities that deal a percentage of weapon damage, or add it to a flat amount, use your actual main-hand, off-hand or dual-wield damage.
- **Finishers:** only the maximum combo-point row is counted (for example 5 points for Eviscerate).
- **Spellbook:** compact stats shown next to each spell entry (PC / PS / PM).
- **English and French** are the supported languages: spell descriptions are parsed in both, and the addon text is localised. Other languages are not supported and may show no stats.

## Options

Type `/manainsight` (or `/mins`) or open the AddOns options panel to turn on or off:

- healing tooltips
- healing stats in the spellbook
- damage tooltips
- damage stats in the spellbook

Nothing is hooked for a disabled feature, so it costs nothing when off.

Each option can also be set from chat: `/mins <option> [on|off]`, where the option is
`healtooltip`, `healbook`, `damagetooltip` or `damagebook`. Without `on` or `off` the option is
toggled. `/mins help` lists the commands and the current state.

## Notes

- The game has no API for heal or damage amounts, so values are read from the spell description text. A number counts only when the text says what it is: a verb before it ("Heals the target for 45", "inflige 26") or a noun behind it ("26 Arcane damage", "50 points de vie"). Buff values such as "Health by 560" are left out. Drains ("Transfers 10 health… from the target to the caster") count as both damage and healing. Figures are estimates, and unusual wordings may not be recognised.
- Weapon damage uses the average swing from your character sheet. Normalized weapon speed and the off-hand penalty are not modelled.
- Spells that cost energy or rage show per-cast and per-second values only, because the ratio is per mana.

Please report spells that display wrong numbers: hover the spell, type `/mins report`, and
paste the report that opens (Ctrl+C copies it). It holds the spell, its description, cast time,
mana cost, what the parser read and what is shown, which is all a new test fixture needs.

## Tests

The description parser is tested offline against real WoW Forever tooltips taken from Wowhead
([tests/fixtures.lua](tests/fixtures.lua)), in every client language. English and French must
pass; the other languages are reported as "pending" until the parser supports them.

```
uv run tests/lua.py tests/run.lua
```

This runs the tests with Lua 5.1 (the WoW version) through [lupa](https://pypi.org/project/lupa/), so no Lua install is needed. With Lua 5.1 installed, `lua tests/run.lua` works too. The tests run on every push, and a release is not uploaded if they fail.

To add a case, copy a spell's tooltip text from `https://www.wowhead.com/forever/<lang>/spell=<id>` (`fr`, `es`, `de`, `pt`, `ru`, `ko`, `cn`; no prefix for English) into a new fixture with its cast time, mana cost and the values the tooltip should show.

## Icons

Both icons are drawn by code (it needs the Windows Impact font):

```
uv run tools/make_logo.py
```

- `media/MI_logo.png`: the CurseForge project icon (512x512).
- `media/MI_logo.tga`: the in-game icon (64x64), with bigger letters and arrow so it stays readable. Its sizes are the `GAME` style in the script.

## Releasing

Add the release notes to [CHANGELOG.md](CHANGELOG.md) (CurseForge shows this file as the changelog), then push a version tag. The packager writes the tag into the TOC version.

Pushing a version tag builds the addon with the [BigWigs packager](https://github.com/BigWigsMods/packager) and uploads it to CurseForge:

```
git tag v1.1.2
git push --tags
```

This needs a `CF_API_KEY` secret (a CurseForge API token) in the GitHub repository settings. Tags containing `-beta` or `-alpha` are uploaded as beta or alpha releases.
