local L={db={navigator="native"}}
for _,name in ipairs({"Travel","World","Theme","Navigation"}) do assert(loadfile("addon/"..name..".lua"))("ForeverLantern",L) end
local map,x,y,facing=2,.5,.5,0
local dead,busy,combat=false,false,false
local h={GetPlayerZonePosition=function() return x,y,map end}
local s={map=2,w=1000,h=800,hbd=h,quests={[5]={objectives={{numFulfilled=2,numRequired=6}}}}}
local target={id=5,key="5/do/1",index=1,kind="do",title="Test",pin={map=2,x=.6,y=.5,name="Scout"}}
GetPlayerFacing=function() return facing end
UnitIsDeadOrGhost=function() return dead end
InCombatLockdown=function() return combat end
GetUnitSpeed=function() return 0,7 end
local function near(a,b) assert(math.abs(a-b)<.00001) end
assert(L.navigate(target,s))
L.navSnapshot(s)
local r=L.navReading(0)
near(r.angle,-math.pi/2)
assert(r.text=="2/6  Scout" and r.range:find("Direct · 100 yd · ~14s",1,true))
facing=-math.pi/2
near(L.navReading(1).angle,0)
facing=0
L.db.metric=true
assert(L.navReading(2).range:find("91 m"))
x=.59 assert(L.navReading(3).arrived)
x=.584 assert(L.navReading(4).arrived)
x=.57 assert(not L.navReading(5).arrived)
map=3 assert(not L.navReading(6))
map=2 x=.5
h.GetZoneDistance=function() return 70,0,70 end
near(L.navReading(7).angle,0)
h.GetZoneDistance=nil
L.navProgress({numFulfilled=4,numRequired=6})
assert(L.navReading(8).text=="4/6  Scout")
dead=true assert(not L.navReading(9))
dead=false
L.navigate(nil)
assert(not L.navReading(10))
-- Without Questie's position library a same-zone map pin still works.
s.hbd=nil
C_Map={GetBestMapForUnit=function()return map end,
    GetPlayerMapPosition=function()return {GetXY=function()return x,y end} end}
assert(L.navigate(target,s))
near(L.navReading(11).angle,-math.pi/2)
C_Map.GetUserWaypoint=function() return {} end
assert(not L.navReading(12) and L.navigationLost())
L.navigate(nil)
assert(not L.navigate(target,s))
C_Map=nil
s.hbd=h
print("PASS · native facing, direct ETA, yards and metres, objective progress, arrival and departure")

local starts,stops,restores,hides,pins=0,0,0,0,0
local who,why,foreign
local api={version=2,minor=15,PlanRoute=function() end}
ShortestPathForever={API=api}
api.JourneyState=function() return {busy=who~=nil} end
api.CurrentStop=function(owner) if owner==who then return 1 end return nil,"none" end
api.NavigateRoute=function(owner,steps)
    assert(not combat and not who and steps[1].hold)
    starts=starts+1 who=owner return true
end
api.Cancel=function(owner)
    assert(not combat)
    if owner==who then stops=stops+1 who=nil end
end
api.Guidance=function()
    if why then return nil,why end
    return {owner=who,point={map=2,x=.5,y=.4}}
end
api.Journey=function() return {owner=who,secondsLeft=92} end
api.SetArrowShown=function(owner,shown)
    assert(owner=="ForeverLantern")
    if shown then restores=restores+1 else hides=hides+1 end
    return true
end
TomTom={AddWaypoint=function() pins=pins+1 return {} end,
    RemoveWaypoint=function() pins=pins-1 end,IsCrazyArrowEmpty=function() return not foreign end}
assert(L.navigate(target,s))
r=L.navReading(21)
near(r.angle,0)
assert(r.range:match("~1m 32s") and hides==1 and pins==0)
assert(L.navReading(22) and hides==1)
why="cast" assert(not L.navReading(23) and restores==1)
why="paused" assert(not L.navReading(24))
x=.59 assert(L.navReading(25).arrived)
x=.5 why=nil
foreign=true assert(not L.navReading(26) and restores==2)
foreign=false
assert(L.navReading(27))
who="Player" assert(not L.navReading(28) and restores==3)
assert(L.navigationLost())
L.navigate(nil)
assert(who=="Player" and stops==0 and not L.navigate(target,s))
who=nil
L.db.navigator="daylight"
assert(not L.navigate(target,s) and L.navNotice():find("Daylight"))
C_AddOns={IsAddOnLoaded=function(name) return name=="DaylightSPF" end}
assert(L.navigate(target,s) and not L.nativeActive() and pins==0 and starts==2)
L.navigate(nil)
L.db.navigator="tomtom"
assert(L.navigate(target,s) and pins==1 and starts==2)
L.navigate(nil) assert(pins==0)
L.db.navigator="spf"
assert(L.navigate(target,s) and starts==3 and pins==0)
L.navigate(nil)
L.db.navigator="off"
assert(not L.navigate(target,s) and not who and pins==0 and stops==2)
L.db.navigator="auto"
assert(L.navProvider()=="daylight")
ShortestPathForever=nil
assert(L.navProvider()=="tomtom")
TomTom=nil
assert(L.navProvider()=="native")
print("PASS · SPF turns, arrival hold, Daylight handoff, TomTom isolation, off mode and arrow restoration")

local canvas,ticker
local noop=function() end
local function widget()
    return setmetatable({scripts={},shown=true},{
        __index=function() return noop end})
end
UIParent=widget()
function UIParent:GetEffectiveScale() return 1 end
function CreateFrame(_,name)
    local f=widget()
    function f:SetScript(key,fn) self.scripts[key]=fn end
    function f:Show() self.shown=true end
    function f:Hide() self.shown=false end
    function f:SetHeight(h) self.h=h end
    function f:CreateFontString()
        local t=widget()
        function t:SetWidth(w) self.w=w end
        function t:SetText(text) self.text=text end
        function t:SetTextColor(...) self.color={...} end
        function t:SetWordWrap(on) self.wrap=on end
        function t:SetHeight(h) self.h=h end
        function t:GetStringHeight() return 13*math.ceil(#self.text*6/self.w) end
        return t
    end
    function f:GetCenter() return 310,410 end
    function f:GetEffectiveScale() return 1 end
    function f:CreateLine()
        local line=widget()
        function line:SetStartPoint(_,_,a,b) self.x,self.y=a,b end
        function line:SetShown(on) self.shown=on end
        function line:SetColorTexture(...) self.color={...} end
        return line
    end
    if name then canvas=f else ticker=f end
    return f
end
GetTime=function() return 50 end
L.startNavigation()
L.navPreview(true)
assert(canvas.shown and canvas.strokes[10].shown)
L.db.theme,L.db.matchArrow,L.db.navColor="Arcane",true,3
L.theme.apply(L.db)
L.navPreview(true)
for i,c in ipairs(L.theme.colors.accent) do
    near(canvas.strokes[6].color[i],c)
    near(canvas.distance.color[i],c)
end
L.db.matchArrow=false
L.navPreview(true)
for i=1,3 do near(canvas.distance.color[i],L.navColors[3][i+1]) end
print("PASS · matching native arrow and distance, manual color restored")
canvas.scripts.OnDragStart(canvas)
L.navPreview(true)
canvas.scripts.OnDragStop(canvas)
assert(L.db.navX==310 and L.db.navY==410)
L.navPreview(false) assert(not canvas.shown)
assert(L.navigate(target,s))
local function tick() ticker.scripts.OnUpdate(ticker,.1) end
tick()
assert(canvas.shown)
near(canvas.strokes[6].x,16)
assert(canvas.h==84)
local old=target.pin.name
target.pin.name="Investigate the disappearance of Edward Heartweaver in the Ruins of Lordaeron"
assert(L.navigate(target,s))
tick()
assert(canvas.task.wrap and canvas.task.text==target.pin.name)
assert(canvas.h>84 and canvas.task.h>=canvas.task:GetStringHeight())
near(canvas.strokes[6].x,16)
target.pin.name=old
assert(L.navigate(target,s))
tick()
assert(canvas.h==84)
x=.59 tick()
assert(canvas.shown and not canvas.strokes[10].shown)
L.db.hidden=true tick() assert(not canvas.shown)
L.navigate(nil)
L.db.hidden=false
ShortestPathForever={API=api}
L.db.navigator="native"
assert(L.navigate(target,s))
tick()
assert(canvas.shown and who=="ForeverLantern")
local before=restores
L.navPreview(true)
who="Player"
tick()
assert(not canvas.shown and restores==before+1)
L.navigate(nil)
assert(who=="Player")
print("PASS · arrow and diamond drawing, draggable preview, character anchor and hidden state")
