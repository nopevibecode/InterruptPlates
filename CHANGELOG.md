# Changelog

## 0.4.2 – 2026-12-01
- Perf: spell id lookups (SpellInfo + alias + tracked check) cached per id.
- Perf: with Blizz Nameplates+, plates come only from its OnInit hook plus one sweep at load; the WorldFrame scan runs only without BNP.
- Perf: debug log trimmed in batches of 200 instead of one table.remove per line; stays chronological.
- /iplates status shows plate counts (InterruptPlates vs BNP) and the plate source.

## 0.4.1 – 2026-11-20
- Fix: OctoWoW names the paladin spells Hand of Protection / Hand of Freedom (old Blessing names kept as aliases, saved settings migrated).
- Default cooldowns use the max-talent value where an OctoWoW talent shortens it: Earth Shock 5s, Grounding Totem 13s, Frost Nova 21s, Hammer of Justice 45s, Hand of Protection 180s, Vanish and Blind 210s, Intercept 20s.

## 0.4.0 – 2026-11-20
- New group "Defensives and utility" (Blink, Frost Nova, Ice Block, Divine Shield, BoP, BoF, Evasion, Vanish, WotF, Berserker Rage, Grounding Totem, Deterrence, ...) and more CC (Psychic Scream, Death Coil, Intimidating Shout, Blind, ...).
- Melee and Caster profiles with their own spell lists; each character picks one (auto from class, or forced in the panel).
- New settings panel: live nameplate preview, appearance sliders, profile tabs, spell group tabs with editable cooldowns, All/None.
- Up to 6 icons per plate, sorted interrupts > CC > defensives; long cooldowns shown in minutes.

## 0.3.0 – 2026-11-20
- Icons sit right on top of Blizz Nameplates+' debuff / CC row (or take its place when there are none) and follow its scale.
- Icon size matches BNP's debuff size by default (18px).
- Settings panel: /iplates (size, height, horizontal offset, ready icons, log, per-spell toggles, test).

## 0.2.2 – 2026-11-20
- Normalise plate tokens and caster GUIDs through UnitExists so they match the target GUID.
- Load message; /iplates alias (in case /ip is taken); /ip status lists target and plate keys.

## 0.2.1 – 2026-11-20
- Fix: plates restyled by BlizzNameplatesPlus (regions moved into its scale wrapper) were rejected; now uses BNP's plate registry, name reference and wrapper.

## 0.2.0 – 2026-11-20
- Fix: nameplates were never detected under SuperWoW/ClassicAPI (plates have a name there).
- SuperWoW mode: track casts via UNIT_CASTEVENT, key cooldowns by GUID.
- Add /ip status for diagnostics.

## 0.1.0 – 2026-11-20
- First version: combat-log interrupt tracking, nameplate icons, slash config, debug log.
