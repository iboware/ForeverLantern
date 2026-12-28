local L={}
local function load(name) assert(loadfile("addon/"..name..".lua"))("ForeverLantern",L) end
load("Spec") load("Travel") load("Rewards")
load("Hunting") load("Learning") load("Route")
load("Guide")
load("World") load("Progression") load("Trainer") load("Session")
load("Atlas") load("Leveling") load("Professions")
if not os.getenv("LANTERN_GUIDE_ONLY") then load("Link") end
local function pin(x,kind,i) return {map=2,x=x,y=.50,kind=kind,index=i,zone="Valley"} end
local s={x=.5,y=.5,map=2,level=10,w=4000,h=2400,quests={
 [1]={id=1,title="First",pins={pin(.6,"do",1),pin(.51,"do",1),pin(.7,"do",2)},
 objectives={{text="Wolves 2/4",numRequired=4,numFulfilled=2},{text="Bones 0/1"}}},
 [2]={id=2,title="Second",ready=true,pins={pin(.75,"turn")}},
 [3]={id=3,title="Group",offer=true,hard=true,pins={pin(.5,"accept")}},
 [4]={id=4,title="Offer",offer=true,pins={pin(.52,"accept")}}}}
local db={mode="Solo",later={}}
local function plan()return L.plan(s,db,nil,100)end
local v=plan()
assert(#v==4 and v[1].id==1 and v[1].heading=="E" and math.abs(v[1].dist-40)<.01)
db.focus="2/turn/0";assert(plan()[1].id==2)
db.focus=nil;db.later[v[1].key]=102;assert(plan()[1].id~=1)
db.later[v[1].key]=99;assert(plan()[1].id==1)
s.quests[1].objectives[1].finished=true;assert(plan()[1].id==4)
s.quests[1].ready=true;assert(#plan()==3)
db.mode="Log only";assert(#plan()==2)
db.mode="Explore";assert(#plan()==3)
s.full=true;assert(#plan()==2)
s.quests[1]=nil;s.quests[2]=nil;assert(#plan()==0)
L.progress(db,"QUEST_TURNED_IN",4,235,100)
L.progress(db,"QUEST_TURNED_IN",4,235,100)
assert(db.turns==1 and db.questXP==235)
print("PASS · route ranking, skip/restore, lock, objectives, pickup limits, mode and XP")

-- Exercise a full update against a simulated modern WoW log and Questie pins.
local function val(x) return function()return x end end
C_Map={GetBestMapForUnit=val(2)}
local ready=false
C_QuestLog={GetNumQuestLogEntries=function()return 2,1 end,
 GetInfo=function(i) if i==1 then return {isHeader=true} end return {questID=7,title="Alpha",level=10} end,
 ReadyForTurnIn=function()return ready end,
 GetQuestObjectives=val({{text="Bring hide 0/1",finished=false}})}
load("World")
UnitLevel=val(10) UnitClass=val("Priest") GetRealZoneText=val("Test vale")
UnitXP=val(999) UnitXPMax=val(3000)
local pins={}
local function add(id,kind,name,x)
 pins[{data={Id=id,Type=kind,Name=name,QuestData={name="Beta",level=10},ObjectiveIndex=1,ObjectiveTargetId=55,ObjectiveData=kind=="do" and {Type="item",Id=20} or nil}}]={x=x,y=.5,instanceID=1}
end
add(7,"do","Wolf",.502) add(7,"complete","Hunter",.504) add(12,"available","Scout",.56)
Questie={API={isReady=true}}
local modules={HBD={GetPlayerZonePosition=function()return .5,.5,2 end,GetZoneSize=function()return 4000,3000 end,
 GetZoneCoordinatesFromWorldInstance=function(_,x,y)return x,y end},
 HBDPins={EnumerateRegisteredWorldMapIcons=function()return pairs(pins)end}}
QuestieLoader={ImportModule=function(_,n)return modules[n] end}
db.mode="Solo";L.db=db
local scanned=L.scan()
local path=L.plan(scanned,db,nil,100)
assert(scanned.linked and #path==2 and path[1].pin.name=="Wolf")
assert(path[1].pin.npc==55 and path[1].pin.item==20)
do
    local getInfo=C_QuestLog.GetInfo
    Questie=nil
    C_QuestLog.GetQuestTagInfo=val({tagID=1})
    assert(L.plan(L.scan(),db,nil,100).held[1].risk=="Elite")
    C_QuestLog.GetQuestTagInfo=val({isElite=true})
    assert(L.scan().quests[7].hard=="Elite")
    C_QuestLog.GetQuestTagInfo=val({tagID=21})
    assert(not L.scan().quests[7].hard)
    C_QuestLog.GetQuestTagInfo=nil
    C_QuestLog.GetInfo=function(i) if i==2 then return {questID=7,title="Alpha",level=-1,suggestedGroup=3} end end
    Questie={API={isReady=true}}
    modules.QuestieDB={QueryQuestSingle=function(_,k) if k=="questLevel" then return 22 end end}
    local q=L.scan().quests[7]
    assert(q.hard=="Group" and q.level==22)
    C_QuestLog.GetInfo=getInfo
    for rank=1,4 do
        modules.QuestieDB.QueryNPCSingle=function(n,k) if n==55 and k=="rank" then return rank end end
        local result=L.plan(L.scan(),db,nil,100)
        if rank<4 then assert(result.held[1].risk=="Elite") else assert(not result.held) end
    end
    modules.QuestieDB.QueryQuestSingle=function(id,k)
        if id==12 and k=="objectives" then return {{{55,1}}} end
    end
    modules.QuestieDB.QueryNPCSingle=val(2)
    assert(L.scan().quests[12].hard=="Elite")
    assert(#L.plan(L.scan(),db,nil,100)==0)
    modules.QuestieDB.GetQuestTagInfo=val(81)
    assert(L.scan().quests[7].hard=="Dungeon")
    modules.QuestieDB=nil
    print("PASS · log and Questie tags, level fallback, elite, rare elite, boss and ordinary rare")
end
ready=true;path=L.plan(L.scan(),db,nil,100)
assert(path[1].kind=="turn" and path[1].pin.name=="Hunter")
Questie=nil;assert(L.plan(L.scan(),db,nil,100)[1].kind=="turn")
Questie={API={isReady=true}}
print("PASS · live-style log, Questie pickup and hand-in, log-only fallback")

local periodic,proximity,sessionTicker
local now=3
local cells,display,canvas,scheduled={},nil,nil,nil
local bookEvents,searchBox
local methods,fonts={},{}
function methods:RegisterEvent(name) if name=="ADDON_LOADED" then bookEvents=self end end
function methods:SetShown(on)self.visible=on end
function methods:SetSize(w,h)self.w=w self.h=h end
function methods:SetHeight(h)self.h=h end
function methods:SetPoint(a,owner,b,x,y)
 if type(owner)=="number" then x,y,owner,b=owner,b,self.parent,a end
 self.anchor={a,owner,b,x,y}
end
function methods:SetScale(scale) self.scale=scale end
function methods:GetEffectiveScale()return rawget(self,"scale") or 1 end
function methods:GetLeft()return 114 end
function methods:GetTop()return 500 end
function methods:SetWidth(w)self.w=w end
function methods:GetHeight()return rawget(self,"h") or 720 end
function methods:GetVerticalScroll()return rawget(self,"scroll") or 0 end
function methods:SetVerticalScroll(pos)self.scroll=pos end
local noop=function()end
local function obj(parent)
 return setmetatable({parent=parent,scripts={},visible=true},{__index=function(_,k)return methods[k] or noop end})
end
function methods:SetScript(k,f) self.scripts[k]=f end
function methods:Show()self.visible=true end
function methods:Hide()self.visible=false end
function methods:IsShown()return self.visible end
function methods:GetWidth()return rawget(self,"w") or 1280 end
function methods:GetStringWidth()
    local t=(rawget(self,"text") or ""):gsub("|T.-|t","@@")
    return #t*6
end
function methods:GetStringHeight()
    return math.max(1,math.ceil(self:GetStringWidth()/math.max(1,self.w)))*13
end
function methods:SetTexture(t) self.texture=t self.parent.icon=self end
function methods:SetDesaturated(v) self.desat=v end
function methods:SetText(t)self.text=t end
function methods:SetTextColor(r,g,b)self.tint={r,g,b} end
function methods:SetWordWrap(wrap)self.wrap=wrap end
function methods:SetJustifyH(side)self.align=side end
function methods:CreateLine()return obj(self) end
function methods:CreateFontString()local f=obj(self) fonts[#fonts+1]=f return f end
function methods:CreateTexture(_,layer)
 local t=obj(self)
 if self.parent==canvas and layer=="OVERLAY" then cells[#cells+1]=t end
 return t
end
function methods:SetColorTexture(r,g,b)self.rgb=string.char(b*255,g*255,r*255,0)end
function methods:SetFrameStrata(s)
    self.strata=s
    if s=="TOOLTIP" then canvas=self end
end
function methods:GetFrameStrata()
    return rawget(self,"strata") or (rawget(self,"parent") and self.parent:GetFrameStrata()) or "MEDIUM"
end
function CreateFrame(kind,name,p)
 local f=obj(p)
 if kind=="EditBox" and not searchBox then
    searchBox=f
    function f:GetText() return self.text end
    function f:ClearFocus() self.focused=false end
    function f:SetFocus() self.focused=true end
 end
 if name=="ForeverLanternWindow" then display=f end
 return f
end
UIParent=obj()
SlashCmdList={}
GetTime=function()return now end
GetServerTime=val(12345678) time=val(120) GetPhysicalScreenSize=val(1280)
InCombatLockdown=val(false)
C_Timer={After=function(t,f)f()end,NewTicker=function(t,f) if t==.2 then scheduled=f elseif t==.5 then proximity=f elseif t==1 then sessionTicker=f elseif t==4 then periodic=f end return {Cancel=noop} end}
local initial
TomTom={AddWaypoint=function(_,map,x) initial=x return {} end,
    RemoveWaypoint=function() initial=nil end}
load("Theme") load("Navigation") load("Finder") load("Window")
display.scripts.OnEvent(display,"PLAYER_LOGIN")
assert(initial==.504,"first login should navigate without a click")

assert(display:IsShown())
display.scripts.OnEvent(display,"QUEST_LOG_UPDATE")
display.scripts.OnEvent(display,"QUEST_TURNED_IN",987,210)
assert(L.db.turns==1 and L.db.questXP==210)
assert(L.db.mode=="Fastest")
local function size(w,h)
    assert(display.w==w and display.h==h,("wrong layout %dx%d"):format(display.w,display.h))
end
local function visible(f)
    while f do
        if not f.visible then return false end
        f=rawget(f,"parent")
    end
    return true
end
local function findLabel(text)
    local matches={}
    for _,f in ipairs(fonts) do
        if visible(f) and (rawget(f,"text") or ""):find(text,1,true) then matches[#matches+1]=f end
    end
    return matches
end
local function click(name,index,mouse)
    local n=0
    for _,f in ipairs(findLabel(name)) do
        local b=f.parent
        while b and not b.scripts.OnClick do b=rawget(b,"parent") end
        if b then
            n=n+1
            if n==(index or 1) then b.scripts.OnClick(b,mouse or "LeftButton") return end
        end
    end
    error("no click target for "..name)
end
local command=SlashCmdList.FOREVERLANTERN
size(250,108)
assert(L.db.autoPin and #findLabel("Pause")==1)
local scan,objectives=L.scan,C_QuestLog.GetQuestObjectives
do
    local oldDB=modules.QuestieDB
    local chance=35.2
    modules.QuestieDB={GetItemDroprate=function(item,npc)
        if item==20 and npc==55 then return {chance} end
    end}
    ready=false
    C_QuestLog.GetQuestObjectives=val({{type="item",text="Wolf hide: 4/10",numFulfilled=4,numRequired=10}})
    command("compact")
    size(250,108)
    assert(#findLabel("4/10 · 35% drop")==1 and #findLabel("kills")==0)
    assert(#findLabel("Wolf hide")==1 and #findLabel("Here")==1)
    click("Route")
    assert(#findLabel("35% drop · 50.2, 50.0")==1)
    click("Wolf hide")
    assert(#findLabel("Locked · 4/10 · 35%")==1)
    L.db.focus=nil
    command("details")
    assert(#findLabel("35.2% drop · ~17.0 kills")==1)
    command("compact")
    C_QuestLog.GetQuestTimers=function() return {{questID=7,questTimer=600}} end
    periodic()
    sessionTicker()
    assert(#findLabel("10:00 left")==1 and #findLabel("% drop")==0)
    C_QuestLog.GetQuestTimers=nil
    for _,pair in ipairs({{.1,"<1%"},{99.9,">99%"},{100,"100%"}}) do
        chance=pair[1]
        periodic()
        assert(#findLabel("4/10 · "..pair[2].." drop")==1)
    end
    chance=nil
    periodic()
    assert(#findLabel("4/10")==1 and #findLabel("% drop")==0)
    chance=35.2
    ready=true
    periodic()
    assert(#findLabel("% drop")==0 and #findLabel("Ready to deliver")==1)
    C_QuestLog.GetQuestObjectives=objectives
    modules.QuestieDB=oldDB
    print("PASS · compact drop percentage, route, detailed estimate, rare, unknown and turn-in cases")
end
do
    local oldDB,oldZone,oldScan=modules.QuestieDB,modules.ZoneDB,L.scan
    local data={
        [21]={name="Before sunrise",level=10,zoneOrSort=2,startedBy={{10}},nextQuestInChain=22},
        [22]={name="After sunrise",level=12,zoneOrSort=2,startedBy={{11}},preQuestGroup={21}},
        [23]={name="The end",level=10,zoneOrSort=2,preQuestSingle={22}},
    }
    data[22].nextQuestInChain=23
    local completed,held={},{}
    local oldDone=C_QuestLog.IsQuestFlaggedCompleted
    C_QuestLog.IsQuestFlaggedCompleted=function(id)return completed[id] end
    modules.QuestieDB={
        QuestPointers={[21]=true,[22]=true,[23]=true},
        QueryQuestSingle=function(id,key) return data[id] and (key=="questLevel" and data[id].level or data[id][key]) end,
        GetQuest=function(id)return data[id] end,
        IsDoable=function(id) return id==21 or completed[id-1] end,
        GetNPC=function(_,id)return {name=id==10 and "The Scout" or "The Chief",spawns={[2]={{id==10 and 55 or 73,50}}}} end
    }
    modules.ZoneDB={GetUiMapIdByAreaId=function(_,id) return id end,GetZoneName=function()return "Hills" end}
    L.scan=function()
        return {level=10,map=2,zone="Hills",x=.5,y=.5,w=4000,h=2667,total=0,linked=true,quests=held}
    end
    command("compact")
    click("Menu")
    click("Quest Finder")
    size(304,341)
    assert(searchBox.focused and #findLabel("Quest name or ID")==1)
    searchBox:SetText("sunrise")
    searchBox.scripts.OnTextChanged(searchBox,true)
    assert(#findLabel("Before sunrise")==1 and #findLabel("After sunrise")==1)
    click("Filter")
    click("Current zone")
    click("Within 3 levels")
    click("Show results")
    click("After sunrise")
    assert(#findLabel("DO FIRST")==1 and #findLabel("The Scout")==1)
    assert(#findLabel("FOLLOW-UP")==1 and #findLabel("REQUIRES")==0)
    assert(not initial and not L.db.chainGoal and not searchBox.focused)
    click("Save")
    assert(L.db.savedQuests[22]=="After sunrise")
    click("The end")
    click("< Back")
    assert(#findLabel("Unsave")==1)
    click("< Back")
    click("Saved")
    assert(#findLabel("Before sunrise")==0)
    click("After sunrise")
    click("Follow chain")
    size(250,108)
    assert(initial==.55 and L.db.chainGoal==22 and #findLabel("Chain >")==1)
    held[21]={id=21,title="Before sunrise",level=10,xp=400,items={{name="Scout boots",points=4}},
        objectives={{text="Bring hide: 4/10",type="item",numRequired=10,numFulfilled=4}},
        pins={{map=2,x=.65,y=.5,kind="do",index=1,zone="Hills",name="Wolf",chance=25},
              {map=2,x=.68,y=.5,kind="turn",name="Ranger",zone="Hills"}}}
    display.scripts.OnEvent(display,"QUEST_ACCEPTED",21)
    assert(initial==.65 and #findLabel("4/10 · 25% drop")==1)
    command("search 21")
    searchBox.scripts.OnEnterPressed(searchBox)
    assert(#findLabel("Scout boots")==1 and #findLabel("+4.0 pts")==1 and #findLabel("400 XP")==1)
    assert(#findLabel("Wolf · 25% drop")==1)
    command("compact")
    held[21].ready=true
    periodic()
    assert(initial==.68 and #findLabel("Turn in to Ranger")==1)
    held[21]=nil completed[21]=true
    display.scripts.OnEvent(display,"QUEST_REMOVED",21)
    assert(not initial and #findLabel("Chain paused · High level")==1)
    L.db.levelGap=2
    periodic()
    assert(initial==.73 and #findLabel("Talk to The Chief")==1)
    L.db.levelGap=nil
    click("Chain >")
    click("Stop following")
    assert(not initial and not L.db.chainGoal)
    command("search After sunrise")
    click("After sunrise")
    click("Unsave")
    click("Navigate")
    assert(initial==.73 and #findLabel("Unpin")==1)
    command("search 21")
    assert(initial==.73,"browsing must preserve a manual destination")
    command("compact")
    click("Unpin")
    assert(not initial and not L.db.savedQuests[22])
    for i=100,279 do
        modules.QuestieDB.QuestPointers[i]=true
        data[i]={name="Scout "..i,level=10,zoneOrSort=2}
    end
    command("search Scout")
    local tick=searchBox.parent.scripts.OnUpdate
    assert(#findLabel("Searching")==1)
    tick() tick()
    assert(#findLabel("1–8 of 180")==1)
    click("Next >")
    assert(#findLabel("9–16 of 180")==1)
    local scroll=findLabel("Scout 110")[1].parent.parent.parent
    scroll:SetVerticalScroll(50)
    click("Scout 110")
    click("< Back")
    assert(#findLabel("9–16 of 180")==1 and scroll:GetVerticalScroll()==50)
    searchBox:SetText("Scout 2")
    searchBox.scripts.OnTextChanged(searchBox,true)
    searchBox:SetText("Scout 202")
    searchBox.scripts.OnTextChanged(searchBox,true)
    searchBox.scripts.OnEnterPressed(searchBox)
    tick() tick()
    assert(#findLabel("Scout 202")==1 and #findLabel("No verified starting step")==1)
    command("compact")
    C_QuestLog.IsQuestFlaggedCompleted=oldDone
    modules.QuestieDB,modules.ZoneDB,L.scan=oldDB,oldZone,oldScan
    periodic()
    print("PASS · Finder input, filters, saved quests, Back, chain handoff, rewards, stop and manual navigation")
end
-- Empty log on a new character, then the first acceptance. Exercise the
-- Questie adapter, planner and compact card together with the real ticker.
do
    local count=C_QuestLog.GetNumQuestLogEntries
    local original=pins
    ready=false
    pins={}
    C_QuestLog.GetNumQuestLogEntries=function() return 0,0 end
    command("xp")
    assert(not initial)
    TomTom=nil
    assert(#findLabel("Pick up a quest")==1 and #findLabel("Find a yellow !")==1)
    assert(#findLabel("Skip")==0 and #findLabel("Restore")==0)
    local function offer(id,name,x,kind,hard)
        pins[{data={Id=id,Type="available",Name=name,StarterType=kind,StarterInDungeon=hard,
            QuestData={name="Quest "..id,level=1}}}]={x=x,y=.5,instanceID=1}
    end
    offer(30,"Object",.5001,"Object")
    offer(31,"Group",.5002,nil,true)
    offer(32,"Distant",.65)
    periodic()
    assert(#findLabel("Pick up a quest")==1)
    offer(7,"Kaltunk",.502)
    offer(9,"Other NPC",.54,"NPC")
    for _,mode in ipairs({"XP","Fastest","Balanced","Items"}) do
        command(mode:lower())
        assert(L.db.mode==mode and #findLabel("Talk to Kaltunk")==1)
        local suggestions=L.plan(L.scan(),L.db,nil,120)
        assert(suggestions.pickups and #suggestions==1 and not suggestions.summary)
    end
    command("xp")
    click("Route")
    assert(#findLabel("XP resumes")==1)
    click("Accept")
    assert(L.db.focus=="7/accept/0")
    C_QuestLog.GetNumQuestLogEntries=count
    add(7,"do","Wolf",.55)
    display.scripts.OnEvent(display,"QUEST_ACCEPTED",7)
    assert(not L.db.focus and L.db.mode=="XP" and #findLabel("Bring hide")==1)
    command("details")
    click("Later")
    assert(#findLabel("Steps deferred")==1 and #findLabel("Talk to Other NPC")==0)
    command("details")
    click("Restore")
    pins=original
    ready=true
    command("fastest")
    print("PASS · empty log, nearby Questie starter, automatic return to XP and deferred log")
end
-- A manually chosen pickup must survive reranking but release on acceptance.
do
    local oldPins=pins
    pins={}
    local icon={data={Id=21,Type="available",Name="Wayfinder",QuestData={Id=21,name="Meet the scout",level=10}}}
    pins[icon]={uiMapID=8,mapX=.38,mapY=.42,x=700,y=500,instanceID=1}
    modules.HBD.GetPlayerWorldPosition=function() return 0,500,1 end
    modules.QuestieDB={}
    modules.QuestXP={GetQuestLogRewardXP=function(_,id) return id==21 and 600 or 0 end}
    C_Map.GetMapInfo=function() return {name="New zone"} end
    local pinMap
    TomTom={AddWaypoint=function(_,map) pinMap=map return {} end,RemoveWaypoint=function() pinMap=nil end}
    command("route")
    click("Next zones")
    assert(#findLabel("BEST PICKUP")==1 and #findLabel("Meet the scout")==1)
    click("New zone")
    assert(pinMap==8 and #findLabel("Talk to Wayfinder")==1)
    periodic()
    assert(pinMap==8 and #findLabel("Unpin")==1 and #findLabel("Skip")==0)
    display.scripts.OnEvent(display,"QUEST_ACCEPTED",21)
    assert(not pinMap and #findLabel("Pinned pickup")==0)
    modules.HBD.GetPlayerWorldPosition=nil
    modules.QuestieDB=nil modules.QuestXP=nil C_Map.GetMapInfo=nil
    command("next")
    assert(#findLabel("No comparison yet")==1)
    click("Route")
    TomTom=nil pins=oldPins
    print("PASS · next zone panel, manual pickup pin, acceptance and unavailable data")
end
local quest={id=11,title="The Cult of the Damned",xp=900,level=12,
    objectives={{text="2/8 Dark Enforcer slain",type="monster",numRequired=8,numFulfilled=2},
                {text="0/8 Dark Neophyte slain",type="monster",numRequired=8,numFulfilled=0}},
    pins={pin(.51,"do",1),pin(.6,"do",2),pin(.65,"turn")}}
quest.pins[1].name="Dark Enforcer"
quest.pins[2].name="Dark Neophyte"
quest.pins[3].name="Hadric"
L.scan=function()return {x=.5,y=.5,map=2,level=11,w=4000,h=2667,zone="Hills",quests={[11]=quest}} end
command("compact")
display.scripts.OnDragStop(display)
assert(L.db.position[1]=="TOPLEFT" and L.db.position[3]==114 and L.db.position[4]==-220)
assert(#findLabel("Kill Dark Enforcer")==1 and #findLabel("2/8 slain")==1)
assert(#findLabel("900 XP")==0 and #findLabel("The Cult of the Damned")==1)
do
    TomTom={AddWaypoint=function(_,map,x) initial=x return {} end,RemoveWaypoint=function() initial=nil end}
    command("settings")
    click("Quest level · +1")
    click("Quest level · +2")
    assert(L.db.levelGap==0 and not initial)
    command("compact")
    assert(#findLabel("No solo steps in range")==1)
    click("Route")
    assert(#findLabel("SET ASIDE")==1 and #findLabel("High level · Lv 12")==2)
    click("2/8 Dark Enforcer")
    assert(L.db.focus=="11/do/1" and initial==.51 and #findLabel("High level · The Cult")==1)
    L.db.focus=nil
    command("settings")
    click("Quest level · Mine")
    command("compact")
    assert(initial==.51)
    quest.hard="Elite"
    periodic()
    assert(not initial and #findLabel("No solo steps in range")==1)
    quest.hard=nil
    periodic()
    assert(initial==.51)
    TomTom=nil
    print("PASS · character level limit, held steps, lock, automatic marker cleanup and recovery")
    local originalTitle,originalObjective=quest.title,quest.objectives[1]
    quest.title="A Frightened Request"
    local objective="Investigate the disappearance of Edward Heartweaver in the Ruins of Lordaeron"
    quest.objectives[1]={text=objective,type="event",numFulfilled=0,numRequired=1}
    periodic()
    local title=findLabel(quest.title)[1]
    local body=findLabel(objective)[1]
    local status=findLabel("0/1")[1]
    assert(title.wrap and body.wrap and body.text==objective)
    assert(body.h>=body:GetStringHeight() and display.h>108 and display.w==250)
    assert(-body.anchor[5]>=6+title.h and -status.anchor[5]>=-body.anchor[5]+body.h)
    local bar=findLabel("Train")[1].parent.parent
    assert(bar.anchor[1]=="BOTTOMLEFT" and display.h-28>=-status.anchor[5]+status.h)
    quest.title=originalTitle.." and a longer second half"
    periodic()
    assert(title.h>=title:GetStringHeight() and -body.anchor[5]>=6+title.h)
    local tall=display.h
    click("Menu")
    size(304,341)
    periodic()
    size(304,341)
    click("Home")
    size(250,tall)
    quest.title,quest.objectives[1]=originalTitle,originalObjective
    periodic()
    size(250,108)
    print("PASS · long quest title and objective wrap above footer and shrink on a short step")
end
do
    TomTom={AddWaypoint=function(_,map,x) initial=x return {} end,RemoveWaypoint=function() initial=nil end}
    local skip=findLabel("Skip")[1].parent
    local distance=findLabel("40 yd")[1]
    assert(skip.anchor[1]=="RIGHT" and distance.anchor[4]+distance.w+5+skip.w==240)
    assert(-skip.anchor[5]+skip.h/2<=display.h-28)
    L.db.focus="11/do/1"
    periodic()
    click("Skip")
    assert(not L.db.focus and L.db.later["11/do/1"]==time()+600)
    assert(#findLabel("Kill Dark Neophyte")==1 and initial==.6)
    click("Skip")
    assert(#findLabel("Steps deferred")==1 and #findLabel("Skip")==0 and not initial)
    click("Restore")
    assert(not next(L.db.later) and #findLabel("Kill Dark Enforcer")==1 and initial==.51)
    click("Skip")
    local clock=time
    time=val(clock()+600)
    periodic()
    assert(not next(L.db.later))
    time=clock
    TomTom=nil
    print("PASS · compact Skip advances navigation, releases the lock, restores and expires")
end
-- Only the rendered distances change. The planner still receives the same yards.
assert(#findLabel("40 yd")==1 and L.distanceText(100)=="100 yd")
command("details")
click("Yards")
assert(L.db.metric and #findLabel("m / km")==1 and #findLabel("37 m")==1)
assert(L.distanceText(0)=="0 m" and L.distanceText(100)=="91 m")
assert(L.distanceText(1093)=="999 m" and L.distanceText(1094)=="1.0 km")
assert(L.distanceText(2000)=="1.8 km")
assert(L.location({pin={zone="Other",x=.5,y=.6},dist=2000}):find("1.8 km",1,true))
click("m / km")
assert(not L.db.metric and #findLabel("40 yd")==1)
command("compact")
command("units metric")
assert(L.db.metric and #findLabel("37 m")==1)
command("units yards")
assert(not L.db.metric and #findLabel("40 yd")==1)
print("PASS · per-character distance selector, metres, kilometres and yard fallback")
-- A manual marker belongs to the clicked objective, not the current winner
-- of each rerank. Run the actual ticker and quest events with changing pins.
do
    local active,adds,removes=nil,0,0
    TomTom={
        AddWaypoint=function(_,map,x,y,options)
            adds=adds+1 active={x=x,opts=options} return active
        end,
        RemoveWaypoint=function(_,uid)
            assert(active==uid) removes=removes+1 active=nil
        end
    }
    click("Pause")
    assert(not L.db.autoPin and not active)
    click("Pin")
    local original=assert(active)
    local p=quest.pins[1]
    p.x=.52
    periodic()
    assert(active==original and removes==0,"ticker cleared a manual pin after coordinates changed")
    assert(original.opts.cleardistance==0)
    local originalPins=quest.pins
    quest.pins={}
    display.scripts.OnEvent(display,"QUEST_LOG_UPDATE")
    assert(active==original and adds==1 and removes==0,"pin vanished while map data reloaded")
    quest.pins=originalPins
    p.x=.82
    periodic()
    assert(#findLabel("Kill Dark Neophyte")==1 and active==original)
    quest.objectives[1].numFulfilled=8
    periodic()
    assert(not active and removes==1,"completed objective left stale guidance")
    quest.objectives[1].numFulfilled=2
    p.x=.51
    periodic()
    click("Pin")
    click("Unpin",1,"RightButton")
    assert(not active and removes==2)
    click("Pin")
    command("details")
    click("Later")
    assert(not active and removes==3)
    command("details")
    click("Restore")
    IsShiftKeyDown=val(true)
    click("Pin")
    assert(active and L.db.autoPin)
    p.x=.82
    periodic()
    assert(active and active.x==.6 and removes==4)
    click("Pin")
    assert(not active and not L.db.autoPin and removes==5)
    IsShiftKeyDown=nil
    p.x=.51
    periodic()
    click("Pin")
    display.scripts.OnEvent(display,"QUEST_REMOVED",77)
    assert(active,"unrelated quest removal cleared the marker")
    InCombatLockdown=val(true)
    display.scripts.OnEvent(display,"PLAYER_REGEN_DISABLED")
    display.scripts.OnEvent(display,"QUEST_REMOVED",11)
    assert(active,"combat must not cancel navigation")
    InCombatLockdown=val(false)
    display.scripts.OnEvent(display,"PLAYER_REGEN_ENABLED")
    assert(not active and removes==6)
    local locate=L.nearestTrainer
    L.nearestTrainer=function() return {kind="trainer",title="Trainer",id=11,key="trainer/11",pin=pin(.72,"trainer")} end
    L.db.autoPin=true
    command("trainer")
    click("Pin trainer")
    periodic()
    display.scripts.OnEvent(display,"QUEST_REMOVED",11)
    assert(active and active.x==.72)
    L.nearestTrainer=locate
    periodic()
    click("Clear trainer")
    assert(active and active.x==.51)
    command("compact")
    IsShiftKeyDown=val(true)
    click("Pin")
    IsShiftKeyDown=nil
    assert(not active and not L.db.autoPin)
    local arrow,foreign
    TomTom.RegisterCallback=function(_,event,fn) assert(event=="ArrowTargetChanged") arrow=fn end
    TomTom.IsCrazyArrowEmpty=function() return not foreign and not active end
    L.watchArrow()
    foreign={}
    arrow("ArrowTargetChanged",foreign)
    click("Resume")
    assert(L.db.autoPin and not active)
    foreign=nil
    arrow("ArrowTargetChanged",nil)
    periodic()
    assert(active and active.x==.51)
    arrow("ArrowTargetChanged",active)
    periodic()
    assert(active)
    foreign={}
    arrow("ArrowTargetChanged",foreign)
    periodic()
    assert(not active and L.db.autoPin)
    click("Pause")
    arrow("ArrowTargetChanged",nil)
    TomTom=nil
    print("PASS · external TomTom target takes priority")
    print("PASS · manual waypoint survives reranking and missing pins, automatic navigation follows the route")
end
-- Automatic guidance must be passive while another owner is active, even
-- during route calculations. The simulated provider has one shared route.
do
    local owner,stop,starts,clears="External",nil,0,0
    local api={version=2,minor=18,PlanRoute=noop}
    ShortestPathForever={API=api}
    api.JourneyState=function() return {busy=owner~=nil,owner=owner} end
    api.CurrentStop=function(name) if owner==name then return 1 end return nil,"none" end
    api.NavigateRoute=function(name,stops)
        assert(not InCombatLockdown() and not owner and name=="ForeverLantern")
        starts=starts+1 owner=name stop=stops[1]
        return true
    end
    api.Cancel=function(name)
        assert(not InCombatLockdown() and name=="ForeverLantern")
        if name==owner then owner=nil stop=nil clears=clears+1 end
    end
    click("Resume")
    periodic()
    assert(owner=="External" and starts==0)
    owner=nil
    C_Map.GetUserWaypoint=val({uiMapID=1})
    periodic()
    assert(starts==0)
    C_Map.GetUserWaypoint=nil
    periodic()
    assert(starts==1 and stop.x==.51 and stop.hold)
    periodic()
    assert(starts==1 and clears==0)
    local current=L.scan
    local position=.5
    local hbd={GetPlayerZonePosition=function() return position,.5,2 end}
    L.scan=function() local st=current() st.x=position st.hbd=hbd return st end
    periodic()
    position=.508
    proximity()
    assert(not stop and clears==1 and #findLabel("Kill Dark Enforcer")==1)
    position=.506
    proximity()
    assert(not stop and starts==1)
    position=.50
    proximity()
    assert(starts==2 and stop.x==.51)
    click("Pin")
    position=.508
    periodic()
    assert(stop.x==.51 and starts==2 and #findLabel("Unpin")==1)
    local p=quest.pins[1]
    p.x=.82
    periodic()
    assert(stop.x==.51 and #findLabel("Kill Dark Neophyte")==1)
    click("Unpin")
    assert(stop.x==.6 and starts==3)
    InCombatLockdown=val(true)
    display.scripts.OnEvent(display,"PLAYER_REGEN_DISABLED")
    p.x=.51
    position=.5
    periodic()
    display.scripts.OnEvent(display,"QUEST_LOG_UPDATE")
    assert(stop.x==.6 and starts==3)
    InCombatLockdown=val(false)
    display.scripts.OnEvent(display,"PLAYER_REGEN_ENABLED")
    assert(stop.x==.51 and starts==4)
    command("pause")
    assert(not owner and not L.db.autoPin)
    periodic()
    assert(not owner)
    command("resume")
    assert(owner and starts==5)
    owner="External"
    periodic()
    assert(owner=="External" and starts==5)
    owner=nil
    periodic()
    assert(starts==6 and stop.x==.51)
    quest.ready=true
    periodic()
    assert(stop.x==.65)
    InCombatLockdown=val(true)
    display.scripts.OnEvent(display,"PLAYER_REGEN_DISABLED")
    command("")
    assert(stop and not display:IsShown())
    InCombatLockdown=val(false)
    display.scripts.OnEvent(display,"PLAYER_REGEN_ENABLED")
    assert(not stop)
    quest.ready=nil
    L.scan=current
    ShortestPathForever=nil
    L.forgetTravel()
    command("compact")
    print("PASS · auto navigation, arrival and departure, manual hold, combat, pause, hand-in and other owners")
end
-- A HUD label can otherwise be drawn above the menu background and
-- beneath its buttons. Exercise the background, header and mode popup.
assert(display:GetFrameStrata()=="MEDIUM")
click("Menu")
assert(display:GetFrameStrata()=="DIALOG","menu background shares the HUD layer")
assert(findLabel("CHARACTER")[1].parent:GetFrameStrata()=="DIALOG")
click("Home")
assert(display:GetFrameStrata()=="MEDIUM")
click("Fastest")
assert(findLabel("Balanced")[1].parent:GetFrameStrata()=="DIALOG")
click("Balanced")
assert(L.db.mode=="Balanced")
click("Route")
size(304,341)
assert(display:GetFrameStrata()=="DIALOG")
click("Balanced")
assert(findLabel("Fastest")[1].parent:GetFrameStrata()=="FULLSCREEN_DIALOG")
click("Balanced")
assert(#findLabel("The Cult of the Damned")==1 and #findLabel("900 XP")==2) -- total and one delivery
assert(#findLabel("3 stops · 1 hand-in · 900 XP")==1)
assert(#findLabel("Dark Neophyte")==1 and #findLabel("Then turn in")==1)
assert(display.anchor[4]==114 and display.anchor[5]==-220)
click("Settings")
assert(#findLabel("SETTINGS")==1)
click("< Back")
assert(#findLabel("Then turn in")==1)
local planSteps=L.plan
L.plan=function(...)
    local planned=planSteps(...)
    table.insert(planned,2,{id=22,kind="turn",title="Another quest",label="Turn in",quest={xp=100},key="22/turn/0"})
    return planned
end
display.scripts.OnEvent(display,"QUEST_LOG_UPDATE")
assert(#findLabel("The Cult of the Damned")==2 and #findLabel("Another quest")==1)
local function numbered(name,number)
    local row=findLabel(name)[1].parent
    for _,f in ipairs(findLabel(number)) do if f.parent==row and f.text==number then return true end end
end
assert(numbered("Dark Neophyte","3") and numbered("Then turn in","4"))
L.plan=planSteps
display.scripts.OnEvent(display,"QUEST_LOG_UPDATE")
assert(#findLabel("The Cult of the Damned")==1 and #findLabel("Another quest")==0)
InCombatLockdown=val(true)
display.scripts.OnEvent(display,"PLAYER_REGEN_DISABLED")
size(205,30)
assert(display:GetFrameStrata()=="MEDIUM")
C_QuestLog.GetQuestObjectives=val({{numRequired=8,numFulfilled=3}})
display.scripts.OnEvent(display,"QUEST_LOG_UPDATE")
assert(#findLabel("3/8")==1)
InCombatLockdown=val(false)
display.scripts.OnEvent(display,"PLAYER_REGEN_ENABLED")
size(304,341)
assert(display:GetFrameStrata()=="DIALOG")
click("Then turn in")
size(250,108)
assert(display:GetFrameStrata()=="MEDIUM")
print("PASS · foreground menus and mode popup, combat and compact layer restoration")
assert(L.db.focus=="11/do/1")
click("Menu")
click("Details")
size(304,341)
quest.best={name="Frost Gloves",points=6.5,choice=true,icon=1234}
periodic()
assert(#findLabel("REWARD")==1 and #findLabel("900 XP")==1)
assert(findLabel("Frost Gloves")[1].parent.icon.texture==1234 and findLabel("+6.5 pts")[1].align=="RIGHT")
quest.best=nil
periodic()
assert(#findLabel("Frost Gloves")==0 and #findLabel("+6.5 pts")==0)
click("Settings")
click("Combat mini")
assert(L.db.combatMini==false)
display.scripts.OnEvent(display,"PLAYER_REGEN_DISABLED")
size(304,341)
display.scripts.OnEvent(display,"PLAYER_REGEN_ENABLED")
click("+",1)
click("-",2)
assert(L.db.scale==105 and L.db.opacity==90)
assert(math.abs(display.anchor[4]*display.scale-114)<.01)
assert(math.abs(display.anchor[5]*display.scale+220)<.01)
click("< Back")
click("Unlock")
size(250,108)
assert(not L.db.focus)
command("details")
click("Later")
assert(L.db.later["11/do/1"])
command("details")
click("Restore")
assert(not next(L.db.later))
assert(L.location({pin={zone="Other",x=.5,y=.6},dist=200}):match("200 yd"))
command("details")
click("Training")
size(304,341)
do
    assert(#findLabel("Visit a class trainer")==1 and #findLabel("Forget samples")==0)
    local prior=L.scan
    L.scan=function() local st=prior() st.level=2 return st end
    C_Spell={GetSpellTexture=function(id) if type(id)=="number" then return id+100 end end}
    C_CurrencyInfo={GetCoinTextureString=function(n) return n==10 and "10|Tcopper|t" or "1|Tsilver|t" end}
    L.db.lessons={
        rock={name="Rockbiter Weapon",rank=1,spell=8017,level=1,cost=10,available=true},
        earth={name="Earth Shock",rank=1,spell=8042,level=4,cost=100},
        late={name="Later spell",rank=1,level=8,cost=200},
    }
    periodic()
    assert(#findLabel("AVAILABLE AT LAST VISIT")==1 and #findLabel("Later 2")==1)
    local price=findLabel("10|Tcopper|t")[1]
    if price.align~="RIGHT" then price=findLabel("10|Tcopper|t")[2] end
    local spell=findLabel("Rockbiter Weapon")[1]
    assert(price.align=="RIGHT" and price.wrap==false and price.parent==spell.parent)
    assert(spell.parent.icon.texture==8117 and not spell.parent.icon.desat)
    assert(spell.anchor[4]+spell.w<283-price.w-7)
    click("Rockbiter Weapon")
    assert(#findLabel("Skipped")==1 and #findLabel("List 0")==1)
    click("Rockbiter Weapon")
    click("Later 2")
    assert(#findLabel("Level 4")==1 and #findLabel("Later spell")==1)
    local future=findLabel("Earth Shock")[1]
    assert(future.parent.icon.desat and future.parent.icon.texture==8142)
    assert(findLabel("1|Tsilver|t")[1].parent==future.parent)
    click("List 1")
    GetMoney=val(3)
    display.scripts.OnEvent(display,"PLAYER_MONEY")
    assert(#findLabel("TRAINING BUDGET")==1 and #findLabel("Save for training")==1)
    assert(#findLabel("0/1 affordable")==1)
    GetMoney=val(10)
    display.scripts.OnEvent(display,"PLAYER_MONEY")
    assert(#findLabel("1/1 affordable")==1)
    GetMoney=nil
    click("Now 1")
    L.db.lessons.rock.name=string.rep("Long spell name ",13)
    L.db.lessons.rock.available=false
    periodic()
    assert(#findLabel("AVAILABLE AT LAST VISIT")==0 and #findLabel("CHECK WITH TRAINER")==1)
    local long=findLabel("Long spell name")[1]
    assert(long.h>16 and long.parent.h>=long.h+15)
    local scroller=long.parent.parent.parent
    scroller.scripts.OnMouseWheel(scroller,-1)
    assert(scroller.scroll>0)
    periodic()
    assert(scroller.scroll>0)
    local oldScroll=scroller.scroll
    click("Menu")
    click("Dungeons")
    click("< Back")
    assert(#findLabel("CHARACTER")==1)
    click("< Back")
    assert(scroller.scroll==oldScroll and #findLabel("Long spell name")==1)
    L.scan=prior L.db.lessons=nil C_Spell=nil C_CurrencyInfo=nil
    periodic()
    assert(scroller.scroll==0 and #findLabel("Earth Shock")==0)
    print("PASS · trainer groups, live icons and currency, aligned prices, long spell rows, scrolling and recycled frames")
end
do
    local oldOpacity,oldScale,oldAuto=L.db.opacity,L.db.scale,L.db.autoPin
    local function same(t,c)
        for i=1,3 do assert(math.abs(t[i]-c[i])<.00001) end
    end
    click("Settings")
    click("Appearance")
    size(304,341)
    local header=assert(findLabel("APPEARANCE")[1])
    local home=assert(findLabel("Home")[1])
    local original=home.parent.fill.rgb
    for _,name in ipairs(L.theme.names) do
        if name~="Custom" then
            click(name)
            assert(L.db.theme==name)
            same(header.tint,L.theme.colors.heading)
            same(home.tint,L.theme.colors.accent)
            assert(#findLabel(name)==2)
        end
    end
    click("Emerald")
    assert(original~=home.parent.fill.rgb)
    local green=L.theme.copy(L.db)
    same(header.tint,green.heading)
    local picker
    ColorPickerFrame={IsShown=val(false),SetupColorPickerAndShow=function(_,options) picker=options end,
        GetColorRGB=function() return .93,.78,.99 end}
    click("Headings")
    picker.swatchFunc()
    assert(L.db.theme=="Custom" and L.db.customColors)
    same(header.tint,{.93,.78,.99})
    picker.cancelFunc()
    assert(L.db.theme=="Emerald" and not L.db.customColors)
    same(header.tint,green.heading)
    click("Accent")
    picker.swatchFunc()
    same(home.tint,{.93,.78,.99})
    local saved=L.db.customColors
    click("Frost")
    click("Buttons")
    picker.swatchFunc()
    picker.cancelFunc()
    assert(L.db.theme=="Frost" and L.db.customColors==saved)
    click("Custom")
    same(home.tint,{.93,.78,.99})
    ColorPickerFrame=nil
    click("Match native arrow")
    click("-")
    assert(L.db.matchArrow and L.db.opacity==(oldOpacity or 95)-5)
    click("< Back")
    click("< Back")
    assert(#findLabel("TRAINING")==1)
    click("Home")
    same(findLabel("Menu")[1].tint,{.93,.78,.99})
    command("theme")
    click("Defaults")
    assert(not L.db.matchArrow and not L.db.theme and not L.db.opacity)
    assert(saved==L.db.customColors and home.parent.fill.rgb==original)
    assert(L.db.autoPin==oldAuto and L.db.scale==oldScale)
    L.db.customColors=nil L.db.opacity=oldOpacity
    command("training")
    print("PASS · presets, live window colors, picker cancel, custom recall, opacity and theme reset")
end
click("Settings")
local oldAuto=L.db.autoPin
click("Auto navigation")
assert(L.db.autoPin~=oldAuto)
click("Auto navigation")
assert(L.db.autoPin==oldAuto)
click("Learning")
click("Steady route")
click("Level alerts")
assert(L.db.learning==false and L.db.steady==false and L.db.reminders==false)
L.db.samples={kills={[9]={n=5,sum=45}}}
click("Forget samples")
assert(L.db.samples)
click("Click to confirm")
assert(not L.db.samples)
click("Learning")
click("Steady route")
click("Level alerts")
assert(L.db.learning and L.db.steady and L.db.reminders)
click("< Back")
assert(#findLabel("TRAINING")==1)
click("Home")
size(250,108)
print("PASS · Assist settings, explicit reset, trainer pin overrides automatic navigation until cleared")
do
    local oldScan=L.scan
    local st=oldScan()
    st.level=2
    L.scan=function() return st end
    command("compact")
    L.db.lessons={}
    for i=1,35 do
        L.db.lessons["Spell#"..i]={name="Spell",rank=i,level=i+2,available=i==1,cost=i*10}
    end
    display.scripts.OnEvent(display,"SPELLS_CHANGED")
    assert(#findLabel("Train 1")==0)
    st.level=3
    display.scripts.OnEvent(display,"PLAYER_LEVEL_UP",3)
    assert(#findLabel("Train 1")==1)
    click("Train 1")
    click("Later 34")
    assert(#findLabel("Level 4")==1 and #findLabel("Level 14")==0)
    click(">")
    assert(#findLabel("Level 14")==1 and #findLabel("Level 4")==0)
    click("Pet")
    assert(#findLabel("Visit a pet trainer")>=1 and #findLabel("Level 14")==0)
    click("Profession")
    click("Weapon")
    assert(#findLabel("Visit a weapon master")>=1)
    click("Known")
    assert(#findLabel("No learned ranks recorded")==1)
    click("Home")
    -- Simulate a load-on-demand book after login, then combat, hide and reopen.
    local book=obj(UIParent)
    book.HookScript=methods.SetScript
    book.IsVisible=methods.IsShown
    book:Hide()
    PlayerSpellsFrame={SpellBookFrame=book}
    local listener=bookEvents
    assert(listener)
    listener.scripts.OnEvent(listener,"ADDON_LOADED","Blizzard_PlayerSpells")
    assert(#findLabel("Training")==0)
    book:Show() book.scripts.OnShow()
    assert(#findLabel("Training")==1)
    InCombatLockdown=val(true)
    listener.scripts.OnEvent(listener,"PLAYER_REGEN_DISABLED")
    assert(#findLabel("Training")==0)
    InCombatLockdown=val(false)
    listener.scripts.OnEvent(listener,"PLAYER_REGEN_ENABLED")
    click("Training")
    assert(#findLabel("AVAILABLE AT LAST VISIT")==1)
    book:Hide() book.scripts.OnHide()
    click("Home")
    assert(#findLabel("Training")==0)
    L.db.lessons=nil L.scan=oldScan
    display.scripts.OnEvent(display,"SPELLS_CHANGED")
    print("PASS · level badge, paged future ranks, category hints, lazy spellbook button and combat visibility")
end
command("reset")
assert(L.db.scale==nil and L.db.combatMini==nil and L.db.turns==1)
L.scan=scan
C_QuestLog.GetQuestObjectives=objectives
command("fastest")
print("PASS · compact default, grouped itinerary, lock, menu, combat progress, restoration and resize controls")
UnitClass=function()return "Priest","PRIEST" end
SlashCmdList.FOREVERLANTERN("spec 2")
assert(L.db.tree==2 and L.profile(L.db).name=="Holy")
SlashCmdList.FOREVERLANTERN("spec auto")
assert(not L.db.tree and L.profile(L.db).source=="default")
C_QuestLog.GetQuestTimers=function() return {{questID=7,questTimer=600}} end
command("compact")
periodic()
sessionTicker()
assert(#findLabel("10:00 left")>0)
now=now+1 sessionTicker()
assert(#findLabel("9:59 left")>0)
now=now-1
C_QuestLog.GetQuestTimers=nil
periodic()
command("gear")
size(304,341)
local function intellect() return L.profile(L.db).weights.INTELLECT end
local base=intellect()
click("Intellect")
assert(math.abs(intellect()-base-.1)<.001)
click("Intellect",1,"RightButton")
assert(intellect()==base)
command("gear INTELLECT 1.75")
assert(intellect()==1.75)
command("gear INTELLECT auto")
assert(intellect()==base and not L.profile(L.db).custom.INTELLECT)
click("Session")
sessionTicker()
assert(#findLabel("XP per hour")==1)
click("Reset session")
click("Click to reset")
assert(L.sessionStats().turns==0 and L.db.turns==1)
command("compact")
size(250,108)
print("PASS · live countdown, gear controls, session dashboard and isolated reset")
do
    local oldFaction,oldSkill=UnitFactionGroup,C_SkillInfo
    local oldTom=TomTom
    TomTom={AddWaypoint=function(_,map,x) initial=x return {} end,RemoveWaypoint=function() initial=nil end}
    UnitFactionGroup=function() return "Horde" end
    C_SkillInfo={GetSkillLineInfoByID=function(id)
        if id==171 then return {rank=60,maxRank=75,skillID=id,name="Alchemy"} end
    end}
    local oldDb,oldZones,oldJourney=modules.QuestieDB,modules.ZoneDB,modules.QuestieJourney
    modules.QuestieJourney={zoneMap={[2437]={[1234]=true},[17]={[1235]=true}}}
    modules.QuestieDB={
        GetQuest=function(id)
            if id==1234 or id==1235 then return {Id=id,level=10,name="Guide quest "..id,startedBy={{977}}} end
        end,
        GetNPC=function(_,id) if id==977 then return {name="Quartermaster",spawns={[17]={{66,50}}}} end end,
        IsDoable=function(id) return id==1234 or id==1235 end,
    }
    modules.ZoneDB={GetUiMapIdByAreaId=function()return 2 end,
        GetDungeonLocation=function() return {{17,72,50}} end}
    command("compact")
    periodic()
    local original=initial
    click("Route")
    click("Guides")
    size(304,341)
    assert(#findLabel("Guide quest 1235")==1)
    click("Follow · Off")
    assert(L.db.followLevels)
    click("Follow · On")
    assert(not L.db.followLevels)
    click("Lv 58-59")
    assert(#findLabel("PREVIEW")==1)
    click("Return to your level")
    click("Dungeons")
    click("Ragefire Chasm")
    assert(#findLabel("Guide quest 1234")==1 and #findLabel("Dungeon entrance")==1)
    click("< Back")
    click("Professions")
    click("Alchemy")
    assert(#findLabel("60/75")==1 and #findLabel("Journeyman")==1)
    click("Batch ×1")
    assert(#findLabel("Batch ×5")>0)
    assert(initial==original,"browsing should preserve navigation")
    command("dungeons")
    click("Ragefire Chasm")
    click("Dungeon entrance")
    size(250,108)
    assert(#findLabel("Pinned stop")==1 and initial==.72 and #findLabel("Skip")==0)
    periodic()
    assert(initial==.72)
    click("Unpin")
    command("professions")
    assert(#findLabel("YOUR SKILLS")==1)
    command("leveling")
    click("Guide quest 1235")
    assert(#findLabel("Talk to Quartermaster")==1 and initial==.66)
    click("Unpin")
    command("compact")
    modules.QuestieDB,modules.ZoneDB,modules.QuestieJourney=oldDb,oldZones,oldJourney
    UnitFactionGroup,C_SkillInfo=oldFaction,oldSkill
    command("nav off")
    assert(not initial)
    TomTom=oldTom
    periodic()
    print("PASS · guides tabs, live level, previews, recipe batch, entrance hold and manual quest pickup")
end
do
    command("menu")
    click("Navigation")
    size(304,341)
    click("Lantern Native")
    assert(L.db.navigator=="native" and #findLabel("Drag to position")==1)
    command("appearance")
    click("Match native arrow")
    click("< Back")
    assert(#findLabel("Color · Theme")==1)
    click("Color · Theme")
    assert(not L.db.matchArrow)
    click("Color · Gold")
    click("+",1)
    click("-",2)
    assert(L.db.navColor==2 and L.db.navScale==110 and L.db.navOpacity==90)
    L.db.navX,L.db.navY=120,260
    click("Reset position")
    assert(not L.db.navX and not L.db.navY)
    click("Daylight SPF")
    assert(#findLabel("Enable Daylight")==1 and #findLabel("Drag to position")==0)
    click("Off")
    assert(L.db.navigator=="off" and not initial and not L.nativeActive())
    command("compact")
    click("Nav off")
    assert(#findLabel("Guidance off")==1)
    command("nav auto")
    assert(L.navMode()=="auto" and L.navProvider()=="native")
    command("compact")
    print("PASS · navigation menu, provider switching, native controls, per-character settings and off mode")
end
for _,choice in ipairs({"XP","Items","Balanced","Explore","Solo","Fastest"}) do
    SlashCmdList.FOREVERLANTERN(choice:lower())
    assert(L.db.mode==choice)
    SlashCmdList.FOREVERLANTERN("route")
    SlashCmdList.FOREVERLANTERN("route")
    assert(not L.active or not L.active())
end
SlashCmdList.FOREVERLANTERN("test")
SlashCmdList.FOREVERLANTERN("Where next?")
assert(not canvas and not L.linkEnabled)
if not L.send then
    SlashCmdList.FOREVERLANTERN("link on")
    assert(not L.linkEnabled and not canvas)
    print("PASS · standalone guide has no link")
    return
end
L.send("test","")
assert(not L.active() and not canvas)
SlashCmdList.FOREVERLANTERN("link on")
assert(L.linkEnabled and not L.db.linkEnabled)
click("Menu")
click("Details")
click("Ask AI")
size(350,287)
click("< Back")
assert(#findLabel("DETAILS")==1)
click("Home")
size(250,108)
local message
local reply=L.reply
function L.reply(text)message=text;reply(text)end
SlashCmdList.FOREVERLANTERN("test")
assert(L.active() and #cells>72 and canvas.visible)
local function export(path)
 local f=assert(io.open(path,"wb"))
 local rows=#cells/120
 for y=0,95 do for x=0,287 do
  local yy=y<rows and y or y>=rows+24 and y-24
  local t=x<240 and yy and cells[math.floor(yy/2)*120+math.floor(x/2)+1]
  f:write(t and t.rgb or "\0\0\0\0")
 end end
 f:close()
end
if arg[1] then export(arg[1]) end
ForeverLanternReceive("stale","ignore");assert(L.active())
C_AddOns={LoadAddOn=function(name)
 assert(name=="ForeverLantern_R001")
 if arg[2] then dofile(arg[2]) else ForeverLanternReceive("12345678-3000-1","Connected. |c") end
 return true
end}
now=7.1;scheduled()
assert(not L.active() and message:match("^Connected%."))
SlashCmdList.FOREVERLANTERN("How do I finish this quest? Çığ")
assert(L.active())
if arg[1] then export(arg[1]..".ask") end
L.cancel("cancelled")
C_AddOns.LoadAddOn=function()return true end
SlashCmdList.FOREVERLANTERN("test")
assert(message:match("desktop app") and message:match("Lantern badge"))
now=8.5;scheduled()
assert(canvas.visible and L.active())
now=10.2;scheduled()
assert(L.active() and message:match("Still waiting"))
now=13.3;scheduled()
assert(not L.active() and not canvas.visible and message:match("No desktop reply"))
L.send(string.rep("x",440),string.rep("y",1100))
assert(canvas.visible and #cells==3120)
if arg[1] then export(arg[1]..".max") end
SlashCmdList.FOREVERLANTERN("link off")
assert(not L.linkEnabled and not L.active() and not canvas.visible)
print("PASS · window events, visual request, reply slot, stale-ID rejection and chat")
