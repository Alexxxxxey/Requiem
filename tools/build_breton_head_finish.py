"""Write the existing optional Breton preview with fitted MakeHuman hair.

Preserves the selected V4 head geometry/morph controllers and all ordinary BODY
resources. Output is staged; only the existing opt-in preview addon is changed.
"""
import argparse,hashlib,json,struct
from pathlib import Path
import numpy as np
from PIL import Image
from build_light_wisp import block,named,node,object_data,refs,string
from build_requiem_cities_side_room import encode
from build_offhand_throw_animation import Reader,HEADER
from build_ingredient_harvest_patch import Record,records,sub,header_count,zstring
from requiem_body import _native_surface_blocks
from requiem_robert_texture_detail import encode_dds
ROOT=Path(__file__).resolve().parents[1]

def replace(record,changes):return Record(record.kind,b''.join(sub(k,changes.get(k,v)) for k,v in record.fields),record.unknown,record.flags)
def build(profile,output):
 p=json.loads(profile.read_text());art=ROOT/p['output'];source=ROOT/p['sourceHead'];raw=source.read_bytes();assert hashlib.sha256(raw).hexdigest()==p['sourceHeadSha256'];layout=_native_surface_blocks(raw);rows=list(layout['records']);shape=next(iter(layout['shapes'].values()));geometry=shape['geometry'];r=Reader(rows[geometry]);assert r.string()=='NiTriShapeData';count=r.take('H');assert r.take('I')==1;r.pos+=count*12;assert r.take('I')==1;offset=r.pos;data=bytearray(rows[geometry]);matrix=np.asarray(p['headNativeToBlend']);normal_records=json.loads((art/'head_shading.json').read_text())['overrides']
 for row in normal_records:
  n=np.asarray(row['normalBlend'])@matrix[:3].T;n/=np.linalg.norm(n);struct.pack_into('<3f',data,offset+row['index']*12,*n)
 rows[geometry]=bytes(data)
 for i,kind in enumerate(layout['kinds']):
  if kind=='NiSourceTexture':rows[i]=rows[i].replace(b'br_fit_b4.dds',b'br_fit_b5.dds')
 head=layout['header']+b''.join(rows)+layout['footer'];root=output/'meshes/Requiem/mpfb';tex=output/'textures/Requiem/mpfb';root.mkdir(parents=True,exist_ok=True);tex.mkdir(parents=True,exist_ok=True);(root/'br_fit_b5.nif').write_bytes(head);(tex/'br_fit_b5.dds').write_bytes(encode_dds(Image.open(art/'head_albedo.png').convert('RGB')))
 hair=json.loads((art/'hair_geometry.json').read_text());assert len(hair['meshes'])==1;mesh=hair['meshes'][0];v=np.asarray(mesh['vertices']);v[:,:3]=(v[:,:3]-matrix[3])@np.linalg.inv(matrix[:3]);v[:,3:6]=v[:,3:6]@matrix[:3].T;v[:,3:6]/=np.linalg.norm(v[:,3:6],axis=1)[:,None];faces=np.asarray(mesh['faces']);stencil=_native_surface_blocks((ROOT/'optional/requiem_visuals/meshes/Requiem/bodies/robert_frame/br_f.nif').read_bytes());stencil=next(r for r,k in zip(stencil['records'],stencil['kinds']) if k=='NiStencilProperty');stencil=stencil[:-4]+struct.pack('<I',3)
 blocks=[node('NiNode','Hair MakeHuman bob01',(1,)),block('NiTriShape',object_data('Tri Hair MakeHuman bob01',(3,4,6,7))+struct.pack('<ii',2,-1)),block('NiTriShapeData',encode([(v,faces)],False)),block('NiMaterialProperty',named('Hair')+struct.pack('<H14f',0,1,1,1,1,1,1,.08,.08,.08,0,0,0,10,1)),block('NiTexturingProperty',named('')+struct.pack('<HIIIiIII6x',0,2,7,1,5,3,2,0)+bytes(24)),block('NiSourceTexture',named('')+struct.pack('<B',1)+string('textures\\Requiem\\mpfb\\br_hair_b5.dds')+struct.pack('<IIIB',6,2,3,1)),block('NiAlphaProperty',named('')+struct.pack('<HB',4845,64)),stencil]
 (root/'br_hair_b5.nif').write_bytes(HEADER+struct.pack('<I',len(blocks))+b''.join(blocks)+refs((0,)));(tex/'br_hair_b5.dds').write_bytes(encode_dds(Image.open(ROOT/p['makehumanHair']['diffuse']).convert('RGBA'),pixel_format='DXT5'))
 source_addon=ROOT/'optional/requiem_visuals/RequiemBretonV4Preview.omwaddon';header,*content=records(source_addon);out=[]
 for row in content:
  if row.kind==b'BODY' and row.rid in ('req_mpfb_br_f_fit_b4','req_br_frame_v1_head'):row=replace(row,{'MODL':zstring('Requiem\\mpfb\\br_fit_b5.nif')})
  if row.kind==b'NPC_' and row.rid in ('req_preview_breton_v4','req_breton_frame_v1'):row=replace(row,{'KNAM':zstring('req_mpfb_br_f_hair_b5' if row.rid=='req_preview_breton_v4' else 'req_br_frame_v1_hair')})
  if row.rid not in ('req_mpfb_br_f_hair_b5','req_br_frame_v1_hair'):out.append(row)
 for rid,race in [('req_mpfb_br_f_hair_b5','Breton'),('req_br_frame_v1_hair','req_br_frame_v1')]:out.append(Record(b'BODY',b''.join(sub(k,v) for k,v in [('NAME',zstring(rid)),('MODL',zstring('Requiem\\mpfb\\br_hair_b5.nif')),('FNAM',zstring(race)),('BYDT',bytes((1,0,1,0)))]),0,0))
 (output/source_addon.name).write_bytes(header_count(header,len(out)).raw+b''.join(r.raw for r in out))
 report={'status':'STAGED / native validation pending','sourceBlend':p['sourceBlend'],'sourceBlendSha256':p['sourceBlendSha256'],'sourceHeadSha256':p['sourceHeadSha256'],'preservedHeadGeometryAndMorphs':True,'changedHeadBlocks':['NiTriShapeData normals in collar only','NiSourceTexture path'],'hairLicense':'CC0-1.0','hairAsset':'MakeHuman bob01','vanillaHairUsed':False,'bodyAndSkeletonChanged':False,'files':{str(x.relative_to(output)):hashlib.sha256(x.read_bytes()).hexdigest() for x in output.rglob('*') if x.is_file()}};(art/'native_build.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
if __name__=='__main__':
 parser=argparse.ArgumentParser();parser.add_argument('--profile',type=Path,default=ROOT/'tools/body_assets/breton_head_finish_v5.json');parser.add_argument('--output',type=Path,required=True);args=parser.parse_args();build(args.profile,args.output)
