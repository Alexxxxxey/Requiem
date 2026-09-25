Morrowind Requiem v0.96z81fn
TELEKINESIS CHANNEL ANIMATION SYNC

- Telekinesis now uses Requiem's maintained/channel animation framework.
- On a valid target, the ordinary OSSC transient quick-cast animation is cancelled.
- The target is locked immediately, but it does NOT move during animation wind-up.
- Pulling starts only when RequiemChannelAnimation enters phase=hold.
- Current shared channel wind-up is ~0.34 s.
- Magicka upkeep starts together with the physical pull, not during wind-up.
- Releasing before HOLD means the object never moves.
- Releasing after HOLD plays the channel release animation and drops the object.
- Physics behavior itself is unchanged from z81fm.

Expected log:
  [Requiem:Telekinesis] ARMED ...
  [Requiem:ChannelAnimation] START | profile=telekinesis | group=quickbuff ...
  [Requiem:ChannelAnimation] WINDUP ...
  [Requiem:ChannelAnimation] HOLD ...
  [Requiem:Telekinesis] ENGAGE | ... animationPhase=hold
  [Requiem:TelekinesisItem] PHYSICS READY ...
