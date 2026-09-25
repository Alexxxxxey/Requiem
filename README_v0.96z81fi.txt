Morrowind Requiem v0.96z81fi
ARCANE WARD I prototype

Added:
- Arcane Ward I / Магический оберег I
- School: Mysticism
- Maintained/channel spell through the same OSSC Quick Cast path as Shalidor's Mirror
- Maximum WardPower: 20
- Ward buildup: 20/s (about one second from empty to full)
- Upkeep: 12 Magicka/s (temporary balance value, centralized in balance_config.lua)
- Physical damage reduction while maintained: 50%
- Physical reduction is multiplicative AFTER armor and therefore is not reduced by armor penetration
- Successful magic block consumes WardPower and destroys the incoming spell
- Unlike Shalidor's Mirror, Arcane Ward launches NO return projectile
- If incoming spell power exceeds current WardPower, the ward breaks and the spell passes through
- Reuses the existing WardPower HUD, break sound, stagger and lockout

Developer test cleanup:
- z81fh's weak 250-WardPower automatic break-test spell is gone because this build is based on the clean z81fg branch
- automatic incoming projectile remains OFF
- startup fixture grants both Shalidor's Mirror and Arcane Ward I, and selects Arcane Ward I for this test iteration

Reference target from classic Skyrim Requiem:
- Arcane Ward I: 20 points of spell protection
- physical protection implemented here as 50% multiplicative reduction
