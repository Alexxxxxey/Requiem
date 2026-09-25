Morrowind Requiem v0.96z73i

First-run lockpicking help centering fix.

- Removed all screen-pixel arithmetic from the help dialog position.
- The help dialog is now a root-level Windows container centered with
  relativePosition=(0.5,0.5) and anchor=(0.5,0.5), matching Requiem's
  already-working centered class/level-up UI pattern.
- Fixed panel size: 500x350 UI units.
- Russian and English help text is manually wrapped so long paragraphs
  cannot force MyGUI to expand the desired width.
- The fallback lock input layer is explicitly disabled while help is open.
- Lock visuals and lockpicking balance/mechanics are unchanged.
