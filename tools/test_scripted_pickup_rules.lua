-- Actual reviewed policy with native source snapshots, including mod changes.
local sources=dofile('tools/fixtures/passive_pickup_scripts.lua')
local scripts={}
for id,source in pairs(sources)do scripts[id]={text=source}end
local core={mwscripts={records=scripts}}
local types={Armor={},Clothing={},Book={},Miscellaneous={}}
for _,kind in pairs(types)do kind.record=function(item)return item.record end end
types.Book.objectIsInstance=function(item)return item.type==types.Book end
types.Item={isCarriable=function()return true end}
types.Actor={isDead=function()return false end}
types.NPC={isWerewolf=function()return false end}
package.loaded['openmw.core']=core;package.loaded['openmw.types']=types
local policy=require('scripts.Requiem.scripted_pickup_rules')
local books=require('scripts.Requiem.book_read_rules')
local rows={
    {'imperial cuirass_armor','Armor','legionuniform'},
    {'imperial_chain_cuirass','Armor','legionuniform'},
    {'silver_dukesguard_cuirass','Armor','legionuniform'},
    {'indoril helmet','Armor','ordinatoruniform'},
    {'bk_nerevarinenotice','Book','enablenotice'},
    {'common_ring_01_mge','Clothing','expelledmg'},
}
local function object(row)
    return {recordId=row[1],type=types[row[2]],record={mwscript=row[3]},enabled=true,count=1,
        isValid=function(item)return not item.invalid end}
end
for _,row in ipairs(rows)do
    local item=object(row)
    assert(policy.isReviewedPassive(item),row[1])
    item.record.mwscript=row[3]:upper();assert(policy.isReviewedPassive(item))
    item.globalVariable='quest_permission';assert(not policy.isReviewedPassive(item));item.globalVariable=nil
    item.record.mwscript='other_quest';assert(not policy.isReviewedPassive(item));item.record.mwscript=row[3]
    item.type=types.Miscellaneous;assert(not policy.isReviewedPassive(item));item.type=types[row[2]]
    item.recordId='unreviewed_item';assert(not policy.isReviewedPassive(item));item.recordId=row[1]
    local source=scripts[row[3]].text
    scripts[row[3]].text=source..'\n; OnActivate and Activate inside a comment are harmless\n'
    assert(policy.isReviewedPassive(item),'comments changed the reviewed source identity')
    scripts[row[3]].text=source:gsub('\n','\r\n')
    assert(policy.isReviewedPassive(item),'line endings changed identity')
    scripts[row[3]].text=source..'\nif ( OnActivate )\n Activate\nendif\n'
    assert(not policy.isReviewedPassive(item),'same-name script acquired an activation hook')
    scripts[row[3]].text=source:gsub('return','MessageBox "a; b"')
    if scripts[row[3]].text~=source then assert(not policy.isReviewedPassive(item),'string content was mistaken for comments')end
    scripts[row[3]].text='';assert(not policy.isReviewedPassive(item))
    scripts[row[3]]=nil;assert(not policy.isReviewedPassive(item))
    scripts[row[3]]={text=source};assert(policy.isReviewedPassive(item),'cache did not recover after source restoration')
    item.invalid=true;assert(not policy.isReviewedPassive(item))
end
local notice=object(rows[5])
assert(not books.hasSpecialActivation(notice)and books.canReadWorld(notice,{}),'passive notice lost E pickup/F reading')
scripts.enablenotice.text=sources.enablenotice..'\nActivate\n'
assert(books.hasSpecialActivation(notice)and not books.canReadWorld(notice,{}),'changed notice bypassed quest activation')
scripts.enablenotice.text=sources.enablenotice
local museum=require('scripts.Requiem.museum_pickup_profiles')
local museumSources=dofile('tools/fixtures/museum_pickup_scripts.lua')
local total=0
types.Weapon={record=function(item)return item.record end}
for id,plan in pairs(museum.items)do
    total=total+1
    scripts[plan.script]={text=assert(museumSources[plan.script])}
    local item={recordId=id,type=types[plan.kind],record={mwscript=plan.script},count=1,isValid=function()return true end}
    assert(policy.museum(item)==plan,id)
    assert(not policy.isReviewedPassive(item),'a museum script must not use the passive move path')
    item.count=2;assert(not policy.museum(item));item.count=1
    item.globalVariable='quest';assert(not policy.museum(item));item.globalVariable=nil
    scripts[plan.script].text=assert(museumSources[plan.script])..'\nActivate\n'
    assert(not policy.museum(item),'changed museum activation was bypassed')
    scripts[plan.script].text=museumSources[plan.script]..'\n; unchanged presentation\n'
    assert(policy.museum(item)==plan)
end
assert(total==33)
for _,id in ipairs{'misc_vivec_ashmask_01','misc_vivec_ashmask_01_fake','misc_6th_ash_statue_01'}do
    assert(not policy.museum{recordId=id,count=1,isValid=function()return true end},'mask/statue enrolled in museum handling')
end
core.mwscripts=nil;assert(not policy.isReviewedPassive(notice),'unavailable source was treated as reviewed')
print('PASS: six exact passive-script item/type pairs, native source tokens, comment/format tolerance, changed/missing source and quest gates; shared notice pickup/read identity')
print('PASS:33 exact museum source/type/target/local profiles, staged-only eligibility and statue/mask exclusions')
