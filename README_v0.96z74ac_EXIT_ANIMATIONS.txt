Morrowind Requiem v0.96z74ac — Security exit animation polish

Changes from v0.96z74ab:
- Success: keep cylinder at 90 degrees, withdraw pick + tension wrench, then resolve unlock/disarm and close.
- Cancel: smoothly return cylinder to 0 degrees, withdraw both tools, then close/cancel.
- Success becomes irrevocable once the full 90-degree turn has been reached.
- Existing lockpicking balance is unchanged: grace 0.35s; strain rates 9/12.5/16/21/28; sweet/partial bands unchanged.
- Trap behavior, key-only behavior, XP, crime/ownership, tool gates and model poses are unchanged.

Developer-facing timing knobs in balance_config.lua:
  successWithdrawSeconds = 0.24
  cancelReturnSeconds = 0.18
  cancelWithdrawSeconds = 0.24
