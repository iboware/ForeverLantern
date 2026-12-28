local L={}
local function load(name) assert(loadfile("addon/"..name..".lua"))("ForeverLantern",L) end
load("Spec") load("Travel") load("Rewards") load("Hunting") load("Learning") load("Route") load("Guide")
local function marker(x,k,i)
    return {map=2,x=x,y=.5,kind=k or "turn",index=i,name="Target",zone="A"}
end
local function turn(id,x,xp,loot)
    return {id=id,title="Route "..id,ready=true,xp=xp,loot=loot,pins={marker(x)}}
end
local s={map=2,level=22,x=.5,y=.5,w=1000,h=800,linked=true}
local d={mode="Fastest",later={}}
local function plan(mode)
    d.mode=mode or "Fastest"
    return L.plan(s,d,nil,100)
end
s.quests={turn(1,.6),turn(2,.39),turn(3,.9)}
local p=plan()
assert(p[1].id==2 and math.abs(p.summary.yards-620)<.1)
d.focus="1/turn/0";p=plan()
assert(p[1].id==1 and p.summary.yards>620)
d.focus=nil
s.quests={turn(1,.45,10,20),turn(2,.58,2500,0)}
assert(plan()[1].id==1)
assert(plan("XP")[1].id==2)
assert(plan("Items")[1].id==1)
s.quests[1].loot=0 s.quests[2].loot=35
assert(plan("Balanced")[1].id==2)
assert(plan("Items")[1].id==2)
s.quests[1].loot=nil s.quests[2].loot=nil
assert(plan("Items")[1].id==1)
print("PASS · nearest-neighbor trap (620 vs 820 yd), lock, XP, gear, combined and missing rewards")

s.quests={turn(1,.45,10,20),turn(2,.58,2500,0)}
s.quests[1].pins={} s.quests[2].pins={}
assert(plan("XP")[1].id==2 and plan("Items")[1].id==1 and plan().summary.unknown==2)

local function todo(id)
    return {id=id,title="Job",level=20,objectives={{text="A",numRequired=3,numFulfilled=2,type="monster"},{text="B"}},
        pins={marker(.80,"do",1),marker(.62,"do",1),marker(.72,"do",2),marker(.77)},xp=800}
end
local a=todo(1)
s.quests={a,turn(2,.74),{id=3,title="New",offer=true,pins={marker(.5,"accept")}}}
p=plan()
assert(#p==4 and p[1].index==1 and p[1].pin.x==.62 and p[2].index==2)
assert(p[3].id==2 and p[4].forecast and p[4].kind=="turn")
assert(p[1].work==14 and p[3].eta<p[4].eta)
assert(p.summary.xp==800 and p.summary.missing==1 and p.summary.turns==2)
d.later["1/do/2"]=200
p=plan();assert(#p==2 and not p[1].forecast and not p[2].forecast)
d.later={}
a.pins[3]=marker(.72,"do",3)
p=plan();assert(#p==3 and p.summary.unknown==1 and not p[3].forecast)
a.objectives[2].finished=true
p=plan();assert(p[3].forecast)
a.ready=true
p=plan();assert(#p==2 and not p[1].forecast and not p[2].forecast)
s.inst=9 s.wx=400 s.wy=400
local outside={map=3,x=.4,y=.4,kind="turn",inst=9,wx=400,wy=500}
s.quests={turn(1,.2)}
s.quests[1].pins={outside}
p=plan();assert(p[1].dist==100 and p.summary.mapped==1)
outside.inst=10;p=plan()
assert(p.summary.mapped==0 and p.summary.unknown==1 and not p[1].eta)
print("PASS · prerequisite order, alternate spawns, deferred/unknown goals, completed goals, cross-zone coordinates")

-- Compare the small-route result with independent brute force.
s.inst=nil
math.randomseed(7654)
local function optimal(jobs,x,y,used,depth)
    if depth>#jobs then return 0 end
    local best=math.huge
    for i,q in ipairs(jobs) do
        if not used[i] then
            local pt=q.pins[1]
            used[i]=true
            local dx,dy=(pt.x-x)*s.w,(pt.y-y)*s.h
            best=math.min(best,math.sqrt(dx*dx+dy*dy)+optimal(jobs,pt.x,pt.y,used,depth+1))
            used[i]=nil
        end
    end
    return best
end
for n=1,20 do
    s.quests={}
    for i=1,6 do
        local v=turn(i,math.random()) v.pins[1].y=math.random()
        s.quests[i]=v
    end
    p=plan()
    assert(math.abs(optimal(s.quests,.5,.5,{},1)-p.summary.yards)<.001)
end
print("PASS · 20 different six-stop routes agree with exhaustive reference")

s.quests={}
for i=1,25 do
    local v=todo(100+i)
    for _,pt in ipairs(v.pins) do pt.x,pt.y=math.random(),math.random() end
    s.quests[i]=v
end
d.focus="108/do/2"
local start=os.clock()
for i=1,30 do
    p=plan("Balanced")
    assert(#p==75 and p[1].key==d.focus)
    local done={}
    for _,v in ipairs(p) do
        if v.forecast then assert(done[v.id]==2)
        else done[v.id]=(done[v.id] or 0)+1 end
    end
end
print(("PASS · 25 quests, 75 stops, dependencies and lock, %.2f ms/plan in LuaJIT"):format((os.clock()-start)*1000/30))

-- Mock real Questie module shapes and the WoW reward APIs, including an
-- unusable high-rarity item and two mutually exclusive reward choices.
GetQuestLogRewardXP=function(id)if id==71 then return 1020 end end
GetNumQuestLogRewards=function(id) return 1 end
GetQuestLogRewardInfo=function(i,id)assert(id==71 or id==72) return "Ore",0,1,1,true,999,1 end
GetNumQuestLogChoices=function(id)return 3 end
GetQuestLogChoiceInfo=function(i,id)
    if i==1 then return "Forbidden plate",0,1,5,false,101 end
    if i==2 then return "Old ring",0,1,3,true,102 end
    return "Silk ring",0,1,2,true,103
end
C_Item={GetItemInfoInstant=function(it) return it,nil,nil,it~=999 and "INVTYPE_FINGER" or "" end,
    GetDetailedItemLevelInfo=function(it) return ({[102]=8,[103]=20,[11]=19,[12]=12})[it] end}
GetInventoryItemID=function(_,slot)return slot end
local modules={
    QuestXP={GetQuestLogRewardXP=function(self,id)return 800 end},
    QuestieDB={
        QueryQuestSingle=function(id,key)assert(key=="finishedBy")return {{55},{}} end,
        GetNPC=function(self,id)assert(id==55)return {name="Marin",spawns={[30]={{-1,-1},{74,50}}}} end
    },
    ZoneDB={GetUiMapIdByAreaId=function(self,a)if a==30 then return 2 end end},
    HBD={GetPlayerZonePosition=function()return .5,.5,2 end,GetZoneSize=function()return 1000,800 end,
          GetZoneCoordinatesFromWorldInstance=function(_,x,y)return x,y end},
    HBDPins={EnumerateRegisteredWorldMapIcons=function()
        return pairs({[{data={Id=71,Type="monster",Name="Wolf",ObjectiveIndex=1,ObjectiveData={}}}]={x=.65,y=.5}})
    end}
}
QuestieLoader={ImportModule=function(self,name)return modules[name] end}
Questie={API={isReady=true}}
C_QuestLog={GetNumQuestLogEntries=function()return 2,2 end,
    GetInfo=function(i)return {questID=i+70,title="Job "..i}end,
    GetQuestObjectives=function()return {{text="Wolves 1/2",numRequired=2,numFulfilled=1}}end}
C_Map={GetBestMapForUnit=function()return 2 end}
UnitClass=function()return "Warlock" end UnitLevel=function()return 22 end GetRealZoneText=function()return "A" end
load("World")
s=L.scan()
local q=s.quests[71]
assert(q.xp==1020 and s.quests[72].xp==800 and s.quests[72].estimated)
assert(q.best.id==103 and q.best.delta==8 and q.best.choice)
assert(q.loot==q.best.value+q.items[1].value and q.items[2].value==0)
p=plan()
assert(p[2].forecast and p[2].pin.name=="Marin" and p[2].pin.x==.74 and p[3].id==72)
print("PASS · actual API shapes, predicted hand-in, XP fallback, usable options, ring slots and no double-counting")

do
    local function task(id,level,x,hard)
        return {id=id,title="Quest "..id,level=level,hard=hard,xp=9999,loot=999,
            objectives={{text="Defeat target",type="monster"}},pins={marker(x,"do",1)}}
    end
    local hero={level=16,map=2,x=.5,y=.5,w=1000,h=800,total=4,linked=true}
    local cfg={later={}}
    local safe,high,elite,group=task(1,17,.92),task(2,20,.501),task(3,12,.502,"Elite"),task(4,22,.503,true)
    safe.xp,safe.loot=5,1
    high.timer=12
    hero.quests={safe,high,elite,group}
    for _,mode in ipairs({"Fastest","XP","Items","Balanced","Log only","Explore","Solo"}) do
        cfg.mode=mode
        local path=L.plan(hero,cfg,"2/do/1",1,high.pins[1],3)
        assert(#path==1 and path[1].id==1 and #path.held==3,mode)
        assert(path.held[1].risk=="High level" and path.held[2].risk=="Elite" and path.held[3].risk=="Group")
    end
    cfg.mode="Fastest"
    cfg.focus="3/do/1"
    assert(L.plan(hero,cfg,nil,1)[1].risk=="Elite")
    cfg.focus=nil
    hero.quests={high,elite,group}
    local path=L.plan(hero,cfg,nil,1)
    assert(#path==0 and #path.held==3)
    hero.level=19
    assert(L.plan(hero,cfg,nil,1)[1].id==2)
    hero.quests={turn(6,.51,50)}
    hero.quests[1].level,hero.quests[1].hard=22,"Elite"
    assert(L.plan(hero,cfg,nil,1)[1].kind=="turn")
    local mob=marker(.501,"do",1)
    mob.elite,mob.chance=true,100
    safe.pins[1].chance=1
    safe.pins[2]=mob
    hero.quests={safe}
    assert(L.plan(hero,cfg,nil,1)[1].pin==safe.pins[1])
    mob.index=2
    safe.objectives[2]={text="Boss"}
    safe.pins[3]=marker(.51)
    path=L.plan(hero,cfg,nil,1)
    assert(#path==1 and path.held[1].index==2 and path.summary.turns==0)
    print("PASS · solo limit across modes, timers, locks, level-up, mixed targets and hand-ins")
end
