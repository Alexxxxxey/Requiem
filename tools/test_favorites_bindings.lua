-- Actual character-owned chord store; no engine or UI implementation is copied.
package.path='optional/requiem_ui/?.lua;'..package.path
local chords = dofile('optional/requiem_ui/scripts/RequiemUI/favorites_bindings.lua')
local function plain(code) return {code=code} end
-- OpenMW inputbindings.cpp registers SDL_Keysym as read-only KeyEvent userdata.
-- Table-only fixtures hid the rejection of every actual key press.
local function nativeEvent(fields)
    local value=newproxy(true)
    getmetatable(value).__index=fields
    getmetatable(value).__newindex=function() error('native KeyEvent is read-only') end
    return value
end
local function primitives(value, seen)
    local kind=type(value)
    assert(kind=='table' or kind=='string' or kind=='number' or kind=='boolean' or kind=='nil',
        'binding save contains a nonserializable value')
    if kind~='table' then return end
    seen=seen or {};assert(not seen[value],'binding save contains a cycle');seen[value]=true
    for key,child in pairs(value) do
        assert(type(key)=='string' or type(key)=='number','binding save has a raw object key')
        primitives(child,seen)
    end
    seen[value]=nil
end
for _,event in ipairs({{}, {code=0}, {code=-1}, {code=.5}, {code=0/0}, {code=math.huge},
    {code='7'}, {code=7,withSuper=true}}) do
    assert(chords.chord(event)==nil,'invalid keyboard event accepted')
end
assert(chords.chord(nil)==nil and chords.chord('K')==nil)
local event={code=12,withCtrl=true,withAlt=true,withShift=true}
local value=assert(chords.chord(event))
assert(value.code==12 and value.ctrl and value.alt and value.shift and value.withCtrl==nil)
assert(chords.label(value,function(code)assert(code==12);return 'K'end)=='Ctrl+Alt+Shift+K')
assert(chords.label(nil,function()error('empty chord requested a key name')end)==nil)
local native=nativeEvent(event)
assert(type(native)=='userdata' and not pcall(function()native.code=13 end))
local nativeChord=assert(chords.chord(native),'native KeyEvent userdata was rejected')
assert(nativeChord.code==12 and nativeChord.ctrl and nativeChord.alt and nativeChord.shift)
for _,fields in ipairs({{}, {code=0}, {code=-1}, {code=.5}, {code=0/0}, {code=math.huge},
    {code='7'}, {code=7,withSuper=true}}) do
    assert(chords.chord(nativeEvent(fields))==nil,'invalid native keyboard event accepted')
end
local unreadable=newproxy(true)
getmetatable(unreadable).__index=function() error('not a native keyboard event') end
assert(chords.chord(unreadable)==nil and chords.chord(newproxy())==nil,
    'unreadable userdata must fail validation without escaping an error')
local nativeStore=chords.new()
assert(nativeStore.assign('spell:native',native),'native keyboard assignment failed')
assert(nativeStore.find(native)=='spell:native' and nativeStore.find(event)=='spell:native',
    'native press does not match the stored primitive chord')
assert(nativeStore.assign('item:next',native))
assert(nativeStore.find(native)=='item:next' and nativeStore.get('spell:native')==nil,
    'native chord did not move to the new owner')
primitives(nativeStore.save())
local nativeLoaded=chords.new();nativeLoaded.load(nativeStore.save())
assert(nativeLoaded.find(native)=='item:next','current-save chord cannot match a native event')
assert(nativeLoaded.assign('item:next',native) and next(nativeLoaded.save())==nil,
    'pressing the same native chord again must clear it')
nativeLoaded.load({['spell:raw']=native})
assert(next(nativeLoaded.save())==nil,'raw event userdata entered saved state')
local store=chords.new()
assert(store.assign('item:sword',event))
assert(store.assign('spell:fire',plain(3)))
assert(store.assign('spell:fire',event))
assert(store.find(event)=='spell:fire' and not store.get('item:sword') and not store.find(plain(3)),
    'transfer must clear the source and replace the destination chord')
assert(store.assign('spell:fire',event) and store.find(event)==nil and not store.get('spell:fire'))
assert(store.assign('item:sword',event))
assert(store.assign('spell:fire',{code=12,withShift=true}),'different favorite chords were conflated')
assert(store.find(event)=='item:sword' and store.find({code=12,withShift=true})=='spell:fire')
assert(store.find(plain(12))==nil and store.find({code=12,withSuper=true})==nil)
for _,id in ipairs({'', 'item:', 'spell:', 'weapon:sword'}) do
    local accepted,reason=store.assign(id,event)
    assert(not accepted and reason=='invalid','invalid favorite identity accepted')
end
assert(store.find(event)=='item:sword','a rejected edit must preserve the original owner')
assert(not store.assign('item:sword',{}) and store.find(event)=='item:sword')
assert(not store.assign({},plain(2)))
local copy=store.get('item:sword');copy.code=99
assert(store.get('item:sword').code==12,'get exposes mutable binding state')
local saved=store.save();primitives(saved);saved['item:sword'].code=88
assert(store.get('item:sword').code==12,'save exposes mutable binding state')
local loaded=chords.new();loaded.load(store.save())
assert(loaded.find(event)=='item:sword' and loaded.find({code=12,withShift=true})=='spell:fire')
loaded.clear('item:sword');assert(loaded.find(event)==nil and store.find(event)=='item:sword')
loaded.load({['spell:z']={code=4},['item:a']={code=4},['item:bad']={code=5,super=true},
    ['item:nan']={code=0/0},['bad:id']={code=8},['spell:empty']='invalid'})
assert(loaded.find(plain(4))=='item:a' and loaded.get('spell:z')==nil,
    'duplicate current-save chords are not resolved deterministically')
assert(loaded.get('item:bad')==nil and loaded.get('item:nan')==nil
    and loaded.get('bad:id')==nil and loaded.get('spell:empty')==nil)
primitives(loaded.save())
loaded.load(nil);assert(next(loaded.save())==nil,'new character retained another character bindings')
print('PASS: native Favorites chords, exact modifier matching, ownership transfer, repeat-to-clear and current-save restore')
