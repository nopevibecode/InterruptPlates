# InterruptPlates

Shows enemy interrupt cooldowns as icons above nameplates. OctoWoW / 1.12.1.

With SuperWoW it tracks casts per unit (GUID), so same-named mobs have
separate timers. Without SuperWoW it falls back to the combat log, keyed by
name. Either way it only knows about an interrupt once the enemy uses it. An icon is dimmed with a countdown while on cooldown,
then turns bright for 20s ("ready again") before disappearing.

Spells come in three groups: interrupts, stuns and CC, and defensives and utility.
Two profiles, Melee and Caster, each have their own on/off list. A character uses
the one matching its class unless you pick another in the panel.

## Commands

`/iplates` (or `/ip`) with no arguments opens the settings panel.


- `/ip list` – spells, cooldowns, on/off
- `/ip on <spell>` / `/ip off <spell>` (this character's profile)
- `/ip cd <spell> <seconds>` – override a cooldown (e.g. `/ip cd Earth Shock 5`)
- `/ip size <px>` / `/ip x <px>` / `/ip y <px>` – icon size / horizontal offset / height above the debuff row
- `/ip ready` – toggle the bright "ready again" icons
- `/ip test` – put fake cooldowns on your target's nameplate
- `/ip log` – log matched/unmatched combat-log lines to SavedVariables
- `/ip status` – mode, plates found, whether your target's plate is found
- `/ip clear`

## Limits

- Without SuperWoW, mobs sharing a name share the timer.
- Talents that shorten cooldowns (e.g. Reverberation) aren't seen; use `/ip cd`.
- English client only.
