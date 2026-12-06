"""Build the Cities Lite world addon from the installed game masters."""
import argparse
from pathlib import Path

from build_ore_placement import record
from build_property_catalog import config_files
from build_requiem_cities import (
    HOME, HOME_RU, MASTERS, ROOT, actors, cottage_header, gait_script, grade,
    layout, native_header, pack_price, sale_dialogue, short_global, source_data,
)
from requiem_cities_lite_enchanters import station_cells, station_objects

PLUGIN = 'Requiem_Cities_Lite'
OUTPUT = ROOT / 'optional/requiem_cities_lite'


def build(config, output):
    installed = {path.name.lower(): path for path in config_files(config)[0]}
    masters = [installed[name.lower()] for name in MASTERS]
    definitions, exterior, terrain, landscape, _ = source_data(masters)
    tribunal = installed['tribunal.esm']
    terrain, landscape = grade(terrain, landscape)
    yard, cottage = layout(definitions, terrain)
    price = pack_price()
    content = [
        *actors(definitions, False), gait_script(), short_global('rqcity_guar_sold', 0),
        short_global('rqcity_guar_lang', 0), *sale_dialogue(False, price),
        record('LAND', landscape), record('CELL', exterior + yard),
        record('CELL', cottage_header() + cottage),
        *station_objects(definitions, False), *station_cells([masters[0], tribunal]),
    ]
    russian = [
        *actors(definitions, True), short_global('rqcity_guar_lang', 1),
        *sale_dialogue(True, price), *station_objects(definitions, True),
    ]
    output.mkdir(parents=True, exist_ok=True)
    base = output / (PLUGIN + '.omwaddon')
    description = b'Requiem Cities Lite'
    base.write_bytes(native_header([masters[0], tribunal, *masters[1:]], len(content), description) + b''.join(content))
    (output / (PLUGIN + '_RU.omwaddon')).write_bytes(
        native_header([base], len(russian), description) + b''.join(russian))
    (output / (PLUGIN + '_RU.cel')).write_bytes(f'{HOME}\t{HOME_RU}\r\n'.encode('cp1251'))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--config', type=Path, default=Path.home() / 'Library/Preferences/openmw/openmw.cfg')
    parser.add_argument('--output', type=Path, default=OUTPUT)
    args = parser.parse_args()
    build(args.config, args.output)
