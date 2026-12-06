#!/bin/zsh
set -eu
setopt pipefail
here=${0:A:h}
repo=${here:h:h:h:h}
engine=/Applications/OpenMW.app/Contents
prefs="$HOME/Library/Preferences/openmw/openmw.cfg"
house=${1:-hlaalu}
case "$house" in
    hlaalu|redoran) shoes="req_${house}_gala_shoes" ;;
    telvanni) shoes=req_tel_gala_shoes ;;
    *) print -u2 -- "Unknown house: $house"; exit 2 ;;
esac
profile=$(mktemp -d "${TMPDIR:-/tmp}/${house}Fitting.XXXXXXXX")
mkdir -p "$profile/user/screenshots" "$profile/look/scripts/gala_fit"
print -r -- "return {shoes = '$shoes'}" > "$profile/look/scripts/gala_fit/outfit.lua"
{
    print -r -- 'replace=config' 'replace=data' 'replace=content' 'replace=fallback-archive' | tr ' ' '\n'
    print -r -- 'encoding=win1251'
    print -r -- 'fallback-archive=Morrowind.bsa'
    print -r -- 'fallback-archive=Tribunal.bsa'
    print -r -- 'fallback-archive=Bloodmoon.bsa'
    print -r -- "data=\"$engine/Resources/resources/vfs-mw\""
    awk '/^data=/ && (/GOTY\/Data Files/ || /Tamriel Data/ || /OAAB_Data/ || /Robert.*bodies/) {print}' "$prefs"
    print -r -- "data=\"$repo\""
    print -r -- "data=\"$repo/docs/assets/mpfb_face_trial/openmw/robert_fit_v4/game_preview\""
    print -r -- "data=\"$here/openmw_fitting\""
    print -r -- "data=\"$profile/look\""
    for content in Morrowind.esm Tribunal.esm Bloodmoon.esm Tamriel_Data.esm OAAB_Data.esm "Robert's Bodies.ESP" Requiem.omwaddon GalaStudio.omwaddon GalaFit.omwscripts; do
        print -r -- "content=$content"
    done
} > "$profile/openmw.cfg"
cat > "$profile/settings.cfg" <<'CFG'
[Video]
resolution x = 1280
resolution y = 800
window mode = 0
vsync mode = 1
[Game]
use additional anim sources = true
[Shaders]
auto use object normal maps = true
auto use object specular maps = true
force per pixel lighting = true
[Sound]
master volume = 0
[General]
screenshot format = png
CFG
print -- "N — следующий ракурс или комплект. F12 — снимок. Снимки: $profile/user/screenshots"
exec "$engine/MacOS/openmw" --config "$profile" --user-data "$profile/user" --resources "$engine/Resources/resources" --new-game --skip-menu --start 'Breton V4 Portrait Studio' --no-grab
