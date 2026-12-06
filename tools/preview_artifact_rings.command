#!/bin/sh
# Use the player's usual OpenMW profile, plus priority for these thirteen world meshes.
set -eu
project_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
exec /Applications/OpenMW.app/Contents/MacOS/openmw --data "$project_dir/optional/requiem_artifact_rings" "$@"
