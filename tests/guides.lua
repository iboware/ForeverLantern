local L={db={later={},mode="XP",followLevels=true}}
local faction,race="Horde","Scourge"
local complete,blocked,quests,npcs,areas={},{},{},{},{}
function UnitFactionGroup() return faction end
function UnitRace() return race,race end
function GetTime() return 100 end
time=GetTime
C_QuestLog={IsQuestFlaggedCompleted=function(id)return complete[id] end}
C_Map={GetMapInfo=function(id)return {name="Zone "..id} end}
local function indexed(id,area,npc,level)
    local v={Id=id,name="Quest "..id,level=level or 12,zoneOrSort=area,startedBy={{npc}}}
    quests[id]=v
    areas[area]=areas[area] or {}
    areas[area][id]=true
    return v
end
local db={
    GetQuest=function(id)return quests[id] end,
    IsDoable=function(id)return not blocked[id] end,
    IsGroupQuest=function(id)return quests[id].elite end,
    IsRaidQuest=function(id)return quests[id].raid end,
    IsDungeonQuest=function(id)return quests[id].dungeon end,
    GetNPC=function(_,id)return npcs[id] end,
    QueryQuestSingle=function(id,k) if k=="questLevel" then return quests[id].level end end,
}
local mods={
    QuestieDB=db,QuestieJourney={zoneMap=areas},
    QuestiePlayer={HasRequiredClass=function(mask)return mask~=32 end},
    ZoneDB={
        GetUiMapIdByAreaId=function(_,id)return id end,
        GetDungeons=function()return {[2437]={"Dungeon",{9876}}} end,
        GetDungeonLocation=function()return {{85,10,20},{85,60,50}} end,
    },
    Townsfolk={professionTrainers={[171]={5,6}}},
}
QuestieLoader={ImportModule=function(_,n)return mods[n] end}
Questie={}
for name in io.lines("addon/ForeverLantern.toc") do
    if name:match("%.lua$") and name~="Window.lua" and name~="Link.lua" then
        assert(loadfile("addon/"..name))("ForeverLantern",L)
    end
end
local function state(level)
    return {map=85,x=.5,y=.5,w=1000,h=800,level=level or 13,total=0,quests={}}
end
npcs[5]={name="Nearby",spawns={[85]={{55,50}}},friendlyToFaction="H"}
npcs[6]={name="Hostile",spawns={[85]={{51,50}}},friendlyToFaction="A"}
local d=L.dungeons[1]
assert(#L.dungeons==28)
local seen={}
for _,r in ipairs(L.dungeons) do assert(not seen[r[1]]) seen[r[1]]=true end
indexed(10,2437,5)
indexed(11,2437,5)
indexed(12,9876,5).preQuestSingle={13,14}
indexed(13,17,5).preQuestGroup={15,16}
indexed(14,17,6).requiredClasses=32
indexed(15,17,5)
indexed(16,17,5)
indexed(17,2437,5).raid=true
indexed(18,2437,5).requiredClasses=32
blocked[12],blocked[13],complete[15],complete[11]=true,true,true,true
local p=L.dungeonGuide(state(),d)
assert(#p.quests==3 and p.pickups==1 and p.done==1 and p.blocked==1 and not p.ready)
assert(p.entrance.pin.x==.6 and p.quests[1].spot.pickup=="Nearby")
assert(p.quests[2].parent.id==16 and p.quests[2].spot.id==16)
blocked[16]=true quests[16].preQuestSingle={12}
assert(not L.dungeonGuide(state(),d).quests[2].parent,"cycle must terminate")
blocked[12]=nil
local s=state()
s.quests[10]={id=10,ready=true} s.quests[12]={id=12}
p=L.dungeonGuide(s,d)
assert(p.ready and p.held==2 and p.done==1)
s.quests[12].failed=true s.atlas=nil
assert(not L.dungeonGuide(s,d).ready)
print("PASS · dungeon entrances, alternative zones, AND/OR chains, cycles, class, raid and readiness")

for _,team in ipairs({"Horde","Alliance"}) do
    faction=team
    for level=1,60 do
        local c=L.chapterFor(level)
        local data=L.chapters[c]
        local zones=team=="Alliance" and data[4] or data[3]
        for _,id in ipairs(zones) do assert(L.levelAreas[id]) end
        local area=zones[1]
        local test=indexed(999,area,team=="Horde" and 5 or 6,level)
        local st=state(level)
        local plan=L.levelGuide(st)
        assert(plan.low<=level and plan.high>=level and plan.current==c)
        local found=false
        for _,v in ipairs(plan.picks) do if v.quest.id==test.Id then found=true end end
        assert(found)
        areas[area][999]=nil
    end
end
faction="Horde"
local start=indexed(20,85,5,2)
indexed(21,85,5,2).elite=true
indexed(22,85,5,2).requiredLevel=4
indexed(23,85,5,2).dungeon=true
indexed(24,85,5,2).IsRepeatable=true
indexed(25,85,5,2).isHidden=true
indexed(26,85,6,2)
local function follow(st) return L.followChapter(st,{},L.db) end
s=state(1)
local live=L.levelGuide(s)
assert(live.zones[1]=="Tirisfal Glades" and #live.picks==1 and live.picks[1].quest.id==20)
assert(follow(s)[1].id==20 and not s.quests[20])
assert(#L.levelGuide(s,2).picks==0)
s.full=true assert(#follow(s)==0)
s.full=false s.total=1 assert(#follow(s)==0)
s.total=0 L.db.later["20/accept/0"]=150 assert(#follow(s)==0)
L.db.later={} L.db.followLevels=false assert(#follow(s)==0)
L.db.followLevels=true complete[20]=true assert(#follow(state(1))==0)
complete[20]=nil
s=state(1) s.quests[27]={timer=100}
assert(#L.levelGuide(s).picks==0)
print("PASS · 120 faction/level cases, previews, filters, full logs, timers, deferral and completion")

C_SkillInfo={GetSkillLineInfoByID=function(id)
    if id==171 then return {rank=127,maxRank=150,skillID=id,name="Alchimie"} end
end}
C_Item={GetItemCount=function(id) return id==1 and 12 or 1 end,
    GetItemNameByID=function(id)return "Material "..id end}
local skill=L.professions[1]
C_TradeSkillUI={
    GetBaseProfessionInfo=function()return {professionName="Alchimie"} end,
    GetAllRecipeIDs=function()return {31,32,33,34,35} end,
    GetRecipeInfo=function(id)return {name="Recipe "..id,learned=id~=31,relativeDifficulty=id==32 and 3 or id==34 and 1 or 0} end,
    GetRecipeSchematic=function(id)
        local reagent={itemID=id==33 and 2 or 1}
        return {reagentSlotSchematics={{required=true,quantityRequired=2,reagents={reagent,id==35 and {itemID=2} or nil}},
            {required=true,quantityRequired=1,reagents={{itemID=1}}}}}
    end,
}
assert(#L.professions==13)
for _,g in ipairs(L.professions) do
    assert(g[5][1]==1 and g[#g][1]<300)
    for i=6,#g do assert(g[i][1]>g[i-1][1]) end
end
s=state(20)
p=L.professionGuide(s,skill,1)
assert(p.rank==127 and p.cap==150 and p.nextRank:find("Expert") and p.trainer.title=="Nearby")
assert(#p.recipes==3 and p.recipes[1].id==34 and p.recipes[1].missing==0)
assert(p.recipes[2].id==33 and p.recipes[2].missing==1 and not p.recipes[3].missing)
p=L.professionGuide(s,skill,5)
assert(p.recipes[1].materials:find("12/15") and p.recipes[1].missing==3)
C_TradeSkillUI.IsTradeSkillLinked=function()return true end
assert(not L.professionGuide(s,skill,1).recipes)
C_TradeSkillUI=nil C_SkillInfo=nil
GetNumSkillLines=function()return 1 end
GetSkillLineInfo=function()return "Herbalism",false,nil,226,nil,nil,300 end
assert(L.skills(state())[182].rank==226)
assert(L.professionGuide(state(20),L.professions[13]).cap==100)
print("PASS · 13 skill paths, local skill names, recipe filters, bag shortfalls, batch counts and class cap")

local lookups=0
mods.ZoneDB.GetAreaIdByUiMapId=function(_,map) return map end
db.GetObject=function(_,id)
    lookups=lookups+1
    if id==1617 then return {name="Silverleaf",spawns={[85]={{50,50},{53,50},{54,50},{62,50},{73,50},{83,50},{99,50}},[86]={{40,50}}}} end
    if id==142142 then return {name="Sungrass",spawns={[85]={{52,50}}}} end
end
local plants=L.professions[7]
local loop=L.professionGuide(state(),plants).nodes
assert(#loop==4 and loop[1].title=="Silverleaf" and loop[1].pin.x==.53 and loop[2].pin.x==.62)
local count=lookups
local another=state()
another.x=.8
assert(L.professionGuide(another,plants).nodes[1].pin.x==.83 and lookups==count)
another.map=86
assert(#L.professionGuide(another,plants).nodes==1 and lookups>count)
print("PASS · local gathering route, skill thresholds, duplicate spawns and zone cache")

Questie=nil
assert(not L.dungeonGuide(state(),d).loaded)
assert(#L.levelGuide(state()).picks==0)
assert(not L.professionGuide(state(),skill).trainer)
print("PASS · missing optional providers leave chapters and profession guidance available")
