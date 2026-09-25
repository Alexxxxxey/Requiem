MORROWIND REQUIEM v0.90k — SPEECHCRAFT INTIMIDATE RETURN FIX

Install as the replacement for v0.90j. Start a new test game and wait for:
[Requiem:SpeechcraftTest] READY | v0.90k

Then talk to the spawned pilot NPCs and choose their test topic, then [Запугать].
No console stat changes should be required for Adaves: the bootstrap's default test stats should already pass his intimidation threshold.

Expected log shape:
[Requiem:Speechcraft] GATE | ... Intimidate 60.5 >= 42.9 => true ...
[Requiem:SpeechcraftGlobal] OUTCOME | ... intimidate=1
[Requiem:Speechcraft] RESOLVED | ... method=intimidate ...
