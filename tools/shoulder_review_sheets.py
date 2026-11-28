"""Compose actual shoulder pose renders with identical per-pair scaling."""
import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def font(size):
    p=Path('/System/Library/Fonts/Supplemental/Arial.ttf')
    return ImageFont.truetype(str(p) if p.exists() else 'DejaVuSans.ttf',size)


def place(page,path,left,top):
    im=Image.open(path).convert('RGB')
    assert im.size==(1400,1000)
    page.paste(im.resize((700,500),Image.Resampling.LANCZOS),(left,top))
    return {'file':str(path),'sha256':sha(path),'crop':None,'displaySize':[700,500]}


def build(before,after,output):
    output.mkdir(parents=True,exist_ok=True)
    old=json.loads((before/'shoulder_study_report.json').read_text())
    new=json.loads((after/'shoulder_study_report.json').read_text())
    for key in ('canvasPixels','orthographicScaleNativeUnits','targetNative','garmentScope','allShoulderPartsVisible'):
        assert old['shoulderStudy'][key]==new['shoulderStudy'][key],('Presentation mismatch',key)
    recipe={'scope':'Actual 3D target mesh and weighted diagnostic poses; no anatomy redraw or native-animation acceptance',
            'beforeInputSha256':old['studyInputJsonSha256'],'afterInputSha256':new['studyInputJsonSha256'],
            'sameCamerasLightScaleMaterial':True,'pages':[]}
    page=Image.new('RGB',(1400,1810),'#303236');d=ImageDraw.Draw(page)
    d.text((25,18),'Плечи и подмышки · до и после',font=font(36),fill='white')
    d.text((350,82),'До',font=font(27),fill='white',anchor='mm')
    d.text((1050,82),'После',font=font(27),fill='white',anchor='mm')
    inputs=[]
    for row,(pose,view,title) in enumerate((('t','front','Т-поза · спереди'),('a','back','Руки опущены · сзади'),('raised','back','Руки подняты · сзади'))):
        y=105+row*555
        d.text((25,y),title,font=font(25),fill='white')
        for column,folder in enumerate((before,after)):
            inputs.append(place(page,folder/('shoulder_'+pose+'_'+view+'.png'),column*700,y+40))
    d.line((700,105,700,1755),fill='#60636c',width=2)
    d.text((25,1780),'Одинаковые камеры, свет и масштаб. Рабочая модель; нативные анимации не проверены.',font=font(20),fill='#d0d2d9')
    path=output/'shoulder_before_after.png';page.save(path)
    recipe['pages'].append({'file':str(path),'sha256':sha(path),'inputs':inputs})
    page=Image.new('RGB',(1400,2310),'#303236');d=ImageDraw.Draw(page)
    d.text((25,18),'Плечевой стык · контроль поз',font=font(36),fill='white')
    d.text((350,82),'Спереди',font=font(27),fill='white',anchor='mm')
    d.text((1050,82),'Сзади',font=font(27),fill='white',anchor='mm')
    inputs=[]
    for row,(pose,title) in enumerate((('t','Т-поза'),('mid','Промежуточная поза'),('a','Руки опущены'),('raised','Руки подняты'))):
        y=105+row*545;d.text((25,y),title,font=font(25),fill='white')
        for column,view in enumerate(('front','back')):
            inputs.append(place(page,after/('shoulder_'+pose+'_'+view+'.png'),column*700,y+35))
    d.text((25,2280),'Настоящие рендеры с весовой деформацией; исходные закрывающие грани сохранены.',font=font(20),fill='#d0d2d9')
    path=output/'shoulder_pose_matrix.png';page.save(path)
    recipe['pages'].append({'file':str(path),'sha256':sha(path),'inputs':inputs})
    (output/'shoulder_comparison_recipe.json').write_text(json.dumps(recipe,ensure_ascii=False,indent=2)+'\n')
    return recipe


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--before',type=Path,required=True)
    p.add_argument('--after',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    a=p.parse_args();build(a.before,a.after,a.output)
