"""Compose matching-camera whole-body anatomy study evidence, no redraws."""
import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def font(size):
    path = Path('/System/Library/Fonts/Supplemental/Arial.ttf')
    return ImageFont.truetype(str(path) if path.exists() else 'DejaVuSans.ttf', size)


def place(page, path, crop, box):
    image = Image.open(path).convert('RGB')
    assert image.size == (1500,1400)
    image = image.crop(crop)
    left, top, width, height = box
    scale = min(width/image.width, height/image.height)
    image = image.resize((round(image.width*scale),round(image.height*scale)), Image.Resampling.LANCZOS)
    page.paste(image, (left+(width-image.width)//2,top+(height-image.height)//2))
    return {'file': str(path), 'sha256': sha(path), 'crop': crop,
            'displaySize': list(image.size), 'method': 'Identical per-view crop and uniform resize only'}


def build(before, after, output):
    output.mkdir(parents=True,exist_ok=True)
    old = json.loads((before/'anatomy_study_report.json').read_text())
    new = json.loads((after/'anatomy_study_report.json').read_text())
    for key in ('canvasPixels','orthographicScaleNativeUnits','cameraTargetNative','camerasNative','posesDegreesFromSourceT','profileScope','garments'):
        assert old['anatomyStudy'][key] == new['anatomyStudy'][key], ('Mismatched presentation',key)
    recipe = {'scope': 'Actual before/after geometry renders, not drawings or native-motion/anatomy acceptance',
              'beforeInputSha256':old['studyInputJsonSha256'],'afterInputSha256':new['studyInputJsonSha256'],
              'sameCameraLightMaterialAndScale': True,'pages': []}
    page = Image.new('RGB',(1640,1420),'#303236')
    draw = ImageDraw.Draw(page)
    draw.text((30,20),'Общая форма · до и после',font=font(38),fill='white')
    inputs=[]
    for i,(view,label,folder) in enumerate((('back','Спина · до',before),('back','Спина · после',after),
                                           ('profile','Профиль · до',before),('profile','Профиль · после',after))):
        draw.text((i*410+205,95),label,font=font(27),fill='white',anchor='mm')
        inputs.append(place(page,folder/('body_a_'+view+'.png'),(520,0,980,1400),(i*410+10,130,390,1180)))
    draw.text((30,1340),'Одинаковые камеры, свет, материал и масштаб; руки опущены общей авторской позой.',font=font(22),fill='white')
    draw.text((30,1375),'Рабочая 3D-модель. Анатомия и нативные анимации ещё не приняты.',font=font(22),fill='#c4c7ce')
    path=output/'anatomy_before_after.png';page.save(path)
    recipe['pages'].append({'file':str(path),'sha256':sha(path),'inputs':inputs})

    page=Image.new('RGB',(1640,1700),'#303236');draw=ImageDraw.Draw(page)
    draw.text((30,20),'Т-поза · сравнение общей формы',font=font(38),fill='white')
    inputs=[]
    for row,(view,label) in enumerate((('front','Спереди'),('back','Сзади'))):
        draw.text((30,85+row*780),label,font=font(28),fill='white')
        for column,(folder,caption) in enumerate(((before,'До'),(after,'После'))):
            draw.text((410+column*820,125+row*780),caption,font=font(26),fill='white',anchor='mm')
            inputs.append(place(page,folder/('body_t_'+view+'.png'),(0,0,1500,1400),(column*820+20,150+row*780,780,720)))
    draw.text((30,1650),'Реальные рендеры; одинаковые ракурсы и масштаб, без перерисовки формы.',font=font(22),fill='white')
    path=output/'anatomy_t_pose_before_after.png';page.save(path)
    recipe['pages'].append({'file':str(path),'sha256':sha(path),'inputs':inputs})
    (output/'anatomy_comparison_recipe.json').write_text(json.dumps(recipe,ensure_ascii=False,indent=2)+'\n')
    return recipe


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--before',type=Path,required=True)
    parser.add_argument('--after',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args()
    build(args.before,args.after,args.output)
