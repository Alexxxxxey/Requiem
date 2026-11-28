Morrowind Requiem v0.96z81fw — Quick Cast input authority fix

Reason
------
In v0.96z81fv, Requiem attempted to wrap the already-registered OSSC_QuickCast action.
The test log showed OSSC starting the cast before Requiem received/finished its profiled
preparation.  An early Requiem cancellation therefore stopped only the preparation
animation while the OSSC cast still completed and spawned the summon as source=external.

Fix
---
* Requiem now registers and owns a dedicated `Requiem: Quick Cast` action.
* The OSSC_QuickCast action is no longer intercepted or used as the physical input.
* After Requiem authorizes a release it invokes public `OSSC.triggerQuickCast()`.
* A runtime warning is shown if the native OSSC Quick Cast action is still pressed/bound.
* Ready Magic / empowered Conjuration from v0.96z81fv is unchanged.

IMPORTANT SETUP
---------------
1. Open OSSC settings and CLEAR its Quick Cast key binding.
2. Open Settings -> Morrowind Requiem -> Spell Casting / Сотворение заклинаний.
3. Bind the desired key to `Requiem: Quick Cast`.

Scamp test (prepareTime 0.45 s)
-------------------------------
* Tap shorter than 0.45 s: preparation cancels; NO Scamp should spawn.
* Hold >= 0.45 s: READY message; release; only then OSSC should cast and Scamp should spawn.
* Correct log ordering: PROFILE RELEASE CAST -> CONTEXT QUEUE -> OSSC TRIGGER -> SUMMON CAST source=quick.
* There must be no [OSSC] Casting line before PROFILE RELEASE CAST.
