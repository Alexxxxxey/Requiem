Morrowind Requiem v0.96z4 test

Primary test: approach spawned Kunthar from behind while sneaking.

Expected sequence:
- movement sound crosses SUSPICIOUS;
- Kunthar stays in place and turns toward the heard position without drawing his weapon;
- if that turn exposes the player in his FOV/LoS -> WARNING;
- if the player is hidden/has moved away and Kunthar sees nobody -> SEARCHING, weapon ready, Travel toward last heard position.

Useful log markers:
SUSPICIOUS INVESTIGATE -> TURN TO SOUND
SUSPICIOUS -> WARNING | turned to sound and saw player
SUSPICIOUS -> SEARCHING | turned to sound, no visual contact
SEARCH TRAVEL -> lastKnown=(...)
