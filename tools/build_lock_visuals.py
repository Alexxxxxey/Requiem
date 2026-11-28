#!/usr/bin/env python3
"""Bake existing DAE lock geometry into portable OSG binaries (macOS OpenMW).

OpenMW's COLLADA stream reader failed in the installed runtime, while the
same plugin's filename reader succeeds. Preserve geometry, materials and the
remote Collision node; embed texture pixels without machine-local filenames.
DAE files remain the editable source. Requires clang++ and installed OpenMW.
"""
import argparse
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
MODELS = ('lock_plate', 'lock_cylinder_safe', 'dwemer_plate', 'dwemer_cylinder',
          'daedric_plate', 'daedric_cylinder')
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('models', nargs='*', help='Model stems to bake (default: all six)')
models = parser.parse_args().models or MODELS
if set(models) - set(MODELS):
    parser.error('Supported models: ' + ', '.join(MODELS))
APP = Path('/Applications/OpenMW.app/Contents')
ENV = dict(os.environ, DYLD_LIBRARY_PATH=str(APP / 'Frameworks'),
           OSG_LIBRARY_PATH=str(APP / 'PlugIns/osgPlugins'))
SOURCE = r'''
#include <string>
#include <iostream>
namespace osg {class Node;}
namespace osgDB {
class Options;
osg::Node* readNodeFile(const std::string&,const Options*);
bool writeNodeFile(const osg::Node&,const std::string&,const Options*);
}
int main(int argc,char**argv) {
    if(argc!=3) return 3;
    auto* n=osgDB::readNodeFile(argv[1],nullptr);
    if(!n) return 1;
    return osgDB::writeNodeFile(*n,argv[2],nullptr)?0:2;
}
'''
with tempfile.TemporaryDirectory(prefix='requiem-lock-') as tmp:
    tmp = Path(tmp)
    cpp = tmp / 'convert.cpp'
    cpp.write_text(SOURCE)
    converter = tmp / 'convert'
    subprocess.run(['clang++', str(cpp), str(APP / 'Frameworks/libosgDB.3.6.5.dylib'),
                    '-o', str(converter)], check=True)
    def convert(source, destination):
        subprocess.run([str(converter), str(source), str(destination)], env=ENV, check=True)
    for name in models:
        base = ROOT / 'meshes/Requiem/security' / name
        intermediate = tmp / (name + '.osgt')
        convert(base.with_suffix('.dae'), intermediate)
        original = intermediate.read_text()
        assert 'Name "Collision"' in original
        assert 'Data 1 {' in original  # embedded texture pixels
        portable = re.sub(r'FileName "[^"]*"', 'FileName ""', original)
        # COLLADA's default reader reserves unit 0 and puts diffuse + UVs on
        # unit 1. OpenMW interprets an unnamed texture as diffuse only at unit 0
        # (ShaderVisitor::applyStateSet); otherwise it logs "unknown texture".
        # Move the sole texture stage AND its UV array together. Fail on an
        # unexpected source layout instead of silently changing other stages.
        for field, empty in (('TextureModeList', 'Data 0'),
                             ('TextureAttributeList', 'Data 0'),
                             ('TexCoordArrayList', 'NULL')):
            pattern = rf'({field}) 2 {{([ \t]*\n)[ \t]*{empty}[ \t]*\n'
            portable, count = re.subn(pattern, r'\1 1 {\2', portable)
            assert count > 0, f'{name}: expected diffuse-only {field}'
            assert not re.search(rf'{field} [2-9]', portable)
        intermediate.write_text(portable)
        convert(intermediate, base.with_suffix('.osgb'))
        # Load exported artifact again, checking full scene serialization.
        verified = tmp / (name + '-verified.osgt')
        convert(base.with_suffix('.osgb'), verified)
        assert verified.read_text() == portable, 'OSGB round-trip changed scene data'
        assert b'/Users/' not in base.with_suffix('.osgb').read_bytes()
        print('PASS:', name, 'geometry/materials/collision/embedded pixels round-trip')
