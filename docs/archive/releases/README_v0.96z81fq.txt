Morrowind Requiem v0.96z81fq
MAINTAINED DETECTION FAMILY

Added four maintained Mysticism spells:
- Обнаружение жизни / Detect Life: 150 ft, 4 Magicka/s
- Обнаружение ключей / Detect Keys: 150 ft, 3 Magicka/s
- Обнаружение зачарований / Detect Enchantments: 150 ft, 4 Magicka/s
- Обнаружение контейнеров / Detect Containers: 150 ft, 3 Magicka/s

Quick Cast behavior:
- hold OSSC Quick Cast -> maintained detector active + channel animation
- release -> detector stops
- insufficient Magicka -> detector stops automatically

Toggle abilities also exist as separate zero-cost Power selectors and are NOT intended
as normal player grants yet. The debug starter grants them only so both forms can be tested.
They use separate effect sources, so an ability + maintained spell do not double range.

Detect Containers marks every nearby Container object (green point), including through
walls. Detect Key and Detect Enchantment keep the previous behavior: a hidden matching
item inside a container/NPC marks its host.

Startup test fixture grants all four spells + all four abilities and selects Detect Life.
