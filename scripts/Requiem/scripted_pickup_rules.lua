-- Narrow extension of the existing owned pickup route. Native records/scripts
-- remain untouched; a changed or unavailable script keeps native activation.
local core=require('openmw.core')
local types=require('openmw.types')
local M={}
local reviewed={
    ['imperial cuirass_armor']={kind='Armor',script='legionuniform'},
    ['imperial_chain_cuirass']={kind='Armor',script='legionuniform'},
    ['silver_dukesguard_cuirass']={kind='Armor',script='legionuniform'},
    ['indoril helmet']={kind='Armor',script='ordinatoruniform'},
    ['bk_nerevarinenotice']={kind='Book',script='enablenotice'},
    ['common_ring_01_mge']={kind='Clothing',script='expelledmg'},
}
-- Token fingerprints of the four reviewed native sources. Ignore comments,
-- formatting and identifier case; retain token boundaries and string contents.
-- This is content identity, not a new script interpreter or balance setting.
local fingerprints={legionuniform='226:1969879068',ordinatoruniform='238:1706480613',
    enablenotice='261:1702661368',expelledmg='492:2109992093'}
local cache={}
local function fingerprint(source)
    local tokens,pos={},1
    while pos<=#source do
        local char=source:sub(pos,pos)
        if char==';'then
            pos=source:find('[\r\n]',pos+1)or #source+1
        elseif char=='"'then
            local last=source:find('"',pos+1,true)
            if not last or source:sub(pos,last):find('[\r\n]')then return end
            tokens[#tokens+1]=source:sub(pos,last);pos=last+1
        elseif char:match('%s')then pos=pos+1
        elseif char:match('[%w_.]')then
            local _,last=source:find('[%w_.]+',pos)
            tokens[#tokens+1]=source:sub(pos,last):lower();pos=last+1
        else tokens[#tokens+1]=char;pos=pos+1 end
    end
    local normalized=table.concat(tokens,'\0')
    local hash=0
    for n=1,#normalized do hash=(hash*131+normalized:byte(n))%2147483647 end
    return #normalized..':'..hash
end
local function sourceMatches(id,expected)
    local scripts=core.mwscripts and core.mwscripts.records
    local script=scripts and scripts[id]
    local source=script and script.text
    if type(source)~='string' or source==''then return false end
    local old=cache[id]
    if not old or old.source~=source or old.expected~=expected then
        old={source=source,expected=expected,allowed=fingerprint(source)==expected}
        cache[id]=old
    end
    return old.allowed
end
local function matches(item,record,plan,expected)
    if not item or not item:isValid() or not plan or item.type~=types[plan.kind]
        or (item.globalVariable and item.globalVariable~='')then return false end
    record=record or item.type.record(item)
    local id=record and record.mwscript
    return type(id)=='string'and id:lower()==plan.script and sourceMatches(plan.script,expected)or false
end
function M.isReviewedPassive(item,record)
    local plan=item and reviewed[item.recordId]
    return matches(item,record,plan,plan and fingerprints[plan.script])
end
function M.museum(item,record)
    local plan=item and require('scripts.Requiem.museum_pickup_profiles').items[item.recordId]
    if item and item.count==1 and matches(item,record,plan,plan and plan.fingerprint)then return plan end
end
return M
