local L={}
local data,pointers,done,blocked,mods={},{},{},{},{}
Questie={db={char={complete=done}}}
QuestieLoader={ImportModule=function(_,name) return mods[name] end}
GetTime=function() return 100 end
time=GetTime
UnitFactionGroup=function() return "Horde" end
local fetches=0
local api={
    QuestPointers=pointers,
    GetQuest=function(id) fetches=fetches+1 return data[id] end,
    IsDoable=function(id) return not blocked[id] end,
    IsDoableVerbose=function() return "Needs reputation" end,
    IsDungeonQuest=function(id) return data[id] and data[id].dungeon end,
    GetNPC=function(_,id)
        if id==10 then return {name="Innkeeper",spawns={[1]={{60,50}}},friendlyToFaction="H"} end
    end,
    QueryQuestSingle=function(id,k) return data[id] and data[id][k] end,
}
mods.QuestieDB=api
mods.ZoneDB={GetUiMapIdByAreaId=function(_,id)return 10+id end,GetZoneName=function(id)return "Zone "..id end}
mods.QuestiePlayer={HasRequiredClass=function(mask)return mask~=32 end}
mods.QuestXP={GetQuestLogRewardXP=function(_,id)return id*10 end}
for name in io.lines("addon/ForeverLantern.toc") do
    if name:match("%.lua$") and name~="Window.lua" and name~="Link.lua" then
        assert(loadfile("addon/"..name))("ForeverLantern",L)
    end
end
local function quest(id,name,level,zone)
    pointers[id]=true
    data[id]={name=name,questLevel=level or 11,zoneOrSort=zone or 1,startedBy={{10}}}
    return data[id]
end
local function active(id,ready)
    return {id=id,title=data[id].name,ready=ready,level=11,
        objectives={{text="Bring hide",type="item",numRequired=2,numFulfilled=1}},
        pins={{map=11,x=.75,y=.5,kind="do",index=1,npc=25,item=50,chance=25},
              {map=11,x=.82,y=.5,kind="turn",name="Ranger"}}}
end
local function state(q)
    return {map=11,x=.5,y=.5,level=11,w=1000,h=800,total=1,linked=true,quests=q or {}}
end
local db={later={},mode="Fastest",savedQuests={[2]="Wolf [Hide]"}}
L.db=db
quest(1,"Hungry Wolf")
quest(2,"Wolf [Hide]",12,2).dungeon=true
quest(3,"Wolf",23)
quest(4,"Wolf",11).requiredClasses=32
quest(5,"Hidden Wolf",12).isHidden=true
for id=1000,1399 do quest(id,"Scout "..id) end
done[2]=true
local function search(text,scope,filters)
    local co=L.finderSearch(state({[1]=active(1)}),db,text,scope or "All",filters or {})
    local n=0
    while true do
        local ok,results,indexed=coroutine.resume(co)
        assert(ok,results)
        if coroutine.status(co)=="dead" then return results,n,indexed end
        n=n+1 assert(n<100)
    end
end
local found,n=search("  wOLf  ")
assert(n>=5 and found[1].id==3 and fetches==0)
assert(search("[hide]")[1].id==2)
assert(#search("wolf","In log")==1 and #search("wolf","Done")==1)
assert(#search("","Saved")==1 and #search("")==2)
assert(search("wolf","All",{dungeon=true,level=true})[1].id==2)
assert(#search("wolf","All",{dungeon=true,zone=true})==0)
assert(#search("#1001")==1 and search("1001")[1].id==1001)
assert(#search("unknown")==0 and #search("4")==0)
mods.QuestieDB=nil
local localOnly,_,indexed=search("wolf","In log")
assert(not indexed and #localOnly==1 and localOnly[1].id==1)
mods.QuestieDB=api
print("PASS · batched literal search, ID, log fallback, character filters, favorites and completion")

local target=quest(20,"Final report")
target.preQuestGroup={21,22}
target.nextQuestInChain=30
quest(21,"Road to town").preQuestSingle={23,24}
quest(22,"The last mile")
quest(23,"A first step")
quest(24,"Another path")
quest(30,"Return tomorrow").nextQuestInChain=20
blocked[20],blocked[21]=true,true
done[22]=true
local c=L.finderChain(state(),20)
assert(#c.following==1 and c.following[1].id==30 and c.action.id==23)
assert(L.finderReward(c.root).xp==200)
local s=state({[24]=active(24)})
c=L.finderChain(s,20)
assert(c.action.id==24,"prefer the accepted alternative")
done[24]=true
c=L.finderChain(state(),20)
assert(not c.action,"satisfied alternatives must not be repeated")
blocked[21]=nil
c=L.finderChain(state(),20)
assert(c.action.id==21 and L.finderStep(state(),c.action).pin.x==.6)
s=state() s.full=true
assert(not L.finderStep(s,c.action))
done[21]=true
assert(L.finderChain(state(),20).reason=="Needs reputation")
quest(40,"Loop").preQuestGroup={41}
quest(41,"Loop 2").preQuestSingle={40}
blocked[40],blocked[41]=true,true
c=L.finderChain(state(),40)
assert(c.partial and not c.action)
quest(42,"Too early").requiredLevel=45
assert(L.finderChain(state(),42).reason=="Requires level 45")
quest(43,"Letter").startedBy={nil,nil,{98}}
local none,why=L.finderStep(state(),L.finderChain(state(),43).action)
assert(not none and why:match("item #98"))
print("PASS · AND, OR, character eligibility, live prerequisites, XP, loops, level, full log and item starters")

blocked[20]=nil
db.chainGoal=20
local other=active(1,true)
other.pins[2].x=.501
local function route(q)
    q[1]=other
    return L.chainRoute(state(q),db,nil,100)
end
assert(route({})[1].kind=="accept")
for _,mode in ipairs({"Fastest","XP","Items","Balanced","Explore","Solo"}) do
    db.mode=mode
    local path=route({[20]=active(20)})
    assert(path[1].id==20 and path[1].kind=="do" and not path[1].forecast and not db.focus)
    assert(path[1].chance==25 and path[1].kills==4)
    path=route({[20]=active(20,true)})
    assert(path[1].id==20 and path[1].kind=="turn")
end
local elite=active(20)
elite.hard="Elite"
local paused=route({[20]=elite})
assert(not paused[1] and paused.chainHint=="Chain paused · Elite" and db.chainGoal==20)
local manual=L.finderStep(state({[20]=elite}),{active=true,logged=elite,id=20},paused)
assert(manual.risk=="Elite" and manual.pin)
db.later["20/do/1"]=500
assert(route({[20]=active(20)}).chainHint)
done[20]=true
assert(not route({}) and db.chainGoal==nil)
print("PASS · pickup, focused objectives, delivery, deferral and completion across all six planning modes")
