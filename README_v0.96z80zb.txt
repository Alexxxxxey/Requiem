Morrowind Requiem v0.96z80zb — RESTORED STABLE FIRST-PERSON LOCKPICKING

Base package: v0.96z80za, but lockpicking player/global flow is deliberately restored to the known-good v0.96z80v implementation.

Lockpicking changes:
- Restored the exact v0.96z80v first-person equipment/swap/scene/cleanup path.
- Removed all camera-relative lock-scene support and experimental first-person swap machinery from the lockpicking scripts.
- First person never plays PickProbe and receives no animation-driven camera/stance changes.
- Selected lockpicks use the original v0.96z80v real-equipment path, including selector changes.
- Scene cleanup/removal is restored to the v0.96z80v global implementation.
- Added one isolated feature only: while the minigame is active in ThirdPerson, PickProbe loops slowly (default 0.32x) on the upper body.
- The third-person loop stops during tool insertion/switching, exit animation, first-person view, and equipment restore.
- No extra lockpicking animation sound is added by Requiem.

All non-lockpicking files remain from v0.96z80za, including the newer trap conveniences, alchemy, UI and settings changes.
