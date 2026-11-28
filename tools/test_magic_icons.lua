-- Public spells always have school-colored, individually identifiable artwork.
local icons=require('scripts.Requiem.magic_icons')
local art=require('scripts.Requiem.magic_icon_catalog')
local catalog=require('scripts.Requiem.spell_catalog')
local source=assert(io.open('tools/magic_icons/catalog.tsv','r'))
source:read('*l')
local palettes={}
local elementalPigments={
    ['destruction.fire']=string.char(222,98,85),
    ['destruction.shock']=string.char(242,207,97),
    ['destruction.frost']=string.char(128,201,237),
}
local tones={}
local files={}
local function checkFile(path,pigment)
    if files[path] then return end
    local file=assert(io.open(path:gsub('^icons/requiem/','icons/Requiem/'),'rb'))
    local header=file:read(128)
    if path:sub(-4)=='.dds' then
        assert(header:sub(1,4)=='DDS ' and header:byte(13)==128 and header:byte(17)==128 and header:byte(29)==8,path)
        local pixels=file:read(128*128*4)
        assert(header:byte(108)==255 and pixels:byte(4)==0,path)
        local opaque=false
        for i=4,#pixels,4 do if pixels:byte(i)==255 then opaque=true;break end end
        assert(opaque,path)
        if pigment then assert(pixels:find(pigment..string.char(255),1,true),path) end
    else
        assert(header:sub(13,16)=='IHDR' and header:sub(17,24)=='\0\0\0\128\0\0\0\128',path)
        -- Indexed PNG stores the palette alpha values in the tRNS chunk.
        local bytes=header..file:read('*a')
        if pigment then
            local start=assert(bytes:find('PLTE',1,true))+4
            local length=bytes:byte(start-6)*256+bytes:byte(start-5)
            assert(bytes:sub(start,start+length-1):find(pigment,1,true),path)
        end
        local alpha=assert(bytes:find('tRNS',1,true),path)
        local a,b,c,d=bytes:byte(alpha-4,alpha-1)
        local length=((a*256+b)*256+c)*256+d
        assert(bytes:sub(alpha+4,alpha+3+length):find('\0',1,true),path)
    end
    file:close()
    files[path]=true
end
for line in source:lines() do
    local tone,glyph,mark,rank,effects,spells,aliases=line:match('^([^\t]+)\t([^\t]+)\t([^\t]+)\t([^\t]+)\t([^\t]*)\t([^\t]*)\t(.*)$')
    local school=tone:match('^[^.]+')
    local suffix=(mark~='-' and '_'..mark or '')..(rank~='0' and '_r'..rank or '')
    local path=aliases:match('^[^,]+') or 'icons/requiem/magic/'..school..'/'..glyph..suffix..'.png'
    checkFile(path,elementalPigments[tone]);palettes[path]=school;tones[path]=tone
    local motif=glyph..(mark~='-' and '_'..mark or '')
    local active='icons/requiem/magic/neutral/'..motif..'.png'
    assert(art.activeByIcon[path]==active,path);checkFile(active)
    for alias in aliases:gmatch('[^,]+') do checkFile(alias,elementalPigments[tone]) end
    for id in effects:gmatch('[^,]+') do
        assert(icons.effect({id=id,icon='old.dds'})==path,id)
    end
    for id in spells:gmatch('[^,]+') do
        if id=='@school' then assert(icons.school(school)==path)
        else assert(icons.spell({id=id,effects={}})==path,id) end
    end
end
source:close()
for _,row in ipairs({{'fire','firedamage','requiem_fireshock'}, {'shock','shockdamage','requiem_chain_lightning'},
        {'frost','frostdamage','requiem_iceshock'}}) do
    local tone='destruction.'..row[1]
    assert(tones[art.effects[row[2]]]==tone and tones[art.spells[row[3]]]==tone,row[1])
end
local seen={}
for _,meta in ipairs(catalog.implemented()) do
    local resolved=icons.spell({id=meta.id,effects={{effect={id='fortifyattribute',school='restoration'}}}})
    assert(palettes[resolved]==meta.school and not seen[resolved],meta.id)
    seen[resolved]=true
end
for _,id in ipairs({'fortifyattribute','drainattribute','damageattribute','absorbattribute','restoreattribute',
    'requiem_fortify_max_health','fortifyskill','drainskill'}) do assert(palettes[art.effects[id]]=='neutral',id) end
assert(icons.spell({id='foreign',effects={{effect={id='drainattribute',school='destruction'}}}})==art.effects.drainattribute)
assert(icons.effect({id='requiem_food_marker',icon='hidden.dds'})=='hidden.dds')
local function active(id) return icons.activeEffect({id=id}) end
local function held(id) return icons.activeChannel({id=id}) end
for id,motif in pairs({
    absorbfatigue='sketch_absorb_fatigue',damagefatigue='sketch_damage_fatigue',
    damagemagicka='sketch_damage_magicka',weaknesstomagicka='sketch_weakness_to_magicka',
    drainfatigue='sketch_reduce_max_fatigue',stuntedmagicka='sketch_stunted_magicka',
}) do
    assert(active(id)=='icons/requiem/magic/neutral/'..motif..'.png',id)
end
for _,profile in ipairs(require('scripts.Requiem.balance_config').staffTest.roster) do
    if art.spells[profile.spellId] then
        local marker=assert(art.effects[profile.markerEffectId],profile.key)
        assert(not marker:match('_r%d+%.png$') and active(profile.markerEffectId)==held(profile.spellId),profile.key)
        assert(palettes[marker]==palettes[art.spells[profile.spellId]],profile.key)
    end
end
-- Inventory composites retain the scroll behind the matching colored spell.
-- Use real profile/alias metadata; fixed armor must not inherit executor rankI.
local scrollRules=require('scripts.Requiem.channel_scroll_rules')
local balance=require('scripts.Requiem.balance_config')
local function scrollPicture(source)
    return 'icons/requiem/scrolls/'..source:gsub('^icons/requiem/magic/',''):gsub('^icons/',''):gsub('%.dds$','.png')
end
local scrollCount=0
for _,def in ipairs(scrollRules.declaredDefinitions()) do
    local source=def.armorSpellId and art.effects[balance.pureBonuses.effects.mageArmorScroll.id] or art.spells[def.spellId]
    local picture=assert(art.scrolls[def.recordId],def.recordId)
    assert(picture==scrollPicture(source) and picture~=source,def.recordId)
    assert(art.scrollGlyphs[def.recordId]==source,def.recordId)
    checkFile(picture)
    scrollCount=scrollCount+1
end
for recordId,effectId in pairs(scrollRules.nativeMovementEffects) do
    local picture=assert(art.scrolls[recordId],recordId)
    assert(picture==scrollPicture(art.effects[effectId]),recordId)
    assert(art.scrollGlyphs[recordId]==art.effects[effectId],recordId)
    checkFile(picture);scrollCount=scrollCount+1
end
local mappedScrolls=0
for _ in pairs(art.scrolls) do mappedScrolls=mappedScrolls+1 end
assert(scrollCount==221 and mappedScrolls==scrollCount)
checkFile('icons/requiem/scroll_base.png')
local itemTypes={Book={},Potion={records={}}}
package.loaded['openmw.types']=itemTypes
local overlays=require('scripts.Requiem.potion_icon')
-- Shared inventory art keeps Skooma and alcohol as plain bottles; ordinary
-- restorative potions still expose their effect glyphs in the same path.
for _,id in ipairs({'potion_skooma_01','potion_local_brew_01','potion_cyro_brandy_01'})do
    local item={type=itemTypes.Potion,recordId=id}
    local bottle={icon='original-bottle.dds',effects={{effect={id='restorehealth'}}}}
    assert(overlays.base(item,bottle)==bottle.icon and overlays.effects(item,bottle)==nil,id)
end
do
    local bottle={icon='original-potion.dds',effects={{effect={id='restorehealth'}}}}
    local item={type=itemTypes.Potion,recordId='p_restore_health_b'}
    assert(overlays.base(item,bottle)==bottle.icon and #overlays.effects(item,bottle)==1)
end
-- Poison PNGs are the same neutral base as the unchanged weapon mark; both
-- receive the coating's original RGB multiplier in the shared renderer.
local bottlePigments={health=string.char(237,145,178),fatigue=string.char(184,217,107),
    magicka=string.char(120,197,236),poison=string.char(187,181,164),skill=string.char(242,211,107),
    fire=elementalPigments['destruction.fire'],frost=elementalPigments['destruction.frost'],
    shock=elementalPigments['destruction.shock'],
    resist_magic=string.char(182,154,223),resist_poison=string.char(101,198,174)}
local bottleEffects={
    health={'restorehealth','requiem_fortify_health_regeneration','requiem_fortify_max_health','fortifyhealth'},
    fatigue={'restorefatigue','requiem_fortify_fatigue_regeneration','requiem_fortify_max_fatigue','fortifyfatigue'},
    magicka={'restoremagicka','requiem_fortify_magicka_regeneration','requiem_fortify_max_magicka','fortifymagicka','fortifymaximummagicka'},
    poison={'poison','requiem_poison_bottle_damagehealth','requiem_poison_bottle_lingeringdamagehealth',
        'requiem_poison_bottle_paralysis','requiem_poison_paralysis','paralyze'},
    skill={'requiem_fortify_melee_damage','requiem_fortify_short_blade_damage','requiem_fortify_ranged_damage',
        'requiem_fortify_block','requiem_lockpicking_precision','requiem_pickpocket_expertise','fortifyskill'},
    fire={'resistfire'},frost={'resistfrost'},shock={'resistshock'},
    resist_magic={'resistmagicka'},resist_poison={'resistpoison'},
}
local bottleCount=0
for neutral,colored in pairs(art.potionByIcon) do
    bottleCount=bottleCount+1
    assert(art.inkBounds[neutral][1]==art.inkBounds[colored][1] and art.inkBounds[neutral][2]==art.inkBounds[colored][2])
end
assert(bottleCount==29,'Nine resources, three poisons, seven skill glyphs, five resistances and five spell matches')
for family,ids in pairs(bottleEffects) do
    for _,id in ipairs(ids) do
        local record={id=id}
        local neutral=icons.activeEffect(record)
        local colored=overlays.forEffects({{effect=record}})[1]
        assert(neutral:find('/neutral/',1,true) and colored==art.potionByIcon[neutral],id)
        assert(colored:find('/potions/'..family..'/',1,true),id)
        assert((art.potionTints[colored]=='coating')==(family=='poison'),id)
        checkFile(colored,bottlePigments[family])
    end
end
local alchemy=require('scripts.Requiem.alchemy_mvp_effects')
local matchingBottles={
    {'waterBreathing','requiem_alt_water_breathing','alteration'},
    {'invisibility','requiem_illusion_invisibility','illusion'},
    {'cureCommonDisease','requiem_rest_cure_common','restoration'},
    {'cureBlightDisease','requiem_rest_cure_blight','restoration'},
    {'curePoison','requiem_rest_cure_poison','restoration'},
}
local spellPigments={alteration=string.char(191,134,212),illusion=string.char(154,195,154),
    restoration=string.char(155,174,212)}
local matchedCount=0
for _ in pairs(art.potionSpellSources) do matchedCount=matchedCount+1 end
assert(matchedCount==5)
for _,match in ipairs(matchingBottles) do
    local key,spellId,school=match[1],match[2],match[3]
    local meta=assert(catalog.get(spellId));assert(meta.school==school and meta.implemented~=false)
    local id=alchemy.get(key).magicEffectId
    local neutral=icons.activeEffect({id=id})
    local colored=overlays.forEffects({{effect={id=id}}})[1]
    assert(art.potionSpellSources[neutral]==spellId and colored==art.potionByIcon[neutral],key)
    assert(colored:find('/potions/spells/',1,true) and not art.potionTints[colored],key)
    assert(palettes[art.spells[spellId]]==school and neutral:find('/neutral/',1,true),key)
    checkFile(colored,spellPigments[school])
end
assert(overlays.forEffects({{effect={id='invisibility'}}})[1]==
    overlays.forEffects({{effect={id='requiem_potion_invisibility'}}})[1])
-- Similar purpose or a legacy native school is not a direct spell equivalent.
for _,key in ipairs({'movementSpeed','carryWeight','impactResistance','spellCostReduction','spellAbsorption'}) do
    local id=alchemy.get(key).magicEffectId
    assert(overlays.forEffects({{effect={id=id}}})[1]==icons.activeEffect({id=id}),key)
end
local mixture=overlays.forEffects({{effect={id='restorehealth'}},{effect={id='restoremagicka'}},
    {effect={id='requiem_poison_bottle_paralysis'}}})
assert(#mixture==3 and mixture[1]:find('/health/',1,true) and mixture[2]:find('/magicka/',1,true)
    and mixture[3]:find('/poison/',1,true),'Keep each retained mixture outcome\'s own pigment/order')
for id,glyph in pairs(art.scrollGlyphs) do
    local item={type=itemTypes.Book,recordId=id}
    local record={isScroll=true,icon=art.scrolls[id]}
    local effects=overlays.effects(item,record)
    assert(overlays.base(item,record)=='icons/requiem/scroll_base.png',id)
    assert(#effects==1 and effects[1]==glyph and effects.reservedSlots==1,id)
    record.icon='foreign-winning-scroll.dds'
    assert(overlays.base(item,record)==record.icon and overlays.effects(item,record)==nil,id)
end
package.loaded['openmw.ui']={TYPE={Image='Image'}}
package.loaded['openmw.util']={vector2=function(x,y)return {x=x,y=y}end,
    color={rgb=function(r,g,b)return {r=r,g=g,b=b}end}}
for _,size in ipairs({24,32,56}) do
    local potion,scroll={},{}
    local glyph=art.scrollGlyphs.requiem_scroll_fireball
    local extent=overlays.overlay(scroll,{glyph,reservedSlots=1},0,0,size,function(p)return p end,200,3)
    overlays.overlay(potion,{art.activeByIcon[art.effects.restorehealth]},0,0,size,function(p)return p end,200,3)
    local a,b=scroll[1].props,potion[1].props
    assert(a.position.x==b.position.x and a.position.y==b.position.y and a.size.x==b.size.x)
    assert(extent>size and a.position.x+a.size.x==extent)
    assert(math.abs(extent-size*1.205)<.001)
    local weapon={}
    overlays.overlay(weapon,nil,0,0,size,function(p)return p end,200,nil,true)
    local coating=weapon[1].props
    assert(coating.color.r==.54 and coating.color.g==.92 and coating.color.b==.40)
    for _,id in ipairs({'requiem_poison_bottle_damagehealth','requiem_poison_bottle_lingeringdamagehealth',
        'requiem_poison_bottle_paralysis'}) do
        local bottle={}
        overlays.overlay(bottle,overlays.forEffects({{effect={id=id}}}),0,0,size,function(p)return p end,200,3)
        local badge=bottle[1].props
        assert(badge.color.r==coating.color.r and badge.color.g==coating.color.g and badge.color.b==coating.color.b,id)
        assert(badge.position.x==coating.position.x and badge.position.y==coating.position.y and badge.size.x==coating.size.x)
    end
end
-- The same school silhouette serves menu tabs and school-modifying effects.
-- Effect records use their target school's ID even when their native school
-- is the default Restoration template.
local schoolPaths={}
for _,school in ipairs({'alteration','conjuration','destruction','illusion','mysticism','restoration'}) do
    local motif='school_'..school
    local picture='icons/requiem/magic/'..school..'/'..motif..'.png'
    local neutral='icons/requiem/magic/neutral/'..motif..'.png'
    local effectId='requiem_'..school..'_cost_reduction'
    assert(icons.school(school)==picture,school)
    assert(not schoolPaths[picture],school)
    schoolPaths[picture]=true
    assert(art.activeByIcon[picture]==neutral and active(effectId)==neutral,school)
    assert(icons.activeEffect({id=effectId,school='restoration',icon='old.dds'})==neutral,school)
    assert(active('requiem_spell_cost_reduction')~=neutral,school)

    -- Tabs receive state tint in the UI, so their texture must be white with
    -- transparent background rather than the spell-selection school pigment.
    local path='textures/Requiem/ui/categories/'..school..'.dds'
    local file=assert(io.open(path,'rb'))
    local header=file:read(128)
    assert(header:sub(1,4)=='DDS ' and header:byte(13)==32 and header:byte(17)==32,path)
    assert(header:byte(108)==255,path)
    local pixels=assert(file:read(32*32*4));file:close()
    assert(#pixels==32*32*4,path)
    local transparent,opaque=false,false
    for offset=1,#pixels,4 do
        local r,g,b,a=pixels:byte(offset,offset+3)
        if a==0 then transparent=true
        else
            assert(r==255 and g==255 and b==255,path)
            if a==255 then opaque=true end
        end
    end
    assert(transparent and opaque,path)
end
assert(active('light')==held('requiem_alt_light') and active('light')~=art.spells.requiem_alt_light)
assert(active('levitate')==held('requiem_alt_levitation'))
assert(active('slowfall')==held('requiem_alt_slowfall') and active('levitate')~=active('slowfall'))
assert(active('feather')==held('requiem_alt_feather') and active('feather')~=active('slowfall'))
assert(active('requiem_medium_armor_per_piece')~=active('requiem_heavy_armor_per_piece'))
-- Condition and outcome must remain visible when these passives coexist.
-- In particular, neither of the previously shared armor/economy pairs may
-- collapse back to one texture, and blocking absorption is not an ordinary hit.
for _,pair in ipairs({
    {'requiem_heavy_armor_per_piece','requiem_unarmored_armor'},
    {'requiem_stamina_cost_reduction','requiem_ordinary_movement_saving'},
    {'requiem_fortify_melee_damage','requiem_fortify_all_melee_damage'},
    {'requiem_guard_health_absorb','absorbhealth'},
    {'requiem_fortify_attack_speed','requiem_slow_attacks'},
    {'requiem_fortify_movement_speed','requiem_slow_movement'},
}) do
    local first,second=active(pair[1]),active(pair[2])
    assert(first and second and first~=second,pair[1])
end
assert(art.effects.resistnormalweapons=='icons/s/tx_s_rst_nmlwpn.dds')
assert(art.effects.requiem_fall_damage_reduction~=art.effects.resistnormalweapons)
-- Protection and damage have different silhouettes; native resistance,
-- the independent less-damage layer and elemental-shield aliases share the
-- approved threat family without changing their separate gameplay records.
for _,row in ipairs({
    {'resistfire','requiem_less_fire_damage','firedamage','fireshield'},
    {'resistfrost','requiem_less_frost_damage','frostdamage','frostshield'},
    {'resistshock','requiem_less_shock_damage','shockdamage','lightningshield'},
    {'resistpoison','requiem_less_poison_damage','poison'},
    {'resistmagicka','requiem_less_magic_damage'},
    {'resistnormalweapons','requiem_less_physical_damage'},
}) do
    assert(active(row[1])==active(row[2]),row[1])
    if row[3] then assert(active(row[1])~=active(row[3]),row[1]) end
    if row[4] then assert(active(row[1])==active(row[4]),row[4]) end
end
assert(active('resistparalysis')~=active('paralyze'))
assert(active('resistpoison')==held('requiem_rest_protection_poison_1'))
assert(active('resistnormalweapons')~=active('requiem_mage_armor_1'))
assert(active('requiem_fall_damage_reduction')~=active('slowfall'))
for _,id in ipairs({'resistfire','resistfrost','resistshock'}) do
    assert(active('requiem_less_elemental_damage')~=active(id),id)
end
for _,row in ipairs({
    {'curecommondisease','requiem_rest_cure_common','requiem_rest_cure_common_touch'},
    {'cureblightdisease','requiem_rest_cure_blight','requiem_rest_cure_blight_touch'},
    {'curepoison','requiem_rest_cure_poison','requiem_rest_cure_poison_touch'},
}) do
    assert(active(row[1])==held(row[2]),row[1])
    assert(active(row[1])~=held(row[3]),row[3])
end
for _,id in ipairs({'invisibility','requiem_illusion_invisibility_selector','requiem_potion_invisibility',
    'requiem_scroll_illusion_invisibility_marker','requiem_sc_windform_marker','requiem_shadow_bow_concealment_active'}) do
    assert(active(id)==held('requiem_illusion_invisibility'),id)
end
assert(active('fortifyhealth')==active('requiem_fortify_max_health'))
-- Resource artwork distinguishes current restoration, percentage regeneration
-- and maximum capacity in every consumer of the common neutral resolver.
local resourceEffects={
    health={restore='restorehealth',regeneration='requiem_fortify_health_regeneration',maximum='requiem_fortify_max_health'},
    magicka={restore='restoremagicka',regeneration='requiem_fortify_magicka_regeneration',maximum='requiem_fortify_max_magicka'},
    fatigue={restore='restorefatigue',regeneration='requiem_fortify_fatigue_regeneration',maximum='requiem_fortify_max_fatigue'},
}
local resourcePaths={}
for resource,effects in pairs(resourceEffects) do
    for mode,id in pairs(effects) do
        local path='icons/requiem/magic/neutral/resource_'..resource..'_'..mode..'.png'
        assert(active(id)==path,id)
        assert(not resourcePaths[path],id)
        resourcePaths[path]=true
    end
    -- Native Restore records support timed payloads; that does not make them
    -- the owned percentage-regeneration effect cloned from a native template.
    local timedRestore=icons.activeEffect({id=effects.restore,hasDuration=true,
        icon='icons/s/tx_s_rstor_'..(resource=='magicka' and 'magic' or resource)..'.dds'})
    assert(timedRestore==active(effects.restore) and timedRestore~=active(effects.regeneration),resource)
end
for alias,id in pairs({fortifyhealth='requiem_fortify_max_health',
    fortifymagicka='requiem_fortify_max_magicka',fortifymaximummagicka='requiem_fortify_max_magicka',
    fortifyfatigue='requiem_fortify_max_fatigue',requiem_alt_transmute_muscles_maxhealth='requiem_fortify_max_health'}) do
    assert(active(alias)==active(id),alias)
end
for _,spell in ipairs({{id='requiem_rest_heal_self_1',rank=1},{id='requiem_rest_heal_self_2',rank=3}}) do
    assert(held(spell.id)==active('restorehealth'),spell.id)
    local picture,school=icons.spell({id=spell.id,effects={{effect={id='restorehealth',school='restoration'}}}})
    assert(picture==art.spells[spell.id] and palettes[picture]=='restoration' and school=='restoration',spell.id)
    assert(picture:match('_r'..spell.rank..'%.png$') and picture~=held(spell.id),spell.id)
end
-- Distinct reviewed healing/delivery illustrations remain outside the nine
-- generic resource compositions.
for id,motif in pairs({
    requiem_rest_healing_aura_marker='sketch_healing_aura',
    requiem_rest_healing_aura_2_marker='sketch_healing_aura',
    requiem_rest_healing_aura_marker_touch='sketch_healing_aura_1_touch',
    requiem_rest_healing_aura_2_marker_touch='sketch_healing_aura_1_touch',
    requiem_rest_healing_touch_1_selector='sketch_healing_touch',
    requiem_guard_healing='sketch_guard_healing',
    requiem_guard_fatigue_restore='sketch_guard_fatigue_restore',
}) do
    assert(active(id)=='icons/requiem/magic/neutral/'..motif..'.png',id)
end
local bonuses={maxhealth='requiem_fortify_max_health',carryweight='requiem_fortify_carry_weight',
    handtohanddamage='requiem_fortify_hand_to_hand_damage'}
local distinct={}
for key,id in pairs(bonuses) do
    local icon=active(id)
    assert(icon and not distinct[icon] and active('requiem_alt_transmute_muscles_'..key)==icon,key)
    distinct[icon]=true
end
assert(icons.activeEffect({id='unregistered',icon='ICONS\\S\\TX_S_LIGHT.DDS'})==active('light'))
assert(icons.activeEffect({id='unregistered',icon='unknown.dds'})==art.activeByIcon[art.schools.neutral])
assert(icons.activeEffect({id='unregistered',icon=''})=='')
assert(icons.activeEffect({id='light',icon='icons/Requiem/blank_effect.dds'})=='icons/requiem/blank_effect.dds')
assert(icons.activeEffect({id='requiem_food_marker',icon='hidden.dds'})==nil)
assert(icons.effect({id='foreign',icon='modded.dds'})=='modded.dds')
assert(icons.spell({effects={}},'requiem_detect_ore_spell')==art.spells.requiem_detect_ore_spell)
print('PASS icons: public school/rank catalogue, white tabs, distinct spell silhouettes/mipmaps, twenty-nine bottle glyphs including elemental and Magic/Poison resistance pigments, yellow skills, five spell matches/five exclusions, retained resource/coating colors and neutral active effects')
