local L={}
local function load(name) assert(loadfile("addon/"..name..".lua"))("ForeverLantern",L) end
for _,file in ipairs({"Spec","Travel","Rewards","Hunting","Learning","Route","Guide","World","Navigation"}) do load(file) end
local time=100
GetTime=function()return time end
local code="WARLOCK"
UnitClass=function()return "Class",code end
local points={14,2,4}
C_SpecializationInfo={
    GetActiveSpecGroup=function()return 2 end,
    GetCombatConfigIDForSpecGroup=function(group)assert(group==2)return 45 end,
}
C_Traits={
    GetConfigInfo=function(id)assert(id==45)return {treeIDs={7}} end,
    GetTreeNodes=function()return {1,2,3} end,
    GetGroupDisplayInfoByTreeID=function()return {{groupID=11},{groupID=12},{groupID=13}} end,
    GetNodeInfo=function(_,i)return {ranksPurchased=points[i],groupIDs={10+i}} end,
}
local db={mode="Fastest",later={}}
local profile=L.profile(db)
assert(profile.name=="Affliction" and profile.source=="talents")
points={1,1,16};L.resetSpec()
assert(L.profile(db).name=="Destruction")
db.tree=2;assert(L.profile(db).name=="Demonology")
db.tree=nil;points={0,0,0};L.resetSpec()
assert(L.profile(db).source=="default")
for _,cls in ipairs({"WARRIOR","WARLOCK","MAGE","PRIEST","HUNTER","PALADIN","SHAMAN","ROGUE","DRUID"}) do
    code=cls
    for i=1,3 do assert(L.profile({tree=i}).tree==i) end
end
print("PASS · active trait groups, 27 profiles, manual overrides and empty trees")
C_Item={
    GetItemInfoInstant=function(id)return id,nil,nil,"INVTYPE_HEAD" end,
    GetDetailedItemLevelInfo=function(id)return id==1 and 28 or 30 end,
    GetItemStats=function(id)
        return ({
            ["item:1"]={ITEM_MOD_SPELL_POWER_SHORT=10,ITEM_MOD_STAMINA_SHORT=3},
            ["item:2"]={ITEM_MOD_STRENGTH_SHORT=16},
            ["item:3"]={ITEM_MOD_INTELLECT_SHORT=3},
        })[id]
    end,
}
GetInventoryItemID=function()return 3 end
GetNumQuestLogChoices=function()return 2 end
GetQuestLogChoiceInfo=function(i)return "Reward "..i,0,1,3,true,i end
local q={id=11}
code="WARLOCK"
L.rewards(q,nil,{profile=L.profile({tree=1})})
assert(q.best.id==1 and q.best.delta<0 and q.best.points>0)
code="WARRIOR"
local q2={id=11}
L.rewards(q2,nil,{profile=L.profile({tree=2})})
assert(q2.best.id==2 and q2.best.points>0)
code="PRIEST"
C_Item.GetItemStats=function(link)
    return ({["item:1"]={ITEM_MOD_SPELL_HEALING_DONE_SHORT=15},["item:2"]={ITEM_MOD_SPELL_SHADOW_DAMAGE_SHORT=10},
        ["item:3"]={ITEM_MOD_INTELLECT_SHORT=1}})[link]
end
for i=2,3 do
    local v={id=12}
    L.rewards(v,nil,{profile=L.profile({tree=i})})
    assert(v.best.id==i-1)
end
print("PASS · class and specialization can reverse the choice even at lower item level")
local function pin(x,kind,chance)
    return {map=2,x=x,y=.5,kind=kind or "turn",index=1,zone="Hills",name="Target",chance=chance}
end
local s={map=2,x=.5,y=.5,level=22,w=1000,h=800,linked=true}
local function plan()return L.plan(s,db,nil,100)end
local dropDB={GetItemDroprate=function(item,npc)assert(item==20 and npc==55)return {25,"questie"} end}
local mark={ObjectiveData={Type="item",Id=20},ObjectiveTargetId=55}
assert(L.dropChance(dropDB,mark)==25)
assert(not L.dropChance({},mark))
mark.ObjectiveData.spawnList={[55]={TooltipKey="m_55"},o_55={TooltipKey="o_55"}}
assert(L.dropChance(dropDB,mark)==25)
mark.AlreadySpawnedId="o_55"
assert(not L.dropChance(dropDB,mark))
assert(not L.dropChance(dropDB,{ObjectiveData={Type="monster",Id=20},ObjectiveTargetId=55}))
s.quests={{id=1,title="Hides",objectives={{text="Hide",type="item",numRequired=5,numFulfilled=2}},
    pins={pin(.51,"do",5),pin(.80,"do",25),pin(.52)}}}
local p=plan()
assert(p[1].pin.x==.8 and p[1].kills==12 and p[1].work==168)
assert(p[2].forecast and L.tripText(p[1]):match("25%.0%%"))
s.quests[1].pins[2].chance=nil
p=plan();assert(not p[1].kills and p[1].work==57)
print("PASS · 25% chance beats a nearby 5% farm, remaining quantity, absent rate fallback")
local function turn(id,x)
    return {id=id,title="Hand in",ready=true,pins={pin(x)}}
end
local jobs={}
local air=false
local navigated=false
local function defer(f)
    local cancelled=false
    jobs[#jobs+1]=function()if not cancelled then f()end end
    return function()cancelled=true end
end
C_Timer={After=function(_,f)defer(f)end}
local function drain()
    local n=0
    while #jobs>0 do n=n+1 assert(n<1000) table.remove(jobs,1)() end
end
local api={version=2,minor=18}
ShortestPathForever={API=api}
api.PlanRoute=function(owner,from,to,cb)
    assert(owner=="ForeverLantern" and (from=="player" or from.map==2))
    return defer(function()
        if to.x==.65 then return cb(nil,"unreachable") end
        local fly=air and from=="player" and to.x==.85
        cb({seconds=fly and 8 or 12,legs={{mode=fly and "flight" or "walk",text="via East",seconds=fly and 8 or 12}}})
    end)
end
api.WalkPath=function(owner,from,to,cb)
    return defer(function()
        local x=from=="player" and .5 or from.x
        local d=math.abs(x-to.x)*1000
        if x==.5 and to.x==.52 then d=1700 end
        cb({yards=d})
    end)
end
api.Navigate=function() navigated=true return true end
api.Cancel=function(owner)assert(owner=="ForeverLantern") navigated=false end
s.quests={turn(1,.52),turn(2,.85)}
p=plan()
assert(p[1].id==1 and not navigated)
drain()
p=plan()
assert(p[1].id==2 and p[1].trip.terrain and not navigated)
assert(p.summary.measured==2 and p.summary.flights==0)
L.forgetTravel()
s.quests={turn(1,.60),turn(2,.85)}
air=true
assert(plan()[1].id==1)
drain();p=plan()
assert(p[1].id==2 and p[1].trip.mode=="Flight" and p.summary.flights==1)
assert(L.tripText(p[1])=="Flight" and not navigated)
assert(L.navigate(p[1]) and navigated)
L.navigate(nil);assert(not navigated)
-- Newer providers can keep guidance visible through the interaction at a stop.
local held
api.NavigateRoute=function(owner,stops)
    if owner=="ForeverLantern" and #stops==1 then held=stops[1] end
    navigated=true
    return true
end
assert(L.navigate(p[1]) and navigated and held and held.hold)
assert(held.map==p[1].pin.map and held.x==p[1].pin.x and held.y==p[1].pin.y and held.title==p[1].title)
L.navigate(nil);assert(not navigated)
api.NavigateRoute=function() return false end
assert(L.navigate(p[1]) and navigated)
api.NavigateRoute=nil
L.navigate(nil);assert(not navigated)
L.forgetTravel()
s.quests={turn(1,.65)}
plan();drain();p=plan()
assert(p.summary.unknown==1 and not p[1].eta)
assert(not p[1].pin and L.tripText(p[1]):match("No path") and not L.navigate(p[1]) and not navigated)
s.quests[1].pins[2]=pin(.88)
p=plan()
assert(p[1].pin.x==.88 and not p[1].unreachable)
L.forgetTravel()
drain()
api.version=3
s.quests={turn(1,.52)}
assert(plan()[1].eta and not plan()[1].trip)
print("PASS · delayed mountain detour, flight changes order, explicit guidance only, no route and fallback")
