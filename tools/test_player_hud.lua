-- Optional player controller: stock public interfaces, simulated clock and cell changes.
package.path='optional/requiem_hud/?.lua;'..package.path
local calls,settings,now,menu,visible,paused={}, {},1,nil,true,false
local self={cell={id='exterior',isExterior=true}}
local stat={base=60,modifier=15,current=47}
local function dynamic() return stat end
local allowed={Stats=true,Map=true,Magic=true,Inventory=true}
local ammo={count=24,isValid=function()return true end,type={record=function()return {name='Железная стрела'} end}}
local thrown,enchanted,right,held
local selected={name='Лечение'}
local function spell(id,temporary,seconds,left,effect)
    return {activeSpellId=id,temporary=temporary,effects={{
        id=effect or 'shield',duration=seconds,durationLeft=left,index=0}}}
end
local spells={spell('a',true,10,3),spell('b',false,10,6),spell('c',true,10,0),
    spell('d',true,nil,nil),spell('e',true,10,9,'requiem_food_marker')}
package.loaded['openmw.core']={getRealTime=function()return now end,isWorldPaused=function()return paused end,
    magic={spells={records={requiem_alt_levitation={id='requiem_alt_levitation',effects={{id='requiem_alt_levitation_selector'}}}}},
        EFFECT_TYPE={SummonBear='summonbear'},effects={records={shield={id='shield',icon='shield.dds'}}}},
    sendGlobalEvent=function(n,data) calls.north=data.cell end}
package.loaded['openmw.camera']={getYaw=function()return 1 end,getExtraYaw=function()return .25 end}
package.loaded['openmw.storage']={playerSection=function(key)assert(key=='Settings_RequiemHUD')
    return {get=function(_,k)return settings[k] end} end}
package.loaded['openmw.self']=self
package.loaded['openmw.types']={Actor={stats={dynamic={health=dynamic,magicka=dynamic,fatigue=dynamic}},
    EQUIPMENT_SLOT={Ammunition=18,CarriedRight=16},getEquipment=function(actor,slot)
        assert(actor==self);if slot==16 then return right end;assert(slot==18);return ammo end,
    getSelectedEnchantedItem=function()return enchanted end,
    getSelectedSpell=function()return selected end,activeSpells=function()return spells end}}
package.loaded['openmw.interfaces']={RequiemDetectChannel={getActiveSelfSpell=function()return held end},RequiemOffhandThrowTest={getSelected=function()return thrown end},UI={getMode=function()return menu end,
    isHudVisible=function()return visible end,getWindowsForMode=function()return allowed end}}
package.loaded['scripts.Requiem.native_knockout']={virtualCurrent=function()return 50 end}
package.loaded['scripts.RequiemHUD.hud_view']={clear=function()calls={}end,viewport=function()return {}end,
    meter=function(_,id,show,value,max,label)calls[id]={show,value,max,label} end,
    effects=function(_,rows)calls.rows=rows end,compass=function(_,ok,yaw)calls.compass=ok and yaw end}
package.loaded['scripts.RequiemHUD.enemy_health']={frame=function()end,reset=function()end,changed=function()end}
package.loaded['openmw.ui']={}
local hud=dofile('optional/requiem_hud/scripts/RequiemHUD/player_hud.lua')
assert(hud.interfaceName=='RequiemHUD')
local center=hud.interface.getCenterStyle()
assert(center.eye.width==54 and center.eye.dot=='textures/target.dds'
    and center.eye.dotSize==27 and center.ward.segmentCount==32)
local crosshair=assert(io.open('optional/requiem_hud/textures/target.dds','rb'))
local crosshairHeader=crosshair:read(128);crosshair:close()
assert(crosshairHeader:sub(1,4)=='DDS ' and crosshairHeader:byte(13)==32
    and crosshairHeader:byte(17)==32,'The native reticle texture must be power-of-two and centered')
for _,file in ipairs({center.eye.closed,center.eye.searching,center.eye.open,center.ward.track}) do
    local asset=assert(io.open('optional/requiem_hud/'..file,'rb'),file)
    assert(asset:read(8)=='\137PNG\13\10\26\10',file);asset:close()
end
for i=1,center.ward.segmentCount do
    local file=center.ward.segmentPrefix..string.format('%02d',i)..'.png'
    local asset=assert(io.open('optional/requiem_hud/'..file,'rb'),file)
    assert(asset:read(8)=='\137PNG\13\10\26\10',file);asset:close()
end
local function frame()now=now+.2;hud.engineHandlers.onFrame()end
frame()
assert(calls.health[2]==47 and calls.health[3]==75 and calls.fatigue[2]==50 and calls.magicka[1])
assert(#calls.rows==1 and calls.rows[1][1].fraction==.3 and calls.compass==1.25 and not calls.north)
assert(calls.fatigue[4]=='Железная стрела x 24' and calls.magicka[4]=='Лечение' and not calls.health[4])
ammo.count=1;selected={name='Щит'};frame();assert(calls.fatigue[4]=='Железная стрела x 1' and calls.magicka[4]=='Щит')
allowed.Inventory,allowed.Magic=false,false;frame();assert(not calls.fatigue[4] and not calls.magicka[4])
allowed.Inventory,allowed.Magic=true,true
ammo,selected=nil,nil;frame();assert(not calls.fatigue[4] and not calls.magicka[4])
local weapon={TYPE={MarksmanThrown=11},record=function(o)return o.record end,objectIsInstance=function()return true end}
package.loaded['openmw.types'].Weapon=weapon
right={count=5,isValid=function()return true end,type=weapon,record={name='Дротик',type=11}}
enchanted={count=1,isValid=right.isValid,type=weapon,record={name='Кольцо'}}
frame();assert(calls.fatigue[4]=='Дротик x 5' and calls.magicka[4]=='Кольцо')
thrown={count=7,isValid=right.isValid,type=weapon,record={name='Сюрикен',type=11}}
frame();assert(calls.fatigue[4]=='Сюрикен x 7')
local interfaces=package.loaded['openmw.interfaces']
local inBed,inChair=false,false
interfaces.RequiemBed={isUsingBed=function()return inBed end}
interfaces.RequiemChair={isUsingChair=function()return inChair end}
for _,kind in ipairs({'bed','chair'})do
    inBed,inChair=kind=='bed',kind=='chair'
    now=now+.001;hud.engineHandlers.onFrame()
    for _,id in ipairs({'health','magicka','fatigue'})do
        assert(not calls[id][1] and not calls[id][4],'Furniture hides resources and their selection captions immediately: '..kind)
    end
    assert(calls.compass and calls.rows,'Furniture does not hide the compass or active effects')
    inBed,inChair=false,false
    now=now+.001;hud.engineHandlers.onFrame()
    assert(calls.health[1] and calls.magicka[1] and calls.fatigue[1]
        and calls.fatigue[4]=='Сюрикен x 7','Leaving furniture restores meters and current selection without waiting for the next sample')
end
interfaces.RequiemBed,interfaces.RequiemChair=nil,nil
right.record.type=1;thrown=nil;enchanted=nil;frame();assert(not calls.fatigue[4] and not calls.magicka[4])
held='requiem_alt_levitation';frame()
assert(#calls.rows==2 and calls.rows[2][1].key=='held:'..held and calls.rows[2][1].fraction==nil)
assert(calls.rows[1].kind=='shield' and calls.rows[2].untimed)
assert(calls.rows[2][1].icon==require('scripts.Requiem.magic_icons').activeEffect({id='levitate'}))
held=nil
spells[1].effects[1].durationLeft=1;frame();assert(calls.rows[1][1].fraction==.1)
spells[1].effects[1].durationLeft=0;frame();assert(#calls.rows==0)
interfaces.RequiemElementalControl={getActiveStatuses=function()
    return {{kind='jolt',key='jolt:b',nameKey='LightningJoltName',iconId='requiem_lightning_jolt_selector',remaining=3,duration=30},
        {kind='jolt',key='jolt:a',nameKey='LightningJoltName',iconId='requiem_lightning_jolt_selector',remaining=15,duration=30}}
end}
frame()
assert(#calls.rows==1 and #calls.rows[1]==2 and calls.rows[1][1].fraction==.5 and calls.rows[1][2].fraction==.1)
assert(calls.rows[1].harmful and calls.rows[1][1].harmful)
interfaces.RequiemElementalControl=nil
self.cell={id='hall',isExterior=false};frame();assert(calls.north=='hall')
hud.eventHandlers.RequiemHUDCompassBearing{cell='old',north=.9};frame();assert(calls.compass==1.25)
hud.eventHandlers.RequiemHUDCompassBearing{cell='hall',north=.5};frame();assert(calls.compass==.75)
settings.showHud=false;frame();assert(not next(calls) and not hud.interface.getCenterStyle())
settings.showHud=true;frame();assert(calls.health and hud.interface.getCenterStyle()==center)
menu='Inventory';frame();assert(not next(calls))
menu=nil;visible=false;frame();assert(not next(calls))
visible=true;paused=true;frame();assert(not next(calls))
paused=false;allowed={};frame();assert(not calls.compass and not calls.health[1] and #calls.rows==0)
hud.engineHandlers.onLoad();assert(not next(calls));frame();assert(calls.north=='hall')
print('PASS standalone HUD: resource values, virtual Fatigue, timed and held icons with independent lifetimes, camera and interior north, permissions, visibility, preference and load')

-- Inspect the actual grouped collector and the widget tree it produces.
local core=package.loaded['openmw.core']
local function timed(key,id,left,attribute,harmful)
    core.magic.effects.records[id]={id=id,icon='unknown.dds',harmful=harmful==true}
    local source=spell(key,true,100,left,id)
    source.effects[1].affectedAttribute=attribute
    return source
end
spells={
    timed('potion','requiem_fortify_max_health',90),
    timed('muscles','requiem_alt_transmute_muscles_maxhealth',30),
    timed('native','fortifyhealth',70),
    timed('regen','requiem_fortify_health_regeneration',60),
    timed('scamp','requiem_fx_conj_scamp',50),
    timed('skeleton','requiem_fx_conj_skeletal_minion',80),
    timed('bear','summonbear',40),
    timed('sword','requiem_fx_conj_bound_longsword',40),
    timed('slot','requiem_undead_summon_slots',20),
    timed('str','fortifyattribute',45,'strength'),
    timed('agi','fortifyattribute',45,'agility'),
    timed('flight','levitate',50),
    timed('mod1','unknown_1',45),
    timed('mod2','unknown_2',45),
}
held='requiem_alt_levitation'
local collect=require('scripts.RequiemHUD.effect_rows')
local rows=collect()
local groups,heldGroups={},{}
for i,row in ipairs(rows) do
    if row.untimed then heldGroups[row.kind]=row else groups[row.kind]=row end
    if i>1 then
        local previous=rows[i-1]
        if previous.untimed~=row.untimed then assert(not previous.untimed)
        else assert(previous.remaining>row.remaining or previous.remaining==row.remaining and previous.kind<row.kind) end
    end
end
local hp,summons,flight=groups.requiem_fortify_max_health,groups.creatureSummons,groups.levitate
local heldFlight=heldGroups.levitate
assert(#rows==11 and #hp==3 and #summons==3 and #flight==1 and #heldFlight==1)
assert(hp[1].fraction==.9 and hp[2].fraction==.7 and hp[3].fraction==.3 and hp.remaining==30)
assert(summons[1].icon~=summons[2].icon and summons[2].icon~=summons[3].icon)
assert(groups['fortifyattribute:strength'] and groups['fortifyattribute:agility'])
assert(groups.unknown_1[1].icon==groups.unknown_2[1].icon)
assert(flight[1].fraction==.5 and flight.remaining==50 and not flight.untimed)
assert(heldFlight[1].fraction==nil and heldFlight.untimed and rows[#rows]==heldFlight)
spells[1].effects[1].durationLeft=0
for _,row in ipairs(collect()) do
    if row.kind==hp.kind then assert(#row==2 and row[1].key==hp[2].key and row[2].key==hp[3].key) end
end

-- A source can contain both outcomes. Native hostile flags and inert Requiem
-- penalties must sort below every bonus, including a lexically later unknown.
local mixed=timed('mixed','requiem_fortify_max_health',80)
mixed.effects[2]={id='poison',index=1,duration=100,durationLeft=30}
local paralysis=timed('poison-paralysis','requiem_poison_paralysis',60,nil,false)
spells={mixed,paralysis,
    timed('native-poison','poison',40,nil,true),
    timed('native-paralysis','paralyze',20,nil,true),
    timed('native-silence','silence',50,nil,true),
    timed('native-drain','drainattribute',50,'strength',true),
    timed('slow','requiem_slow_movement',50,nil,true),
    timed('attack-slow','requiem_slow_attacks',50,nil,true),
    timed('prepare','requiem_spell_prepare_penalty',50,nil,false),
    timed('health-penalty','requiem_health_regen_penalty',50,nil,false),
    timed('fatigue-penalty','requiem_fatigue_regen_penalty',50,nil,false),
    timed('speed-penalty','requiem_movement_speed_penalty',50,nil,false),
    timed('maximum-penalty','requiem_reduce_max_magicka',50,nil,false),
    timed('blind-carrier','requiem_illusion_blind_lifetime',50,nil,false),
    timed('sound-carrier','requiem_illusion_sound_lifetime',50,nil,false),
    timed('blind-offset','requiem_illusion_blind_penalty',50,nil,false),
    timed('absorbing-block','requiem_guard_health_absorb',50,nil,true),
    timed('new-bonus','zzz_foreign_bonus',50,nil,false),
    timed('new-curse','aaa_foreign_curse',50,nil,true),
}
core.magic.effects.records.blind={id='blind',harmful=true}
interfaces.RequiemElementalControl={getActiveStatuses=function()
    local list={}
    for _,kind in ipairs({'burning','jolt','freeze','shock'}) do
        list[#list+1]={kind=kind,key=kind,nameKey='status',iconId='firedamage',remaining=10,duration=20}
    end
    return list
end}
interfaces.RequiemIllusionControl={getActiveStatuses=function()
    local list={}
    for _,kind in ipairs({'blind','sound','silence','sleep','nightmare','courage'}) do
        list[#list+1]={kind=kind,key='control:'..kind,nameKey='status',iconId='silence',remaining=10,duration=20}
    end
    return list
end}
interfaces.RequiemTargetLight={getActiveStatuses=function()
    return {{kind='light',key='target-light',nameKey='status',iconId='light',remaining=10,duration=20}}
end}
local adverseSeen=false
local polarityGroups={}
for index,row in ipairs(collect()) do
    assert(not adverseSeen or row.harmful,'Bonus below a penalty: '..row.kind)
    if row.harmful then adverseSeen=true end
    for _,item in ipairs(row) do assert(item.harmful==row.harmful) end
    polarityGroups[row.kind]=row
end
for _,kind in ipairs({'poison','requiem_poison_paralysis','paralyze','silence','drainattribute:strength',
    'requiem_slow_movement','requiem_slow_attacks','requiem_spell_prepare_penalty',
    'requiem_health_regen_penalty','requiem_fatigue_regen_penalty','requiem_movement_speed_penalty',
    'requiem_reduce_max_magicka','requiem_illusion_blind_lifetime','requiem_illusion_sound_lifetime',
    'blind','burning','jolt','freeze','shock','sound','sleep','nightmare','aaa_foreign_curse'}) do
    assert(polarityGroups[kind] and polarityGroups[kind].harmful,kind)
end
for _,kind in ipairs({'requiem_fortify_max_health','requiem_guard_health_absorb',
    'zzz_foreign_bonus','courage','light','levitate'}) do
    assert(polarityGroups[kind] and not polarityGroups[kind].harmful,kind)
end
assert(#polarityGroups.poison==2 and polarityGroups.poison[2].key=='mixed:1')
assert(polarityGroups.requiem_fortify_max_health[1].key=='mixed:0')
interfaces.RequiemElementalControl=nil
interfaces.RequiemIllusionControl=nil
interfaces.RequiemTargetLight=nil

-- Sort by seconds, not by bar fraction or source/type IDs. A grouped row
-- follows the earliest deadline; untimed channels follow all timed bonuses.
local longBonus=timed('z-long','restorehealth',80)
longBonus.effects[1].duration=1000
local midBonus=timed('a-mid','restoremagicka',40)
midBonus.effects[1].duration=50
local equalBonus=timed('z-equal','restorefatigue',40)
local shortBonus=timed('short','requiem_fortify_max_health',10)
local stackedBonus=timed('stacked','fortifyhealth',90)
local longPenalty=timed('z-curse','poison',70,nil,true)
longPenalty.effects[1].duration=1000
local shortPenalty=timed('a-curse','paralyze',5,nil,true)
shortPenalty.effects[1].duration=10
spells={shortPenalty,shortBonus,equalBonus,longPenalty,stackedBonus,midBonus,longBonus}
interfaces.RequiemElementalControl={getActiveStatuses=function()
    return {
        {kind='burning',key='burning',nameKey='burn',iconId='firedamage',remaining=9,duration=10},
        {kind='jolt',key='jolt',nameKey='shock',iconId='requiem_lightning_jolt_selector',remaining=20,duration=1000},
    }
end}
local byExpiry=collect()
local expected={'restorehealth','restorefatigue','restoremagicka',
    'requiem_fortify_max_health','levitate','poison','jolt','burning','paralyze'}
assert(#byExpiry==#expected)
for index,kind in ipairs(expected) do assert(byExpiry[index].kind==kind,kind) end
assert(byExpiry[5].remaining==math.huge and byExpiry[5][1].fraction==nil and byExpiry[5].untimed)
assert(byExpiry[1][1].fraction<byExpiry[3][1].fraction)
assert(byExpiry[4].remaining==10 and byExpiry[4][1].remaining==90 and byExpiry[4][2].remaining==10)
assert(byExpiry[6][1].fraction<byExpiry[9][1].fraction)
shortBonus.effects[1].durationLeft=0
byExpiry=collect()
assert(byExpiry[1].kind=='requiem_fortify_max_health' and byExpiry[1].remaining==90 and #byExpiry[1]==1)
shortBonus.effects[1].durationLeft=100
midBonus.effects[1].durationLeft=120
byExpiry=collect()
assert(byExpiry[1].kind=='restoremagicka' and byExpiry[2].kind=='requiem_fortify_max_health')
assert(byExpiry[2][1].key=='short:0' and byExpiry[2][2].key=='stacked:0')
-- Equal deadlines have deterministic kind/source ties across collection order.
shortBonus.effects[1].durationLeft=90
byExpiry=collect()
assert(byExpiry[2][1].key=='short:0' and byExpiry[2][2].key=='stacked:0')
spells={longBonus,midBonus,stackedBonus,longPenalty,equalBonus,shortBonus,shortPenalty}
byExpiry=collect()
assert(byExpiry[2][1].key=='short:0' and byExpiry[2][2].key=='stacked:0')
interfaces.RequiemElementalControl=nil

-- Both maintained owners occupy the beneficial tail before every penalty.
-- Releasing either owner removes only that held row.
local wardHeld='requiem_arcane_ward_1'
core.magic.spells.records[wardHeld]={id=wardHeld,effects={{id=wardHeld..'_selector'}}}
interfaces.RequiemReflectChannel={getActiveSelfSpell=function()return wardHeld end}
local function heldTail(expectedCount)
    local count,heldSeen,harmfulSeen=0,false,false
    for _,row in ipairs(collect()) do
        if row.harmful then harmfulSeen=true
        elseif row.untimed then
            assert(not harmfulSeen and #row==1 and row[1].fraction==nil)
            heldSeen=true;count=count+1
        else assert(not heldSeen and not harmfulSeen) end
    end
    assert(count==expectedCount)
end
heldTail(2)
wardHeld=nil;heldTail(1)
held=nil;heldTail(0)
interfaces.RequiemReflectChannel=nil

local ui=package.loaded['openmw.ui']
ui.TYPE={Widget=1,Image=2,Text=3};ui.ALIGNMENT={Center=1}
ui.content=function(children)return children end
ui.texture=function(args)return args.path end
local node,updates=nil,0
ui.create=function(layout)
    node={layout=layout,update=function()updates=updates+1 end,destroy=function()node=nil end}
    return node
end
local function vec(x,y)return {x=x,y=y} end
package.loaded['openmw.util']={vector2=vec,color={hex=function(s)return s end}}
core.l10n=function()return function(key)return key end end
package.loaded['openmw.interfaces'].MWUI={templates={textNormal={}}}
local view=dofile('optional/requiem_hud/scripts/RequiemHUD/hud_view.lua')
local screen=vec(1280,720)
for id,pigment in pairs({health='902f28',fatigue='587145',magicka='3d6190'})do
    view.meter(screen,id,true,25,100)
    local rows=node.layout.content
    local w,h=node.layout.props.size.x,node.layout.props.size.y
    assert(w==224,'Resource meters retain their original width at1280 logical pixels')
    assert(#rows==6 and rows[1].props.color=='181512' and rows[1].props.alpha==.94)
    assert(rows[2].props.color=='847457' and rows[2].props.position.x==2
        and rows[2].props.position.y==2 and rows[2].props.size.x==w-4 and rows[2].props.size.y==h-4)
    assert(rows[3].props.color=='181512' and rows[3].props.alpha==.96)
    assert(rows[4].props.color==pigment and rows[4].props.position.x==5
        and rows[4].props.position.y==5 and rows[4].props.size.y==h-10
        and rows[4].props.size.x==math.floor((w-10)*.25+.5))
    assert(rows[5].props.size.y==2 and rows[5].props.alpha==.88)
    assert(rows[6].props.text=='25 / 100','Resource meters keep their existing figures')
    view.meter(screen,id,true,25,100);assert(updates==0,'The resource meter cache must stay unchanged')
    view.meter(screen,id,true,20,100)
    assert(updates==1 and node.layout.content==rows and rows[6].props.text=='20 / 100')
    assert(rows[4].props.size.x==math.floor((w-10)*.2+.5) and rows[4].props.size.x==rows[5].props.size.x)
    view.meter(screen,id,true,0,100)
    assert(#node.layout.content==4 and node.layout.content[4].props.text=='0 / 100')
    view.meter(screen,id,true,20,100)
    assert(#node.layout.content==6 and node.layout.content[6].props.text=='20 / 100')
    view.meter(vec(1600,900),id,true,20,100)
    assert(node.layout.props.size.x~=w and node.layout.content[4].props.size.x==math.floor((node.layout.props.size.x-10)*.2+.5))
    view.meter(screen,id,false,25,100)
    updates=0
end
view.effects(screen,{hp,summons,flight,heldFlight})
local parts=node.layout.content
assert(#parts==22) -- Seven timed icons with two bar parts each, one held icon.
assert(parts[1].props.position.y==parts[4].props.position.y)
assert(parts[4].props.position.x<parts[1].props.position.x)
assert(parts[3].props.size.x>parts[6].props.size.x and parts[6].props.size.x>parts[9].props.size.x)
assert(parts[10].props.position.y>parts[1].props.position.y and parts[10].props.position.y==parts[16].props.position.y)
assert(parts[22].props.position.y>parts[19].props.position.y)
view.effects(screen,{hp,summons,flight,heldFlight});assert(updates==0)
-- Changing polarity alone must invalidate icon and timer tint. The boundary
-- still has exactly the ordinary row pitch.
local probe={
    {{key='bonus',icon=hp[1].icon,fraction=.5,harmful=false}},
    {{key='penalty',icon=hp[1].icon,fraction=.5,harmful=true}},
    {{key='penalty2',icon=hp[1].icon,fraction=.5,harmful=true}},
}
view.effects(screen,probe)
parts=node.layout.content
assert(#parts==9 and parts[3].props.color=='dbbd84' and parts[6].props.color=='bf5542')
assert(parts[1].props.color==nil and parts[4].props.color=='bf5542' and parts[7].props.color=='bf5542')
assert(parts[4].props.position.y-parts[1].props.position.y==parts[7].props.position.y-parts[4].props.position.y)
local previousUpdates=updates
probe[2][1].harmful=false
view.effects(screen,probe)
assert(updates==previousUpdates+1 and node.layout.content[6].props.color=='dbbd84')
assert(node.layout.content[4].props.color==nil)
view.effects(screen,probe);assert(updates==previousUpdates+1)
view.effects(screen,{hp,summons,flight,heldFlight})
updates=0
-- Same longest row, item order and fills. Only the row boundaries change.
view.effects(screen,{{hp[1],hp[2]},{hp[3],summons[1],summons[2]},{summons[3],flight[1],heldFlight[1]}})
assert(updates==1 and node.layout.content[7].props.position.y==node.layout.content[10].props.position.y)

-- Crowd both axes, verify every hidden source is included and children fit.
local crowd,total={},0
for i=1,24 do
    local group={}
    for j=1,i do group[j]={key=i..'/'..j,icon='fake',fraction=.25} end
    total=total+#group;crowd[i]=group
end
view.effects(vec(640,360),crowd)
local box=node.layout.props
local items=node.layout.content
local shown=(#items-1)/3
assert(shown>0 and shown<total and items[#items].props.text=='+'..(total-shown))
assert(box.position.x>320 and box.position.x+box.size.x<=640 and box.position.y+box.size.y<=360)
for _,child in ipairs(items) do
    local p=child.props
    assert(p.position.x>=0 and p.position.x+p.size.x<=box.size.x)
    assert(p.position.y>=0 and p.position.y+p.size.y<=box.size.y)
end
view.effects(screen,{});assert(not node)
print('PASS effect rows: aliases, stat targets, creature summons, individual timers, held channels at the beneficial tail and independent timed sources, right alignment, beneficial-first outcomes, inert/scripted penalties, remaining-seconds order and refresh/ties, red adverse icons/timers without a group gap, cache and overflow')
