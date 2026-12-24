local L={}
for _,file in ipairs({"Spec","Travel","Rewards","Hunting","Learning","Route","Guide","World","Trainer"}) do
    assert(loadfile("addon/"..file..".lua"))("ForeverLantern",L)
end
local s={map=2,level=11,x=.51,y=.5,w=1000,h=800,linked=true,quests={}}
local d={mode="Fastest",later={},metric=true}
L.db=d
local function pin(x) return {map=2,x=x,y=.5,kind="turn"} end
local function close(x,y) assert(math.abs(x-y)<1e-6,tostring(x).." vs "..tostring(y)) end
for i,x in ipairs({.45,.55}) do
    s.quests[i]={id=i,ready=true,title="Job",pins={pin(x)}}
end
local function plan(key,p) return L.plan(s,d,key,120,p) end
local k="1/turn/0"
assert(plan()[1].id==2)
local route=plan(k)
assert(route[1].id==1)
close(route[1].eta,60/7+6)
d.steady=false
assert(plan(k)[1].id==2)
d.steady=true
s.x=.55
route=plan(k)
assert(route[1].id==2)
close(route[1].eta,6)
s.x=.51
d.focus="2/turn/0"
assert(plan(k)[1].id==2)
d.focus=nil
d.later[k]=130
assert(plan(k)[1].id==2)
d.later={}
local a,b=s.quests[1].pins[1],s.quests[2].pins[1]
s.quests[1].pins={a,b}
s.quests[2]=nil
for _,mode in ipairs({"Fastest","Balanced","Items","XP","Explore","Solo"}) do
    d.mode=mode
    assert(plan(k,a)[1].pin==a and plan(k)[1].pin==b)
    s.x=.54
    assert(plan(k,a)[1].pin==b)
    s.x=.51
end
d.mode="Fastest"
s.quests[1].pins={b}
assert(plan(k,a)[1].pin==b)
print("PASS · steady step and spawn selection, physical ETA, lock, defer and missing pin")

local now,dead,group,guid,secret=0,false,false
local function creature(id,n) return "Creature-0-1-2-3-"..id.."-"..n end
function GetTime() return now end
time=GetTime
function UnitGUID() return guid end
function UnitIsDead() return dead end
function IsInGroup() return group end
function issecretvalue(v) return secret~=nil and v==secret end
local p=pin(.51)
p.npc,p.item,p.kind,p.chance=55,20,"do",25
s.quests={{id=1,title="Hides",pins={p},objectives={{type="item",numRequired=3}}}}
L.watchObjectives(s)
local function event(e) L.learnEvent(d,e,"target") end
local function fight(seconds,change)
    dead=false
    event("PLAYER_REGEN_DISABLED")
    now=now+seconds
    if change then guid=change event("PLAYER_TARGET_CHANGED") end
    dead=true
    event("UNIT_HEALTH")
    event("PLAYER_REGEN_ENABLED")
end
guid=creature(55,0)
group=true fight(5) group=false
secret=guid fight(6) secret=nil
fight(7,creature(55,1))
fight(121)
d.hidden=true fight(8) d.hidden=false
assert(not d.samples)
for i=1,3 do
    guid=creature(55,i)
    fight(8)
    if i<3 then assert(plan()[1].work==168) end
end
assert(d.samples.kills[55].n==3)
local rows={}
function GetNumLootItems() return #rows end
function GetLootSlotLink(i) return rows[i].link end
function GetLootSourceInfo(i) return unpack(rows[i]) end
event("LOOT_READY")
rows={{guid,1}}
event("LOOT_READY")
rows={{guid,1,link="item:20"}}
secret=guid event("LOOT_READY") secret=nil
group=true event("LOOT_READY") group=false
assert(not d.samples.drops)
rows={{creature(55,1),2,creature(55,2),1,link="item:20"},
      {creature(55,1),1,creature(55,3),1,creature(55,4),1,link="item:99"}}
event("LOOT_READY") event("LOOT_READY")
local r=d.samples.drops["55/20"]
assert(r.n==4 and r.sum==2 and not plan()[1].drops)
rows={{creature(55,5),1,link="item:99"}}
event("LOOT_READY")
local step=plan()[1]
assert(step.drops==5 and step.times==3 and p.chance==25)
close(step.chance,500/17)
close(step.work,3*17/5*(14*4+24)/7)
assert(L.tripText(step):find("5 loot checks",1,true))
assert(L.observedText(d,p):find("8.0s/kill (3) · 40.0% drop (5 checks)",1,true))
s.zone,s.class="Glades","Warlock"
assert(not L.context(s,{step}):find("Observed"))
d.learning=false
fight(10)
assert(plan()[1].work==168 and d.samples.kills[55].n==3)
d.learning=true
p.chance=nil
close(plan()[1].chance,300/7)
for i=1,50 do guid=creature(55,i+10) fight(10) end
assert(d.samples.kills[55].n==40)
L.resetSamples(d)
event("LOOT_READY")
assert(not d.samples and not plan()[1].times)
print("PASS · solo timing, multi-source loot, duplicates, partial data, blending, pause, reset and cap")

local modules={
    Townsfolk={GetClassTrainers=function() return {WARLOCK={2126,5520,5,6,7}} end},
    QuestieDB={GetNPC=function(_,id)
        return {name="Trainer "..id,friendlyToFaction=id==5 and "A" or "H",
            spawns={[9]={{(id==2126 or id==5520) and 51 or 46+id,50}}}}
    end},
    ZoneDB={GetUiMapIdByAreaId=function(_,id) return id end},
    HBD={GetZoneDistance=function(_,map,x,y,map2,x2,y2)
        assert(map==2 and map2==9)
        return math.abs(x2-x)*1000
    end},
}
QuestieLoader={ImportModule=function(_,name) return modules[name] end}
Questie={}
function UnitClass() return "Warlock","WARLOCK" end
function UnitFactionGroup() return "Horde" end
local nearest=L.nearestTrainer(s)
assert(nearest.id==6 and nearest.pin.map==9 and L.location(nearest):match("9 m"))
Questie=nil
assert(not L.nearestTrainer(s))
Questie={}
Enum={SpellBookSpellBank={Player=0}}
local book={{itemType=1,name="Corruption",spellID=172,subName="Rank 1"},
            {itemType=2,name="Future",spellID=999}}
C_SpellBook={GetNumSpellBookSkillLines=function() return 1 end,
    GetSpellBookSkillLineInfo=function() return {numSpellBookItems=#book,itemIndexOffset=0} end,
    GetSpellBookItemInfo=function(i) return book[i] end}
C_Spell={GetSpellName=function(id) return ({[172]="Corruption",[755]="Health Funnel",[689]="Drain Life"})[id] end,
    GetSpellLevelLearned=function(id) return ({[172]=4,[999]=16})[id] or 0 end}
assert(L.lessonPrice(0)=="Free" and L.lessonPrice(nil)=="—")
assert(L.lessonPrice(10)=="10c" and L.lessonPrice(100)=="1s" and L.lessonPrice(10203)=="1g 2s 3c")
assert(L.lessonIcon({name="Unknown"}):match("QuestionMark"))
local due,nextUp=L.lessons(d,11)
assert(#due==0 and #nextUp==3 and nextUp[1].level==12 and nextUp[1].source=="Estimate")
guid=creature(6,1)
local services={{"Health Funnel","available",nil,12,"Rank 1"},{"Corruption","Rank 2","unavailable"}}
function GetNumTrainerServices() return #services end
function GetTrainerServiceInfo(i) return unpack(services[i],1,5) end
function GetTrainerServiceLevelReq() return 14 end
function GetTrainerServiceCost() return 250 end
assert(L.readTrainer(d)==6)
due,nextUp=L.lessons(d,12)
assert(#due==1 and due[1].name=="Health Funnel" and due[1].source=="Listed" and due[1].cost==250)
assert(#nextUp==3 and nextUp[1].rank==2)
local handle,alert,visit,busy
function CreateFrame() return {RegisterEvent=function()end,SetScript=function(_,_,f) handle=f end} end
function InCombatLockdown() return busy end
C_Timer={After=function(_,fn) fn() end}
L.scan=function() return s end
L.registerTrainer(function(kind) visit=kind end)
local output=print
print=function(t) alert=t end
busy=true handle(nil,"PLAYER_LEVEL_UP",12)
assert(not alert)
busy=false handle(nil,"PLAYER_REGEN_ENABLED")
assert(alert:match("Health Funnel") and alert:match("Trainer 6"))
d.reminders=false alert=nil
handle(nil,"PLAYER_LEVEL_UP",13)
assert(not alert)
print=output
services[1][2]="used"
book[3]={itemType=1,name="Health Funnel",spellID=755,subName="Rank 1"}
guid=creature(5520,1) handle(nil,"TRAINER_SHOW")
assert(visit=="pet" and d.lessons["Health Funnel#1"])
visit=nil
guid=creature(400,1) handle(nil,"TRAINER_SHOW")
assert(not visit)
guid=creature(6,1) handle(nil,"TRAINER_UPDATE")
assert(visit=="class" and not d.lessons["Health Funnel#1"] and #L.lessons(d,12)==0)
print("PASS · friendly trainer, ranks, observed and estimated spells, deferred level alerts and learning")

-- Cross-category isolation, both trainer signatures, filters, learned rows
-- and per-character choices. No Questie or trainer NPC for Beast Training.
local fresh={lessons={["Legacy#1"]={name="Legacy",rank=1,available=true,level=2,cost=200}}}
local original=Questie
Questie=nil
local actual=0
C_Trainer={GetTrainerType=function() return actual end}
Enum.TrainerType={General=0,Tradeskills=2,Pet=3}
function GetTrainerServiceTypeFilter(kind) return kind~="unavailable" end
function GetTrainerServiceSkillReq(i) if i==1 and actual==2 then return "Alchemy",55 end end
function SetTrainerServiceTypeFilter() error("must not change filters") end
function BuyTrainerService() error("must not purchase") end
local function read(npc,typeID,expected,rows)
    guid=npc and creature(npc,1)
    actual,services=typeID,rows
    local id,kind=L.readTrainer(fresh)
    assert(id==(npc or true) and kind==expected)
    return L.lessons(fresh,12,kind)
end
local weapon=read(11865,0,"weapon",{{"Daggers","available",nil,0,""}})
assert(#weapon==1 and weapon[1].name=="Daggers")
local pet=read(nil,3,"pet",{{"Bite","available",nil,2,"Rank 1"}})
assert(#pet==1 and pet[1].points and pet[1].cost==250)
local prof,up,trained,cat=read(27,2,"profession",{
    {"Minor Potion","available",nil,1,""},
    {"Elixir","unavailable",nil,16,""},
    {"Elixir","unavailable",nil,24,"Rank 2"},
    {"Alchemy","used",nil,0,"Apprentice"},
    {"Alchemy","used",nil,0,"Journeyman"},
})
assert(#prof==1 and prof[1].skill=="Alchemy" and prof[1].skillRank==55)
assert(cat.filtered and #up==2 and #trained==2)
L.toggleLesson(fresh,"profession",prof[1].key)
assert(L.lessons(fresh,12,"profession")[1].skipped)
assert(not L.lessons(fresh,12,"weapon")[1].skipped)
local budget=L.economy({}, {},nil,{prof[1],pet[1]})
assert(budget.total==250)
assert(L.economy({}, {},nil,L.lessons(fresh,12,"profession")).total==0)
prof,up,trained=read(27,2,"profession",{{"Minor Potion","used",nil,0,""}})
assert(#prof==0 and #trained==3 and not next(cat.skip))
local current,_,learned=read(4565,0,"class",{{"Another spell","available",nil,8,"Rank 1"}})
assert(#current==2 and current[1].name=="Legacy" and #learned>=2)
assert(#L.lessons(fresh,12,"pet")==1)
assert(#L.lessons({},12,"profession")==0)
Questie=original
print("PASS · class migration, weapon masters, pet points, profession requirements, learned ranks and shopping isolation")
