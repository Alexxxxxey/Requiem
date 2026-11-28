Morrowind Requiem v0.96z43 — MARKSMAN NPC ACTOR PARITY

Purpose
-------
Prepare all non-camera Marksman mechanics to work identically for Player and NPC
actors without granting any Marksman perks to NPCs yet.

Actor-agnostic now
------------------
* Ranged Combat Training damage multiplier
* Ranged Combat Training Marksman-based Fatigue efficiency
* Ranger movement rule
* Quick Shot bow-draw speed
* Rapid Reload crossbow reload speed
* Precise Aim damage multiplier
* Piercing Shot ammunition AP multiplier
* Penetrating Shot ammunition AP multiplier
* Power Shot stagger bonus
* Stunning Precision 1-second stun/knockdown

Player-only by design
---------------------
* Eagle Eye camera zoom
* Marksman's Focus simulation-time slowdown

NPC policy in this build
------------------------
NPCs receive NO Marksman perks automatically.
Their actor-local Marksman state defaults to all perk flags false.
Therefore:
* no Ranged Combat Training => ammo AP multiplier 0, same rule as player;
* no Ranger => NPC cannot run while actively using a bow/crossbow;
* no Quick Shot / Rapid Reload / Power Shot / Stunning Precision etc.

Future NPC profile hook
-----------------------
An NPC profile system can send local event:
  RequiemMarksmanSetActorPerks
with boolean fields such as:
  rangedCombatTraining, ranger, preciseAim, piercingShot, penetratingShot,
  quickShot, rapidReload, powerShot, stunningPrecision
All numeric multipliers remain resolved centrally from balance_config.lua.

Debug verification
------------------
When an NPC uses ranged combat, look for:
* [Requiem:MarksmanRanger] WALK-GATE | actor=NPC:...
* [Requiem:RangedHandling] actor=openmw.self[...] ...
* [Requiem:AttackStamina] RANGED actor=openmw.self[...] ...
When an NPC arrow/bolt hits, armor logs should report untrained Marksman ammo AP
instead of the old NPC-only free AP fallback.

No weapon/armor/ammo price or weight changes in this build.
No ranged Health/Fatigue/Magicka-on-hit redesign in this build.
