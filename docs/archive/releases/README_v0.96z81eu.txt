Morrowind Requiem v0.96z81eu
Feature: Ward/Reflect semi-circle HUD above crosshair.

What changed
- Added a HUD indicator shown while поддерживается Reflect / будущий WardPower-щит.
- Indicator is a semicircle of segments above the reticle.
- Filled segments represent current WardPower charge.
- The current Reflect prototype now publishes shared WardPower state through
  interface RequiemWardPower so the HUD can be reused later by normal wards.

Files
- scripts/Requiem/ward_power_hud.lua
- scripts/Requiem/reflect_channel_global.lua (WardPower interface export)
- scripts/Requiem/balance_config.lua (all meter tuning constants centralized)
- Requiem.omwscripts (HUD script registration)

Tuning notes
- All numeric meter parameters live in balance_config.lua -> reflectChannel.wardMeterHud
- Current defaults:
  - segmentCount = 17
  - radius = 34
  - segmentSize = 6
  - relativeY = 0.50

Test
- Hold Reflect.
- Check that a blue semicircle appears above the crosshair.
- Let the charge fill, then take hits and verify the semicircle drops.
- Ensure it hides immediately when Reflect ends or menus open.
