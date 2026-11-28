#!/bin/bash
set -euo pipefail

# Extract the two independent test archives into the same directory.
requiem_addon_dir="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)"
requiem_test_engine="$requiem_addon_dir/../OpenMW Requiem UI Test.app/Contents/MacOS/openmw"
if [[ ! -x "$requiem_test_engine" ]]; then
    printf '%s\n' 'Поместите тестовое приложение рядом с папкой RequiemEngineUI.' \
        'Place the test app beside the RequiemEngineUI folder.'
    exit 1
fi

# Append only this data root for this process. Do not edit the normal profile.
exec "$requiem_test_engine" --data="$requiem_addon_dir" "$@"
