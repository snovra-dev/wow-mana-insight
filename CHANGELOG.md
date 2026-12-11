# Changelog

## 1.1.9 (2026-12-11)

- Amounts count only when the text marks them as healing or damage, instead of being guessed from nearby words. Fixes:
  - Bear Form no longer shows "Health by 560" as healing.
  - Mind Flay shows its damage ("Shadow energy" was read as a resource).
  - Drain Life counts as both damage and healing (it takes health from the target and gives it to the caster), for its whole duration ("Lasts 5 sec.").
  - Hellfire no longer counts the damage the caster takes, and uses its duration.
  - Holy Shock shows both its damage and its healing.
  - French Rend ("perd 15 points de vie") counts as damage, not healing.
- About 45 more spells in the parser tests (English and French), including buffs that must show nothing.

## 1.1.8 (2026-12-09)

- "26 damage each second for 3 sec" (Arcane Missiles) now counts 26 per second, 78 in all, instead of 26 spread over 3 sec. Also "every second", "toutes les secondes", "chaque seconde"...

## 1.1.7 (2026-12-05)

- Instant spells now show a per-second value: their direct amount is divided by the global cooldown (1.5 sec, 1 sec for energy abilities). A cast shorter than the global cooldown also uses it.

## 1.1.6 (2026-12-04)

- A number followed by a stat ("gain 3 Stamina") no longer counts as healing or damage.
- Profession recipes (trainer, profession window) no longer show stats: their text is the crafted item's ("Use: Restores 294 health..."), not something the spell does.

## 1.1.5 (2026-12-02)

- Options can be set from chat: `/mins healtooltip`, `/mins damagebook off`... (`/mins help` lists them).
- `/mins report` opens a copyable report of the last spell shown in a tooltip, to paste into a bug report.

## 1.1.4 (2026-11-29)

- Damage absorbs (Power Word: Shield, Shadow Ward...) now count as healing: per cast and per mana are shown for them.
- Added parser tests for Power Word: Shield and Shadow Ward in eight languages.

## 1.1.3 (2026-11-27)

- The addon list icon now ships as a TGA, the texture format every WoW client can read.
- The addon list icon is easier to read at its small size: taller, more spaced letters, a bigger arrow and a thicker border.

## 1.1.2 (2026-11-26)

- The addon list now shows the Mana Insight logo instead of a generic heal icon.
- The version shown in the addon list now matches the release.
- Added offline parser tests built from real WoW Forever tooltips (Heal, Renew) in eight languages.

## 1.1.1 (2026-11-25)

First CurseForge release.

- Healing and damage per cast, per second and per mana in spell tooltips.
- Compact stats (PC / PS / PM) next to each spellbook entry.
- Weapon-damage abilities use your actual main-hand, off-hand or dual-wield damage.
- Finishers count only the maximum combo-point row.
- English and French spell descriptions are supported.
- Options panel and `/manainsight` (`/mins`) command to turn each feature on or off.
