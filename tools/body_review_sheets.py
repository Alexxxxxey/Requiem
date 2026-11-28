"""Compose evidence sheets from actual 3D renders and the drawn reference.

Uniform scaling only; no generated/inpainted model or hidden surface cleanup.
The concept is illustrative, so equal height is a silhouette aid, not metrology.
"""
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
BODY = ROOT / 'docs/assets/bodies/female_fit_v1'
REVIEW = BODY / 'review'


def evidence_sheet(folder,name,caption,tiles,columns,cell=(540,520),footer=None):
    """One common crop/label/layout path for actual form and surface evidence."""
    font='/System/Library/Fonts/Supplemental/Arial.ttf'
    if not Path(font).exists():font='DejaVuSans.ttf'
    title,label,note=(ImageFont.truetype(font,size) for size in (34,26,21))
    rows=(len(tiles)+columns-1)//columns
    page=Image.new('RGB',(columns*cell[0]+40,rows*cell[1]+145),'#303236')
    draw=ImageDraw.Draw(page);draw.text((24,20),caption,font=title,fill='white');inputs=[]
    for index,(path,text,crop) in enumerate(tiles):
        source=Image.open(path).convert('RGB')
        if crop:source=source.crop(crop)
        scale=min((cell[0]-26)/source.width,(cell[1]-48)/source.height)
        display=(round(source.width*scale),round(source.height*scale))
        image=source.resize(display,Image.Resampling.LANCZOS)
        x=(index%columns)*cell[0]+20;y=(index//columns)*cell[1]+85
        draw.text((x+cell[0]/2,y),text,font=label,anchor='mt',fill='white')
        page.paste(image,(round(x+(cell[0]-display[0])/2),y+42))
        inputs.append({'file':str(path.relative_to(ROOT)),'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),
                       'crop':crop,'displayPixels':display,'label':text})
    draw.text((24,page.height-38),footer or 'Рабочая модель в Blender; проверка в игре ещё не выполнена.',font=note,fill='#c4c7ce')
    output=folder/name;page.save(output)
    return {'file':str(output.relative_to(ROOT)),'sha256':hashlib.sha256(output.read_bytes()).hexdigest(),
            'canvasPixels':list(page.size),'inputs':inputs}


def leather_foundation_sheets(folder,report,report_path,views,concept_path=None):
    """Nine source/model pairs for the accepted six-view leather sheet.

    The drawn panels have independent illustrative cameras. No view is mirrored,
    stretched or registered as if it were a calibrated model projection.
    """
    concept=(concept_path or ROOT/'docs/assets/dark_seducer/cuirass_construction_v1/leather_foundation_v2.png').resolve()
    assert concept.is_relative_to(ROOT) and concept.is_file()
    with Image.open(concept) as source:
        assert source.size==(1536,1024), 'The leather comparison expects the six-view/three-detail sheet layout'
    profile=json.loads(Path(report['profile']).read_text())
    assert profile['geometry']['cuirass'].get('foundationOnly') is True, 'Do not label metal renders as a leather-only study'
    required=('front','rightprofile','back','oblique','leftprofile','rear_oblique','armhole','collar','lower')
    # The focused renderer records any temporary visibility change as a
    # diagnosticCutaway, including legitimate isolation of the garment from
    # other armor/hair. Accept only those explicit presentation-only objects;
    # hiding source BODY/head or any Cuirass geometry remains disallowed.
    presentation_prefixes=('Belt /','Boot /','Boot -','Boot 1 /','Forearm ',
                           'Glove /','Hair /','Helmet /','Helmet -','Helmet 1 /',
                           'Hip ','Shin ','Skirt /','Pauldron ')
    def presentation_only(row):
        hidden=row.get('hiddenObjects',[])
        return not row['diagnosticCutaway'] or bool(hidden) and all(
            item.startswith(presentation_prefixes) for item in hidden)
    assert all(name in views and presentation_only(views[name]) for name in required), 'Render all six leather views and three details with the full BODY and garment visible'
    assert views['leftprofile']['eyeNative'][0]<views['leftprofile']['targetNative'][0]
    assert views['rear_oblique']['eyeNative'][0]<views['rear_oblique']['targetNative'][0], 'Use the rear-left camera to match the drawn view; never mirror the render'
    pixels=report['pixels']
    for name in required:
        with Image.open(folder/views[name]['file']) as actual:
            assert actual.size==(pixels,pixels), (name,actual.size)
    layouts=(
        ('front','Спереди',(150,64,435,370),(110,135,790,845)),
        ('rightprofile','Справа',(675,64,925,370),(260,135,830,845)),
        ('back','Сзади',(1125,64,1435,370),(100,135,800,845)),
        ('oblique','Три четверти спереди',(150,406,455,720),(150,135,830,845)),
        ('leftprofile','Слева',(665,406,920,720),(70,135,640,845)),
        ('rear_oblique','Три четверти сзади',(1125,406,1455,720),(70,135,810,845)),
    )
    details=(
        ('armhole','Пройма и плечо',(75,785,485,1014),(0,235,900,855)),
        ('collar','Край и шов',(520,785,986,1014),(0,275,900,875)),
        ('lower','Низ и крепление',(1020,785,1526,1014),(40,300,900,825)),
    )
    def model_tile(row):
        name,label,_,crop=row
        crop=tuple(round(value*pixels/900) for value in crop)
        return folder/views[name]['file'],'3D · '+label,crop
    sheets=[]
    for name,caption,rows in (
        ('leather_foundation_front_profile_back.png','Кожаная основа · перед, бок и спина',layouts[:3]),
        ('leather_foundation_oblique_views.png','Кожаная основа · три четверти и левый бок',layouts[3:]),
        ('leather_foundation_detail_comparison.png','Кожаная основа · пройма, воротник и крепление',details),
    ):
        tiles=[(concept,'2D · '+row[1],row[2]) for row in rows]
        tiles.extend(model_tile(row) for row in rows)
        sheets.append(evidence_sheet(folder,name,caption,tiles,3,(550,565),
            'Рисунок не калиброван. Реальная кожаная основа: только обрезка, равномерный масштаб и подписи; без зеркалирования.'))
    receipt={
        'stage':'Leather foundation alone; metal cuirass/pauldron art acceptance is not evaluated by these sheets',
        'method':'Six drawn torso views plus three construction details paired with actual saved-scene renders. Fixed crops, uniform resizing and labels only; no warping, mirroring, redraw, inpainting or surface cleanup.',
        'scope':'The accepted drawing defines appearance and one coherent garment, not metric orthographic calibration. Visual similarity, contact/pose checks and native/game acceptance remain separate.',
        'sourceConcept':{'file':str(concept.relative_to(ROOT)),'sha256':hashlib.sha256(concept.read_bytes()).hexdigest(),'canvasPixels':[1536,1024]},
        'composerSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        'renderReceipt':{'file':str(report_path.relative_to(ROOT)),'sha256':hashlib.sha256(report_path.read_bytes()).hexdigest()},
        'sourceSceneSha256':report['sourceBefore']['scene'],
        'sourceProfileSha256':report['sourceBefore']['profile'],
        'sourceSceneUnchangedDuringRender':report['sourceBefore']==report['sourceAfter'],
        'presentationIsolation':'Only explicitly named non-cuirass armor and Hair may be temporarily hidden; BODY, head and complete leather garment stay visible',
        'viewPairs':[{'renderView':row[0],'label':row[1],'conceptCrop':row[2],'actualCropAt900Pixels':row[3],
                      'eyeNative':views[row[0]]['eyeNative'],'targetNative':views[row[0]]['targetNative'],
                      'orthographicScaleNative':views[row[0]]['orthographicScaleNative'],
                      'hiddenPresentationObjects':views[row[0]].get('hiddenObjects',[])} for row in (*layouts,*details)],
        'sheets':sheets,
    }
    (folder/'leather_foundation_comparison_recipe.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n')


def shoulder_contour_sheets(folder,before_folder):
    """Matched high-angle evidence for both shoulders and their front turns.

    Camera equality is verified in native scene units. Each pair uses the same
    normalized crop, even when the source PNG resolutions differ.
    """
    folder,before=folder.resolve(),before_folder.resolve()
    base=ROOT/'docs/assets/dark_seducer'
    assert folder.is_relative_to(base) and before.is_relative_to(base)
    reports={key:json.loads((path/'cuirass_review.json').read_text())
             for key,path in (('before',before),('after',folder))}
    required=(('shoulder_high_right','Правое плечо сверху',(240,420,1000,1000)),
              ('shoulder_high_left','Левое плечо сверху',(0,420,760,1000)),
              ('shoulders_top_front','Оба плеча сверху',(100,390,900,850)))
    camera_fields=('eyeNative','targetNative','orthographicScaleNative')
    presentation_prefixes=('Belt /','Boot /','Boot -','Boot 1 /','Forearm ',
                           'Glove /','Hair /','Helmet /','Helmet -','Helmet 1 /',
                           'Hip ','Shin ','Skirt /','Pauldron ')
    views={}
    for key,report in reports.items():
        assert report['status'].startswith('RENDERED') and report['pauldronsOmitted'] is True
        assert report['sourceBefore']==report['sourceAfter'], (key,'render source changed')
        profile=json.loads(Path(report['profile']).read_text())
        assert profile['geometry']['cuirass'].get('foundationOnly') is True
        views[key]={Path(row['file']).stem:row for row in report['views']}
        for name,_,_ in required:
            assert name in views[key], (key,name,'missing shoulder camera')
            row=views[key][name];hidden=row.get('hiddenObjects',[])
            assert not row['diagnosticCutaway'] or bool(hidden) and all(
                item.startswith(presentation_prefixes) for item in hidden), (key,name,'BODY or garment was hidden')
    for name,_,_ in required:
        assert all(views['before'][name][field]==views['after'][name][field]
                   for field in camera_fields), (name,'shoulder cameras differ')
        assert views['before'][name].get('hiddenObjects',[])==views['after'][name].get('hiddenObjects',[]), (name,'presentation visibility differs')
    tiles=[];pairs=[]
    for key,path,prefix in (('before',before,'До'),('after',folder,'После')):
        report=reports[key];pixels=report['pixels']
        for name,label,crop in required:
            row=views[key][name];source=path/row['file']
            with Image.open(source) as actual:
                assert actual.size==(pixels,pixels), (key,name,actual.size)
            box=tuple(round(value*pixels/1000) for value in crop)
            tiles.append((source,prefix+' · '+label,box))
            camera={field:row[field] for field in camera_fields}
            pairs.append({'stage':key,'renderView':name,'cameraNative':camera,
                          'cameraSha256':hashlib.sha256(json.dumps(camera,sort_keys=True,separators=(',',':')).encode()).hexdigest(),
                          'sourcePixels':[pixels,pixels],'cropAt1000Pixels':crop,'actualCrop':box})
    sheet=evidence_sheet(folder,'shoulder_contour_before_after.png',
        'Кожаная основа · контур плеча до и после',tiles,3,(600,485),
        'Реальные рендеры: одинаковые камеры и обрезка, равномерный масштаб; без зеркалирования и правки поверхности.')
    receipt={'stage':'Local shoulder contour before/after; visual acceptance remains a separate inspection',
        'method':'Matched native cameras, fixed proportional crops, uniform resizing and labels only. No warping, mirroring, redraw, inpainting or surface cleanup.',
        'composerSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        'renderReceipts':{key:{'file':str((path/'cuirass_review.json').relative_to(ROOT)),
                              'sha256':hashlib.sha256((path/'cuirass_review.json').read_bytes()).hexdigest(),
                              'sourceBefore':reports[key]['sourceBefore'],'sourceAfter':reports[key]['sourceAfter']}
                          for key,path in (('before',before),('after',folder))},
        'viewPairs':pairs,'sheets':[sheet]}
    (folder/'shoulder_contour_comparison_recipe.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n')


def breast_fit_sheets(folder,before_folder):
    """Show the actual breast fit before/after with one fixed crop per camera.

    This is a visual comparison of two garment builds on the same BODY, not a
    registration against an illustrative concept or a substitute for fit QA.
    """
    folder,before=folder.resolve(),before_folder.resolve()
    base=ROOT/'docs/assets/dark_seducer'
    assert folder.is_relative_to(base) and before.is_relative_to(base)
    reports={key:json.loads((path/'cuirass_review.json').read_text())
             for key,path in (('before',before),('after',folder))}
    required=(('front','Спереди',(170,285,830,870)),
              ('rightprofile','В профиль',(270,285,845,870)),
              ('oblique','Три четверти',(180,285,910,870)))
    camera_fields=('eyeNative','targetNative','orthographicScaleNative')
    presentation_prefixes=('Belt /','Boot /','Boot -','Boot 1 /','Forearm ',
                           'Glove /','Hair /','Helmet /','Helmet -','Helmet 1 /',
                           'Hip ','Shin ','Skirt /','Pauldron ')
    views={}
    for key,report in reports.items():
        assert report['status'].startswith('RENDERED') and report['pauldronsOmitted'] is True
        assert report['sourceBefore']==report['sourceAfter'], (key,'render source changed')
        profile_path=Path(report['profile'])
        assert hashlib.sha256(profile_path.read_bytes()).hexdigest()==report['sourceBefore']['profile'], (key,'profile changed after render')
        profile=json.loads(profile_path.read_text())
        assert profile['geometry']['cuirass'].get('foundationOnly') is True
        views[key]={Path(row['file']).stem:row for row in report['views']}
        for name,_,_ in required:
            assert name in views[key], (key,name,'missing breast-fit camera')
            row=views[key][name];hidden=row.get('hiddenObjects',[])
            assert not row['diagnosticCutaway'] or bool(hidden) and all(
                item.startswith(presentation_prefixes) for item in hidden), (key,name,'BODY or garment was hidden')
    for name,_,_ in required:
        assert all(views['before'][name][field]==views['after'][name][field]
                   for field in camera_fields), (name,'breast-fit cameras differ')
        assert views['before'][name].get('hiddenObjects',[])==views['after'][name].get('hiddenObjects',[]), (name,'presentation visibility differs')
    tiles=[];pairs=[]
    for name,label,crop in required:
        for key,path,prefix in (('before',before,'До'),('after',folder,'После')):
            report=reports[key];pixels=report['pixels'];row=views[key][name];source=path/row['file']
            with Image.open(source) as actual:
                assert actual.size==(pixels,pixels), (key,name,actual.size)
            box=tuple(round(value*pixels/1000) for value in crop)
            tiles.append((source,prefix+' · '+label,box))
            camera={field:row[field] for field in camera_fields}
            pairs.append({'stage':key,'renderView':name,'cameraNative':camera,
                          'cameraSha256':hashlib.sha256(json.dumps(camera,sort_keys=True,separators=(',',':')).encode()).hexdigest(),
                          'sourcePixels':[pixels,pixels],'cropAt1000Pixels':crop,'actualCrop':box})
    sheet=evidence_sheet(folder,'breast_fit_before_after.png',
        'Кожаная основа · прилегание до и после',tiles,2,(610,535),
        'Тело неизменно; одинаковые камеры и обрезка. Только равномерный масштаб и подписи; без ретуши.')
    receipt={'stage':'Actual breast-conforming leather before/after; visual acceptance remains a separate inspection',
        'method':'Matched native cameras, fixed proportional crops, uniform resizing and labels only. No warping, mirroring, redraw, inpainting or surface cleanup.',
        'composerSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        'renderReceipts':{key:{'file':str((path/'cuirass_review.json').relative_to(ROOT)),
                              'sha256':hashlib.sha256((path/'cuirass_review.json').read_bytes()).hexdigest(),
                              'sourceBefore':reports[key]['sourceBefore'],'sourceAfter':reports[key]['sourceAfter']}
                          for key,path in (('before',before),('after',folder))},
        'viewPairs':pairs,'sheets':[sheet]}
    (folder/'breast_fit_comparison_recipe.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n')


def rear_fit_sheets(folder,before_folder,concept_path=None):
    """Compare the exposed rear leather with its drawing and actual baseline.

    Drawn panels are illustrative. Before/after model cameras and normalized
    crops must match; no body/garment part may be hidden to improve a contour.
    """
    folder,before=folder.resolve(),before_folder.resolve()
    base=ROOT/'docs/assets/dark_seducer'
    assert folder.is_relative_to(base) and before.is_relative_to(base)
    concept=(concept_path or base/'cuirass_construction_v1/leather_foundation_v2.png').resolve()
    assert concept.is_relative_to(ROOT) and concept.is_file()
    with Image.open(concept) as source:
        assert source.size==(1536,1024), 'Expected the selected leather V2 sheet'
    reports={key:json.loads((path/'cuirass_review.json').read_text())
             for key,path in (('before',before),('after',folder))}
    required=(('back','Сзади',(1125,64,1435,370),(110,155,890,880)),
              ('rear_oblique','Сзади под углом',(1125,406,1455,720),(80,155,900,880)),
              ('lower','Низ и крепление',(1020,785,1526,1014),(45,330,1000,920)))
    camera_fields=('eyeNative','targetNative','orthographicScaleNative')
    presentation_prefixes=('Belt /','Boot /','Boot -','Boot 1 /','Forearm ',
                           'Glove /','Hair /','Helmet /','Helmet -','Helmet 1 /',
                           'Hip ','Shin ','Skirt /','Pauldron ')
    views={}
    def valid_visibility(row):
        hidden=row.get('hiddenObjects',[])
        return not row['diagnosticCutaway'] or bool(hidden) and all(
            item.startswith(presentation_prefixes) for item in hidden)
    for key,report in reports.items():
        assert report['status'].startswith('RENDERED') and report['pauldronsOmitted'] is True
        assert report['sourceBefore']==report['sourceAfter'], (key,'render source changed')
        profile_path=Path(report['profile'])
        assert hashlib.sha256(profile_path.read_bytes()).hexdigest()==report['sourceBefore']['profile'], (key,'profile changed after render')
        assert json.loads(profile_path.read_text())['geometry']['cuirass'].get('foundationOnly') is True
        views[key]={Path(row['file']).stem:row for row in report['views']}
        for name,_,_,_ in required:
            assert name in views[key] and valid_visibility(views[key][name]), (key,name,'missing view or BODY/garment hidden')
    for name,_,_,_ in required:
        assert all(views['before'][name][field]==views['after'][name][field]
                   for field in camera_fields), (name,'rear cameras differ')
        assert views['before'][name].get('hiddenObjects',[])==views['after'][name].get('hiddenObjects',[]), (name,'presentation visibility differs')
    tiles=[];pairs=[]
    for name,label,drawn_crop,crop in required:
        tiles.append((concept,'2D · '+label,drawn_crop))
        for key,path,prefix in (('before',before,'До'),('after',folder,'После')):
            report=reports[key];pixels=report['pixels'];row=views[key][name];source=path/row['file']
            with Image.open(source) as actual:
                assert actual.size==(pixels,pixels), (key,name,actual.size)
            box=tuple(round(value*pixels/1000) for value in crop)
            tiles.append((source,prefix+' · '+label,box))
            camera={field:row[field] for field in camera_fields}
            pairs.append({'stage':key,'renderView':name,'cameraNative':camera,
                          'cameraSha256':hashlib.sha256(json.dumps(camera,sort_keys=True,separators=(',',':')).encode()).hexdigest(),
                          'sourcePixels':[pixels,pixels],'conceptCrop':drawn_crop,
                          'cropAt1000Pixels':crop,'actualCrop':box})
    sheets=[evidence_sheet(folder,'rear_fit_concept_before_after.png',
        'Кожаная основа · спина: концепт, до и после',tiles,3,(560,550),
        'Рисунок не калиброван. Модели: одинаковые камеры и обрезка; равномерный масштаб, без ретуши.')]
    details=(('rear_arch','Верхняя дуга и плечи',(0,90,1000,970)),
             ('rear_bar','Нижняя перемычка',(0,280,1000,700)),
             ('rear_oblique_right','Другой задний ракурс',(80,135,950,900)))
    if all(name in views['after'] for name,_,_ in details):
        detail_tiles=[]
        for name,label,crop in details:
            row=views['after'][name];assert valid_visibility(row), (name,'BODY/garment hidden')
            source=folder/row['file']
            with Image.open(source) as actual:
                assert actual.size==(reports['after']['pixels'],reports['after']['pixels'])
            box=tuple(round(value*reports['after']['pixels']/1000) for value in crop)
            detail_tiles.append((source,label,box))
            camera={field:row[field] for field in camera_fields}
            pairs.append({'stage':'after detail','renderView':name,'cameraNative':camera,
                          'cameraSha256':hashlib.sha256(json.dumps(camera,sort_keys=True,separators=(',',':')).encode()).hexdigest(),
                          'sourcePixels':[reports['after']['pixels']]*2,
                          'cropAt1000Pixels':crop,'actualCrop':box})
        sheets.append(evidence_sheet(folder,'rear_construction_details.png',
            'Кожаная основа · открытая спина и крепления',detail_tiles,3,(560,560),
            'Тело и кожаная основа не скрыты; обрезка и равномерный масштаб, без зеркалирования и ретуши.'))
    receipt={'stage':'Exposed rear leather construction and actual before/after; art acceptance separate',
        'method':'Illustrative drawing crops; actual before/after have identical native cameras and fixed proportional crops. Uniform scale and labels only; no warping, mirroring, redraw or surface cleanup.',
        'sourceConcept':{'file':str(concept.relative_to(ROOT)),'sha256':hashlib.sha256(concept.read_bytes()).hexdigest()},
        'composerSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        'renderReceipts':{key:{'file':str((path/'cuirass_review.json').relative_to(ROOT)),
                              'sha256':hashlib.sha256((path/'cuirass_review.json').read_bytes()).hexdigest(),
                              'sourceBefore':reports[key]['sourceBefore'],'sourceAfter':reports[key]['sourceAfter']}
                          for key,path in (('before',before),('after',folder))},
        'viewPairs':pairs,'sheets':sheets}
    (folder/'rear_fit_comparison_recipe.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n')


def rear_junction_sheets(folder,before_folder,concept_path=None):
    """Large, matched patches for the five rear junctions marked by the user.

    Keep sufficient adjacent shoulder/strap/panel context to assess the curve
    direction and attachment, rather than isolating a buckle from its support.
    Before/after crops use identical normalized image coordinates. The drawing
    receives only a fixed crop and uniform resize, never a local registration.
    """
    folder,before=folder.resolve(),before_folder.resolve()
    base=ROOT/'docs/assets/dark_seducer'
    assert folder.is_relative_to(base) and before.is_relative_to(base)
    concept=(concept_path or base/'cuirass_construction_v1/leather_foundation_v2.png').resolve()
    assert concept.is_relative_to(ROOT) and concept.is_file()
    with Image.open(concept) as source:
        assert source.size==(1536,1024), 'Expected the selected leather V2 sheet'
    # Coordinates on the original 1536x1024 drawing and on a normalized
    # 1000x1000 actual render. No row may change its crop for the new model.
    required=(
        ('upper_back','back','Верхний стык сзади',
         (1130,95,1280,215),(210,270,460,500)),
        ('upper_oblique','rear_oblique','Верхний стык под углом',
         (1135,435,1310,575),(300,270,580,505)),
        ('lower_back','back','Нижний стык сзади',
         (1130,245,1285,375),(220,580,440,820)),
        ('lower_oblique','rear_oblique','Нижний стык под углом',
         (1120,565,1320,730),(240,555,580,825)),
        ('lower_panel','lower','Боковая панель и крепление',
         (1020,780,1370,1018),(60,280,630,820)),
    )
    camera_fields=('eyeNative','targetNative','orthographicScaleNative')
    presentation_prefixes=('Belt /','Boot /','Boot -','Boot 1 /','Forearm ',
                           'Glove /','Hair /','Helmet /','Helmet -','Helmet 1 /',
                           'Hip ','Shin ','Skirt /','Pauldron ')
    reports={};views={};pinned={concept:hashlib.sha256(concept.read_bytes()).hexdigest()}
    for key,path in (('before',before),('after',folder)):
        report_path=path/'cuirass_review.json'
        report=json.loads(report_path.read_text());reports[key]=report
        assert report['status'].startswith('RENDERED') and report['pauldronsOmitted'] is True
        assert report['sourceBefore']==report['sourceAfter'], (key,'render source changed')
        profile_path=Path(report['profile'])
        assert hashlib.sha256(profile_path.read_bytes()).hexdigest()==report['sourceBefore']['profile'], (key,'profile changed after render')
        assert json.loads(profile_path.read_text())['geometry']['cuirass'].get('foundationOnly') is True
        pinned[profile_path]=hashlib.sha256(profile_path.read_bytes()).hexdigest()
        pinned[report_path]=hashlib.sha256(report_path.read_bytes()).hexdigest()
        views[key]={Path(row['file']).stem:row for row in report['views']}
        for name in {row[1] for row in required}:
            assert name in views[key], (key,name,'missing rear junction camera')
            row=views[key][name];hidden=row.get('hiddenObjects',[])
            assert all(item.startswith(presentation_prefixes) for item in hidden), (key,name,'BODY or garment hidden')
            assert not row['diagnosticCutaway'] or bool(hidden), (key,name,'unrecorded visibility change')
            source_path=path/row['file']
            with Image.open(source_path) as actual:
                assert actual.size==(report['pixels'],report['pixels']), (key,name,actual.size)
            pinned[source_path]=hashlib.sha256(source_path.read_bytes()).hexdigest()
    for name in {row[1] for row in required}:
        assert all(views['before'][name][field]==views['after'][name][field]
                   for field in camera_fields), (name,'rear junction cameras differ')
        assert views['before'][name].get('hiddenObjects',[])==views['after'][name].get('hiddenObjects',[]), (name,'presentation visibility differs')
    tiles=[];pairs=[]
    for region,name,label,drawn_crop,crop in required:
        tiles.append((concept,'2D · '+label,drawn_crop))
        stages=[]
        for key,path,prefix in (('before',before,'До'),('after',folder,'После')):
            report=reports[key];pixels=report['pixels'];row=views[key][name]
            box=tuple(round(value*pixels/1000) for value in crop)
            tiles.append((path/row['file'],prefix+' · '+label,box))
            camera={field:row[field] for field in camera_fields}
            stages.append({'stage':key,'renderView':name,
                           'cameraNative':camera,
                           'cameraSha256':hashlib.sha256(json.dumps(camera,sort_keys=True,separators=(',',':')).encode()).hexdigest(),
                           'sourcePixels':[pixels,pixels],
                           'cropAt1000Pixels':crop,'actualCrop':box,
                           'hiddenPresentationObjects':row.get('hiddenObjects',[])})
        pairs.append({'region':region,'label':label,
                      'conceptCropOriginal1536x1024':drawn_crop,
                      'conceptCropNormalized':[drawn_crop[0]/1536,drawn_crop[1]/1024,drawn_crop[2]/1536,drawn_crop[3]/1024],
                      'actualCropNormalized':[value/1000 for value in crop],
                      'models':stages})
    footer='Одни и те же участки: одинаковые камеры и обрезки моделей; только равномерный масштаб, без зеркалирования и ретуши.'
    sheets=[evidence_sheet(folder,'rear_junction_concept_before_after.png',
        'Кожаная основа · отмеченные стыки: концепт, до и после',tiles,3,(610,500),footer),
        evidence_sheet(folder,'rear_junction_upper_comparison.png',
        'Кожаная основа · верхние стыки',tiles[:6],3,(610,500),footer),
        evidence_sheet(folder,'rear_junction_lower_comparison.png',
        'Кожаная основа · нижние стыки и боковая панель',tiles[6:],3,(610,500),footer)]
    assert all(hashlib.sha256(path.read_bytes()).hexdigest()==expected
               for path,expected in pinned.items()), 'A comparison input changed during composition'
    receipt={'stage':'Five user-marked rear junction comparisons; exact local art inspection remains required',
        'method':'Fixed original drawing crops, identical native before/after cameras and proportional model crops; uniform resize and labels only. No mirroring, local warp, redraw, inpainting or surface cleanup.',
        'scope':'Assess upper yoke/strap and lower panel/buckle/bar junctions with their adjacent support curves visible. Drawing cameras are illustrative; no artificial local registration is applied.',
        'sourceConcept':{'file':str(concept.relative_to(ROOT)),'sha256':pinned[concept],'canvasPixels':[1536,1024]},
        'composerSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        'renderReceipts':{key:{'file':str((path/'cuirass_review.json').relative_to(ROOT)),
                              'sha256':pinned[path/'cuirass_review.json'],
                              'sourceBefore':reports[key]['sourceBefore'],'sourceAfter':reports[key]['sourceAfter']}
                          for key,path in (('before',before),('after',folder))},
        'inputFilesUnchangedDuringComposition':True,'junctions':pairs,'sheets':sheets}
    (folder/'rear_junction_comparison_recipe.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n')


def cuirass_study_sheets(folder,before_folder=None,concept_path=None,leather_foundation=False):
    """Compare the actual no-pauldron cuirass with its existing B4 references.

    This focused mode intentionally does not use the hip-plate layouts. C1's
    inset is a shoulder construction study, not a complete bare-shoulder view.
    """
    folder=folder.resolve()
    base=ROOT/'docs/assets/dark_seducer'
    assert folder.is_relative_to(base), 'Keep authored armor evidence in its existing asset tree'
    report_path=folder/'cuirass_review.json'
    report=json.loads(report_path.read_text())
    assert report['status'].startswith('RENDERED')
    assert report['sourceBefore']==report['sourceAfter'], 'Only completed unmodified-source renders'
    assert report['pauldronsOmitted'] is True, 'This review evaluates the cuirass without pauldrons'
    views={Path(row['file']).stem:row for row in report['views']}
    if leather_foundation:
        assert before_folder is None, 'The leather stage compares the selected drawing, not a previous metal assembly'
        return leather_foundation_sheets(folder,report,report_path,views,concept_path)
    assert concept_path is None, '--cuirass-concept currently belongs to the leather-foundation comparison'
    required=('front','rightprofile','back','oblique','armhole','collar')
    assert all(name in views and not views[name]['diagnosticCutaway'] for name in required)
    pixels=report['pixels']
    for name in required:
        with Image.open(folder/views[name]['file']) as actual:
            assert actual.size==(pixels,pixels), (name,actual.size)
    def actual(name,crop=None):
        if crop:
            crop=tuple(round(value*pixels/900) for value in crop)
        return folder/views[name]['file'],crop
    def tile(name,label,crop=None):
        path,box=actual(name,crop)
        return path,label,box
    color=ROOT/'docs/assets/character_visuals/body3_b4_reference_v1/color/armor_details.png'
    robert=ROOT/'docs/assets/character_visuals/dark_seducer_robert_frame_v1/armor_turnaround.png'
    original=base/'concept_b4_front_back.png'
    construction=base/'b4_construction_c1.png'
    sheets=[]
    sheets.append(evidence_sheet(folder,'cuirass_concept_comparison.png',
        'Кираса · концепт и модель без наплечников',[
            (color,'2D · грудь и нижний край',(10,205,240,490)),
            (robert,'2D · профиль',(704,180,875,365)),
            (color,'2D · открытая спина',(435,175,760,490)),
            tile('front','3D · спереди',(160,210,745,755)),
            tile('rightprofile','3D · сбоку',(310,210,740,755)),
            tile('back','3D · сзади',(160,210,750,755)),
        ],3,(525,570),
        'Концепты не являются точными проекциями. Модель показана без наплечников; только обрезка, масштаб и подписи.'))
    sheets.append(evidence_sheet(folder,'cuirass_collar_armhole_comparison.png',
        'Кираса · воротник и плечевой узел',[
            (original,'2D · исходная кираса B4',(365,140,585,330)),
            (construction,'2D · плечевой узел C1',(240,550,495,855)),
            (color,'2D · воротник и пройма',(15,200,285,440)),
            tile('collar','3D · разрез воротника'),
            tile('armhole','3D · пройма'),
            tile('oblique','3D · три четверти',(235,215,780,755)),
        ],3,(525,570),
        'В C1 показана конструкция плечевого узла. Цвет B4/C1 переопределён серым металлом; рисунки не подменяют 3D.'))
    if before_folder:
        before=before_folder.resolve()
        assert before.is_relative_to(base)
        old_report_path=before/'cuirass_review.json'
        old=json.loads(old_report_path.read_text())
        old_views={Path(row['file']).stem:row for row in old['views']}
        assert old['sourceBefore']==old['sourceAfter'] and old['pauldronsOmitted'] is True
        assert old['pixels']==pixels
        camera=('eyeNative','targetNative','orthographicScaleNative')
        tiles=[]
        for name,label in (('front','Спереди'),('rightprofile','Профиль'),('back','Сзади'),('oblique','Три четверти')):
            assert all(old_views[name][key]==views[name][key] for key in camera), (name,'cameras differ')
            assert not old_views[name]['diagnosticCutaway'] and not views[name]['diagnosticCutaway']
            tiles.append((before/old_views[name]['file'],label+' · до',None))
            tiles.append(tile(name,label+' · текущая модель'))
        sheets.append(evidence_sheet(folder,'cuirass_before_after.png','Кираса · одинаковые камеры без наплечников',
            tiles,2,(610,595),
            'Реальные сохранённые рендеры. Одинаковые камеры и масштаб; материал кирасы мог измениться.'))
    receipt={'method':'Existing B4/C1/grey-green references and actual cuirass scene renders; fixed crops, uniform resizing and labels only. No redraw, inpainting or surface cleanup.',
        'scope':'Cuirass without pauldrons. C1 shoulder inset is a partial construction study, not a complete no-pauldron design. Drawings are illustrative, not calibrated projections; no art or native-motion PASS follows.',
        'composerSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        'renderReceipt':{'file':str(report_path.relative_to(ROOT)),'sha256':hashlib.sha256(report_path.read_bytes()).hexdigest()},
        'sheets':sheets}
    if before_folder:
        receipt['baselineRenderReceipt']={'file':str(old_report_path.relative_to(ROOT)),
            'sha256':hashlib.sha256(old_report_path.read_bytes()).hexdigest()}
    (folder/'cuirass_comparison_recipe.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n')


def frame_study_sheets(folder):
    """Compare raw Robert and the bounded frame-only candidate at equal scale."""
    folder=folder.resolve()
    assert folder==BODY/'robert_frame_study_v1'
    reports={key:json.loads((folder/key/'form_study_report.json').read_text())
             for key in ('source','candidate')}
    # Exact camera/pose equality is required, rather than separate height fits.
    audits={key:report['formStudy'] for key,report in reports.items()}
    views={key:{row['name']:row for row in audit['views']} for key,audit in audits.items()}
    assert set(views['source'])==set(views['candidate'])
    for name in views['source']:
        for field in ('eyeNative','targetNative','orthographicScaleNative','canvasPixels','hiddenArmSide'):
            assert views['source'][name][field]==views['candidate'][name][field],(name,field)
    sheets=[]
    neutral=[('form_a_front','Спереди'),('form_a_back','Сзади'),('form_a_profile_right','Сбоку')]
    sheets.append(evidence_sheet(folder,'frame_front_comparison.png','Robert · оригинал и проба',[
        (folder/key/'form_a_front.png',label,(320,0,1180,1400))
        for key,label in (('source','Оригинал'),('candidate','Плечи и таз чуть шире'))],2,(560,930)))
    sheets.append(evidence_sheet(folder,'frame_before_after.png','Robert · небольшая правка плеч и таза',[
        (folder/key/(view+'.png'),caption+' · '+label,(320,0,1180,1400))
        for view,caption in neutral
        for key,label in (('source','Оригинал'),('candidate','Проба'))],2,(560,730)))
    motion=[('form_t_front','T-поза'),('pose_raised_front','Руки вверх'),
            ('pose_stride_front','Шаг'),('pose_sit_oblique_right','Сидя')]
    sheets.append(evidence_sheet(folder,'frame_pose_comparison.png','Robert · одинаковые взвешенные позы',[
        (folder/key/(view+'.png'),caption+' · '+label,None)
        for view,caption in motion
        for key,label in (('source','Оригинал'),('candidate','Проба'))],2,(560,600)))
    receipt={'method':'Same pose matrices, cameras, materials and light; identical per-pair crop and uniform resize only; no shape redraw/retouching',
             'scope':'Bounded authoring comparison. Native KF motion, full contact/equipment and anatomical or user acceptance are not certified.',
             'sourceBodyJsonSha256':reports['source']['studyInputJsonSha256'],
             'candidateBodyJsonSha256':reports['candidate']['studyInputJsonSha256'],
             'matchedCameraViews':len(views['source']),'sheets':sheets}
    (folder/'comparison_recipe.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n')


def armor_contour_sheets(folder,before_folder=None):
    """Focused cut/overlap evidence using the existing sheet layout owner."""
    folder=folder.resolve()
    revision=int(folder.name.removeprefix('frame_fit_v'))
    assert folder.name==f'frame_fit_v{revision}' and revision in (17,18,19,20)
    default_baseline=17 if revision==19 else revision-1
    before=(before_folder or folder.parent/f'frame_fit_v{default_baseline}').resolve()
    baseline_revision=int(before.name.removeprefix('frame_fit_v'))
    assert before.name==f'frame_fit_v{baseline_revision}'
    if revision==18:
        assert baseline_revision==17, 'The local root sheet compares actual V17 and V18 geometry'
    if revision==19:
        assert baseline_revision==17, 'The V19 comparison retains the accepted V17 baseline, not rejected V18'
    if revision==20:
        assert baseline_revision==19, 'V20 curvature review must show the actual previous V19 model'
    baseline_model,current_model=f'V{baseline_revision}',f'V{revision}'
    report=json.loads((folder/'armor_study_report.json').read_text())
    old=json.loads((before/'armor_study_report.json').read_text())
    renders=json.loads((folder/'contour_comparison_render_receipt.json').read_text())
    if revision>=19:
        assert renders['status'].startswith('RENDERED') and renders['inputFilesUnchanged'] is True, 'Compose only completed final matched renders'
    fields=('eyeNative','targetNative','orthographicScaleNative','canvasPixels')
    paired={}
    for row in renders['views']:
        path=folder/row['file']
        assert path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest()==row['sha256']
        paired[row['model'],row['name']]=row
    for model,directory in ((baseline_model,before),(current_model,folder)):
        source=renders['sourceScenes'][model]
        assert Path(source['file']).resolve()==directory/'armor_t_pose.blend'
        assert hashlib.sha256(Path(source['file']).read_bytes()).hexdigest()==source['sha256']
        source_report=old if model==baseline_model else report
        profile=renders['profiles'][model]
        assert Path(profile['file']).resolve()==Path(source_report['armorStudy']['profile']).resolve()
        assert profile['sha256']==source_report['armorStudy']['profileSha256']
        assert hashlib.sha256(Path(profile['file']).read_bytes()).hexdigest()==profile['sha256']
    sheets=[];tiles=[]
    contour_views=[('front','Спереди'),('profile','Сбоку'),('oblique','Три четверти'),('back','Сзади')]
    if revision>=19:contour_views.append(('rear_oblique','Сзади под углом'))
    for name,label in contour_views:
        assert all(paired[baseline_model,name][field]==paired[current_model,name][field] for field in fields)
        for model in (baseline_model,current_model):
            tiles.append((folder/paired[model,name]['file'],label+' · '+model,None))
    sheets.append(evidence_sheet(folder,'plate_contour_before_after.png','Пластины · контур и нахлёст',tiles,2,(610,570),
        'Одинаковые камеры и T-поза. Реальная геометрия, ткань и крепления; без перерисовки.'))
    construction=folder.parent/'b4_construction_c1.png'
    color=ROOT/'docs/assets/character_visuals/body3_b4_reference_v1/color/armor_details.png'
    sheets.append(evidence_sheet(folder,'plate_concept_comparison.png',f'Пластины {current_model} · форма и взаимное положение',[
        (construction,'2D · конструкция C1',(990,75,1530,585)),
        (color,'2D · вид спереди',(8,515,385,958)),
        (color,'2D · сбоку и сзади',(395,515,773,958)),
        (folder/paired[current_model,'oblique']['file'],'3D · три четверти',None),
        (folder/paired[current_model,'front']['file'],'3D · спереди',None),
        (folder/paired[current_model,'profile']['file'],'3D · сбоку',None)],3,(550,590),
        'Рисунки задают форму, а не точную проекцию. Палитра C1 заменена серым металлом и зелёной тканью.'))
    if revision in (18,19,20):
        root_tiles=[]
        # One hip per view, with exactly the same pixel crop for both saved
        # 1200px 3D renders. The drawings illustrate the joint, not its scale.
        root_views=(
                ('front','Спереди',(10,675,155,865),(185,355,545,827)),
                ('back','Сзади',(540,610,635,735),(200,355,465,704)))
        if revision>=19:
            # The user circled the larger RIGHT rear leaf of the slightly
            # oblique drawing; its small left counterpart is a different view.
            root_views=(
                ('front','Спереди',(10,675,155,865),(175,350,565,875)),
                ('back','Сзади справа',(655,600,775,795),(735,355,1010,925)))
        for name,label,concept_crop,actual_crop in root_views:
            root_tiles.append((color,label+' · 2D',concept_crop))
            for model in (baseline_model,current_model):
                row=paired[model,name]
                assert row['canvasPixels']==[1200,1200]
                root_tiles.append((folder/row['file'],label+' · '+model,actual_crop))
        sheets.append(evidence_sheet(folder,'plate_root_comparison.png',
            f'Пластины {current_model} · передний и задний стыки',root_tiles,3,(500,570),
            f'Одинаковые камеры и обрезка {baseline_model}/{current_model}. Рисунок задаёт форму; только обрезка, масштаб и подписи.'))
    if revision>=19:
        for name in ('front','back','oblique','rear_oblique'):
            assert paired[current_model,name]['canvasPixels']==[1200,1200]
        sheets.append(evidence_sheet(folder,'plate_root_concept_review.png',
            f'Передний и задний стыки · концепт и {current_model}',[
                (color,'2D · передний стык',(10,675,155,865)),
                (folder/paired[current_model,'front']['file'],'3D · спереди',(175,350,565,875)),
                (folder/paired[current_model,'oblique']['file'],'3D · спереди под углом',(180,355,720,890)),
                (color,'2D · задний правый стык',(655,600,775,795)),
                (folder/paired[current_model,'back']['file'],'3D · сзади справа',(735,355,1010,925)),
                (folder/paired[current_model,'rear_oblique']['file'],'3D · сзади под углом',(590,355,1005,940)),
            ],3,(550,650),
            'Рисунок задаёт форму. Реальные модели: только обрезка, масштаб и подписи; художественная проверка отдельно.'))
    if revision==20:
        curve_tiles=[]
        for name,label,concept_crop,actual_crop in (
                ('front','Передняя дуга',(106,696,153,755),(440,410,560,535)),
                ('back','Задняя верхняя дуга',(674,642,708,696),(755,435,845,535)),
                ('back','Длинная задняя кромка',(674,685,771,792),(740,535,950,925))):
            curve_tiles.append((color,label+' · концепт',concept_crop))
            for model in (baseline_model,current_model):
                curve_tiles.append((folder/paired[model,name]['file'],label+' · '+model,actual_crop))
        sheets.append(evidence_sheet(folder,'plate_curvature_review.png',
            'Пластины · направление изгиба трёх кромок',curve_tiles,3,(470,540),
            'Настоящие изображения. Проверяются выпуклость коротких дуг и S-образная длинная кромка; только обрезка и масштаб.'))
    sheets.append(evidence_sheet(folder,'plate_overlap_details.png',f'Пластины {current_model} · нахлёст и верхний край',[
        (folder/paired[current_model,'profile']['file'],'Слои сбоку',None),
        (folder/paired[current_model,'oblique']['file'],'Передний кончик нижнего листа',None),
        (folder/'detail_armor_upper_lip.png','Посадка под поясом',None),
        (folder/'detail_armor_plate_underlap.png','Нижняя сторона нахлёста',None)],2,(620,590),
        'Чёрная тень под верхним листом не означает отсутствие геометрического перекрытия.'))
    views={row['name']:row for row in report['formStudy']['views']}
    old_views={row['name']:row for row in old['formStudy']['views']}
    for name in ('armor_a_front','armor_a_profile_right','armor_a_back','armor_a_oblique_right'):
        assert all(views[name][field]==old_views[name][field] for field in fields)
    sheets.append(evidence_sheet(folder,'armor_turnaround.png',f'Доспехи {current_model} · общий вид',[
        (folder/(name+'.png'),label,(400,60,1100,1360)) for name,label in (
            ('armor_a_front','Спереди'),('armor_a_profile_right','Сбоку'),
            ('armor_a_back','Сзади'),('armor_a_oblique_right','Три четверти'))],4,(420,770)))
    pose_tiles=[]
    for pose,label in (('cast','Руки'),('stride','Шаг'),('sit','Сидя')):
        for view,caption in (('front','спереди'),('profile_right','сбоку'),('oblique_right','три четверти'),('back','сзади')):
            pose_tiles.append((folder/f'armor_pose_{pose}_{view}.png',label+' · '+caption,None))
    sheets.append(evidence_sheet(folder,'armor_pose_gallery.png',f'Доспехи {current_model} · проверочные позы',pose_tiles,4,(420,490),
        'Контакты проверяются отдельно. Полная подвижность ткани и нативная игровая проверка не подтверждены.'))
    receipt={'method':'Actual saved-scene renders; fixed crops, uniform resizing and labels only. No retouching or generated replacement geometry.',
        'scope':'Focused contour and relative-overlap review. Drawings are not calibrated projections; no artistic or native motion PASS follows from these sheets.',
        'profileSha256':report['armorStudy']['profileSha256'],
        'composerSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        'pairedRenderReceiptSha256':hashlib.sha256((folder/'contour_comparison_render_receipt.json').read_bytes()).hexdigest(),
        'sheets':sheets}
    (folder/'comparison_recipe.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n')


def armor_study_sheets(folder,before_folder=None,concept_path=None):
    """Actual armor evidence; drawings and historical models remain labeled inputs."""
    folder=folder.resolve()
    base=ROOT/'docs/assets/dark_seducer'
    if folder in (base/'frame_fit_v17',base/'frame_fit_v18',base/'frame_fit_v19',base/'frame_fit_v20'):
        return armor_contour_sheets(folder,before_folder)
    assert folder in tuple(base/('frame_fit_v'+str(i)) for i in range(1,17)), 'Only the final armor evidence directories'
    is_v2=folder.name in ('frame_fit_v2','frame_fit_v3','frame_fit_v4','frame_fit_v5','frame_fit_v6','frame_fit_v7','frame_fit_v8','frame_fit_v9','frame_fit_v10','frame_fit_v11','frame_fit_v12','frame_fit_v13','frame_fit_v14','frame_fit_v15','frame_fit_v16')
    is_v3=folder.name=='frame_fit_v3'
    is_v4=folder.name=='frame_fit_v4'
    is_v5=folder.name=='frame_fit_v5'
    is_v6=folder.name in ('frame_fit_v6','frame_fit_v7','frame_fit_v8','frame_fit_v9','frame_fit_v10','frame_fit_v11','frame_fit_v12','frame_fit_v13','frame_fit_v14','frame_fit_v15','frame_fit_v16')
    is_v7=folder.name in ('frame_fit_v7','frame_fit_v8')
    is_v8=folder.name=='frame_fit_v8'
    is_v9=folder.name=='frame_fit_v9'
    is_v10=folder.name=='frame_fit_v10'
    is_v11=folder.name=='frame_fit_v11'
    is_v12=folder.name=='frame_fit_v12'
    is_v13=folder.name=='frame_fit_v13'
    is_v14=folder.name=='frame_fit_v14'
    is_v15=folder.name=='frame_fit_v15'
    is_v16=folder.name=='frame_fit_v16'
    is_v10plus=is_v10 or is_v11 or is_v12 or is_v13 or is_v14 or is_v15 or is_v16
    is_skirt=is_v9 or is_v10plus
    report=json.loads((folder/'armor_study_report.json').read_text())
    if is_v5 or is_v6:
        from dark_seducer_body_input_checks import review_body_input
        profile=json.loads(Path(report['armorStudy']['profile']).read_text())
        review_body_input(profile,ROOT/profile['bodyJson'])
    else:
        assert report['armorStudy']['bodyJsonSha256']=='6158c3f53d06573b553e9cd43ef436eb8d1bc2f7c540f6c0cde895129dc61811'
    views={row['name']:row for row in report['formStudy']['views']}
    names=set(views);sheets=[];omitted=[]

    def available(items):
        return all(name in names and (folder/(name+'.png')).is_file() for name,_ in items)

    turns=[('armor_a_front','Спереди'),('armor_a_profile_right','Справа'),
           ('armor_a_back','Сзади'),('armor_a_oblique_right','Три четверти')]
    assert available(turns), 'Missing actual full-body armor views'
    sheets.append(evidence_sheet(folder,'armor_turnaround.png',
        'Соблазнитель · текущая 3D-модель' if is_v2 else 'Б4 · примерка на исправленный Robert',[
        (folder/(name+'.png'),label,(350,0,1150,1400)) for name,label in turns],4,(440,790)))
    # Keep all six original details, especially gloves and boots. Optional head
    # and helmet renders get their own sheets instead of replacing these slots.
    details=[('detail_armor_chest','Кираса'),('detail_armor_open_back','Открытая спина'),
             ('detail_armor_shoulder','Наплечник'),('detail_armor_glove','Перчатка и наруч'),
             ('detail_armor_waist','Пояс и юбка'),('detail_armor_boot','Сапог и поножи')]
    assert available(details), 'Missing an actual armor detail, including the boot view'
    sheets.append(evidence_sheet(folder,'armor_details.png','Б4 · детали реальной 3D-модели',[
        (folder/(name+'.png'),label,None) for name,label in details],3,(500,510)))
    poses=[('armor_pose_cast_front','Проверочная поза рук'),('armor_pose_stride_front','Шаг'),
           ('armor_pose_sit_oblique_right','Сидя')]
    assert available(poses), 'Missing actual armor pose renders'
    sheets.append(evidence_sheet(folder,'armor_poses.png','Б4 · позы примерки',[
        (folder/(name+'.png'),label,None) for name,label in poses],3,(500,600)))
    if is_v6:
        pose_tiles=[]
        for pose,label in (('cast','Руки'),('stride','Шаг'),('sit','Сидя')):
            for view,caption in (('front','спереди'),('profile_right','сбоку'),('oblique_right','три четверти'),('back','сзади')):
                name='armor_pose_'+pose+'_'+view
                assert available([(name,label)])
                pose_tiles.append((folder/(name+'.png'),label+' · '+caption,None))
        sheets.append(evidence_sheet(folder,'armor_pose_gallery.png','Доспехи · все проверочные позы',
            pose_tiles,4,(430,510),
            'Реальные позы примерки. Посадка и контакты проверяются отдельными отчётами.' if is_v10plus else
            'Реальные позы примерки. Контакт юбки и пластин ещё требует доработки.'))
        around=[('front','Спереди'),('profile_right','Справа'),('back','Сзади'),('profile_left','Слева'),
                ('oblique_right','Спереди справа'),('oblique_left','Спереди слева'),
                ('back_oblique_right','Сзади справа'),('back_oblique_left','Сзади слева')]
        sheets.append(evidence_sheet(folder,'armor_all_angles.png','Доспехи · восемь ракурсов',[
            (folder/('armor_a_'+view+'.png'),label,(350,0,1150,1400)) for view,label in around],4,(400,720)))
    receipt={'method':'Actual unretouched 3D renders; crop, uniform resize and labels only. Not image-generated character art.',
             'bodyJsonSha256':report['armorStudy']['bodyJsonSha256'],
             'armorProfileSha256':report['armorStudy']['profileSha256'],
             'scope':'First armor fitting with provisional head/hair and reference binding. Native KF, final shape/textures and complete clearance are not certified.',
             'sheets':sheets}
    if is_v10:
        receipt['scope']='V10 actual skirt geometry/materials and stored authoring-pose evidence. Sheets do not certify complete moving clearance, production rigging, native KF or game material parity.'
    if is_v11:
        receipt['scope']='V11 actual C1 skirt refinement and stored authoring-pose evidence, compared with frozen V10. Sheets do not certify complete moving clearance, production rigging, native KF or game material parity.'
    if is_v2:
        receipt['scope']='Current authored armor/head review, not final native/KF/production-clearance or user art acceptance. Drawn concepts are approximate design references, never mesh evidence.'
        heads=[('detail_head_front','Спереди'),('detail_head_profile','Профиль'),
               ('detail_head_back','Сзади'),('detail_head_oblique','Три четверти')]
        if available(heads):
            sizes=[Image.open(folder/(name+'.png')).size for name,_ in heads]
            assert len(set(sizes))==1, ('Head views require one equal review canvas',sizes)
            sheets.append(evidence_sheet(folder,'head_turnaround.png','Голова без шлема · настоящая 3D-модель',[
                (folder/(name+'.png'),label,None) for name,label in heads],4,(430,590),
                'Четыре настоящих ракурса. Форма головы и лицо ещё требуют оценки.'))
        else:omitted.append({'sheet':'head_turnaround.png','reason':'A complete four-view bare-head render set is not available'})
        helmets=[('detail_armor_helmet','Шлем спереди'),('detail_armor_face_profile','Шлем в профиль')]
        if available(helmets):
            sheets.append(evidence_sheet(folder,'armor_helmet_details.png','Шлем и лицо · настоящая 3D-модель',[
                (folder/(name+'.png'),label,None) for name,label in helmets],2,(560,650)))
        else:omitted.append({'sheet':'armor_helmet_details.png','reason':'Both helmet detail views are not available'})
        before=(before_folder or base/('frame_fit_v15' if is_v16 else 'frame_fit_v14' if is_v15 else 'frame_fit_v13' if is_v14 else 'frame_fit_v12' if is_v13 else 'frame_fit_v11' if is_v12 else 'frame_fit_v10' if is_v11 else 'frame_fit_v9' if is_v10 else 'frame_fit_v8' if is_v9 else 'frame_fit_v7' if is_v8 else 'frame_fit_v6' if is_v7 else 'frame_fit_v5' if is_v6 else 'frame_fit_v4' if is_v5 else 'frame_fit_v3' if is_v4 else 'frame_fit_v2' if is_v3 else 'frame_fit_v1')).resolve()
        previous_report=before/'armor_study_report.json'
        if previous_report.is_file() and (before/'armor_a_front.png').is_file():
            old=json.loads(previous_report.read_text())
            expected_before=(profile['bodyDerivative']['baseBodyJsonSha256'] if is_v5
                             else report['armorStudy']['bodyJsonSha256'])
            assert old['armorStudy']['bodyJsonSha256']==expected_before,'Before/after must retain the frozen body or its verified bounded neck derivative'
            old_views={row['name']:row for row in old['formStudy']['views']}
            fields=('eyeNative','targetNative','orthographicScaleNative','canvasPixels','hiddenArmSide')
            exact_camera=all(old_views['armor_a_front'].get(field)==views['armor_a_front'].get(field) for field in fields)
            old_size=Image.open(before/'armor_a_front.png').size
            new_size=Image.open(folder/'armor_a_front.png').size
            assert old_size==new_size==(1500,1400),('Before/after crop expects the same full-body canvas',old_size,new_size)
            pair=((before,'V15 · предыдущая модель' if is_v16 else 'V14 · предыдущая модель' if is_v15 else 'V13 · предыдущая модель' if is_v14 else 'V12 · предыдущая модель' if is_v13 else 'V11 · предыдущая модель' if is_v12 else 'V10 · предыдущая модель' if is_v11 else 'Предыдущая версия' if is_v3 or is_v4 or is_v5 or is_v6 else 'Первая примерка'),
                  (folder,'V16 · текущая модель' if is_v16 else 'V15 · текущая модель' if is_v15 else 'V14 · текущая модель' if is_v14 else 'V13 · текущая модель' if is_v13 else 'V12 · текущая модель' if is_v12 else 'V11 · текущая модель' if is_v11 else 'Текущая модель'))
            comparisons=[('armor_before_after.png','Доспехи · до и после',(350,0,1150,1400),(580,1000)),
                         ('armor_upper_before_after.png','Кираса и пояс · до и после',(400,285,1100,840),(620,650))]
            if is_skirt:
                comparisons=comparisons[:1]
            if not is_v6:
                comparisons.append(('armor_head_before_after.png','Голова и шлем · первая и текущая модель',(520,50,980,425),(620,650)))
            for filename,title,crop,cell in comparisons:
                sheets.append(evidence_sheet(folder,filename,title,[(path/'armor_a_front.png',label,crop) for path,label in pair],2,cell,
                    'Две настоящие 3D-модели; одинаковая обрезка, без перерисовки формы.'))
            receipt['historicalComparison']={'directory':str(before.relative_to(ROOT)),
                'reportSha256':hashlib.sha256(previous_report.read_bytes()).hexdigest(),
                'equalCanvasPixels':list(new_size),'equalReportedFrontCamera':exact_camera,
                'cameraFieldsChecked':list(fields),
                'limits':'Actual historical/current model renders with identical pair crops and uniform resize. Material, lighting and geometry equality are not asserted; no silhouette-distance or anatomical metric.'}
            if is_v6:
                assert old['armorStudy']['bodyJsonSha256']==report['armorStudy']['bodyJsonSha256']
                focused=[('detail_armor_chest','Кираса'),('detail_armor_shoulder','Наплечник'),
                         ('detail_armor_waist','Пояс и юбка'),('detail_armor_glove','Наруч и перчатка'),
                         ('detail_armor_boot','Сапог')]
                if is_skirt:
                    focused=[('detail_armor_waist','Пояс и юбка')]
                    if is_v14 or is_v15 or is_v16:
                        focused.append(('detail_armor_hip_plate','Форма пластин' if is_v15 or is_v16 else 'Толщина пластин'))
                for name,label in focused:
                    assert all(old_views[name].get(field)==views[name].get(field) for field in fields),'Armor comparison requires identical cameras'
                    sheets.append(evidence_sheet(folder,name+'_before_after.png',label+' · до и после',[
                        (path/(name+'.png'),version,None) for path,version in pair],2,(650,650),
                        'Реальные модели с одинаковой камерой. Тело, голова и скелет сохранены.'))
                if is_v7:
                    boots=[('front','Спереди'),('profile','Сбоку'),('back','Сзади'),('ankle','Щиколотка')]
                    sheets.append(evidence_sheet(folder,'boot_turnaround.png','Сапоги · новая форма и стык',[
                        (folder/('detail_armor_boot_'+view+'.png'),label,None) for view,label in boots],2,(600,550)))
                    baseline=folder/'review_baseline'
                    prior_boot=lambda view:before/('detail_armor_boot_'+view+'.png') if is_v8 else baseline/('v6_boot_'+view+'.png')
                    if all(prior_boot(view).is_file() for view,_ in boots):
                        if is_v8:
                            for view,_ in boots:
                                name='detail_armor_boot_'+view
                                assert all(old_views[name].get(field)==views[name].get(field) for field in fields),'Boot view cameras differ'
                        sheets.append(evidence_sheet(folder,'boots_before_after.png','Сапоги · до и после',[
                            (path,label+' · '+version,None)
                            for view,label in ([('front','Спереди'),('back','Сзади')] if is_v8 else [('profile','Сбоку'),('ankle','Щиколотка')])
                            for path,version in [(prior_boot(view),'было'),
                                                 (folder/('detail_armor_boot_'+view+'.png'),'стало')]],2,(620,570),
                            'Одинаковые камеры и масштаб. Реальные модели без изменения силуэтов на картинках.'))
                    if is_v8:
                        sheets.append(evidence_sheet(folder,'materials_before_after.png','Кожа и металл · прежние и новые материалы',[
                            (path/(name+'.png'),label+' · '+version,None)
                            for name,label in [('detail_armor_glove','Перчатка и наруч'),('detail_armor_chest','Кираса')]
                            for path,version in pair],2,(620,570),
                            'Геометрия наручей и кирасы сохранена; одинаковые камеры и освещение.'))
            if is_v3 or is_v4 or is_v5:
                neck_views=[('detail_head_profile','neck_profile_before_after.png','Шея в профиль · до и после',(200,100,1150,1100)),
                            ('detail_armor_face_profile','neck_collar_before_after.png','Шея с воротником · до и после',(150,200,1150,1100))]
                for name,filename,title,crop in neck_views:
                    assert name in old_views and name in views
                    assert all(old_views[name].get(field)==views[name].get(field) for field in fields),'Neck comparison requires identical cameras'
                    sheets.append(evidence_sheet(folder,filename,title,[(path/(name+'.png'),label,crop) for path,label in pair],2,(650,740),
                        'Одинаковые камеры и обрезка; реальные изображения моделей без ретуши.'))
                tiles=[]
                for name,label in [('detail_head_front','Спереди'),('detail_head_back','Сзади'),('detail_head_oblique','Три четверти')]:
                    assert all(old_views[name].get(field)==views[name].get(field) for field in fields)
                    tiles.extend((path/(name+'.png'),label+' · '+version.lower(),None) for path,version in pair)
                sheets.append(evidence_sheet(folder,'neck_views_before_after.png','Шея · проверка остальных ракурсов',tiles,2,(570,540),
                    'Одинаковые камеры; форма головы и положение относительно тела показаны как в сохранённых моделях.'))
                rejected=base/'frame_fit_v3_placement_trial'
                rejected_report=rejected/'armor_study_report.json'
                if is_v3 and rejected_report.is_file():
                    rejected_data=json.loads(rejected_report.read_text())
                    rejected_view=next(row for row in rejected_data['formStudy']['views'] if row['name']=='detail_head_profile')
                    assert all(rejected_view.get(field)==views['detail_head_profile'].get(field) for field in fields)
                    sheets.append(evidence_sheet(folder,'neck_contour_before_after.png','Задний контур шеи · отдельное исправление',[
                        (rejected/'detail_head_profile.png','Отвергнутый вариант посадки',(200,100,1150,1100)),
                        (folder/'detail_head_profile.png','Исправлена форма шеи',(200,100,1150,1100))],2,(650,740),
                        'Положение головы и камера одинаковы; изменена сама задняя поверхность шеи.'))
                    receipt['rejectedPlacementComparison']={'report':str(rejected_report.relative_to(ROOT)),
                        'reportSha256':hashlib.sha256(rejected_report.read_bytes()).hexdigest(),
                        'role':'The placement-only preview was explicitly rejected by the user; it is a negative visual control, not accepted anatomy.'}
                motion=folder/'neck_pose_diagnostic.json'
                if motion.is_file():
                    motion_data=json.loads(motion.read_text())
                    labels={'nod_up':'Наклон вверх','nod_down':'Наклон вниз','turn_left':'Поворот влево','turn_right':'Поворот вправо'}
                    cases=motion_data['cases'];tiles=[]
                    for index,view in enumerate(('Спереди','Сбоку')):
                        for row in cases:
                            tiles.append((Path(row['images'][index]),labels[row['pose']]+' · '+view.lower(),None))
                    sheets.append(evidence_sheet(folder,'neck_head_poses.png','Шея и воротник · проверочные движения головы',tiles,4,(390,510),
                        'Четыре статические авторские позы реальной кости Head; игровые анимации отдельно не проверены.'))
        if is_v4 or is_v5:
            old_proportions=base/('frame_fit_v4/proportion_review' if is_v5 else 'frame_fit_v3/proportion_audit')
            new_proportions=folder/'proportion_review'
            measurements=[json.loads((path/'measurements.json').read_text()) for path in (old_proportions,new_proportions)]
            for view in ('front','profile'):
                a,b=[next(r for r in m['renders'] if Path(r['file']).stem=='figure_'+view) for m in measurements]
                for field in ('eyeNative','targetNative','orthographicScaleNative','canvas'):
                    assert a[field]==b[field],('Neutral proportion comparison must use identical cameras',view,field)
            sheets.append(evidence_sheet(folder,'proportions_before_after.png','Голова и шея · пропорции до и после',[
                (path/('figure_'+view+'.png'),label+' · '+version,(300,50,900,1560))
                for view,label in (('front','Спереди'),('profile','Сбоку'))
                for path,version in ((old_proportions,'было'),(new_proportions,'стало'))],4,(440,1110),
                'Одинаковые камеры, масштаб тела и обрезка; реальные модели без шлема, волос и ретуши.'))
            if is_v5:
                sheets.append(evidence_sheet(folder,'neck_length_before_after.png','Шея · укорочение при прежнем размере головы',[
                    (path/('figure_'+view+'.png'),label+' · '+version,(375,65,840,485))
                    for view,label in (('front','Спереди'),('profile','Сбоку'))
                    for path,version in ((old_proportions,'было'),(new_proportions,'стало'))],2,(620,600),
                    'Одинаковые камеры и масштаб; плечи и размер головы сохранены, шея укорочена.'))
            receipt['neutralProportionComparison']={'before':str((old_proportions/'measurements.json').relative_to(ROOT)),
                'after':str((new_proportions/'measurements.json').relative_to(ROOT)),
                'cameraEquality':'eye/target/orthographic scale/canvas, both views',
                'headHeightDefinition':'Crown of evaluated skin to retained source chin anchor; evaluated-surface chin reported separately by neck QA'}
        if not previous_report.is_file() or not (before/'armor_a_front.png').is_file():
            omitted.append({'sheet':'armor_before_after.png','reason':'Historical actual front render/report unavailable'})
        reference=(concept_path or ROOT/'docs/assets/character_visuals/dark_seducer_robert_frame_v1/armor_turnaround.png').resolve()
        if reference.is_file():
            with Image.open(reference) as drawing:
                assert drawing.size==(1536,1024),('The reviewed concept crops require the archived concept canvas',drawing.size)
            concepts=[('front','Спереди',(250,40,570,985),'armor_a_front'),
                      ('profile','Сбоку',(690,40,950,985),'armor_a_profile_right'),
                      ('back','Сзади',(1070,40,1385,985),'armor_a_back')]
            tiles=[(reference,'Эскиз · '+label.lower(),crop) for _,label,crop,_ in concepts]
            tiles.extend((folder/(name+'.png'),'3D · '+label.lower(),(500,80,1000,1340)) for _,label,_,name in concepts)
            sheets.append(evidence_sheet(folder,'armor_concept_comparison.png','Эскиз и настоящая 3D-модель',tiles,3,(500,830),
                'Эскиз приблизителен: поза и проекция отличаются. Это не измерение пропорций.'))
            receipt['drawnReference']={'file':str(reference.relative_to(ROOT)),
                'sha256':hashlib.sha256(reference.read_bytes()).hexdigest(),
                'role':'Approximate drawn armor-design reference; not measured anatomy, a rendered mesh or proof of matching contours.',
                'registration':'Only fixed figure crops and uniform display resizing; no warping, overlay, automatic matching or error metric.'}
            if is_v7:
                sheets.append(evidence_sheet(folder,'boot_concept_comparison.png','Сапог · эскиз и текущая модель',[
                    (reference,'Принятый эскиз · профиль',(735,805,865,998)),
                    (folder/'detail_armor_boot_profile.png','Текущая 3D-модель · профиль',(275,145,1135,1040))],2,(600,640),
                    'Эскиз приблизителен; масштаб отображения разный. Это сравнение формы, а не измерение.'))
        else:omitted.append({'sheet':'armor_concept_comparison.png','reason':'The archived drawn reference is unavailable'})
        if is_skirt:
            skirt=[('detail_armor_skirt_front','Спереди'),('detail_armor_skirt_back','Сзади'),
                   ('detail_armor_skirt_profile','Сбоку'),('detail_armor_skirt_attachment','Крепление к поясу')]
            assert available(skirt), 'Missing an actual skirt or attachment view'
            sheets.append(evidence_sheet(folder,'skirt_turnaround.png','Юбка V16 · настоящая 3D-модель' if is_v16 else 'Юбка V15 · настоящая 3D-модель' if is_v15 else 'Юбка V14 · настоящая 3D-модель' if is_v14 else 'Юбка V13 · настоящая 3D-модель' if is_v13 else 'Юбка V12 · настоящая 3D-модель' if is_v12 else 'Юбка V11 · настоящая 3D-модель' if is_v11 else 'Юбка · настоящая 3D-модель',[
                (folder/(name+'.png'),label,None) for name,label in skirt],2,(650,630),
                'Реальные виды юбки и крепления. Посадка и подвижность проверяются отдельными отчётами.'))
            tailoring=[('detail_armor_skirt_waist_fit','Посадка пояса и верх юбки'),
                       ('detail_armor_skirt_hem','Складки и подол')]
            if is_v12 or is_v13 or is_v14 or is_v15 or is_v16:
                tailoring.extend([('detail_armor_belt_buckle','Пряжка, кожа и крепёж'),
                                  ('detail_armor_upper_lip','Верхний край и его посадка') if is_v16 else
                                  ('detail_armor_hip_plate','Форма и узор пластин')])
                assert available(tailoring), 'Missing an actual belt buckle, hip plate or V16 upper-lip detail'
            if is_v10plus and available(tailoring):
                sheets.append(evidence_sheet(folder,'skirt_construction_details.png','Юбка V16 · форма и посадка пластин' if is_v16 else 'Юбка V15 · полотнища и форма пластин' if is_v15 else 'Юбка V14 · полотнища и толщина пластин' if is_v14 else 'Юбка V13 · полотнища и толщина пластин' if is_v13 else 'Юбка V12 · ткань и посадка' if is_v12 else 'Юбка V11 · ткань и посадка' if is_v11 else 'Юбка · ткань и посадка',[
                    (folder/(name+'.png'),label,None) for name,label in tailoring],2,(650,630),
                    'Реальные крупные планы модели; ткань и геометрия без перерисовки изображения.'))
            if is_v13 or is_v14 or is_v15 or is_v16:
                layers=[('detail_armor_skirt_overlap','Нахлёсты и отдельные края ткани'),
                        ('detail_armor_hip_plate','Торцы и толщина пластин')]
                if available(layers):
                    sheets.append(evidence_sheet(folder,'skirt_layer_details.png','Пластины V16 · слои ткани и металла' if is_v16 else 'Пластины V15 · форма и слои ткани' if is_v15 else 'Пластины V14 · толщина и слои ткани' if is_v14 else 'Юбка V13 · слои ткани и торцы металла',[
                        (folder/(name+'.png'),label,None) for name,label in layers],2,(650,630),
                        'Настоящие ракурсы 3D-модели. Нахлёсты и толщина показаны самой геометрией.'))
                else:omitted.append({'sheet':'skirt_layer_details.png','reason':'Actual low-oblique cloth-overlap or hip-plate view unavailable'})
            if is_v14 or is_v15 or is_v16:
                edge_views=[(name,label) for name,label in (
                    ('detail_armor_plate_edge','Торец и толщина металла'),
                    ('detail_armor_plate_underlap','Стык верхней и нижней пластин'))
                    if available([(name,label)])]
                if edge_views:
                    sheets.append(evidence_sheet(folder,'plate_thickness_details.png','Пластины V16 · торцы и верхний край' if is_v16 else 'Пластины V15 · реальные торцы и стыки' if is_v15 else 'Пластины V14 · реальные торцы и стыки',[
                        (folder/(name+'.png'),label,None) for name,label in edge_views],len(edge_views),(650,630),
                        'Настоящие крупные ракурсы 3D-модели. Толщина и посадка проверяются по сохранённой геометрии.'))
                else:omitted.append({'sheet':'plate_thickness_details.png','reason':'No actual V14 plate-edge detail render is available'})
            if is_v15:
                baseline=folder/'review_baseline'
                baseline_receipt=baseline/'v14_rear_tip_render_receipt.json'
                actual_before=json.loads(baseline_receipt.read_text())
                assert actual_before['sourceSceneSha256']==hashlib.sha256((before/'armor_a_pose.blend').read_bytes()).hexdigest()
                tiles=[]
                for name,label in (('detail_armor_plate_rear_tip','Справа'),('detail_armor_plate_rear_tip_left','Слева')):
                    previous=next(row for row in actual_before['views'] if row['name']==name)
                    assert all(previous.get(field)==views[name].get(field) for field in fields),'Rear-tip comparison requires identical saved-model cameras'
                    previous_path=baseline/('v14_'+name+'.png')
                    assert hashlib.sha256(previous_path.read_bytes()).hexdigest()==previous['sha256']
                    tiles.extend([(previous_path,label+' · V14',None),(folder/(name+'.png'),label+' · V15',None)])
                sheets.append(evidence_sheet(folder,'plate_rear_tip_before_after.png','Пластины · форма под задним остриём',tiles,2,(650,630),
                    'Одинаковые камеры. Сохранённые 3D-модели без ретуши; материал и свет сцены сохранены.'))
                receipt['rearTipComparison']={'baselineReceipt':str(baseline_receipt.relative_to(ROOT)),
                    'baselineReceiptSha256':hashlib.sha256(baseline_receipt.read_bytes()).hexdigest(),
                    'sourceSceneSha256':actual_before['sourceSceneSha256'],'exactCameraFields':list(fields)}
                section_json=folder/'plate_rear_tip_sections.json'
                section_data=json.loads(section_json.read_text())
                assert section_data['inputSha256'][str(Path(report['armorStudy']['profile']).resolve())]==report['armorStudy']['profileSha256']
                assert section_data['inputSha256'][str(folder/'armor_t_pose.blend')]==hashlib.sha256((folder/'armor_t_pose.blend').read_bytes()).hexdigest()
                assert section_data['inputSha256'][str(before/'armor_t_pose.blend')]==hashlib.sha256((before/'armor_t_pose.blend').read_bytes()).hexdigest()
                section_graph=folder/'plate_rear_tip_sections.png'
                assert section_data['graphSha256']==hashlib.sha256(section_graph.read_bytes()).hexdigest()
                receipt['actualPlateSections']={'json':str(section_json.relative_to(ROOT)),
                    'jsonSha256':hashlib.sha256(section_json.read_bytes()).hexdigest(),
                    'graph':str(section_graph.relative_to(ROOT)),'graphSha256':section_data['graphSha256'],
                    'scope':'Actual saved T-pose lower-plate front-grid sections; diagnostic comparison, not a new clearance or artistic acceptance gate.'}
            if is_v16:
                rear_tiles=[]
                for name,label in (('detail_armor_plate_rear_tip','Справа'),('detail_armor_plate_rear_tip_left','Слева')):
                    assert all(old_views[name].get(field)==views[name].get(field) for field in fields),'Whole-form revision retains exact rear-tip cameras'
                    rear_tiles.extend([(before/(name+'.png'),label+' · V15',None),(folder/(name+'.png'),label+' · V16',None)])
                sheets.append(evidence_sheet(folder,'plate_rear_tip_before_after.png','Пластины · форма под задним остриём',rear_tiles,2,(650,630),
                    'Одинаковые камеры. Реальные поверхности V15 и V16; локальный ракурс не заменяет осмотр всей формы.'))
                baseline=folder/'review_baseline'
                baseline_receipt=baseline/'v15_above_render_receipt.json'
                actual_before=json.loads(baseline_receipt.read_text())
                assert actual_before['sourceSceneSha256']==hashlib.sha256((before/'armor_a_pose.blend').read_bytes()).hexdigest()
                above_tiles=[]
                for name,label in (('detail_armor_above_rear','Сверху сзади'),('detail_armor_above_front','Сверху спереди')):
                    previous=next(row for row in actual_before['views'] if row['name']==name)
                    assert all(previous.get(field)==views[name].get(field) for field in fields),'Above-body fit comparison requires identical saved-model cameras'
                    previous_path=baseline/('v15_'+name+'.png')
                    assert hashlib.sha256(previous_path.read_bytes()).hexdigest()==previous['sha256']
                    above_tiles.extend([(previous_path,label+' · V15',None),(folder/(name+'.png'),label+' · V16',None)])
                sheets.append(evidence_sheet(folder,'plate_above_before_after.png','Пластины · посадка и верхний край',above_tiles,2,(650,630),
                    'Одинаковые камеры. Видны тело, ткань, оба слоя металла и реальные зазоры без ретуши.'))
                receipt['aboveBodyFitComparison']={'baselineReceipt':str(baseline_receipt.relative_to(ROOT)),
                    'baselineReceiptSha256':hashlib.sha256(baseline_receipt.read_bytes()).hexdigest(),
                    'sourceSceneSha256':actual_before['sourceSceneSha256'],'exactCameraFields':list(fields)}
                physical_json=folder/'plate_body_fit_sections.json'
                if physical_json.is_file():
                    physical=json.loads(physical_json.read_text())
                    assert physical['inputSha256'][str(Path(report['armorStudy']['profile']).resolve())]==report['armorStudy']['profileSha256']
                    for scene_path in (folder/'armor_t_pose.blend',before/'armor_t_pose.blend'):
                        assert physical['inputSha256'][str(scene_path)]==hashlib.sha256(scene_path.read_bytes()).hexdigest()
                    assert physical['physicalGrid']['coordinateSystem']=='angleDegrees/zNative' and physical['physicalGrid']['sameAcrossModels'] is True
                    graphs=[]
                    for graph in physical['graphs']:
                        graph_path=folder/graph['file']
                        assert graph_path.parent==folder and hashlib.sha256(graph_path.read_bytes()).hexdigest()==graph['sha256']
                        graphs.append({'file':str(graph_path.relative_to(ROOT)),'sha256':graph['sha256']})
                    receipt['actualBodyFitSections']={'json':str(physical_json.relative_to(ROOT)),
                        'jsonSha256':hashlib.sha256(physical_json.read_bytes()).hexdigest(),'graphs':graphs,
                        'scope':'Actual BODY/garment/front-inner metal sections and gaps at shared physical angle/Z samples. No source t/q registration, artistic acceptance or new contact threshold.'}
                else:omitted.append({'sheet':'physical body-fit sections and gap maps','reason':'The current V16 physical angle/Z diagnostic has not been supplied; rendered art sheets alone do not verify quantitative fit.'})
            construction=base/'b4_construction_c1.png'
            color_details=ROOT/'docs/assets/character_visuals/body3_b4_reference_v1/color/armor_details.png'
            if construction.is_file() and color_details.is_file():
                for path in (construction,color_details):
                    with Image.open(path) as drawing:
                        assert drawing.size==(1536,1024),('Skirt concept crops require archived canvases',path,drawing.size)
                sheets.append(evidence_sheet(folder,'skirt_concept_comparison.png','Юбка V16 · рисунки и текущая 3D-модель' if is_v16 else 'Юбка V15 · рисунки и текущая 3D-модель' if is_v15 else 'Юбка V14 · рисунки и текущая 3D-модель' if is_v14 else 'Юбка V13 · рисунки и текущая 3D-модель' if is_v13 else 'Юбка V12 · рисунки и текущая 3D-модель' if is_v12 else 'Юбка V11 · рисунки и текущая 3D-модель' if is_v11 else 'Юбка · рисунки и текущая 3D-модель',[
                    (construction,'2D · крепление С1',(990,75,1530,1015)),
                    (color_details,'2D · пояс и перед юбки',(8,515,385,958)),
                    (color_details,'2D · юбка сбоку и сзади',(395,515,773,958)),
                    (folder/'detail_armor_skirt_attachment.png','3D · крепление к поясу',None),
                    (folder/'detail_armor_skirt_front.png','3D · юбка спереди',None),
                    (folder/'detail_armor_skirt_profile.png','3D · юбка сбоку',None)],3,(540,640),
                    'С1 показывает конструкцию, прежний цвет не применяется. Рисунки не являются видами модели.'))
                receipt['skirtDrawnReferences']={
                    'construction':{'file':str(construction.relative_to(ROOT)),
                        'sha256':hashlib.sha256(construction.read_bytes()).hexdigest(),
                        'crop':[990,75,1530,1015],
                        'role':'Archived C1 construction drawing only; its former violet palette is superseded by dark-grey metal and dark-green cloth.'},
                    'colorDetails':{'file':str(color_details.relative_to(ROOT)),
                        'sha256':hashlib.sha256(color_details.read_bytes()).hexdigest(),
                        'crops':[[8,515,385,958],[395,515,773,958]],
                        'role':'Drawn panels 5/6 illustrate front/side/rear skirt design; not mesh views or measured projections.'},
                    'registration':'Fixed crops and uniform resizing only; no warping, retouching, overlay or contour metric.'}
            else:omitted.append({'sheet':'skirt_concept_comparison.png','reason':'Archived C1 construction or colored detail reference unavailable'})
        receipt['omittedOptionalSheets']=omitted
    if is_v12:
        receipt['scope']='V12 actual skirt, belt and plate refinement and stored authoring-pose evidence, compared with frozen V11. Drawings remain approximate design references. Sheets do not certify complete moving clearance, production rigging, native KF, game material parity or user art acceptance.'
    if is_v13:
        receipt['scope']='V13 actual separate overlapping cloth panels and thicker plate geometry in stored authoring poses, compared with frozen V12. Drawings remain approximate design references. Sheets do not certify complete moving clearance, production rigging, native KF, game material parity or user art acceptance.'
    if is_v14:
        receipt['scope']='V14 actual thicker forged plate shells and nested edges in stored authoring poses, compared with frozen V13. Existing body, head, rig and non-plate garment preservation are separate geometry checks. Drawings remain approximate design references. Sheets do not certify complete moving clearance, production rigging, native KF, game material parity or user art acceptance.'
    if is_v15:
        receipt['scope']='V15 actual smooth lower-plate shape under the retained upper tip, compared with saved V14 at identical close cameras and actual source-grid sections. Plate wall remains 0.40 native. Existing body/head/rig/non-plate garments have independent preservation checks. Full moving clearance, native delivery and user art acceptance are not certified.'
    if is_v16:
        receipt['scope']='V16 actual whole lower-plate fairing, body-following upper fit and formed upper lip, compared with frozen V15 at matched above/rear cameras. Supplied diagnostics use shared physical angle/Z sections rather than source t/q. BODY/head/rig/Belt and other armor preservation, cloth scope and contact/motion outcomes require their independent checks; art sheets and structural PASS do not certify surface fairness or native/user acceptance.'
    (folder/'comparison_recipe.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n')


def surface_study_sheets(folder):
    """Actual colored body/wrap overview, material details and eight poses."""
    folder=folder.resolve();assert folder==BODY/'surface_study_v8'
    review=folder/'review';sheets=[]
    views=[('front','Спереди',(350,0,1150,1400)),('profile_right','Сбоку',(400,0,1100,1400)),
           ('back','Сзади',(350,0,1150,1400)),('oblique_right','Три четверти',(300,0,1200,1400))]
    sheets.append(evidence_sheet(folder,'surface_turnaround.png','Тело и льняные обмотки',[
        (review/('surface_a_'+view+'.png'),text,crop) for view,text,crop in views],4,(450,750)))
    details=[('chest_oblique','Обмотка груди'),('chest_back','Обмотка со спины'),
             ('hip_cloth_front','Обмотка бёдер'),('cloth_knot','Узел и края ткани'),
             ('linen_weave','Фактура льна'),('skin_neck','Кожа и переход шеи'),
             ('skin_hand_back','Кисть и ногти'),('skin_feet_top','Стопы и ногти')]
    sheets.append(evidence_sheet(folder,'surface_detail_gallery.png','Кожа и ткань · реальные материалы',[
        (review/('detail_'+view+'.png'),text,None) for view,text in details],4,(450,460)))
    poses=[('t','T-поза'),('a','Расслабленные руки'),('down','Руки вниз'),('raised','Руки вверх'),
           ('closefeet','Стопы ближе'),('stride','Шаг'),('sit','Сидя'),('squat','Сгибание ног')]
    sheets.append(evidence_sheet(folder,'surface_pose_gallery.png','Льняные обмотки · проверка поз',[
        (review/(('surface_' if pose in ('t','a') else 'surface_pose_')+pose+'_front.png'),text,None)
        for pose,text in poses],4,(450,480)))
    recipe={'method':'Actual textured Blender renders; fixed crops, uniform scale and labels only; no retouching/redraw',
            'scope':'Authoring skin/linen appearance and actual weighted poses. Native runtime, all-animation coverage and user acceptance are not certified by these sheets.',
            'sheets':sheets}
    (folder/'surface_comparison_recipe.json').write_text(json.dumps(recipe,ensure_ascii=False,indent=2)+'\n')


def form_study_sheets(folder):
    """Compose whole-form authoring evidence from unretouched actual renders."""
    folder = folder.resolve()
    assert folder.is_relative_to(BODY/'form_study_v7'), 'Separate form7 evidence only'
    font = '/System/Library/Fonts/Supplemental/Arial.ttf'
    if not Path(font).exists():
        font = 'DejaVuSans.ttf'
    title, label, note = (ImageFont.truetype(font,size) for size in (34,26,21))
    recipe = {'method':'Identical per-pair crops and uniform resizing only; labels/contact sheets, no redraw or cleanup',
              'scope':'Actual Blender authoring poses and native-sided diagnostic surfaces; native KF/lighting and user shape acceptance UNTESTED',
              'sheets':[]}

    def compose(name,caption,tiles,columns,cell=(540,520)):
        recipe['sheets'].append(evidence_sheet(folder,name,caption,tiles,columns,cell))

    previous=BODY/'pelvis_study_v6/full_body'
    current=folder/'full_body'
    views=[('front','Спереди',(120,10,1380,1380)),('profile','Сбоку',(480,10,1000,1380)),
           ('back','Сзади',(120,10,1380,1380)),('oblique','Три четверти',(260,10,1260,1380))]
    compose('form_before_after.png','Тело · до / после',[
        (base/('body_t_'+view+'.png'),caption+' · '+state,crop)
        for view,caption,crop in views
        for base,state in ((previous,'До'),(current,'После'))],4,(450,510))
    pose_dir=folder/'form_review'
    poses=[('t','T-поза'),('a','Расслабленные руки'),('down','Руки вниз'),('raised','Руки вверх'),
           ('closefeet','Стопы ближе'),('stride','Шаг'),('sit','Сидя'),('squat','Сгибание ног')]
    tiles=[]
    for pose,caption in poses:
        prefix='form_' if pose in ('t','a') else 'pose_'
        path=pose_dir/(prefix+pose+'_front.png')
        tiles.append((path,caption,None))
    compose('form_pose_gallery.png','Тело · проверка разных поз',tiles,4,(450,480))
    angles=[('front','Спереди'),('oblique_right','Справа спереди'),('profile_right','Правый профиль'),
            ('back_oblique_right','Справа сзади'),('back','Сзади'),('back_oblique_left','Слева сзади'),
            ('profile_left','Левый профиль'),('oblique_left','Слева спереди')]
    compose('form_all_angles.png','Тело · обзор со всех сторон',[
        (pose_dir/('form_a_'+view+'.png'),caption,None) for view,caption in angles],4,(450,480))
    details=[('chest_front','Грудная клетка'),('chest_profile','Контур груди сбоку'),('chest_oblique','Грудь под углом'),
             ('knees_front','Колени спереди'),('knees_profile','Колени сбоку'),('knees_back','Колени сзади'),
             ('underbutt','Таз снизу'),('shoulders_back','Плечи сзади'),('sit_knees_oblique','Колени при сгибании'),
             ('sit_elbow_front','Локоть спереди'),('sit_elbow_oblique','Локоть под углом'),('squat_knees_profile','Сгиб колена сбоку')]
    compose('form_detail_gallery.png','Тело · детали формы и сгибов',[
        (pose_dir/('detail_'+view+'.png'),caption,None) for view,caption in details],3,(540,545))
    (folder/'form_comparison_recipe.json').write_text(json.dumps(recipe,ensure_ascii=False,indent=2)+'\n')


def ribcage_study_sheet():
    """Four actual study renders; no anatomy redrawing or cleanup."""
    folder = BODY/'ribcage_study'
    font = '/System/Library/Fonts/Supplemental/Arial.ttf'
    if not Path(font).exists():
        font = 'DejaVuSans.ttf'
    title = ImageFont.truetype(font, 42)
    label = ImageFont.truetype(font, 32)
    note = ImageFont.truetype(font, 25)
    page = Image.new('RGB', (1600, 2075), '#303236')
    draw = ImageDraw.Draw(page)
    draw.text((35, 24), 'Грудная клетка · без объёма груди', font=title, fill='white')
    inputs = []
    for index, (view, caption) in enumerate((('front','Спереди'), ('oblique','Три четверти'),
                                            ('profile','Сбоку'), ('back','Сзади'))):
        row, column = divmod(index, 2)
        path = folder/('ribcage_clay_'+view+'.png')
        source = Image.open(path).convert('RGB')
        assert source.size == (900,1100), (path,source.size)
        x, y = 40+800*column, 135+960*row
        draw.text((x+360,y-45), caption, font=label, anchor='mt', fill='white')
        page.paste(source.resize((720,880), Image.Resampling.LANCZOS), (x,y))
        inputs.append({'view':view, 'file':str(path.relative_to(ROOT)),
                       'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),
                       'displaySize':[720,880], 'crop':None})
    draw.text((35, 2000), 'Плечевые стыки ещё требуют доработки.', font=note, fill='white')
    draw.text((35, 2038), 'Ближняя рука скрыта только сбоку; исходная геометрия сохранена.', font=note, fill='#c4c7ce')
    output = folder/'ribcage_study_four_views.png'
    page.save(output)
    recipe = {'output':str(output.relative_to(ROOT)), 'pageSize':[1600,2075],
              'outputSha256':hashlib.sha256(output.read_bytes()).hexdigest(), 'inputs':inputs,
              'renderReport':str((folder/'ribcage_study_report.json').relative_to(ROOT)),
              'method':'Actual four-view study renders with uniform resizing and labels only; no anatomy redraw, crop, inpainting or cleanup',
              'scope':'Separate ribcage study, not production or final anatomical acceptance; nearest arm hidden only in profile, no source geometry deleted'}
    (folder/'ribcage_study_sheet_recipe.json').write_text(json.dumps(recipe, ensure_ascii=False, indent=2)+'\n')


def chest_shape_comparison():
    """Compare matched clay renders without regenerating historical sheets."""
    font = '/System/Library/Fonts/Supplemental/Arial.ttf'
    if not Path(font).exists():
        font = 'DejaVuSans.ttf'
    title = ImageFont.truetype(font, 42)
    label = ImageFont.truetype(font, 32)
    note = ImageFont.truetype(font, 23)
    page = Image.new('RGB', (1680, 1880), '#303236')
    draw = ImageDraw.Draw(page)
    draw.text((35, 25), 'Контур груди · сравнение 3D-моделей', font=title, fill='white')
    draw.text((420, 108), 'До', font=label, anchor='mm', fill='white')
    draw.text((1260, 108), 'Скругление сетки', font=label, anchor='mm', fill='white')
    views = [('front', 'Спереди', (80, 300, 820, 850)),
             ('oblique', 'Три четверти', (80, 300, 880, 850)),
             ('profile', 'Сбоку', (280, 300, 850, 850))]
    inputs = []
    for row, (view, caption, crop) in enumerate(views):
        draw.text((35, 150+row*540), caption, font=label, fill='white')
        old = BODY/'revision7_reference'/('matched_r7_detail_chest_clay_'+view+'.png')
        new = REVIEW/('detail_chest_clay_'+view+'.png')
        pair = []
        for column, path in enumerate((old, new)):
            source = Image.open(path).convert('RGB')
            assert source.size == (900, 1100), (path, source.size)
            im = source.crop(crop)
            im = im.resize((round(im.width*450/im.height), 450), Image.Resampling.LANCZOS)
            page.paste(im, (column*840+(840-im.width)//2, 200+row*540))
            pair.append({'file': str(path.relative_to(ROOT)),
                         'sha256': hashlib.sha256(path.read_bytes()).hexdigest()})
        inputs.append({'view': view, 'crop': crop, 'displayHeightPixels': 450, 'pair': pair})
    draw.text((35, 1775), 'Одинаковые камеры, свет, материал и масштаб в каждой паре.', font=note, fill='white')
    draw.text((35, 1810), 'Нейтральный материал показывает форму без горизонтального края окраски.', font=note, fill='white')
    draw.text((35, 1845), 'Рабочая модель; окончательная оценка формы ещё не получена.', font=note, fill='#c4c7ce')
    output = REVIEW/'chest_shape_before_after.png'
    page.save(output)
    recipe = {'beforeRevision': 7, 'afterRevision': 8, 'output': str(output.relative_to(ROOT)),
              'outputSha256': hashlib.sha256(output.read_bytes()).hexdigest(), 'pageSize': [1680,1880],
              'inputs': inputs, 'matchedBaselineReceipt': 'docs/assets/bodies/female_fit_v1/revision7_reference/chest_clay_matched_r7_receipt.json',
              'method': 'Actual matched-camera clay renders, identical per-pair crop and uniform resize only; no anatomy redraw, inpainting or image cleanup',
              'scope': 'R7 to R8 mesh-shape review, no user acceptance or final anatomical accuracy claim'}
    (REVIEW/'chest_shape_comparison_recipe.json').write_text(json.dumps(recipe, ensure_ascii=False, indent=2)+'\n')


def main():
    font = '/System/Library/Fonts/Supplemental/Arial.ttf'
    if not Path(font).exists():
        font = 'DejaVuSans.ttf'
    title = ImageFont.truetype(font, 32)
    small = ImageFont.truetype(font, 20)
    reference = ROOT / 'docs/assets/character_visuals/body3_b4_reference_v1/color/body_turnaround.png'
    crops = {'front': (145, 90, 435, 880), 'side': (500, 90, 665, 880), 'back': (765, 90, 1045, 880)}
    drawing = Image.open(reference).convert('RGB')
    pages = []
    for view, label in (('front', 'Спереди'), ('side', 'Сбоку'), ('back', 'Сзади')):
        page = Image.new('RGB', (1000, 1160), '#303236')
        draw = ImageDraw.Draw(page)
        draw.text((25, 18), label + ': эскиз / текущая 3D-форма', font=title, fill='white')
        concept = drawing.crop(crops[view])
        concept = concept.resize((round(concept.width*984/concept.height), 984), Image.Resampling.LANCZOS)
        page.paste(concept, ((480-concept.width)//2, 78))
        render = Image.open(REVIEW / ('body_'+view+'.png')).convert('RGB')
        render = render.crop((220, 96, 680, 1080))
        page.paste(render, (510, 78))
        draw.text((25, 1090), 'Высота фигур уравнена; позы рук и одежда различаются.', font=small, fill='white')
        draw.text((25, 1120), '3D: временные материалы и голова; форма ещё на рассмотрении.', font=small, fill='#c4c7ce')
        path = REVIEW / ('comparison_'+view+'.png')
        page.save(path)
        pages.append(path.name)
    atlas = Image.new('RGB', (1800, 1160), '#303236')
    draw = ImageDraw.Draw(atlas)
    draw.text((30, 18), 'Requiem — тело 3, общие пропорции и объём конечностей', font=title, fill='white')
    for i, (view,label) in enumerate((('front','Спереди'),('side','Сбоку'),('back','Сзади'))):
        render = Image.open(REVIEW / ('body_'+view+'.png')).convert('RGB').crop((210,60,690,1095))
        atlas.paste(render, (60+i*600, 75))
        draw.text((190+i*600,1120), label, font=small, fill='white')
    atlas.save(REVIEW / 'body_three_views.png')
    previous = BODY/'revision2_reference/body_front.png'
    if previous.exists():
        legs = Image.new('RGB',(1000,940),'#303236')
        d = ImageDraw.Draw(legs)
        d.text((25,18),'Колени и голени: предыдущая / новая форма',font=title,fill='white')
        for i,path in enumerate((previous,REVIEW/'body_front.png')):
            crop=Image.open(path).convert('RGB').crop((300,555,600,1090))
            crop=crop.resize((450,803),Image.Resampling.LANCZOS)
            legs.paste(crop,(25+i*500,78))
        d.text((25,900),'Одинаковые камера, поза и масштаб; изменена сама 3D-сетка.',font=small,fill='white')
        legs.save(REVIEW/'legs_before_after.png')
    anatomical_views = [('knees_front','Колени'),('calves_back','Икры и ахилл'),('elbow_back','Локоть')]
    if all((REVIEW/('detail_'+v+'.png')).exists() and (BODY/'revision3_reference'/('detail_'+v+'.png')).exists()
           for v,_ in anatomical_views):
        page = Image.new('RGB',(1200,1770),'#303236')
        d = ImageDraw.Draw(page)
        d.text((25,18),'Рельеф: предыдущая / текущая геометрия',font=title,fill='white')
        for row,(view,label) in enumerate(anatomical_views):
            d.text((25,80+row*550),label,font=small,fill='white')
            for column,folder in enumerate((BODY/'revision3_reference',REVIEW)):
                im=Image.open(folder/('detail_'+view+'.png')).convert('RGB')
                im=im.resize((409,500),Image.Resampling.LANCZOS)
                page.paste(im,(95+column*600,115+row*550))
        d.text((25,1740),'Одинаковые камеры и свет. Изменения выполнены в самой сетке.',font=small,fill='white')
        page.save(REVIEW/'anatomy_before_after.png')
    shoulder_views=[('shoulders_front','Шея и плечи спереди'),('shoulders_back','Плечи со спины')]
    if all((REVIEW/('detail_'+v+'.png')).exists() and (BODY/'revision4_reference'/('detail_'+v+'.png')).exists()
           for v,_ in shoulder_views):
        page=Image.new('RGB',(1200,1220),'#303236');d=ImageDraw.Draw(page)
        d.text((25,18),'Переходы: предыдущая / текущая форма',font=title,fill='white')
        for row,(view,label)in enumerate(shoulder_views):
            d.text((25,80+row*550),label,font=small,fill='white')
            for column,folder in enumerate((BODY/'revision4_reference',REVIEW)):
                im=Image.open(folder/('detail_'+view+'.png')).convert('RGB').resize((409,500),Image.Resampling.LANCZOS)
                page.paste(im,(95+column*600,115+row*550))
        d.text((25,1180),'Одинаковые камеры и свет; верхний стык шеи и кости сохранены.',font=small,fill='white')
        page.save(REVIEW/'shoulders_before_after.png')
    # Current arm/chest pass versus its actual preceding mesh, with the same
    # cameras, crop and lighting. No redraw or per-part rescaling.
    if all((BODY/'revision5_reference'/name).exists() for name in ('detail_shoulders_front.png','body_side.png')):
        page=Image.new('RGB',(1200,1280),'#303236');d=ImageDraw.Draw(page)
        d.text((25,18),'Торс: предыдущая / текущая геометрия',font=title,fill='white')
        views=[('detail_shoulders_front.png','Передние стыки рук',(0,0,900,1100)),
               ('body_side.png','Форма груди в профиль',(340,250,550,480))]
        for row,(name,label,crop) in enumerate(views):
            d.text((25,80+row*570),label,font=small,fill='white')
            for column,folder in enumerate((BODY/'revision5_reference',REVIEW)):
                im=Image.open(folder/name).convert('RGB').crop(crop)
                im=im.resize((round(im.width*500/im.height),500),Image.Resampling.LANCZOS)
                page.paste(im,(column*600+(600-im.width)//2,115+row*570))
        d.text((25,1240),'Одинаковые камеры, свет и масштаб; изменена сама 3D-сетка.',font=small,fill='white')
        page.save(REVIEW/'torso_before_after.png')
    if all((BODY/'revision6_reference'/('detail_'+v+'.png')).exists() for v in ('shoulders_front','shoulders_back')):
        page=Image.new('RGB',(1200,1220),'#303236');d=ImageDraw.Draw(page)
        d.text((25,18),'Сглаживание плеч: предыдущая / текущая модель',font=title,fill='white')
        for row,(view,label)in enumerate((('shoulders_front','Спереди'),('shoulders_back','Со спины'))):
            d.text((25,80+row*550),label,font=small,fill='white')
            for column,folder in enumerate((BODY/'revision6_reference',REVIEW)):
                im=Image.open(folder/('detail_'+view+'.png')).convert('RGB').resize((409,500),Image.Resampling.LANCZOS)
                page.paste(im,(95+column*600,115+row*550))
        d.text((25,1180),'Одинаковые камеры и свет; положение всех вершин сохранено.',font=small,fill='white')
        page.save(REVIEW/'surface_before_after.png')
    receipt = {'sourceReference': str(reference.relative_to(ROOT)), 'referenceCrops': crops,
               'renderCrop': [220,96,680,1080], 'figureHeightPixels': 984, 'pages': pages,
               'method': 'Pillow crop/layout and uniform resizing only; no generated geometry or image cleanup',
               'limits': 'Illustrative comparison only; different poses/head/garments, no metric equivalence'}
    (REVIEW / 'comparison_recipe.json').write_text(json.dumps(receipt, indent=2, ensure_ascii=False)+'\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--chest-only', action='store_true', help='Build only the matched R7/R8 clay chest comparison')
    parser.add_argument('--ribcage-study-only', action='store_true', help='Build only the isolated four-view ribcage study sheet')
    parser.add_argument('--concept-overlay-only', action='store_true', help='Plot current evaluated body contours over the original/T-pose Body3 concepts')
    parser.add_argument('--concept-overlay-dir', type=Path, help='Explicit audit directory with projected meshes and registration.json')
    parser.add_argument('--form-study-dir', type=Path, help='Compose current form7 before/after, all-angle and pose evidence only')
    parser.add_argument('--surface-study-dir',type=Path,help='Compose actual colored surface8 turnaround, details and eight poses')
    parser.add_argument('--frame-study-dir',type=Path,help='Compare clean Robert with the minimal shoulder/pelvis trial')
    parser.add_argument('--armor-study-dir',type=Path,help='Compose actual Dark Seducer B4 fitting views and details')
    parser.add_argument('--armor-before-dir',type=Path,help='Optional actual earlier armor study for v2 comparison')
    parser.add_argument('--armor-concept',type=Path,help='Optional archived drawn v2 design reference; never treated as mesh evidence')
    parser.add_argument('--cuirass-study-dir',type=Path,help='Compose focused actual no-pauldron cuirass evidence and B4/C1 comparisons')
    parser.add_argument('--cuirass-before-dir',type=Path,help='Optional matched no-pauldron baseline for the focused cuirass comparison')
    parser.add_argument('--cuirass-concept',type=Path,help='Explicit six-view/three-detail leather concept PNG; source hash is retained in the recipe')
    parser.add_argument('--leather-foundation',action='store_true',help='Compare the complete leather foundation alone with all six accepted views and three details')
    parser.add_argument('--shoulder-contour-before-dir',type=Path,help='Optional matched high-right/high-left/top-front baseline for a shoulder-contour proof sheet')
    parser.add_argument('--breast-fit-before-dir',type=Path,help='Optional matched front/profile/oblique baseline for a breast-fit before/after sheet')
    parser.add_argument('--rear-fit-before-dir',type=Path,help='Optional matched back/rear-oblique/lower baseline for the exposed rear leather comparison')
    parser.add_argument('--rear-junction-before-dir',type=Path,help='Optional matched baseline for five large user-marked rear shoulder/panel junction comparisons')
    args = parser.parse_args()
    if (args.leather_foundation or args.cuirass_concept or args.shoulder_contour_before_dir or args.breast_fit_before_dir or args.rear_fit_before_dir or args.rear_junction_before_dir) and not args.cuirass_study_dir:
        parser.error('--leather-foundation/--cuirass-concept/--shoulder-contour-before-dir/--breast-fit-before-dir/--rear-fit-before-dir/--rear-junction-before-dir require --cuirass-study-dir')
    if args.cuirass_study_dir:
        cuirass_study_sheets(args.cuirass_study_dir,args.cuirass_before_dir,args.cuirass_concept,args.leather_foundation)
        if args.shoulder_contour_before_dir:
            shoulder_contour_sheets(args.cuirass_study_dir,args.shoulder_contour_before_dir)
        if args.breast_fit_before_dir:
            breast_fit_sheets(args.cuirass_study_dir,args.breast_fit_before_dir)
        if args.rear_fit_before_dir:
            rear_fit_sheets(args.cuirass_study_dir,args.rear_fit_before_dir,args.cuirass_concept)
        if args.rear_junction_before_dir:
            rear_junction_sheets(args.cuirass_study_dir,args.rear_junction_before_dir,args.cuirass_concept)
    elif args.armor_study_dir:
        armor_study_sheets(args.armor_study_dir,args.armor_before_dir,args.armor_concept)
    elif args.frame_study_dir:
        frame_study_sheets(args.frame_study_dir)
    elif args.surface_study_dir:
        surface_study_sheets(args.surface_study_dir)
    elif args.form_study_dir:
        form_study_sheets(args.form_study_dir)
    elif args.concept_overlay_only:
        from body_concept_overlay import build, FOLDER
        folder = args.concept_overlay_dir or FOLDER
        build(folder/'model_projections.json', output=folder)
    elif args.ribcage_study_only:
        ribcage_study_sheet()
    elif args.chest_only:
        chest_shape_comparison()
    else:
        main()
