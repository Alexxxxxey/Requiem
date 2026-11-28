MORROWIND REQUIEM v0.87b — NON-BLOCKING CHARGE CONTACT HOTFIX

Purpose:
Fix missed sprint Power Attack contacts without ever stopping the player.

Expected behavior:
1. Sprint Power Charge remains continuous through Strike and Recovery.
2. charge_contact_assist.lua never writes movement/run/yaw controls.
3. During Strike, one conservative native-reach candidate may be remembered.
4. If OpenMW produces a native Hit, `NATIVE ACK` cancels fallback.
5. If no native Hit arrives, one fallback contact is sent after 0.08 s.
6. Fallback is processed through ordinary Requiem Combat.onHit.
7. No reach extension and no more than one fallback target per Charge.
8. v0.87a Impact runtime fix remains active.

Primary logs:
[Requiem:ChargeContact] CANDIDATE
[Requiem:ChargeContact] NATIVE ACK
or
[Requiem:ChargeContact] FALLBACK
[Requiem:Damage]
[Requiem:ChargeContact] SYNTHETIC

Forbidden in v0.87b:
[Requiem:ChargeContact] BRAKE
