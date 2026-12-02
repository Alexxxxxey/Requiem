-- Both actual animation consumers receive the SAME native-shaped options.
-- Native key times/playback are modeled; this does not establish live poses.
local report=print
local model=dofile('tools/test_melee_handling_tempo.lua')
local balance=require('scripts.Requiem.balance_config')
local function near(a,b,label)
    assert(type(a)=='number'and math.abs(a-b)<1e-8,
        (label or '')..': '..tostring(a)..' ~= '..tostring(b))
end
local function loadModule(path,modules)
    local chunk=assert(loadfile(path))
    setfenv(chunk,setmetatable({require=function(name)return assert(modules[name],name)end},{__index=_G}))
    return chunk()
end
local classes={
    {kind='bow',type=9,group='bowandarrow',class='light',multiplier=1.10},
    {kind='bow',type=9,group='bowandarrow',class='heavy',multiplier=.80},
    {kind='crossbow',type=10,group='crossbow',class='light',multiplier=1},
    {kind='crossbow',type=10,group='crossbow',class='heavy',multiplier=.75},
}
local phases={
    {'shoot start','shoot max attack'},
    {'shoot max attack','shoot release'}, -- Native ranged release is not "shoot hit".
    {'shoot follow start','shoot follow stop'},
}
-- Independent expected multipliers: general haste20% * slow.75 = .90;
-- Quick Shot/rapid reload1.50 and bow-only draw25% compose multiplicatively.
local scenarios={
    {name='baseline',haste=0,slow=1,draw=0,bow={1,1,1},crossbow={1,1,1}},
    {name='perks',haste=0,slow=1,draw=0,quick=true,reload=true,
        bow={1.5,1,1},crossbow={1,1,1.5}},
    {name='pure',haste=20,slow=.75,draw=25,
        bow={1.125,.9,.9},crossbow={.9,.9,.9}},
    {name='all',haste=20,slow=.75,draw=25,quick=true,reload=true,
        bow={1.6875,.9,.9},crossbow={.9,.9,1.35}},
}
local function fixture(row,scenario)
    local item={weapon=true,recordId='ranged:'..row.kind..':'..row.class,
        record={type=row.type,speed=1},stats={rangedClass=row.class}}
    item.record.id=item.recordId
    local f=model.controller(item)
    local modules=f.modules
    modules['openmw.types'].Player={}
    modules['openmw.types'].Weapon.TYPE.MarksmanThrown=11
    f.actor.type=modules['openmw.types'].Player
    modules['scripts.Requiem.pure_bonuses'].get=function(actor)
        assert(actor==f.actor)
        return{attackSpeedPercent=scenario.haste,attackSlowMultiplier=scenario.slow,
            bowDrawSpeedPercent=scenario.draw}
    end
    local I=modules['openmw.interfaces']
    I.RequiemPerks.weaponAttackSpeedMultiplier=function()
        error('melee perk speed leaked into a ranged phase')
    end
    I.RequiemMarksmanActor={getStatus=function()
        return{quickShot=scenario.quick==true,rapidReload=scenario.reload==true}
    end}
    modules['scripts.Requiem.marksman_weapon_class']=loadModule('scripts/Requiem/marksman_weapon_class.lua',modules)
    loadModule('scripts/Requiem/ranged_handling.lua',modules)
    assert(#f.hooks==2,'the two real existing animation consumers were not registered')
    return f
end
for _,row in ipairs(classes)do
    near(balance.combat.rangedHandling.animationSpeedMultiplier[row.kind][row.class],row.multiplier)
    for _,scenario in ipairs(scenarios)do
        for _,order in ipairs({{1,2},{2,1}})do
            local f=fixture(row,scenario)
            -- Holding any ranged draw beyond melee Power thresholds must keep
            -- native use input; no melee auto-release or released contact state.
            f:press(2);f:frame()
            assert(f.actor.controls.use==f.actor.ATTACK_TYPE.Any or f.actor.controls.use==1)
            assert(f.api.getCurrentMeleeMode()==nil and f.api.getMeleeStrikeState()==nil)
            assert(not f.api.isPowerMovementLocked())
            for phase,keys in ipairs(phases)do
                for _,nativeSpeed in ipairs({1,.7})do
                    local priority={17,18}
                    local options={speed=nativeSpeed,startKey=keys[1],stopKey=keys[2],
                        startPoint=phase==2 and .35 or 0,priority=priority,loops=0}
                    -- Same mutable table, once per owner, as AnimationController.
                    for _,index in ipairs(order)do f.hooks[index](row.group,options)end
                    local expected=nativeSpeed*row.multiplier*scenario[row.kind][phase]
                    near(options.speed,expected,row.kind..'/'..row.class..'/'..scenario.name..'/'..keys[1])
                    assert(options.startKey==keys[1]and options.stopKey==keys[2])
                    near(options.startPoint,phase==2 and .35 or 0)
                    assert(options.priority==priority and options.loops==0 and options.skip==nil)
                    assert(f.api.getMeleeStrikeState()==nil,'ranged phase captured a melee release')
                end
            end
            -- Preserve the public lower-case option aliases on the actual route.
            local legacy={speed=1,startkey='SHOOT START',stopkey='SHOOT MAX ATTACK',startpoint=.2}
            for _,index in ipairs(order)do f.hooks[index](row.group,legacy)end
            near(legacy.speed,row.multiplier*scenario[row.kind][1]);near(legacy.startpoint,.2)
            for _,section in ipairs({'equip','unequip'}) do
                local options={speed=.8,startKey=section..' start',stopKey=section..' stop'}
                for _,index in ipairs(order) do f.hooks[index](row.group,options) end
                local expected=row.kind=='bow' and section=='equip' and 14/27 or 1
                near(options.speed,.8*expected,section..' tempo')
            end
            for _,kind in ipairs({'idle','staff'})do
                local options={speed=.7,startKey=kind=='idle'and'start'or'shoot start',
                    stopKey=kind=='idle'and'stop'or'shoot max attack',requiemStaffCast=kind=='staff'}
                for _,index in ipairs(order)do f.hooks[index](kind=='idle'and'idle'or row.group,options)end
                near(options.speed,.7,'non-shoot/cosmetic isolation')
            end
        end
    end
end
report('PASS: real AttackTempo + ranged handling share native bow/crossbow draw -> shoot release -> follow options in both callback orders; Light/Heavy, Quick Shot/Rapid Reload, pure haste/slow/draw compose once; native input, keys, release offset and non-SHOOT/cosmetic ownership preserved')
