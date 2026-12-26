local _,L=...
-- Planning stays independent of presentation. Only an owned, active SPF
-- journey may lend its turn instructions to our native arrow.
local owner="ForeverLantern"
local marker,foreign,active,hiddenBy,canvas
local dragging=false
L.arriveAt,L.leaveAt=12,20 -- yards
local function read(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c=pcall(fn,...)
    if not ok then return end
    if issecretvalue and (issecretvalue(a) or issecretvalue(b) or issecretvalue(c)) then return end
    return a,b,c
end
local function tomBusy()
    return TomTom and read(TomTom.IsCrazyArrowEmpty,TomTom)==false
end
function L.watchArrow()
    if TomTom and TomTom.RegisterCallback then
        pcall(TomTom.RegisterCallback,L,"ArrowTargetChanged",function(_,uid) foreign=uid end)
    end
end
function L.navigationBusy()
    return L.providerBusy() or read(C_Map and C_Map.GetUserWaypoint) or tomBusy() or false
end
local function daylight()
    return read(C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded,"DaylightSPF")
end
L.navChoices={{"auto","Auto"},{"native","Lantern Native"},{"daylight","Daylight SPF"},
    {"spf","Shortest Path Forever"},{"tomtom","TomTom"},{"off","Off"}}
function L.navMode()
    return L.db and L.db.navigator or "auto"
end
function L.navProvider()
    local mode=L.navMode()
    if mode~="auto" then return mode end
    if L.travelAPI() then return daylight() and "daylight" or "spf" end
    if TomTom and TomTom.AddWaypoint then return "tomtom" end
    return "native"
end
function L.navNotice()
    local mode=L.navProvider()
    if mode=="off" then return "Guidance off. Choose a provider in Navigation." end
    if mode=="daylight" and not daylight() then return "Enable Daylight UI and Daylight SPF." end
    if (mode=="spf" or mode=="daylight") and not L.travelAPI() then return "Enable Shortest Path Forever (API 2.15+)." end
    if mode=="tomtom" and not (TomTom and TomTom.AddWaypoint) then return "Enable TomTom to use this mode." end
end
function L.nativeActive()
    return active and active.mode=="native"
end
function L.keepsArrival()
    local mode=L.navProvider()
    return L.nativeActive() or mode=="native" or mode=="daylight"
end
function L.navigationLost()
    if marker then
        return (foreign and foreign~=marker) or (TomTom and read(TomTom.IsValidWaypoint,TomTom,marker)==false)
    end
    if active and not active.routed then return L.navigationBusy() end
    return L.providerLost()
end
local function release()
    if hiddenBy then
        read(hiddenBy.SetArrowShown,owner,true)
        hiddenBy=nil
    end
    if canvas then
        if dragging then canvas:StopMovingOrSizing() dragging=false end
        canvas:Hide()
    end
end
local function suppress(a)
    if hiddenBy==a then return true end
    if read(a.SetArrowShown,owner,false)==true then hiddenBy=a return true end
end
function L.navigate(v,s)
    if InCombatLockdown and InCombatLockdown() then return end
    release()
    if marker and TomTom then read(TomTom.RemoveWaypoint,TomTom,marker) end
    marker,active=nil,nil
    L.providerWaypoint(nil)
    if not (v and v.pin) or L.navNotice() then return end
    local mode,p,a=L.navProvider(),v.pin,L.travelAPI()
    if mode=="spf" or mode=="daylight" then
        if L.providerWaypoint(v) then return true end
        if L.navMode()~="auto" then return end
        mode=TomTom and TomTom.AddWaypoint and "tomtom" or "native"
    end
    if mode=="tomtom" then
        marker=read(TomTom.AddWaypoint,TomTom,p.map,p.x,p.y,
          {title="Lantern · "..v.title,persistent=false,silent=true,from="Forever Lantern",minimap=true,world=true,crazy=true,cleardistance=0})
        if marker then return true end
        if L.navMode()~="auto" then return end
    end
    if L.navigationBusy() then return end
    local routed=a and a.Guidance and a.CurrentStop and a.SetArrowShown and L.providerWaypoint(v)
    active={mode="native",routed=routed,api=a,state=s,goal={map=p.map,x=p.x,y=p.y},
        title=v.title,kind=v.kind,id=v.id,index=v.index,detail=v.pin.name or v.caption or v.pickup or v.title}
    return true
end
function L.navProgress(o)
    if not active then return end
    active.progress=o and o.numRequired and o.numRequired>0 and o.numFulfilled
        and (o.numFulfilled.."/"..o.numRequired) or nil
end
function L.navSnapshot(s)
    if not active then return end
    active.state=s
    local q=s.quests and s.quests[active.id]
    L.navProgress(q and q.objectives and q.objectives[active.index])
end
-- WoW facing and Line geometry are counterclockwise from north. HBD's
-- world coordinates increase west and north. UI map coordinates run east/south.
local function vector(s,map,x,y,p)
    if not (p and p.map and p.x and p.y) then return end
    local h=s.hbd
    if h and h.GetZoneDistance then
        local d,west,north=read(h.GetZoneDistance,h,map,x,y,p.map,p.x,p.y)
        if d and west and north then return d,math.atan2(west,north) end
    end
    if p.map~=map or map~=s.map or not s.w or not s.h then return end
    local west,north=(x-p.x)*s.w,(y-p.y)*s.h
    return math.sqrt(west*west+north*north),math.atan2(west,north)
end
local function position(s)
    local h=s.hbd
    if h then
        local x,y,map=read(h.GetPlayerZonePosition,h)
        if x and y and map then return map,x,y end
    end
    local map=read(C_Map and C_Map.GetBestMapForUnit,"player")
    local pos=map and read(C_Map.GetPlayerMapPosition,map,"player")
    if pos then
        local x,y=read(pos.GetXY,pos)
        if x and y then return map,x,y end
    end
end
local function eta(t)
    if not t or t<0 or t>86400 then return "" end
    t=math.floor(t+.5)
    return t<60 and t.."s" or ("%dm %02ds"):format(math.floor(t/60),t%60)
end
-- Return nil on an ownership change, pause, flight prompt or missing
-- bearing. In that case the provider must immediately get its own UI back.
local function sample(now)
    local v=active
    if not v or not v.state or L.db.hidden or read(UnitIsDeadOrGhost,"player") or tomBusy() then return end
    local s,a=v.state,v.api
    local map,x,y=position(s)
    local facing=read(GetPlayerFacing)
    if not map or not facing then return end
    local distance,angle=vector(s,map,x,y,v.goal)
    local arrived=distance and distance<=(v.arrived and L.leaveAt or L.arriveAt)
    local prefix,seconds
    if v.routed then
        if not read(a.CurrentStop,owner) then return end
        -- Guidance copies the full walk. Sample it less often than facing.
        if not v.nextTurn or now>=v.nextTurn then
            local guidance,why=read(a.Guidance)
            v.turn=guidance and guidance.owner==owner and guidance.point or nil
            v.reason=why
            v.nextTurn=now+.2
            if guidance and guidance.owner~=owner then v.reason="foreign" end
        end
        -- SPF pauses a held stop inside its arrival radius. Only show
        -- the diamond while physically nearby and still owning that stop.
        if not v.turn and not (arrived and v.reason=="paused") then return end
        if not arrived then
            local toTurn,bearing=vector(s,map,x,y,v.turn)
            if not bearing then return end
            angle=bearing
            if not distance then distance=toTurn prefix="Next" end
        end
        if not v.nextETA or now>=v.nextETA then
            local j=read(a.Journey)
            v.seconds=j and j.owner==owner and j.secondsLeft or nil
            v.nextETA=now+1
        end
        seconds=v.seconds
        if not suppress(a) then return end
    else
        if not distance or L.navigationBusy() then return end
        local _,speed=read(GetUnitSpeed,"player")
        seconds=distance/((speed and speed>0) and speed or 7)
        prefix="Direct"
    end
    v.arrived=arrived
    local range=arrived and "Here" or ((prefix and prefix.." · " or "")..L.distanceText(distance))
    local estimate=eta(seconds)
    if not arrived and estimate~="" and seconds>0 then range=range.." · ~"..estimate end
    return {angle=angle-facing,arrived=arrived,range=range,
        text=(v.progress and v.progress.."  " or "")..v.detail}
end
function L.navReading(now)
    local ok,result=pcall(sample,now)
    if ok and result then return result end
    release()
end
L.navColors={{"Gold",1,.77,.30},{"Mint",.35,1,.82},{"Ice",.49,.81,1},{"White",1,1,1}}
local function place()
    local d=L.db
    canvas:ClearAllPoints()
    canvas:SetScale((d.navScale or 100)/100)
    canvas:SetAlpha((d.navOpacity or 100)/100)
    if d.navX and d.navY then
        local ratio=UIParent:GetEffectiveScale()/canvas:GetEffectiveScale()
        -- Saved positions are the center of the original 84-unit preview.
        -- Anchor the top so wrapping a caption never moves the arrow.
        canvas:SetPoint("TOP",UIParent,"BOTTOMLEFT",d.navX*ratio,d.navY*ratio+42)
    else canvas:SetPoint("TOP",UIParent,"TOP",0,-60) end
end
local shapes={
    {{0,16,-14,-9},{0,16,14,-9},{-14,-9,0,-3},{0,-3,14,-9},{0,10,0,-2}},
    {{0,14,-12,0},{-12,0,0,-14},{0,-14,12,0},{12,0,0,14}}
}
local function create()
    canvas=CreateFrame("Frame","ForeverLanternDirection",UIParent)
    canvas:SetSize(280,84)
    canvas:SetClampedToScreen(true)
    canvas:SetMovable(true)
    canvas:RegisterForDrag("LeftButton")
    canvas:SetScript("OnDragStart",function(self) dragging=true self:StartMoving() end)
    canvas:SetScript("OnDragStop",function(self)
        dragging=false
        self:StopMovingOrSizing()
        local x,y=self:GetCenter()
        if x and y then
            local scale=self:GetEffectiveScale()/UIParent:GetEffectiveScale()
            L.db.navX,L.db.navY=x*scale,y*scale
            place()
        end
    end)
    canvas.strokes={}
    for i=1,10 do
        local line=canvas:CreateLine(nil,i<=5 and "BACKGROUND" or "ARTWORK")
        line:SetThickness(i<=5 and 7 or 3.5)
        canvas.strokes[i]=line
    end
    local function caption(y,font)
        local f=canvas:CreateFontString(nil,"OVERLAY",font)
        f:SetPoint("TOP",canvas,"TOP",0,y)
        f:SetSize(216,18)
        f:SetWordWrap(false)
        f:SetShadowColor(0,0,0,1)
        f:SetShadowOffset(1,-1)
        return f
    end
    canvas.distance=caption(-46,"GameFontNormal")
    canvas.task=caption(-64,"GameFontHighlightSmall")
    canvas.task:SetWidth(280)
    canvas.task:SetWordWrap(true)
    if canvas.task.SetNonSpaceWrap then canvas.task:SetNonSpaceWrap(true) end
    canvas.task:SetJustifyH("CENTER")
    canvas:EnableMouse(false)
    place()
end
local function paint(r)
    if not canvas then create() end
    local color=L.navColors[L.db.navColor] or L.navColors[1]
    local red,green,blue=color[2],color[3],color[4]
    if L.db.matchArrow then red,green,blue=unpack(L.theme.colors.accent) end
    local shape=shapes[r.arrived and 2 or 1]
    local angle=r.arrived and 0 or r.angle
    local c,s=math.cos(angle),math.sin(angle)
    local function rotate(x,y) return x*c-y*s,-23+x*s+y*c end
    for i,line in ipairs(canvas.strokes) do
        local p=shape[(i-1)%5+1]
        line:SetShown(p~=nil)
        if p then
            if i<=5 then line:SetColorTexture(.025,.034,.05,.92)
            else line:SetColorTexture(red,green,blue,1) end
            line:SetStartPoint("TOP",canvas,rotate(p[1],p[2]))
            line:SetEndPoint("TOP",canvas,rotate(p[3],p[4]))
        end
    end
    canvas.distance:SetTextColor(red,green,blue)
    canvas.distance:SetText(r.range)
    -- Facing updates run frequently. Measure only when the objective changes.
    if canvas.lastText~=r.text then
        canvas.task:SetHeight(0)
        canvas.task:SetText(r.text)
        local h=math.max(18,math.ceil(canvas.task:GetStringHeight())+2)
        canvas.task:SetHeight(h)
        canvas:SetHeight(66+h)
        canvas.lastText=r.text
    end
    canvas:Show()
end
local preview=false
function L.navPreview(on)
    if not on and not preview then return end
    if on then
        if active and active.routed then
            local a=active.api
            on=not tomBusy() and read(a.CurrentStop,owner) and suppress(a) or false
        elseif L.navigationBusy() then on=false end
    end
    preview=on
    if canvas then
        canvas:EnableMouse(on)
        if not on then release() end
    end
    if on then
        if dragging then return end
        if not canvas then create() end
        place()
        canvas:EnableMouse(true)
        paint({angle=-.55,range="Preview",text="Drag to position"})
    end
end
function L.startNavigation()
    local ticker=CreateFrame("Frame")
    local elapsed=0
    ticker:SetScript("OnUpdate",function(_,dt)
        if not preview and not active then return end
        elapsed=elapsed+dt
        if elapsed<.065 then return end
        elapsed=0
        if preview then
            if (hiddenBy and (not read(hiddenBy.CurrentStop,owner) or tomBusy()))
                or (not hiddenBy and L.navigationBusy()) then
                L.navPreview(false)
            end
            return
        end
        local r=L.navReading(GetTime())
        if r and not pcall(paint,r) then release() end
    end)
end
