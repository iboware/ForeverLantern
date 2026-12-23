local L={}
local function load(name) assert(loadfile("addon/"..name..".lua"))("ForeverLantern",L) end
load("Spec") load("Travel") load("Rewards")
load("Route")
load("Guide")
load("World")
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
db.mode="Explore";assert(#plan()==4)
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
 pins[{data={Id=id,Type=kind,Name=name,QuestData={name="Beta",level=10},ObjectiveIndex=1,ObjectiveData=kind=="do" and {} or nil}}]={x=x,y=.5,instanceID=1}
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
ready=true;path=L.plan(L.scan(),db,nil,100)
assert(path[1].kind=="turn" and path[1].pin.name=="Hunter")
Questie=nil;assert(L.plan(L.scan(),db,nil,100)[1].kind=="turn")
Questie={API={isReady=true}}
print("PASS · live-style log, Questie pickup and hand-in, log-only fallback")

local periodic
local now=3
local cells,display,canvas,scheduled={},nil,nil,nil
local methods,fonts={},{}
function methods:SetShown(on)self.visible=on end
function methods:SetSize(w,h)self.w=w self.h=h end
function methods:SetHeight(h)self.h=h end
function methods:SetPoint(a,owner,b,x,y) self.anchor={a,owner,b,x,y} end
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
function methods:GetWidth()return 1280 end
function methods:GetStringHeight()return 35 end
function methods:SetText(t)self.text=t end
function methods:CreateFontString()local f=obj(self) fonts[#fonts+1]=f return f end
function methods:CreateTexture(_,layer)
 local t=obj(self)
 if self.parent==canvas and layer=="OVERLAY" then cells[#cells+1]=t end
 return t
end
function methods:SetColorTexture(r,g,b)self.rgb=string.char(b*255,g*255,r*255,0)end
function methods:SetFrameStrata(s) if s=="TOOLTIP" then canvas=self end end
function CreateFrame(kind,name,p)
 local f=obj(p)
 if name=="ForeverLanternWindow" then display=f end
 return f
end
UIParent=obj()
SlashCmdList={}
GetTime=function()return now end
GetServerTime=val(12345678) time=val(120) GetPhysicalScreenSize=val(1280)
InCombatLockdown=val(false)
C_Timer={After=function(t,f)f()end,NewTicker=function(t,f) if t==.2 then scheduled=f elseif t==4 then periodic=f end return {Cancel=noop} end}
load("Window")
display.scripts.OnEvent(display,"PLAYER_LOGIN")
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
local scan,objectives=L.scan,C_QuestLog.GetQuestObjectives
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
    click("Waypoint")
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
    click("Waypoint")
    click("Waypoint",1,"RightButton")
    assert(not active and removes==2)
    click("Waypoint")
    command("details")
    click("Later")
    assert(not active and removes==3)
    command("details")
    click("Restore")
    IsShiftKeyDown=val(true)
    click("Waypoint")
    assert(active and L.db.autoPin)
    p.x=.82
    periodic()
    assert(active and active.x==.6 and removes==4)
    click("Auto pin")
    assert(not active and not L.db.autoPin and removes==5)
    IsShiftKeyDown=nil
    p.x=.51
    periodic()
    click("Waypoint")
    display.scripts.OnEvent(display,"QUEST_REMOVED",77)
    assert(active,"unrelated quest removal cleared the marker")
    InCombatLockdown=val(true)
    display.scripts.OnEvent(display,"PLAYER_REGEN_DISABLED")
    display.scripts.OnEvent(display,"QUEST_REMOVED",11)
    assert(active,"combat must not cancel navigation")
    InCombatLockdown=val(false)
    display.scripts.OnEvent(display,"PLAYER_REGEN_ENABLED")
    assert(not active and removes==6)
    TomTom=nil
    print("PASS · manual waypoint survives reranking and missing pins, auto pin follows the route")
end
click("Fastest")
click("Balanced")
assert(L.db.mode=="Balanced")
click("Route >")
size(290,278)
assert(#findLabel("The Cult of the Damned")==1 and #findLabel("900 XP")==2) -- total and one delivery
assert(#findLabel("3 stops · 1 hand-in · 900 XP")==1)
assert(#findLabel("Dark Neophyte")==1 and #findLabel("Then turn in")==1)
assert(display.anchor[4]==114 and display.anchor[5]==-220)
local planSteps=L.plan
L.plan=function(...)
    local planned=planSteps(...)
    table.insert(planned,2,{id=22,kind="turn",title="Another quest",label="Turn in",quest={xp=100},key="22/turn/0"})
    return planned
end
display.scripts.OnEvent(display,"QUEST_LOG_UPDATE")
assert(#findLabel("The Cult of the Damned")==2 and #findLabel("Another quest")==1)
assert(#findLabel("3  Dark Neophyte")==1 and #findLabel("4  Then turn in")==1)
L.plan=planSteps
display.scripts.OnEvent(display,"QUEST_LOG_UPDATE")
assert(#findLabel("The Cult of the Damned")==1 and #findLabel("Another quest")==0)
InCombatLockdown=val(true)
display.scripts.OnEvent(display,"PLAYER_REGEN_DISABLED")
size(205,30)
C_QuestLog.GetQuestObjectives=val({{numRequired=8,numFulfilled=3}})
display.scripts.OnEvent(display,"QUEST_LOG_UPDATE")
assert(#findLabel("3/8")==1)
InCombatLockdown=val(false)
display.scripts.OnEvent(display,"PLAYER_REGEN_ENABLED")
size(290,278)
click("Then turn in")
size(250,108)
assert(L.db.focus=="11/do/1")
click("...")
size(304,310)
click("Combat mini")
assert(L.db.combatMini==false)
display.scripts.OnEvent(display,"PLAYER_REGEN_DISABLED")
size(304,310)
display.scripts.OnEvent(display,"PLAYER_REGEN_ENABLED")
click("+",1)
click("-",2)
assert(L.db.scale==105 and L.db.opacity==90)
assert(math.abs(display.anchor[4]*display.scale-114)<.01)
assert(math.abs(display.anchor[5]*display.scale+220)<.01)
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
click("...")
click("Ask AI")
size(350,256)
click("< Back")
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
