#!/usr/bin/env python3
"""Read-only current authored enchantments and official acquisition evidence.

This deliberately distinguishes a record template from a source acquisition
path. CELL paths are evidence, not encounter probability or a gameplay test.
It exports components, not a promise that a found item can be disenchanted.
No gameplay/configuration/master data is modified.
"""
import argparse
from collections import defaultdict, deque, Counter
import hashlib
import json
from pathlib import Path
import re
import struct
import tempfile

from build_ingredient_harvest_patch import records
from build_staff_records import ROOT, SOURCE
from check_project import library_runner
from extract_morrowind_enchanted_items import base_data


def string(value):
    return value.split(b'\0', 1)[0].decode('cp1251', errors='replace')


def get(fields, tag, default=b''):
    return next((value for name, value in fields if name == tag), default)


def lua_data(root):
    with tempfile.TemporaryDirectory(prefix='requiem-found-ranges-') as raw:
        directory = Path(raw)
        out, script = directory/'data.json', directory/'export.lua'
        script.write_text(r'''package.path=%s..'/?.lua;'..package.path
local b=require('scripts.Requiem.balance_config')
local function encode(v)
 local t=type(v)
 if t=='nil' then return 'null' elseif t=='boolean' or t=='number' then return tostring(v)
 elseif t=='string' then return '"'..v:gsub('[%%z\1-\31\\"]',function(c)
  local e={['"']='\\"',['\\']='\\\\',['\n']='\\n',['\r']='\\r',['\t']='\\t'}
  return e[c] or string.format('\\u%%04x',string.byte(c)) end)..'"' end
 assert(t=='table',t)
 local n,array=0,true
 for k in pairs(v)do n=n+1;if type(k)~='number'then array=false end end
 if array then for i=1,n do if v[i]==nil then array=false end end end
 local rows={}
 if array then for _,x in ipairs(v)do rows[#rows+1]=encode(x)end
  return '['..table.concat(rows,',')..']' end
 local keys={};for k in pairs(v)do keys[#keys+1]=k end
 table.sort(keys,function(a,c)return tostring(a)<tostring(c)end)
 for _,k in ipairs(keys)do rows[#rows+1]=encode(tostring(k))..':'..encode(v[k])end
 return '{'..table.concat(rows,',')..'}'
end
local cat=require('scripts.Requiem.enchantment_catalog')
local staff=require('scripts.Requiem.staff_enchanting')
local active=require('scripts.Requiem.active_item_enchanting')
package.loaded['openmw.types']={Weapon={objectIsInstance=function()return true end,
 record=function(item)return item.record end}}
local staffPolicies={}
for _,profile in ipairs(require('scripts.Requiem.staff_profiles').all())do
 if profile.recordId then
  local rec={id=profile.recordId,enchant=profile.enchantmentId,type=5}
  local item={recordId=profile.recordId,record=rec,isValid=function()return true end}
  local key,reason=staff.learnableSource(item,rec)
  staffPolicies[profile.recordId]={allowed=key~=nil,key=key,reason=reason}
 end
end
local out={balance=b,catalog=cat.entries,staffForms=staff.entries,activeForms=active.entries,
 staffProfiles=require('scripts.Requiem.staff_profiles').all(),
 staffPolicies=staffPolicies,
 overrides=require('scripts.Requiem.enchanting_item_overrides').overrides,
 equipment=require('scripts.Requiem.equipment_database').items,
 spells=require('scripts.Requiem.spell_catalog').spells}
local f=assert(io.open(%s,'w'));f:write(encode(out));f:close()
''' % (json.dumps(str(root)), json.dumps(str(out))))
        library_runner()(script, True)
        return json.loads(out.read_text())


# Native identities used by the transferable catalogue. Other native rows stay
# in rawPayload; no Drain/Poison/Paralysis aliasing to a different game effect.
NATIVE_IDS = {3:'shield',14:'firedamage',15:'shockdamage',16:'frostdamage',
 24:'damagemagicka',25:'damagefatigue',58:'soultrap',80:'fortifyhealth',
 81:'fortifymagicka',82:'fortifyfatigue',86:'absorbhealth',87:'absorbmagicka',
 88:'absorbfatigue',90:'resistfire',91:'resistfrost',92:'resistshock',
 93:'resistmagicka',94:'resistcommondisease',95:'resistblightdisease',
 96:'resistcorprusdisease',97:'resistpoison'}


def native_world():
    winning, placement, scripts, dialogue, gmst = {}, defaultdict(list), {}, {}, {}
    paths = [SOURCE.with_name(name) for name in ('Morrowind.esm','Tribunal.esm','Bloodmoon.esm')]
    topic = ''
    for path in paths:
        for record in records(path):
            kind, fields = record.kind, record.fields
            if kind in (b'WEAP',b'ARMO',b'CLOT',b'ENCH',b'NPC_',b'CREA',b'CONT',b'LEVI',b'LEVC',
                        b'ACTI',b'STAT',b'DOOR',b'MISC',b'INGR',b'ALCH',b'BOOK',b'APPA',b'LOCK',b'PROB',b'LIGH'):
                winning[kind,string(get(fields,'NAME')).lower()] = record,path.name
            elif kind == b'CELL':
                cell = string(get(fields,'NAME'))
                if not cell:
                    data=get(fields,'DATA'); cell='Exterior '+str(struct.unpack('<Iii',data)[1:] if len(data)==12 else '?')
                ref=None
                for tag,value in fields:
                    if tag=='FRMR':ref={'cell':cell,'source':path.name}
                    elif ref is not None and tag=='NAME':ref['id']=string(value).lower()
                    elif ref is not None and tag=='DELE':ref['deleted']=True
                    elif ref is not None and tag=='DATA':
                        if 'id'in ref and not ref.get('deleted'):placement[ref['id']].append(ref)
                        ref=None
            elif kind==b'SCPT':
                scripts[string(get(fields,'SCHD')[:32]).lower()]={'source':path.name,'text':string(get(fields,'SCTX'))}
            elif kind==b'DIAL':topic=string(get(fields,'NAME'))
            elif kind==b'INFO':
                dialogue[topic,string(get(fields,'INAM'))]={'topic':topic,'id':string(get(fields,'INAM')),
                    'source':path.name,'speaker':string(get(fields,'ONAM')).lower(),'text':string(get(fields,'BNAM'))}
            elif kind==b'GMST':
                key=string(get(fields,'NAME'))
                for tag,fmt in (('FLTV','<f'),('INTV','<i')):
                    value=get(fields,tag)
                    if value:gmst[key]=struct.unpack(fmt,value)[0]
    items, enchants, parents, script_users = {}, {}, defaultdict(list), defaultdict(list)
    for (kind,rid),(record,master) in winning.items():
        fields=record.fields
        if kind in (b'WEAP',b'ARMO',b'CLOT'):
            items[rid]={'id':rid,'name':string(get(fields,'FNAM')),'kind':{b'WEAP':'weapon',b'ARMO':'armor',b'CLOT':'clothing'}[kind],
                'master':master,'script':string(get(fields,'SCRI')).lower(),'sourceEnchantment':string(get(fields,'ENAM')).lower(),
                'baseData':base_data(kind.decode(),dict(fields))}
        if kind==b'ENCH':
            typ,cost,charge,bits=struct.unpack('<4i',get(fields,'ENDT'))
            effects=[]
            for tag,value in fields:
                if tag=='ENAM':
                    v=struct.unpack('<Hbb5i',value)
                    effects.append(dict(zip(('numericId','skill','attribute','range','area','duration','magnitudeMin','magnitudeMax'),v),id=NATIVE_IDS.get(v[0],f'native:{v[0]}')))
            enchants[rid]={'type':typ,'cost':cost,'charge':charge,'isAutocalc':bool(bits&1),'effects':effects,'master':master}
        if kind in (b'NPC_',b'CREA',b'CONT'):
            for tag,value in fields:
                if tag=='NPCO':parents[string(value[4:]).lower()].append({'id':rid,'kind':'inventory','count':struct.unpack_from('<i',value)[0]})
        elif kind in (b'LEVI',b'LEVC'):
            item=None
            for tag,value in fields:
                if tag in ('INAM','CNAM'):item=string(value).lower()
                elif tag=='INTV' and item is not None:
                    parents[item].append({'id':rid,'kind':kind.decode(),'minimumPlayerLevel':struct.unpack('<H',value)[0]});item=None
        script=string(get(fields,'SCRI')).lower()
        if script:script_users[script].append(rid)
    return items,enchants,placement,parents,scripts,dialogue,script_users,gmst,paths


def audit(root):
    data=lua_data(root);b=data['balance'];catalog={**data['catalog'],**data['activeForms'],**data['staffForms']}
    forms={key:value for key,value in catalog.items()if value.get('policy')=='learnable'}
    alias={alias:key for key,row in forms.items()for alias in row.get('aliases',[])}
    pure=b['pureBonuses']['effects']
    pure_by_id={row['id']:row for row in pure.values()if isinstance(row,dict)and row.get('id')}
    all_alias={effect:(key,row)for key,row in catalog.items()for effect in row.get('aliases',[])}
    items,enchants,placement,parents,scripts,dialogue,script_users,gmst,paths=native_world()
    # Display names and physical/template links use the built current RU addon;
    # runtime authored magnitudes below remain owned by their balance profile.
    for record in records(root/'Requiem_RU.omwaddon'):
        if record.kind in (b'WEAP',b'ARMO',b'CLOT') and record.rid in items:
            items[record.rid]['name']=string(get(record.fields,'FNAM')) or items[record.rid]['name']
            items[record.rid]['currentNativeEnchantment']=string(get(record.fields,'ENAM')).lower()
    cache={}
    def path_to_cell(rid):
        if rid in cache:return cache[rid]
        queue=deque([(rid,[])]);seen=set()
        while queue:
            node,path=queue.popleft()
            if node in seen:continue
            seen.add(node)
            cells=sorted({x['cell']for x in placement[node]})
            # Editor/developer cells remain observations, not normal world paths.
            normal=[x for x in cells if not re.search(r'(^|\W)(test|testing|editor|mark\s*interior|testcell)(\W|$)',x,re.I)]
            if normal:cache[rid]=path+[{'id':node,'kind':'CELL','cells':normal}];return cache[rid]
            for parent in parents[node]:queue.append((parent['id'],path+[parent]))
        cache[rid]=[];return []
    active_scripts={sid for sid,owners in script_users.items()if any(path_to_cell(x)for x in owners)}
    # An explicit INFO StartScript is a real quest bridge even if the script is
    # not directly attached to the reward item (for example Eltonbrand).
    for info in dialogue.values():
        active_scripts.update(re.findall(r'\bstartscript\s*,?\s*"?([a-z0-9_]+)',info['text'],re.I))
    active_scripts={x.lower()for x in active_scripts}
    for _ in range(len(scripts)+1):
        started={x.lower()for sid in active_scripts for x in
            re.findall(r'\bstartscript\s*,?\s*"?([a-z0-9_]+)',scripts.get(sid,{}).get('text',''),re.I)}
        if started<=active_scripts:break
        active_scripts.update(started)
    def award_refs(rid):
        pattern=re.compile(r'\bplayer\s*->\s*additem\s*,?\s*(?:"'+re.escape(rid)+r'"|'+re.escape(rid)+r'(?=\s|,|$))',re.I)
        awards=[]
        for (_,iid),info in dialogue.items():
            if pattern.search(info['text']):awards.append({'kind':'INFO','id':iid,'topic':info['topic'],'source':info['source']})
        for sid,script in scripts.items():
            if pattern.search(script['text']):
                owners=[x for x in script_users[sid]if path_to_cell(x)]
                if owners or sid in active_scripts:awards.append({'kind':'SCPT','id':sid,'source':script['source'],'placedOwners':owners,'startedByQuestOrPlacedScript':sid in active_scripts})
        return awards
    profiles={};family_of={}
    # Preserved source payload precedes reviewed replacements, mirroring runtime.
    groups=b['enchantingMvp']
    order=['remainingMeleeOnStrike','elementalMelee','standardMelee','constantMelee','reviewedUniqueMelee',
        'projectileEnchantments','sanguineArtifacts','glovePassives','shoePassives','beltPassives',
        'robePassives','amuletPassives','ringPassives','shieldPassives','bootPassives','greavesPassives',
        'gauntletPassives','helmetPassives','cuirassPassives']
    for family in order:
        for row in groups.get(family,{}).get('profiles',[]):profiles[row['recordId']]=row;family_of[row['recordId']]=family
    for row in groups['weaponOnStrike'].values():profiles[row['recordId']]=row;family_of[row['recordId']]='weaponOnStrike'
    for name in ('auriel','bonebiter'):
        row=groups['bowOnStrike'][name];profiles[row['recordId']]=row;family_of[row['recordId']]='bowOnStrike'
    sanguine=b['combat']['rangedHandling']['sanguineBow']
    profiles[sanguine['recordId']]={**sanguine,'trigger':'constant','effects':[{'key':'bowDrawSpeed','magnitude':sanguine['drawSpeedPercent']}]}
    family_of[sanguine['recordId']]='sanguineBow'
    # This older shared LOAD adapter predates the reviewed passive families.
    # Inspect its exact original ENCH link, never the inherited vanilla effect.
    tenpace=max(0,min(100,b['stealthPrototype']['muffle']['tenPaceBootsMagnitude']))
    for rid,item in items.items():
        if item['sourceEnchantment']=='tenpaceboots_en':
            profiles[rid]={'recordId':rid,'enchantmentId':'tenpaceboots_en','trigger':'constant',
                'charge':0,'cost':0,'effects':[{'key':'muffle','magnitude':tenpace,'duration':0}]}
            family_of[rid]='registerMuffleSpellAndTenPaceEnchant'
    active_profiles={p['recordId']:p for p in b['channelItems']['profiles']}
    staff_profiles={p['recordId']:p for p in data['staffProfiles']if p.get('recordId')and items.get(p['recordId'],{}).get('baseData',{}).get('type')==5}
    weapon_channels={p['recordId']:p for p in data['staffProfiles']if p.get('recordId')and items.get(p['recordId'],{}).get('baseData',{}).get('type')!=5}
    cleared={p['recordId']for family in ('unenchantedArmor','unenchantedApparel')for p in groups[family]['profiles']}
    sources=[];excluded=[];unresolved=[]
    for rid,item in sorted(items.items()):
        if not item['sourceEnchantment']and rid not in profiles and rid not in active_profiles and rid not in staff_profiles:continue
        if rid in cleared:excluded.append({'id':rid,'reason':'reviewed-enchantment-removed'});continue
        if rid.startswith('bound_'):excluded.append({'id':rid,'reason':'system-bound-template'});continue
        if rid.endswith('_x')and item['script'].startswith('museum')or rid=='boots of blinding speed_x':
            excluded.append({'id':rid,'reason':'museum-alias',
                'aliasOf':'boots of blinding speed[unique]'if rid=='boots of blinding speed_x'else rid[:-2]});continue
        path=path_to_cell(rid);awards=award_refs(rid)
        profile=profiles.get(rid,{})
        policy=data['overrides'].get(rid,{})
        if item['script']:learnable=False;reason='script-sensitive'
        elif data['equipment'].get(rid,{}).get('artifact'):learnable=False;reason='unique-or-quest-id'
        else:learnable=policy.get('disenchantable',not ('unique'in rid or 'artifact'in rid));reason=policy.get('reason','generic-safe')
        row={**item,'profileFamily':family_of.get(rid,'native-unchanged'),'sourceDisenchantable':learnable,'sourcePolicy':reason,
             'sourceTeaches':policy.get('teaches',[]),'acquisitionConfirmed':bool(path or awards),'acquisitionPath':path,
             'awardEvidence':awards,'observedDirectCells':sorted({x['cell']for x in placement[rid]}),
             'unplacedInventoryOrLists':parents[rid]if not path else [],'components':[]}
        raw=[]
        if rid in active_profiles:
            ap=active_profiles[rid];row.update(profileFamily='channelItems',charge=ap['maxCharge'],cost=ap['chargeCost'],trigger=ap['castType'],currentProfile=ap)
            key=ap.get('teaches')
            if not key:
                # Compare exact utility mechanics; marker names are not power.
                for candidate,form in b['channelItems']['creation']['forms'].items():
                    template=active_profiles[form['templateId']]
                    if ap.get('spellId')==template.get('spellId') and ap.get('knockMaxTier')==template.get('knockMaxTier'):
                        key=candidate;break
            if key in forms and ap.get('nativeEffectId')!='restorehealth':row['components'].append({'key':key,'value':ap.get('knockMaxTier',ap.get('health',1)),
                'unit':'lock-tier'if ap.get('knockMaxTier')else'fixed-utility','profile':ap})
            if ap.get('nativeEffectId')=='restorehealth':
                for key in ('item_restore_health','item_cure_common','item_cure_blight'):
                    row['components'].append({'key':key,'value':b['channelItems']['ashamanu']['health']if key=='item_restore_health'else 1,
                        'unit':'health'if key=='item_restore_health'else'fixed-utility','profile':ap})
        elif rid in staff_profiles:
            sp=staff_profiles[rid];row.update(profileFamily='castingStaff',charge=sp['maxCharge'],cost=sp['chargeCost'],trigger=sp['kind'],currentProfile=sp)
            staff_policy=data['staffPolicies'][rid]
            row['sourceDisenchantable']=not item['script']and staff_policy['allowed']
            row['sourcePolicy']='script-sensitive'if item['script']else staff_policy.get('reason','ok')
            row['sourceTeaches']=staff_policy.get('key',[])
            key='staff_'+sp['spellId']
            if key in forms:
                row['components'].append({'key':key,'value':sp.get('powerMultiplier',sp.get('damageMultiplier',sp.get('durationMultiplier',1))),
                    'unit':'template-multiplier','profile':sp})
        elif rid in weapon_channels and not profile and (weapon_channels[rid].get('passiveFireResistance')or weapon_channels[rid].get('maintainedBuff')):
            cp=weapon_channels[rid]
            row.update(profileFamily='weaponChannel',charge=cp['maxCharge'],cost=cp['chargeCost'],
                trigger='constant'if cp.get('passiveFireResistance')else'held-channel',currentProfile=cp)
            if cp.get('passiveFireResistance'):
                raw=[{'id':'resistfire','magnitude':cp['passiveFireResistance'],'duration':0}]
            elif cp.get('maintainedBuff',{}).get('movementSpeedPercent'):
                raw=[{'key':'movementSpeed','magnitude':cp['maintainedBuff']['movementSpeedPercent'],'duration':0}]
        elif profile:
            row.update(charge=profile.get('charge',0),cost=profile.get('cost',0),trigger=profile.get('trigger','constant'if item['kind']!='weapon'else'on_strike'))
            if family_of[rid]in('weaponOnStrike','bowOnStrike'):row['currentProfile']=profile
            if family_of[rid]=='elementalMelee':raw=[{'id':profile['element'],'magnitude':profile['damage'],'duration':groups['elementalMelee']['durationSeconds']}]
            elif family_of[rid]=='weaponOnStrike':
                if profile.get('nativeStrike'):
                    raw=[{'id':'soultrap','magnitude':1,'duration':profile['soulTrapDurationSeconds']},
                        {'id':'absorbmagicka','magnitude':profile['absorbMagicka'],'duration':profile['absorbDurationSeconds']},
                        {'id':'absorbfatigue','magnitude':profile['absorbFatigue'],'duration':profile['absorbDurationSeconds']}]
                elif profile.get('effect')in alias:raw=[{'id':profile['effect'],'magnitude':profile['damage'],'duration':1}]
                elif profile.get('daedraOnly')and profile.get('effect')=='damagehealth':
                    # Related unique Banish-family contact, not the ordinary
                    # banish marker. Its current implementation only damages;
                    # spell daedraControl.banishPower must not be copied here.
                    row['components'].append({'key':'banish_daedra','value':profile['damage'],
                        'valueMin':profile['damage'],'valueMax':profile['damage'],'unit':'damage-only-to-daedra',
                        'trigger':'bespoke-contact','mechanicalComparison':'related-unique; not identical ordinary marker',
                        'mechanics':{'damage':profile['damage'],'daedraOnly':True,'instantBanish':False,'levelCap':None,
                            'ignoreMagicResistance':profile.get('ignoreMagicResistance',False),
                            'ignoreSpellAbsorption':profile.get('ignoreSpellAbsorption',False)},
                        'sourceEffectId':profile['effectId']})
            else:raw=profile.get('effects',[])
            if profile.get('passive'):
                e=profile['passive'];raw=raw+[{'id':e['effectId'],'magnitude':e['magnitude'],'duration':0,'trigger':'constant'}]
        else:
            en=enchants.get(item['sourceEnchantment'])
            if not en:unresolved.append({'id':rid,'reason':'missing-original-enchantment'});continue
            row.update(charge=en['charge'],cost=en['cost'],trigger={0:'cast_once',1:'on_strike',2:'on_use',3:'constant'}[en['type']],nativeAutocalc=en['isAutocalc'])
            raw=en['effects']
        row['rawPayload']=raw
        if any(x.get('mechanicalComparison')for x in row['components']):row['route']='bespoke-contact'
        elif row['profileFamily']=='channelItems':row['route']='active-apparel'
        elif row['profileFamily']=='castingStaff':row['route']='casting-staff'
        elif item['kind']=='weapon'and item['baseData']['type']in(11,12,13):row['route']='consumed-projectile'
        elif item['kind']=='weapon':row['route']='weapon-'+row['trigger']
        else:row['route']='passive-apparel'
        for effect in raw:
            eid=effect.get('id')or pure.get(effect.get('key'),{}).get('id')
            key=alias.get(eid)
            if not key:continue
            lo=effect.get('magnitude',effect.get('magnitudeMin',0));hi=effect.get('magnitude',effect.get('magnitudeMax',lo));duration=effect.get('duration',0)
            if hi<=0:continue
            unit='magnitude';vlo,vhi=lo,hi
            if key=='soul_trap':unit='seconds';vlo=vhi=duration
            elif key in ('fire_damage','frost_damage','shock_damage','damage_magicka','damage_stamina','absorb_magicka','absorb_stamina'):
                unit='total-per-contact';vlo*=max(1,duration);vhi*=max(1,duration)
            elif key in ('turn_undead','banish_daedra'):unit='power-and-level-ceiling'
            component={'key':key,'valueMin':vlo,'valueMax':vhi,'value':vhi,'unit':unit,
                'magnitudeMin':lo,'magnitudeMax':hi,'duration':duration,'trigger':effect.get('trigger',row['trigger']),
                'sourceEffectId':eid,'authoredUnit':pure_by_id.get(eid,{}).get('unit'),
                'condition':profile.get('penetratingAttack')if key=='two_handed_armor_penetration'else None}
            if key in ('turn_undead','banish_daedra'):
                supernatural=b['perks']['conjuration']['mysticBanishment']
                component['mechanics']={'bonusMagicDamage':vhi*supernatural['bonusMagicDamagePerPower'],
                    'targetTag':'undead'if key=='turn_undead'else'daedra',
                    'fearLevelCeiling':vhi if key=='turn_undead'else None,
                    'fearDurationSeconds':supernatural['turnUndeadDurationSeconds']if key=='turn_undead'else None,
                    'summonedDaedraBanishLevelCeiling':vhi if key=='banish_daedra'else None}
            row['components'].append(component)
        if row['route']not in ('casting-staff','active-apparel'):
            recognized={component['key']for component in row['components']}
            unique={all_alias[eid][0]for e in raw
                for eid in [e.get('id')or pure.get(e.get('key'),{}).get('id')]
                if eid in all_alias and all_alias[eid][1].get('policy')=='unique'}
            nontransferable={all_alias[eid][0]for e in raw
                for eid in [e.get('id')or pure.get(e.get('key'),{}).get('id')]
                if eid in all_alias and all_alias[eid][1].get('policy')=='nontransferable'}
            teaches=row['sourceTeaches']
            if isinstance(teaches,str):teaches=[teaches]
            if not teaches and len(recognized)==1:teaches=list(recognized)
            if row['sourceDisenchantable']:
                if unique:row['sourceDisenchantable']=False;row['sourcePolicy']='unique-effect'
                elif len(recognized)>1 and not policy.get('teaches'):
                    row['sourceDisenchantable']=False;row['sourcePolicy']='ambiguous-multi-effect'
                elif nontransferable and not(policy.get('disenchantable')and policy.get('enchantmentId')and policy.get('teaches')):
                    row['sourceDisenchantable']=False;row['sourcePolicy']='nontransferable-effect'
            row['sourceTeaches']=[key for key in teaches if key in recognized]if row['sourceDisenchantable']else[]
        for component in row['components']:
            teaches=row['sourceTeaches'];teaches=[teaches]if isinstance(teaches,str)else teaches
            component['sourceTeachable']=row['sourceDisenchantable']and component['key']in teaches
        if not row['components']:
            excluded.append({'id':rid,'reason':'no-transferable-component','profileFamily':row['profileFamily']})
        sources.append(row)
    ranges={}
    for key,form in forms.items():
        all_hits=[{'id':row['id'],'name':row['name'],'kind':row['kind'],'sourceDisenchantable':row['sourceDisenchantable'],
            'sourcePolicy':row['sourcePolicy'],'acquisitionConfirmed':row['acquisitionConfirmed'],'route':row['route'],**component}
            for row in sources for component in row['components']if component['key']==key]
        hits=[x for x in all_hits if not x.get('mechanicalComparison')]
        cohorts={}
        for label,predicate in {'allTemplates':lambda x:True,'worldConfirmed':lambda x:x['acquisitionConfirmed'],
            'worldOrdinaryLearnableSources':lambda x:x['acquisitionConfirmed']and x['sourceTeachable'],
            'worldProtectedSources':lambda x:x['acquisitionConfirmed']and not x['sourceDisenchantable']}.items():
            rows=[x for x in hits if predicate(x)]
            lo=min((x.get('valueMin',x['value'])for x in rows),default=None);hi=max((x.get('valueMax',x['value'])for x in rows),default=None)
            cohorts[label]={'count':len(rows),'minimum':lo,'maximum':hi,
                'minItems':[x for x in rows if x.get('valueMin',x['value'])==lo],
                'maxItems':[x for x in rows if x.get('valueMax',x['value'])==hi]}
        by_route={}
        for route in sorted({x['route']for x in hits}):
            route_hits=[x for x in hits if x['route']==route]
            by_route[route]={}
            for label,predicate in {'allTemplates':lambda x:True,'worldConfirmed':lambda x:x['acquisitionConfirmed'],
                'worldOrdinaryLearnableSources':lambda x:x['acquisitionConfirmed']and x['sourceTeachable'],
                'worldProtectedSources':lambda x:x['acquisitionConfirmed']and not x['sourceDisenchantable']}.items():
                route_rows=[x for x in route_hits if predicate(x)]
                lo=min((x.get('valueMin',x['value'])for x in route_rows),default=None);hi=max((x.get('valueMax',x['value'])for x in route_rows),default=None)
                by_route[route][label]={'count':len(route_rows),'minimum':lo,'maximum':hi,
                    'minItems':[x for x in route_rows if x.get('valueMin',x['value'])==lo],
                    'maxItems':[x for x in route_rows if x.get('valueMax',x['value'])==hi]}
        ranges[key]={'definition':form,**cohorts,'byRoute':by_route,
            'comparisonUnits':sorted({x['unit']for x in hits}),
            'relatedUniqueComparisons':[x for x in all_hits if x.get('mechanicalComparison')]}
    return {'status':'READ-ONLY current authored/native-source audit; native gameplay UNTESTED',
        'method':{'scope':'Winning official Morrowind/Tribunal/Bloodmoon templates, current central runtime profiles and RU display overrides. OAAB/TD are excluded; original physical ammunition is included separately from craftable recipients.',
            'magnitude':'Learns archetype only, never copies found magnitude. Components are unbuffed authored payload; resistances, actor perks, caps and combinations can alter realized outcome.',
            'relatedUnique':'Banish lists related unique Scourge separately as damage-only-to-daedra, outside identical-form ranges. Scourge has no instant banishment/level ceiling in its current contact handler; the spell-level20 setting belongs to a separate spell. Do not compare these as identical capabilities.',
            'acquisition':'Confirmed means an observed path to a non-editor CELL, or explicit player AddItem in INFO / SCPT attached to a placed object or started by an INFO/placed script. Includes nested LEVI/LEVC and actor/container inventories. It does not prove frequency, purchase access, encounter difficulty or quest conditions. Unplaced templates remain separate.',
            'cellLimitation':'Observed distinct source CELLs merge master overrides; not winning placed-copy counts. Disabled references are not simulated.',
            'sourceLearning':'Curated source policy/script/artifact gates are reported independently of effect learnability. Exact teaches and unique/nontransferable/ambiguous mixed payload rules restrict per-component sourceTeachable. Found magnitudes are never copied into knowledge.',
            'activeUtilities':'Fixed utility profiles are exported; values are semantic rank/presence, not the zero selector marker. Ashamanu decomposes heal and cures.',
            'staffs':'Fixed ordinary spell-template multiplier, profile, charge and cost. Caster-dependent spell outcome is not fabricated as a flat magnitude.',
            'autocalc':'Original native autocalc cost is stored source cost, not a resolved current GMST/perk quote; inspect nativeAutocalc. Magnitudes remain exact.'},
        'counts':{'learnableForms':len(forms),'sources':len(sources),'withComparableComponents':sum(bool(x['components'])for x in sources),
            'withIdenticalFormComponents':sum(any(not c.get('mechanicalComparison')for c in x['components'])for x in sources),
            'withRelatedUniqueComponents':sum(any(c.get('mechanicalComparison')for c in x['components'])for x in sources),
            'worldConfirmedComparable':sum(bool(x['components'])and x['acquisitionConfirmed']for x in sources),'unresolved':len(unresolved),
            'excludedReasons':dict(Counter(x['reason']for x in excluded))},
        'sourceHashes':{path.name:hashlib.sha256(path.read_bytes()).hexdigest()for path in paths},
        'fixedDefaults':{'ashamanu':b['channelItems']['ashamanu'],'boundArmor':b['channelItems']['boundArmor'],
            'staffSoultrap':b['staffTest']['soultrap'],
            'spellNameKeys':{row['id']:row['nameKey']for row in data['spells']if row.get('nameKey')}},
        'forms':ranges,'sources':sources,'excluded':excluded,'unresolved':unresolved}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root',type=Path,default=ROOT)
    parser.add_argument('--out',type=Path,default=Path('/tmp/requiem-enchant-comparison/found.json'))
    args=parser.parse_args();result=audit(args.root)
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps(result['counts'],ensure_ascii=False));print(args.out)


if __name__=='__main__':main()
