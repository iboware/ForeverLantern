local L={}
for line in io.lines("addon/ForeverLantern.toc") do
    if line:match("%.lua$") and line~="Window.lua" and line~="Link.lua" then
        assert(loadfile("addon/"..line))("ForeverLantern",L)
    end
end
local now=100
function GetTime() return now end
time=GetTime
local db={later={},mode="XP"}
L.db=db
local function pin(x,map,npc)
    return {map=map,x=x/10000,y=.5,wx=x,wy=500,inst=1,kind="do",npc=npc,index=1}
end
local s=pin(1000,1)
s.level,s.w,s.h,s.linked,s.quests,s.freeSlots=10,10000,3000,true,{},3
local icons,quests,values,complete={}, {}, {}, {}
local function add(id,x,map,xp)
    local info=quests[id] or {Id=id,level=10,name="Quest "..id}
    local data={Type="available",Id=id,QuestData=info,Name="NPC "..id}
    local icon={data=data}
    icons[icon]={uiMapID=map,instanceID=1,x=x,y=500,mapX=x/10000,mapY=.5}
    quests[id],values[id]=info,xp
    return icon
end
local requirements={{field="preQuestSingle",isMet=false}}
local modules={
    QuestieDB={
        IsDoable=function(id) return id~=42 end,
        GetNextQuestInChain=function(id) return quests[id].nextQuestInChain end,
        IsDoableVerbose=function() return "Blocked",true,7,requirements end,
        IsGroupQuest=function(id) return id==43 end,
        DoableStates={NO_PREQUESTSINGLE=7,NO_PREQUESTGROUP=11},
        GetQuest=function(id) return quests[id] end
    },
    QuestXP={GetQuestLogRewardXP=function(_,id) return values[id] end},
    HBDPins={EnumerateRegisteredWorldMapIcons=function() return pairs(icons) end},
}
QuestieLoader={ImportModule=function(_,m) return modules[m] end}
Questie={}
C_Map={GetMapInfo=function(id) return {name="Zone "..id} end}
C_QuestLog={IsQuestFlaggedCompleted=function(id) return complete[id] end}
s.hbd={}
add(1,1070,1,300)
add(2,1700,2,320)
add(2,1750,2,320)
add(3,1750,2,320)
add(40,1001,1,9999).hidden=true
add(41,1002,1,9999).data.StarterType="Object"
add(42,1003,1,9999)
add(43,1004,1,9999)
add(44,1005,1,9999)
complete[44]=true
add(45,1006,1,9999)
quests[45].requiredLevel=11
add(46,1007,1,nil)
add(47,1008,1,9999)
db.later["47/accept/0"]=150
local steps={{kind="turn",pin=pin(1100,1),eta=20,quest={xp=100}}}
steps.summary={mapped=1,seconds=20,missing=0,unknown=0,xp=100}
local function zones() return L.progression(s,steps).zones end
local z=zones()
assert(#z==2 and z[1].map==1 and z[1].xp==300 and z[2].xp==640 and #z[2].picks==2)
assert(z[1].after==1 and z[1].combined>z[1].rate)
assert(L.progression(s,steps).current==18000)
steps.summary.unknown=1
assert(not L.progression(s,steps).current)
quests[2].nextQuestInChain=4
quests[2].finishedBy={{10}}
quests[4]={Id=4,level=10,name="Follow-up",startedBy={{10}},preQuestSingle={2}}
values[4]=1200
z=zones()
assert(z[1].map==2 and z[1].xp==1520 and #z[1].chains==1 and z[1].first.distance==700)
steps[1].id=2
assert(L.progression(s,steps).unlocks[1].title=="Follow-up")
steps[1].id=nil
modules.ZoneDB={GetUiMapIdByAreaId=function() return 2 end}
modules.QuestieDB.GetNPC=function() return {spawns={[1]={{50,50}}}} end
s.hbd.GetWorldCoordinatesFromZone=function() return 12000,500,1 end
assert(zones()[1].map==1,"a distant hand-in should reduce XP per hour")
modules.ZoneDB=nil
requirements[2]={field="requiredClasses",isMet=false}
assert(zones()[1].map==1)
requirements[2]=nil
quests[4].startedBy={{9}}
assert(zones()[1].map==1)
s.freeSlots=1
assert(zones()[2].xp==320)
s.full=true
assert(#zones()==0 and L.progression(s,steps).reason:find("slot"))
s.full=false
local travel=L.travelCost
L.travelCost=function(_,_,p) if p.map==1 then return nil,{blocked=true} end end
assert(#zones()==1 and zones()[1].map==2)
L.travelCost=travel
local across=add(50,3400,3,2000)
icons[across].instanceID=2
assert(#zones()==2)
local callback
ShortestPathForever={API={version=2,minor=18,PlanRoute=function(_,from,to,cb)
    if to.map==3 then callback=cb else cb({seconds=10,legs={}}) end
    return function() end
end}}
assert(#zones()==2)
L.pumpTravel() L.pumpTravel()
assert(callback and #zones()==2)
callback({seconds=120,legs={{mode="zeppelin",seconds=120}}})
local acrossPlan=zones()
assert(#acrossPlan==3 and acrossPlan[1].first.via=="Zeppelin")
s.quests[51]={timer=100}
assert(#zones()==0 and L.progression(s,steps).reason:find("timed"))
s.quests[51]=nil
L.forgetTravel()
ShortestPathForever=nil
L.prepareTravel(s)
icons[across]=nil
print("PASS · remote zone waits for confirmed transport and yields to active timers")
Questie=nil
assert(#zones()==0 and next(s.quests)==nil and not db.focus)
print("PASS · zone comparison, chain eligibility, direct pickup, exclusions, capacity, blocked travel and route prefix")

local plates={}
C_NamePlate={GetNamePlates=function() return plates end}
function GetCVarBool() return true end
function UnitGUID() return "Creature-0-1-2-3-99-9" end
function UnitIsDead(unit) return unit=="target" end
s.hbd.GetUnitWorldPosition=function() return 1000,500,1 end
s.hbd.GetPlayerWorldPosition=function() return s.wx,s.wy,s.inst end
local a,b=pin(1000,1,99),pin(1070,1,99)
s.quests[5]={id=5,title="Test",pins={a,b},objectives={{type="monster",numRequired=2}}}
local function scan() L.watchObjectives(s) end
local function plan() return L.plan(s,db,"5/do/1",now,a)[1] end
local function cycle(away)
    plates={}
    scan()
    L.huntDeath(db,99)
    assert(plan().pin==b)
    for i=1,10 do
        now=now+4
        s.wx=away and i==3 and 1200 or 1000
        if i==10 then plates={{namePlateUnitToken="nameplate1"}} end
        scan()
    end
    assert(plan().pin==a and L.huntWait(db,a,0)==0)
end
cycle(true)
assert(not db.samples)
cycle(false) cycle(false)
assert(db.samples.returns[99].n==2 and db.samples.returns[99].sum==80)
L.huntDeath(db,99)
assert(L.huntWait(db,a,7)==33 and L.huntWait(db,a,41)==0)
assert(L.huntWait(db,pin(1000,1,100),0)==0)
assert(L.observedText(db,a):find("40s to return"))
s.quests[5].pins={a}
assert(plan().wait==40 and plan().eta==68 and L.tripText(plan()):find("Recently cleared"))
db.learning=false
scan()
assert(plan().wait==0 and not L.observedText(db,a))
db.learning=true
scan()
L.huntLoot(db,99)
assert(L.huntWait(db,a,0)==20)
L.resetSamples(db)
assert(not db.samples and L.huntWait(db,a,0)==0)
print("PASS · cleared area, alternative spawn, continuous observation, learned delay, expiry, loot fallback and reset")

local cash=50
function GetMoney() return cash end
local due={{source="Listed",cost=100},{source="Listed",cost=60},{source="Listed"},{source="Check requirements",cost=1}}
local near={pin=pin(1100,1)}
local gear={usable=true,name="Boots",points=4,value=10}
steps[1].quest={money=110,items={gear}}
local function budget() return L.economy(s,steps,near,due) end
local p=budget()
assert(p.afford==0 and p.short==110 and p.count==2 and p.after==1 and p.extra==0 and p.gear==gear)
cash=100
assert(budget().afford==1)
cash=160
assert(budget().afford==2 and budget().after==1)
gear.points=-1
assert(budget().after==0 and not budget().gear)
steps[1].kind="do"
cash=0
assert(not budget().after and budget().afford==0)
due[1].cost=0
assert(budget().afford==1)
assert(L.economy(s,steps,nil,due).after==nil)
GetMoney=nil
assert(not budget().money)
print("PASS · combined budget, missing prices, free ranks, delayed payouts, gear score and trainer detour")
