#!/bin/zsh
set -eu
setopt pipefail
here=${0:A:h}
repo=${here:h:h:h:h:h}
engine=/Applications/OpenMW.app/Contents
game_data="$HOME/Games/The Elder Scrolls III Morrowind GOTY/Data Files"
visuals="$repo/optional/requiem_visuals"
studio="$here/game_preview"
archive="$here/Breton_Head_V4_OpenMW.zip"
for needed in "$engine/MacOS/openmw" "$game_data/Morrowind.esm" "$game_data/Morrowind.bsa" "$visuals/RequiemVisuals.omwaddon" "$studio/BretonV4Studio.omwaddon" "$archive"; do
    if [[ ! -r "$needed" ]]; then
        print -u2 -- "Не найден файл $needed"
        exit 1
    fi
done

profile=$(mktemp -d "${TMPDIR:-/tmp}/BretonV4Game.XXXXXXXX")
mkdir -p "$profile/user" "$profile/head"
unzip -qo "$archive" -d "$profile/head"
cat > "$profile/openmw.cfg" <<CFG
replace=data
replace=content
replace=fallback-archive
data="$engine/Resources/resources/vfs-mw"
data="$game_data"
data="$visuals"
data="$profile/head"
data="$studio"
fallback-archive=Morrowind.bsa
content=Morrowind.esm
content=RequiemVisuals.omwaddon
content=RequiemBretonHeadFit4.omwaddon
content=BretonV4Studio.omwaddon
content=BretonV4Studio.omwscripts
skip-menu=true
new-game=false
start=Breton V4 Portrait Studio
no-grab=true
encoding=win1251
CFG
cat > "$profile/settings.cfg" <<'CFG'
[Video]
window mode = 2
resolution x = 1152
resolution y = 864
vsync = true

[Camera]
field of view = 42

[HUD]
crosshair = false

[General]
screenshot format = png
CFG
print -- "1 — анфас, 2 — три четверти, 3 — затылок, 4 — полный рост. Стрелки ← → вращают камеру."
print -- "Снимки F12: $profile/user/screenshots"
cd "$engine/MacOS"
exec ./openmw --replace=config --config "$profile" --user-data "$profile/user" --data-local "$profile/head" --resources "$engine/Resources/resources"
