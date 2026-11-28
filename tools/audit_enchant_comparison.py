#!/usr/bin/env python3
"""Join read-only real creation-plan endpoints to current authored effects.

Inputs are produced by audit_crafted_enchant_bounds.lua and
audit_found_enchant_ranges.py. This report does not change game balance.
"""
import argparse
from collections import Counter
import csv
import hashlib
import json
from pathlib import Path
import re

ROOT=Path(__file__).resolve().parents[1]
DEFAULT=Path('/tmp/requiem-enchant-comparison')
NUMERIC=('minimumSkill','lowMin','lowMax','highMin','highMax','dualMax','worldMin',
         'worldMax','ordinaryMin','ordinaryMax','protectedMax','theoreticalMax')
PROFILE_FIELDS=('key','kind','castType','spellId','chargeCost','maxCharge','chargePerSecond',
    'durationSeconds','damageMultiplier','powerMultiplier','durationMultiplier','restoreHealth',
    'healingPerSecond','effectiveSkill','knockMaxTier','boundArmorBonus','health','cureEffectIds',
    'damage','radiusFeet','daedraOnly','ignoreMagicResistance','ignoreSpellAbsorption',
    'extraSpellIds','ward','maintainedBuff','animalsOnly','boundArmorAdditionalBonuses',
    'soulTrapDurationSeconds','passiveFireResistance','targetSelf','school','durationSource')


def project_hashes(root):
    """Fingerprint the dirty-tree inputs, including static Lua dependencies."""
    seeds=('balance_config','enchanting_rules','enchantment_catalog','enchanting_item_overrides',
        'active_item_enchanting','staff_enchanting','staff_profiles','weapon_supernatural_effects','content')
    pending=[root/'scripts/Requiem'/f'{name}.lua'for name in seeds]
    pending.extend(root/path for path in('l10n/Requiem/ru.yaml','tools/audit_enchant_comparison.py',
        'tools/audit_found_enchant_ranges.py','tools/audit_crafted_enchant_bounds.lua','tools/audit_enchant_bases.py'))
    result={}
    require_pattern=re.compile(r'''\brequire\s*\(?\s*['"](scripts\.Requiem\.[A-Za-z0-9_.]+)['"]''')
    while pending:
        path=pending.pop()
        relative=str(path.relative_to(root))
        if relative in result:continue
        assert path.is_file(),f'Missing audit project input: {relative}'
        raw=path.read_bytes();result[relative]=hashlib.sha256(raw).hexdigest()
        if path.suffix=='.lua':
            for module in require_pattern.findall(raw.decode('utf-8')):
                dependency=root/(module.replace('.','/')+'.lua')
                if dependency.is_file():pending.append(dependency)
    return dict(sorted(result.items()))


def strings(path):
    result={}
    pattern=r'''^([A-Za-z0-9_]+):\s*(?:"((?:[^"\\]|\\.)*)"|'((?:[^']|'')*)')\s*$'''
    for match in re.finditer(pattern,path.read_text(),re.M):
        key,double,single=match.groups()
        if double is None:
            result[key]=single.replace("''", "'")
        else:
            try:result[key]=json.loads('"'+double+'"')
            except json.JSONDecodeError:result[key]=double
    return result


def compact_profile(profile):
    return {key:profile[key]for key in PROFILE_FIELDS if key in profile}


def normalized_profile(profile,defaults):
    """Resolve existing shared defaults without inventing native marker power."""
    out=dict(profile or{})
    ashamanu=defaults.get('ashamanu',{})
    if out.get('spellId')==ashamanu.get('spellId')and 'health'not in out:
        out['health']=ashamanu['health'];out['cureEffectIds']=ashamanu['cureEffectIds']
    bound=defaults.get('boundArmor',{})
    if out.get('spellId')==bound.get('spellId'):
        out.setdefault('durationSeconds',bound['baseDuration'])
        bonus=bound.get('bonuses',{}).get(out.get('boundArmorBonus','plain'),{})
        out['boundArmorAdditionalBonuses']={key:value for key,value in bonus.items()if key!='markerSpellId'}
    soultrap=defaults.get('staffSoultrap',{})
    if out.get('spellId')==soultrap.get('spellId'):
        out.setdefault('durationSeconds',soultrap['durationSeconds'])
        out['soulTrapDurationSeconds']=soultrap['durationSeconds']
        out['durationSource']='balance.staffTest.soultrap.durationSeconds'
    return compact_profile(out)


def plan_value(plan,key):
    if not plan:return None
    return plan.get('duration')if key=='soul_trap'else plan.get('magnitude')


def items_label(items):
    values=sorted({(x['name'],x['id'])for x in items})
    label='; '.join(f'{name} [{rid}]'for name,rid in values[:3])
    return label+(f'; ещё {len(values)-3}'if len(values)>3 else'')


def endpoint(value):
    if not value:return None
    return {'id':value.get('baseId'),'name':value.get('baseName',value.get('baseId')),
        'capacity':value.get('capacity'),'soulPower':value.get('soulPower'),'soulId':value.get('soulId'),
        'power':value.get('power'),'normalPower':value.get('normalPower'),'magnitude':value.get('magnitude'),
        'duration':value.get('duration'),'charge':value.get('charge'),'cost':value.get('cost')}


def unit(key,fixed):
    if fixed:return 'фиксированная форма'
    if key=='soul_trap':return 'с'
    if key in('banish_daedra','turn_undead'):return 'сила: урон / предел уровня'
    if key in('fire_damage','frost_damage','shock_damage','damage_magicka','damage_stamina','absorb_magicka','absorb_stamina'):
        return 'ед. за попадание'
    if key in('fortify_health','fortify_magicka','fortify_stamina','carry_weight','shield','unarmored_armor','hand_to_hand_damage'):
        return 'ед.'
    if key.endswith('_armor_per_piece'):return 'ед. брони за часть комплекта'
    if key in('block','impact_resistance','spell_absorption','one_handed_armor_penetration','two_handed_armor_penetration'):
        return 'п.п.'
    if key in('health_regeneration','fatigue_regeneration','magicka_regeneration'):
        return '% к базовой регенерации'
    return '%'


def mechanism(key,profile,name,spell_names=None):
    profile=profile or{}
    spell_names=spell_names or{}
    if key=='item_bound_armor':
        bonus=profile.get('boundArmorBonus','plain')
        detail={'plain':'без дополнительного бонуса','magic':'с дополнительным сопротивлением магии',
            'absorption':'с дополнительным поглощением заклинаний','shock':'с дополнительным сопротивлением электричеству'}
        text='Полный комплект призывной брони; '+detail.get(bonus,bonus)
    elif key=='item_restore_health':text=f"Восстановление {profile['health']:g} здоровья"if profile.get('health')is not None else'Форма восстановления здоровья'
    elif key=='item_cure_common':text='Излечение обычной болезни'
    elif key=='item_cure_blight':text='Излечение моровой болезни'
    elif key.startswith('item_open_'):text='Отпирание: '+('новичок и ученик'if key.endswith('apprentice')else'новичок')
    elif key.startswith('item_'):
        text=name+('; действует при удержании каста'if profile.get('castType')=='channel'else'; разовое применение')
    else:text=f"Фиксированная форма «{name}» ({profile.get('spellId',key.removeprefix('staff_'))})"
    additions=[]
    for field,label in(('damageMultiplier','множитель урона'),('powerMultiplier','множитель силы'),('durationMultiplier','множитель длительности')):
        if field in profile:additions.append(f'{label} {profile[field]:g}×')
    if profile.get('durationSeconds')is not None:additions.append(f"базовая длительность {profile['durationSeconds']:g}с")
    if profile.get('extraSpellIds'):
        additions.append('одновременно дополнительные заклинания: '+', '.join(spell_names.get(s,s)for s in profile['extraSpellIds']))
    if profile.get('animalsOnly'):additions.append('действует только на животных')
    ward=profile.get('ward',{})
    if ward:
        if ward.get('maxPower')is not None:additions.append(f"сила оберега {ward['maxPower']:g}")
        if ward.get('chargePerSecond')is not None:additions.append(f"восполнение силы оберега {ward['chargePerSecond']:g}/с")
        if ward.get('physicalDamageReductionPercent')is not None:additions.append(f"защита от физического урона {ward['physicalDamageReductionPercent']:g}%")
        if ward.get('reflectsProjectiles'):additions.append('отражение магических снарядов Requiem')
    buff=profile.get('maintainedBuff',{})
    if buff:
        if buff.get('templateSpellId'):additions.append('поддерживаемый эффект: '+spell_names.get(buff['templateSpellId'],buff['templateSpellId']))
        if buff.get('movementSpeedPercent')is not None:additions.append(f"скорость передвижения +{buff['movementSpeedPercent']:g}% при поддержании")
    bonus=profile.get('boundArmorAdditionalBonuses',{})
    for field,label in(('magicResistance','сопротивление магии'),('spellAbsorption','поглощение заклинаний'),('shockResistance','сопротивление электричеству')):
        if bonus.get(field)is not None:additions.append(f'{label} {bonus[field]:g}%')
    if key!='item_restore_health'and profile.get('health',0)>0:additions.append(f"также восстановление {profile['health']:g} здоровья")
    if profile.get('restoreHealth',0)>0:additions.append(f"базовое восстановление {profile['restoreHealth']:g} здоровья")
    if profile.get('healingPerSecond',0)>0:additions.append(f"восстановление {profile['healingPerSecond']:g} здоровья/с при поддержании")
    if profile.get('passiveFireResistance')is not None:additions.append(f"постоянное сопротивление огню {profile['passiveFireResistance']:g}%")
    cures=profile.get('cureEffectIds',[])
    if 'curecommondisease'in cures and key!='item_cure_common':additions.append('также излечение обычной болезни')
    if 'cureblightdisease'in cures and key!='item_cure_blight':additions.append('также излечение моровой болезни')
    if additions:text+='; '+', '.join(additions)
    return text


def quote(profile,charge=None,cost=None):
    profile=profile or{}
    charge=profile.get('maxCharge')if charge is None else charge
    cost=profile.get('chargeCost')if cost is None else cost
    parts=[]
    if charge is not None:parts.append(f'заряд {charge:g}')
    if profile.get('chargePerSecond')is not None:
        parts.append(f"расход {profile['chargePerSecond']:g}/с")
        if charge is not None and profile['chargePerSecond']>0:
            parts.append(f"базовый запас поддержания {charge/profile['chargePerSecond']:g}с без снижения расхода")
    elif cost is not None:parts.append(f'расход {cost:g} за применение')
    if profile.get('effectiveSkill')is not None:parts.append(f"эффективный навык школы {profile['effectiveSkill']:g}")
    return ', '.join(parts)


def belongs(source,kind,mode):
    if kind=='staff':return source['route']=='casting-staff'
    if source['kind']!=kind:return False
    if kind=='weapon':return source['route'].startswith('weapon-')
    if mode=='active':return source['route']=='active-apparel'
    return source['route']=='passive-apparel'


def cohort(hits,predicate):
    rows=[x for x in hits if predicate(x)]
    lo=min((x.get('valueMin',x['value'])for x in rows),default=None)
    hi=max((x.get('valueMax',x['value'])for x in rows),default=None)
    low=[x for x in rows if x.get('valueMin',x['value'])==lo]
    high=[x for x in rows if x.get('valueMax',x['value'])==hi]
    return rows,lo,hi,low,high


def build(crafted,found,locale):
    keys={row['key']:row for row in crafted['keys']};rows=[]
    defaults=found.get('fixedDefaults',{})
    spell_names={sid:locale.get(key,key)for sid,key in defaults.get('spellNameKeys',{}).items()}
    for variant in crafted['variants']:
        key,kind,mode=variant['key'],variant['kind'],variant['mode']
        fixed=mode in('active','staff');defn=keys[key]
        name=locale.get(defn.get('nameKey'),defn.get('nameKey',key))
        hits=[]
        for source in found['sources']:
            if not belongs(source,kind,mode):continue
            for component in source['components']:
                if component['key']!=key or component.get('mechanicalComparison'):continue
                hits.append({'id':source['id'],'name':source['name'],'kind':source['kind'],
                    'world':source['acquisitionConfirmed'],'sourceTeachable':component['sourceTeachable'],
                    'sourcePolicy':source['sourcePolicy'],'charge':source.get('charge'),'cost':source.get('cost'),
                    'profile':normalized_profile(source.get('currentProfile',{}),defaults),
                    **{k:v for k,v in component.items()if k!='profile'}})
        worlds,wlo,whi,wlow,whigh=cohort(hits,lambda x:x['world'])
        ordinary,olo,ohi,olow,ohigh=cohort(hits,lambda x:x['world']and x['sourceTeachable'])
        protected,plo,phi,plow,phigh=cohort(hits,lambda x:x['world']and not x['sourceTeachable'])
        unknown,ulo,uhi,ulow,uhigh=cohort(hits,lambda x:not x['world'])
        earliest=variant.get('atMinimumSkill')or{}
        low=(variant.get('tiers')or[{}])[0];high=variant.get('atMaximumSkill')or{}
        lowmin,lowmax=low.get('minimum'),low.get('maximum');highmin,highmax=high.get('minimum'),high.get('maximum')
        known=found['forms'][key]['worldOrdinaryLearnableSources']
        known_ids=sorted({source['id']for source in found['sources']if source['acquisitionConfirmed']
            and any(c['key']==key and c['sourceTeachable']for c in source['components'])})
        notes=[]
        if fixed:notes.append('Форма фиксирована: нулевой маркер не является нулевой силой; числовые диапазоны силы оставлены пустыми.')
        if not variant['reachable']:notes.append('Нет допустимой основы достаточной вместимости даже при навыке100; зарегистрированная форма пока недостижима для этого типа экипировки.')
        if not worlds:notes.append('Подтверждённого мирового предмета с этой формой в данном типе экипировки не найдено.')
        if unknown:notes.append('Есть шаблоны без подтверждённого получения: '+items_label(unknown)+'.')
        if not known_ids:notes.append('Во всей проверенной мировой раздаче нет подтверждённого разрешённого источника снятия этой формы; регистрация формы не означает знание игрока.')
        if key=='soul_trap':notes.append('Сравнивается длительность заключения души, а не величина служебного маркера.')
        if key=='turn_undead':notes.append('Силаn даётn дополнительного магического урона нежити и страх на6с при уровне цели≤n; итог зависит от разрешения магической защиты.')
        if key=='banish_daedra':notes.append('Обычная силаn изгоняет призванного даэдра уровня≤n; другим даэдра наноситn магического урона. Бич — иной уникальный механизм:100 чистого урона даэдра, без изгнания и без предела уровня.')
        if key=='health_regeneration':notes.append('Это процент к базовой регенерации, а не процент максимального здоровья в секунду; например100 соответствует добавочным0,2% максимального здоровья/с.')
        if kind=='weapon'and key=='attack_speed':notes.append('Оружейная шкала силы отличается от шкалы того же эффекта на броне и одежде.')
        if key=='two_handed_armor_penetration'and any(x.get('condition')for x in worlds):notes.append('Бонус Даэдрического полумесяца действует для режущего удара; безусловный бонус с ним не равнозначен.')
        if not fixed and whi is not None and plan_value(highmax,key)is not None and whi>plan_value(highmax,key):
            notes.append('Максимум готового предмета выше достижимого здесь самостоятельного зачарования; артефакт или авторская комбинация сами по себе не означают ошибку.')
        row={'name':name,'key':key,'kind':kind,'mode':mode,'isFixed':fixed,'unit':unit(key,fixed),
            'reachable':variant['reachable'],'minimumSkill':variant.get('minimumSkill'),
            'minimumPerk':variant.get('minimumPerk'),'lowMin':None if fixed else plan_value(lowmin,key),
            'lowMax':None if fixed else plan_value(lowmax,key),'highMin':None if fixed else plan_value(highmin,key),
            'highMax':None if fixed else plan_value(highmax,key),'dualMax':None if fixed else plan_value(variant.get('dual'),key),
            'worldMin':None if fixed else wlo,'worldMax':None if fixed else whi,
            'ordinaryMin':None if fixed else olo,'ordinaryMax':None if fixed else ohi,'protectedMax':None if fixed else phi,
            'worldMinItem':items_label(wlow),'worldMaxItem':items_label(whigh),'worldMinItems':wlow,'worldMaxItems':whigh,
            'ordinaryMinItems':olow,'ordinaryMaxItems':ohigh,'protectedMaxItems':phigh,
            'bestBase':endpoint(highmax),'lowMinimumEndpoint':endpoint(lowmin),'lowMaximumEndpoint':endpoint(lowmax),
            'highMinimumEndpoint':endpoint(highmin),'highMaximumEndpoint':endpoint(highmax),
            'dualEndpoint':endpoint(variant.get('dual')),'minimumSkillChargeRange':[earliest.get('minimumCharge'),earliest.get('maximumCharge')],
            'earliestMinimumEndpoint':endpoint(earliest.get('minimum')),'earliestMaximumEndpoint':endpoint(earliest.get('maximum')),
            'earliestChargeRange':[earliest.get('minimumCharge'),earliest.get('maximumCharge')],
            'skill5ChargeRange':[low.get('minimumCharge'),low.get('maximumCharge')],
            'maximumSkillChargeRange':[high.get('minimumCharge'),high.get('maximumCharge')],
            'knownSource':bool(known_ids),'knownSourceIds':known_ids,'knownSourceCount':len(known_ids),
            'foundCount':len(worlds),'ordinaryCount':len(ordinary),'protectedCount':len(protected),
            'unconfirmedTemplateCount':len(unknown),'unconfirmedTemplateIds':sorted({x['id']for x in unknown}),
            'sourceIds':sorted({x['id']for x in hits}),'baseIds':variant['baseIds'],'baseCount':variant['baseCount'],
            'compatibleSlots':variant.get('compatibleSlots',[]),
            'theoreticalMax':None,
            'noAbsolutePowerCeiling':not fixed,
            'ordinarySoulReference':crafted['config'].get('ordinarySoulReference'),
            'relatedUniqueComparisons':found['forms'][key].get('relatedUniqueComparisons',[]),
            'notes':' '.join(notes)}
        if fixed:
            descriptions=[]
            for hit in worlds or unknown:
                p=hit.get('profile')or{}
                descriptions.append(('Только шаблон без подтверждённого получения: 'if not hit['world']else'')+
                    items_label([hit])+': '+mechanism(key,p,name,spell_names)+'; '+quote(p,hit.get('charge'),hit.get('cost')))
            row['foundSummary']=' | '.join(descriptions)if descriptions else'Подтверждённых мировых предметов с этой формой для этого типа экипировки нет.'
            if variant['reachable']:
                p=normalized_profile(variant.get('profile')or{},defaults)
                row['craftedProfile']=p
                row['craftedSummary']=mechanism(key,p,name,spell_names)+'; '+quote(p,highmax.get('charge')if highmax else None,highmax.get('cost')if highmax else None)
                if earliest and high:
                    row['craftedSummary']+=f"; заряд на первом доступном пороге {earliest.get('skill')}: {earliest.get('minimumCharge')}–{earliest.get('maximumCharge')}, на100: {high.get('minimumCharge')}–{high.get('maximumCharge')}"
            else:
                row['craftedProfile']=None;row['craftedSummary']='Создать на этом типе экипировки невозможно при текущей вместимости основ.'
                row['templateProfile']=compact_profile(variant.get('templateProfile')or{})
            row['fixedFoundProfiles']=[{'id':x['id'],'name':x['name'],'world':x['world'],'profile':x['profile'],'charge':x.get('charge'),'cost':x.get('cost')}for x in hits]
        else:
            row['foundSummary']='Нет подтверждённого мирового предмета'if not worlds else f'{wlo:g}–{whi:g} {row["unit"]}'
            row['craftedSummary']='Недостижимо'if not variant['reachable']else f'{row["lowMin"]:g}–{row["lowMax"]:g} при навыке5; {row["highMin"]:g}–{row["highMax"]:g} при навыке100'
        for field in NUMERIC:assert row.get(field)is None or isinstance(row[field],(int,float)),(key,kind,field)
        rows.append(row)
    assert len(rows)==165 and len({(r['key'],r['kind'])for r in rows})==165
    evidence=[]
    for source in found['sources']:
        evidence.append({key:source.get(key)for key in('id','name','kind','route','master','profileFamily',
            'sourceDisenchantable','sourcePolicy','sourceTeaches','acquisitionConfirmed','acquisitionPath','awardEvidence','charge','cost')}|
            {'components':[{k:v for k,v in c.items()if k not in('profile',)}for c in source['components']],
             'profile':normalized_profile(source.get('currentProfile',{}),defaults)})
        if source.get('currentProfile'):
            p=evidence[-1]['profile'];effect_name=locale.get(source['currentProfile'].get('effectNameKey'),source['name'])
            evidence[-1]['profileSummary']=mechanism('staff_'+p.get('spellId','unknown'),p,effect_name,spell_names)+'; '+quote(p,source.get('charge'),source.get('cost'))
    return {'schemaVersion':1,'status':'READ-ONLY AUDIT; balance unchanged; gameplay UNTESTED',
        'method':{'foundScope':found['method'],
            'matching':'Each key/kind row compares that equipment kind. Weapons exclude consumed ammunition/thrown and casting staffs; fixed utilities/staffs carry descriptions and charge, no fake numeric0. Museum aliases are deduplicated.',
            'crafting':'Actual shared creationPlan endpoints over current eligible blank bases and actual native soul powers up to the ordinary Golden Saint400 reference. Numeric lowMin/lowMax use skill5 (tiers[1]); highMin/highMax use skill100. First accessible perk threshold is separately minimumSkill/earliest endpoints/charge. The400 reference restricts this ordinary audit only, never runtime enchanting; stronger souls are reserved for separate comparison. Lower soul and item capacity can create lower values at either skill.',
            'minimumSkill':'First accessible perk threshold for this form/kind, not universally skill5. An unreachable form has no minimumSkill.',
            'knownSource':'A confirmed source for learning anywhere in the audited world, not necessarily this recipient kind. Learning transfers an archetype, never magnitude. Absence does not assert NPC commissioning is impossible.',
            'capacityUnits':'Current crafting reads logical Requiem capacity from enchanting_rules.capacity: exact source/material values in balance_config, registered transformed origins, or winning native fallback for unmanaged items. Original native fields are unchanged. Native fallback already divides raw WPDT/AODT/CTDT by10; crafting separately applies budgetPerPowerPoint10 to the resolved logical capacity.',
            'capacitySourceLinks':[
                'https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwlua/types/weapon.cpp#L145-L146',
                'https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwlua/types/armor.cpp#L105-L106',
                'https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwlua/types/clothing.cpp#L99-L100'],
            'theoretical':'theoreticalMax is empty: neither raw power nor effect conversion has an absolute ceiling. Reported highMax is the observed result of eligible current bases and available souls, not a restriction on stronger future souls or bases. Ordinary Soul Reference (Golden Saint400) is comparison metadata only. SoulTrap uses seconds, never its zero magnitude marker.',
            'fixed':'Fixed spell/profile identity and actual configured charge/cost are compared separately from actor perks, resistances and current native gameplay. Staff profile multipliers can distinguish unique variants.',
            'limits':'Observed source paths are not encounter frequency or gameplay tests. Full initial planning inputs are reproducible via the audit tools; this output retains compact source evidence.',
            'projectSnapshot':'projectHashes fingerprints actual current dirty-tree bytes of the audit tools, RU locale, nine primary gameplay/catalogue/LOAD owners and their existing static scripts.Requiem require dependencies. Native sourceHashes and intermediate inputHashes are separate. Dynamic dependency names are not inferred.'},
        'sourceHashes':found['sourceHashes'],'counts':{'keys':len(keys),'rows':len(rows),'byMode':dict(Counter(r['mode']for r in rows)),
            'fixedRows':sum(r['isFixed']for r in rows),'unreachableRows':sum(not r['reachable']for r in rows),
            'noConfirmedWorldRows':sum(not r['foundCount']for r in rows),'withoutKnownWorldLearningSource':sum(not r['knownSource']for r in rows),
            'sourceEvidence':len(evidence)},'rows':rows,'sourceEvidence':evidence}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--crafted',type=Path,default=DEFAULT/'crafted.json')
    parser.add_argument('--found',type=Path,default=DEFAULT/'found.json')
    parser.add_argument('--out',type=Path,default=DEFAULT/'comparison.json')
    parser.add_argument('--csv',type=Path)
    args=parser.parse_args();result=build(json.loads(args.crafted.read_text()),json.loads(args.found.read_text()),strings(ROOT/'l10n/Requiem/ru.yaml'))
    result['inputHashes']={name:hashlib.sha256(path.read_bytes()).hexdigest()for name,path in(('crafted',args.crafted),('found',args.found))}
    result['projectHashes']=project_hashes(ROOT)
    args.out.parent.mkdir(parents=True,exist_ok=True);args.out.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
    if args.csv:
        fields=('name','key','kind','mode','unit','minimumSkill','worldMin','worldMax','ordinaryMin','ordinaryMax','protectedMax',
            'lowMin','lowMax','highMin','highMax','dualMax','theoreticalMax','knownSource','foundCount','worldMinItem','worldMaxItem',
            'foundSummary','craftedSummary','notes')
        with args.csv.open('w',encoding='utf-8-sig',newline='')as stream:
            writer=csv.DictWriter(stream,fieldnames=fields,extrasaction='ignore');writer.writeheader();writer.writerows(result['rows'])
    print(json.dumps(result['counts'],ensure_ascii=False));print(args.out)


if __name__=='__main__':main()
