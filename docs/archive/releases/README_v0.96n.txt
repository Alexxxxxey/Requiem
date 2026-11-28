Morrowind Requiem v0.96n — direct warning exit + hard sheathe hold

Changes from v0.96m:
- Successful visible WARNING retreat now ends threat immediately: WARNING -> UNAWARE.
- Removed the post-warning SUSPICIOUS interval from the accepted-retreat path.
- Added a 0.90s post-warning local sheathe hold for the debug actor:
  AI is briefly paused, STANCE.Nothing is forced every frame, then normal AI resumes.
- Losing sight before accepted retreat still enters SEARCHING.
- Reacquiring the player during SEARCHING still restores WARNING.
- Close approach / player attack still starts COMBAT.

Expected key log lines on accepted retreat:
  WARNING RETREAT ACCEPTED -> UNAWARE
  POST-WARNING SHEATHE HOLD ON | 0.90s
  PLAYER -> UNAWARE
  POST-WARNING SHEATHE HOLD OFF
