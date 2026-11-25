# Mana Insight

Adds healing/damage per cast, per second and per mana to spell tooltips and the spellbook.

See at a glance how much each spell is worth. Mana Insight adds extra lines to spell tooltips and to the spellbook, so you can compare spells without a calculator.

## Features

- **Per cast:** total healing or damage of one cast (direct plus over time).
- **Per second:** direct amount divided by cast time, plus the periodic part (HoT/DoT) per second.
- **Per mana:** total amount divided by mana cost, shown as a ratio (e.g. `x2.5`).
- **Healing and damage:** both are supported, each with its own colour.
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

## Notes

- The game has no API for heal or damage amounts, so values are read from the spell description text. Figures are estimates, and unusual wordings may not be recognised.
- Weapon damage uses the average swing from your character sheet. Normalized weapon speed and the off-hand penalty are not modelled.
- Spells that cost energy or rage show per-cast and per-second values only, because the ratio is per mana.

Please report spells that display wrong numbers, with the spell name and tooltip text.

## Releasing

Pushing a version tag builds the addon with the [BigWigs packager](https://github.com/BigWigsMods/packager) and uploads it to CurseForge:

```
git tag v1.1.1
git push --tags
```

This needs a `CF_API_KEY` secret (a CurseForge API token) in the GitHub repository settings. Tags containing `-beta` or `-alpha` are uploaded as beta or alpha releases.
