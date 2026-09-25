Morrowind Requiem v0.84m — SPRINT ELIGIBILITY CHARGE GATE

Fixes the zero-Fatigue Charge bypass. Charge creation now requires the authoritative resolved Sprint state from RequiemMovement plus current Fatigue above movement.sprintMinimumFatigue. A held Sprint key by itself can no longer create Charge when Sprint is denied.

At zero Fatigue, a moving Power Attack remains ordinary MOVING/WALK. A Charge that was already validly committed before Fatigue reaches zero is allowed to finish. v0.84l visual Recovery and movement release are unchanged.
