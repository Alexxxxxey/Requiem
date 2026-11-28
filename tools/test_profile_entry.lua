-- Execute the shared editor's profile-only transition/confirmation with host mocks.
local source=assert(io.open('scripts/Requiem/chargen_post_editor.lua')):read('*a')
local env=setmetatable({},{__index=_G})
local gameplayInput=dofile('tools/gameplay_input_test_fixture.lua')({UI={getMode=function()return nil end}})
env.gameplayInput=gameplayInput
local menuQuery=assert(source:match("gameplayInput%.registerMenu%('RequiemChargenEditor',%s*(function%b().-)end%)"))..'end'
local register=assert(loadstring("gameplayInput.registerMenu('RequiemChargenEditor',"..menuQuery..')'))
setfenv(register,env);register()
for _,visible in ipairs({false,true})do
 for _,started in ipairs({false,true})do
  for _,done in ipairs({false,true})do
   env.element=visible and {}or nil;env.flowStarted,env.completed=started,done
   assert(gameplayInput.blocked()==(visible or(started and not done)),
    'Chargen editor query must cover visible elements and the active-flow host gap only')
  end
 end
end
env.element=nil
local applied,grants,restored=0,0,0
local profile={majorSkills={'alchemy'},minorSkills={'marksman'},favoredAttributes={'strength'},specialization='stealth',className='Tester'}
env.flowStarted=false;env.completed=true
env.arrayToSet=function(a)local s={} for _,v in ipairs(a or {})do s[v]=true end return s end
env.skillOrderFromArrays=function(a,b)return {a[1],b[1]}end
env.normalizeSkillState=function()end
env.nativeClassSnapshot=function()return {name='Native',id='native'}end
env.l10n=function(s)return s end
env.requiemDebugEnabled=function()return false end
env.normalizedClassName=function()return env.draftClassName end
env.canContinueClass=function()return true end
env.selectedSkillArrays=function()return profile.majorSkills,profile.minorSkills end
env.setToArray=function()return profile.favoredAttributes end
env.levelingInterface=function()return {setClassProfile=function(major,minor,spec,favored,stats,name)
 assert(major==profile.majorSkills and minor==profile.minorSkills)
 assert(spec=='stealth' and stats==false and name=='Tester')
 applied=applied+1;return true
end}end
env.restoreHost=function()restored=restored+1 end
env.I={RequiemPerks={grantStartingPerkPoints=function()grants=grants+1 end}}
env.ui={showMessage=function()end}
local function extract(first,last)
 local text=assert(source:match('(local function '..first..'.-)\nlocal function '..last))
 local chunk=assert(loadstring(text..'\nreturn '..first));setfenv(chunk,env);return chunk()
end
local start=extract('startFlow','onInit')
start(profile)
assert(env.flowStarted and not env.completed and env.profileOnly)
assert(gameplayInput.blocked(),'Profile start before an Interface/element exists must block gameplay shortcuts')
assert(env.draftMajor.alchemy and env.draftMinor.marksman and env.draftFavored.strength)
assert(env.draftSpecialization=='stealth' and env.draftClassName=='Tester')
local confirm=extract('confirmProfileOnly','classLayout')
confirm()
assert(applied==1 and grants==1 and restored==1 and env.completed and not env.flowStarted)
assert(gameplayInput.allowed(),'Completed closed profile must release the gameplay shortcut gate')
env.completed=false;start()
assert(not env.profileOnly and next(env.draftMajor)==nil and env.draftSpecialization==nil)
assert(gameplayInput.blocked(),'Normal creation flow must block gameplay shortcuts before its host opens')
print('PASS: debug profile shares editor; seeded choices, no stats reset, one grant/host restoration; normal flow starts blank')
