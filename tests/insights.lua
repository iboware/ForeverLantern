local now,level,xp,cap,speed=100,11,950,1000,7
function GetTime() return now end
time=GetTime
function UnitLevel() return level end
function UnitXP() return xp end
function UnitXPMax() return cap end
function UnitClass() return "Warlock","WARLOCK" end
function GetUnitSpeed() return speed,7 end
function GetRealZoneText() return "Test" end
C_Map={GetBestMapForUnit=function() return 2 end}
C_QuestLog={
    GetQuestTimers=function() return {{questID=55,questTimer=100},{questID=2,questTimer=15}} end,
    GetNumQuestLogEntries=function() return 2 end,
    GetInfo=function(i) return {questID=i,title="Test "..i,level=i==1 and 6 or 11} end,
    ReadyForTurnIn=function() return true end,
}
local L={}
for name in io.lines("addon/ForeverLantern.toc") do
    if name:match("%.lua$") and name~="Window.lua" and name~="Link.lua" then
        assert(loadfile("addon/"..name))("ForeverLantern",L)
    end
end
local db={later={},mode="XP"}
L.db=db
local function pin(x,kind,i)
    return {map=2,x=x,y=.5,kind=kind or "turn",index=i}
end
local s=L.scan()
s.x,s.y,s.w,s.h,s.linked=.5,.5,1000,1000,true
local a,b=s.quests[1],s.quests[2]
assert(s.xpLeft==50 and not a.timer and b.timer==15 and b.expires==115)
a.pins,b.pins={pin(.51)},{pin(.64)}
a.xp,b.xp=100,80
local function plan() return L.plan(s,db,"1/turn/0",now) end
local route=plan()
assert(route[1].id==2 and route[1].slack<0 and route[2].payout==80 and route[2].atLevel==12)
assert(route.summary.xp==160 and route.summary.estimate)
assert(L.payout(s,5,80,50)==60 and L.payout(s,1,50,50)==50)
db.focus="1/turn/0"
assert(plan()[1].id==1)
db.focus=nil
b.timer,b.ready=180,false
b.objectives={{text="One"},{text="Two"}}
b.pins={pin(.62,"do",1),pin(.66,"do",2),pin(.64)}
for i=3,10 do
    s.quests[i]={id=i,title="More",ready=true,pins={pin(.5+i/1000)},xp=200}
end
s.quests[8].timer=240
route=plan()
assert(route[1].id==2 and route[2].id==2 and route[3].forecast and route[4].id==8)
assert(route[1].slack==route[3].slack and route[1].slack>0)
db.later["2/do/1"]=now+30
assert(not plan()[1].slack)
db.later={}
print("PASS · timed objectives, deadline slack, locks and one-level XP scaling")

local posX,posY=.5,.5
s.hbd={GetPlayerZonePosition=function() return posX,posY,2 end}
local target=pin(.6)
local function walk(dx,dy,n)
    for i=1,n do
        now=now+1
        posX,posY=posX+dx,posY+dy
        L.traceTravel(s,{key="a",pin=target,dist=100},true)
    end
end
walk(0,0,1) walk(0,.01,5) walk(.01,0,10) walk(0,-.01,4)
local seconds,trip=L.travelCost(s,s,target)
assert(trip and trip.learned and math.abs(seconds-200/7)<.01)
assert(not L.travelCost(s,target,s))
db.learning=false L.prepareTravel(s)
assert(not L.travelCost(s,s,target))
db.learning=true L.prepareTravel(s)
assert(L.travelCost(s,s,target))
L.resetSamples(db)
assert(not L.travelCost(s,s,target))
ShortestPathForever={API={version=2,minor=18,PlanRoute=function(owner,from,to,cb)
    cb({seconds=90,legs={{mode="teleport",text="Use Hearthstone",seconds=10},
        {mode="boat",seconds=30},{mode="zeppelin",seconds=30},{mode="flight",seconds=20}}})
    return function() end
end}}
local remote={x=.5,y=.8,map=3}
L.prepareTravel(s)
L.requestTrip(s,s,remote,1) L.flushTravel(s)
seconds,trip=L.travelCost(s,s,remote)
assert(seconds==90 and trip.via=="Hearthstone > Boat > Zeppelin > Flight" and trip.flight)
assert(#trip.segments==4 and trip.segments[2].seconds==30)
L.requestTrip(s,target,remote,1) L.flushTravel(s)
assert(not L.travelCost(s,target,remote),"a later leg cannot spend a player cooldown")
remote.kind="turn"
local cross={x=.5,y=.5,map=2,level=11,w=1000,h=1000,quests={
    [1]={id=1,title="Nearby",ready=true,pins={target}},
    [2]={id=2,title="Across",ready=true,pins={remote}}
}}
db.focus="1/turn/0"
local pending=L.plan(cross,db,nil,now)
assert(pending[1].eta and not pending[2].eta and not pending.summary.seconds)
db.focus=nil
print("PASS · mixed transport, cooldown protection and directed terrain observations")

C_Item={GetItemStats=function() return {ITEM_MOD_INTELLECT_SHORT=10} end}
function GetInventoryItemID(_,slot) return slot==1 and 42 or 17 end
local function profile() return L.profile(db) end
local key="INTELLECT"
local function weight() return profile().weights[key] end
local base=weight()
local reward={items={{id=42,usable=true,points=1,choice=true}}}
L.watchReward(db,profile(),reward)
L.equippedReward(db,2)
assert(weight()==base)
L.equippedReward(db,1) L.equippedReward(db,1)
assert(weight()==base*1.05)
for i=1,10 do assert(L.gearFeedback(db,profile(),42,1)) end
assert(weight()==base*1.35)
db.learning=false
assert(weight()==base and not L.gearFeedback(db,profile(),42,-1))
db.learning=true
assert(L.setStat(db,profile(),key,0) and weight()==0)
assert(not L.gearFeedback(db,profile(),42,-1) and not L.setStat(db,profile(),key,11))
local tree=profile().tree
db.tree=tree%3+1
assert(not profile().custom[key] and not profile().learned[key])
db.tree=tree
L.resetSamples(db)
assert(weight()==0 and L.setStat(db,profile(),key,nil) and weight()==base)
L.watchReward(db,profile(),reward)
now=now+121
L.equippedReward(db,1)
assert(weight()==base)
print("PASS · equipment confirmation, vote limits, per-spec overrides and reset")

L.resetSession()
L.sessionTick(false)
local goal={id=2,key="2/do/1",index=1,kind="do",eta=10}
L.trackETA(s,goal)
now=now+5 L.sessionTick(true)
goal.eta=2 L.trackETA(s,goal)
now=now+10 level,xp,cap,speed=12,50,1200,0
L.sessionTick(false)
b.objectives[1].finished=true
L.trackETA(s,{id=1,key="1/turn/0",kind="turn",eta=8})
now=now+5 L.sessionTurn(1) L.sessionTick(false)
local m=L.sessionStats()
assert(m.elapsed==20 and m.travel==5 and m.combat==10 and m.idle==5)
assert(m.xp==100 and m.rate==18000 and m.turns==1)
assert(m.n==2 and m.mae==4 and m.errorPct==40)
b.objectives[1].finished=false
L.trackETA(s,goal) L.stopClock()
now=now+2 b.ready=true L.trackETA(s,nil)
assert(L.sessionStats().n==2)
L.resetSession()
assert(L.sessionStats().xp==0 and not L.sessionStats().mae)
print("PASS · session XP rollover, activity split, frozen ETA and cancelled steps")
