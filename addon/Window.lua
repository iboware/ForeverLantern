local _,L=...
local frame=CreateFrame("Frame","ForeverLanternWindow",UIParent)
frame:SetSize(250,108)
frame:SetFrameStrata("MEDIUM")
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:Hide()

-- Preserve the visible top left when switching cards, even after a drag
-- snapped to the bottom or right edge of the screen.
local function anchor()
    local p=L.db.position or {"TOPLEFT","TOPLEFT",68,-156}
    frame:ClearAllPoints()
    local scale=(L.db.scale or 100)/100
    frame:SetPoint(p[1],UIParent,p[2],p[3]/scale,p[4]/scale)
end
local function remember()
    local x,y=frame:GetLeft(),frame:GetTop()
    if x and y then
        local scale=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
        L.db.position={"TOPLEFT","TOPLEFT",x*scale,y*scale-UIParent:GetHeight()}
        anchor()
    end
end
frame:SetScript("OnDragStart",function(self) self:StartMoving() end)
frame:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() remember() end)

local gold,teal,white,muted={1,.79,.43},{.45,.91,.80},{.96,.95,.90},{.69,.75,.80}
local function rect(parent,x,y,w,h,r,g,b,a)
    local t=parent:CreateTexture(nil,"BACKGROUND")
    t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    t:SetSize(w,h)
    t:SetColorTexture(r,g,b,a or 1)
    return t
end
local function label(parent,x,y,w,h,font,color)
    local t=parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlight")
    t:SetSize(w,h)
    t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    t:SetTextColor(unpack(color or white))
    t:SetJustifyH("LEFT")
    t:SetJustifyV("MIDDLE")
    return t
end
local function button(parent,x,y,w,title,fn)
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(w,23)
    b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    rect(b,0,0,w,23,.12,.19,.22)
    local t=label(b,1,0,w-2,23,"GameFontHighlightSmall",teal)
    t:SetJustifyH("CENTER")
    t:SetText(title)
    t:SetWordWrap(false)
    b.label=t
    b:SetScript("OnEnter",function() t:SetTextColor(unpack(gold)) end)
    b:SetScript("OnLeave",function() t:SetTextColor(unpack(teal)) end)
    b:SetScript("OnClick",fn)
    return b
end
local function line(parent,x,y,w,h,color,font)
    local t=label(parent,x,y,w,h,font or "GameFontHighlightSmall",color)
    t:SetWordWrap(false)
    return t
end
local function tip(owner,title,body)
    GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
    GameTooltip:SetText(title)
    if body then GameTooltip:AddLine(body,.86,.92,.92,true) end
    GameTooltip:Show()
end
local function tooltip(b,title,body)
    b:SetScript("OnEnter",function(self)
        self.label:SetTextColor(unpack(gold))
        tip(self,title,type(body)=="function" and body() or body)
    end)
    b:SetScript("OnLeave",function(self)
        self.label:SetTextColor(unpack(teal))
        GameTooltip:Hide()
    end)
    b:SetScript("OnHide",function(self)
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
end
local bg=frame:CreateTexture(nil,"BACKGROUND",nil,-8)
bg:SetAllPoints()
local rim=rect(frame,0,0,250,2,.81,.56,.22)
local state,steps,chosen,first,sessionTurns,marked
local refresh,edit,renderRoute,renderDetails
local linked,fighting=false,false
local view="card"
local pages={}
local function page(id,w,h)
    local p=CreateFrame("Frame",nil,frame)
    p:SetPoint("TOPLEFT")
    p:SetSize(w,h)
    p:Hide()
    pages[id]={panel=p,w=w,h=h}
    return p
end
local card=page("card",250,108)
local routes=page("route",290,278)
local info=page("details",304,310)
local chat=page("chat",350,256)
local combat=page("combat",205,30)
local menu=CreateFrame("Frame",nil,frame)
menu:Hide()
menu:SetFrameStrata("DIALOG")
menu:SetSize(148,172)
menu:EnableMouse(true)
menu:SetClampedToScreen(true)
rect(menu,0,0,148,172,.035,.065,.09)
local function layout()
    menu:Hide()
    local active=fighting and L.db and L.db.combatMini~=false and "combat" or view
    local pageInfo=pages[active]
    if edit and active~="chat" then edit:ClearFocus() end
    frame:SetSize(pageInfo.w,pageInfo.h)
    rim:SetWidth(pageInfo.w)
    for id,p in pairs(pages) do p.panel:SetShown(id==active) end
    if L.db then anchor() end
end
local function open(id)
    view=id
    layout()
    if id=="route" then renderRoute(true)
    elseif id=="details" then renderDetails() end
end
local function compact() open("card") end
local function back(parent,name)
    button(parent,10,7,52,"< Back",compact)
    line(parent,70,8,parent==info and 85 or 121,21,gold,"GameFontNormal"):SetText(name)
end
local function clearWaypoint()
    if marked then L.navigate(nil) marked=nil end
end
local function hide()
    L.db.hidden=true frame:Hide()
    L.forgetTravel()
    clearWaypoint()
    if L.active and L.active() then L.cancel("Stopped waiting.") end
    compact()
end
local modes={}
local picks={
    {"Fastest","Shortest estimated completion time"},
    {"XP","Prioritize early XP payouts"},
    {"Items","Prioritize useful gear"},
    {"Balanced","Balance travel, XP and gear"},
    {"Solo","Include nearby solo pickups"},
    {"Explore","Favor new nearby quests"},
}
local function setMode(name)
    menu:Hide()
    if name~=L.db.mode then
        L.db.mode=name
        L.db.focus=nil
        chosen=nil
    end
    refresh()
    if view=="route" then renderRoute(true) end
end
for i,pick in ipairs(picks) do
    local name=pick[1]
    modes[name:lower()]=name
    tooltip(button(menu,5,6+(i-1)*27,138,name,function() setMode(name) end),name,pick[2])
end
local function modeButton(parent,x)
    local b=button(parent,x,6,74,"",function(self)
        if menu:IsShown() then menu:Hide() return end
        menu:ClearAllPoints()
        menu:SetPoint("TOPRIGHT",self,"BOTTOMRIGHT",0,-2)
        if self:GetBottom() and self:GetBottom()<176 then
            menu:ClearAllPoints()
            menu:SetPoint("BOTTOMRIGHT",self,"TOPRIGHT",0,2)
        end
        menu:Show()
    end)
    b.label:SetWidth(59)
    for i=0,3 do rect(b,60+i,10+i,7-2*i,1,.45,.91,.80) end
    tooltip(b,"Choose a plan","Four current-log plans and two pickup modes.")
    return b
end
frame:SetScript("OnMouseDown",function() menu:Hide() end)
local cardMode=modeButton(card,166)
local routeMode=modeButton(routes,206)
-- Keep a small snapshot, not an entire previous quest scan. A manual click
-- selects a particular spot even if the optimizer later prefers another one.
local function mark(v)
    local p=v.pin
    local ok=L.navigate(v)
    marked=ok and {key=v.key,id=v.id,kind=v.kind,index=v.index,map=p.map,x=p.x,y=p.y,
        title=v.title,location=L.location({pin=p})} or nil
    return ok
end
local function samePlace(v)
    local p=v and v.pin
    return marked and p and marked.key==v.key and marked.map==p.map
        and math.abs(marked.x-p.x)<.0001 and math.abs(marked.y-p.y)<.0001
end
local function stepEnded(m,s,db)
    if m.ended or db.later[m.key] then return true end
    local q=s.quests[m.id]
    -- Missing pins and incomplete log scans are not completion events.
    if not q then return false end
    if m.kind=="accept" then return not q.offer end
    if q.offer or q.failed then return true end
    if m.kind=="turn" then return false end
    local o=q.objectives and q.objectives[m.index]
    return q.ready or (o and (o.finished or
        ((o.numRequired or 0)>0 and (o.numFulfilled or 0)>=o.numRequired)))
end
-- Objective text can describe an item even when the map pin names a mob.
-- Prefer the actual log for non-kill tasks and unknown objective formats.
local function progress(o)
    if o and o.numRequired and o.numRequired>0 and o.numFulfilled then
        return ("%d/%d"):format(o.numFulfilled,o.numRequired)
    end
end
local function describe(v)
    local o=v.objective
    local name=v.pin and v.pin.name
    if v.kind=="turn" then return name and "Turn in to "..name or "Turn in quest","Ready to deliver" end
    if v.kind=="accept" then return name and "Talk to "..name or "Accept quest","New quest" end
    local text=o and o.text or ""
    local count=progress(o)
    if count and o.type=="monster" then
        local target=text:match("^%d+/%d+%s+(.+) slain$") or text:match("^(.+) slain:?%s+%d+/%d+$") or text:match("^(.+) slain$")
        if not target and text=="" then target=name end
        if target then
            local left=o.numRequired-o.numFulfilled
            return "Kill "..target.."  ×"..left,count.." slain",target
        end
    end
    if text=="" then text=v.detail or v.title end
    if count and text:find(count,1,true) then
        local clean=text:gsub("^"..count.."%s+",""):gsub(":?%s+"..count.."$","")
        if clean~="" and clean~=text then return clean,count end
        count=nil
    end
    return text,count or v.why
end
local function bearing(v)
    if v.unreachable then return "No path" end
    if not v.pin then return "Check log" end
    if v.trip and v.trip.mode=="Flight" then return "Flight" end
    if v.heading=="Here" then return "Here" end
    if v.heading and v.dist then return ("%s  %s"):format(v.heading,L.distanceText(v.dist)) end
    return v.pin.zone or "See map"
end
local title=line(card,10,6,151,22,gold,"GameFontNormal")
local task=label(card,10,28,230,33,"GameFontHighlight",white)
local countText=line(card,10,61,126,15,muted)
local loc=line(card,138,61,102,15,teal)
loc:SetJustifyH("RIGHT")
local miniName=line(combat,9,5,141,20,white,"GameFontHighlight")
local miniCount=line(combat,151,5,45,20,teal)
miniCount:SetJustifyH("RIGHT")
local waypoint=button(card,10,80,83,"Waypoint",function(_,mouse)
    menu:Hide()
    if InCombatLockdown() then print("Lantern · Change guidance after combat.") return end
    if mouse=="RightButton" then
        L.db.autoPin=false
        clearWaypoint()
        refresh()
    elseif IsShiftKeyDown and IsShiftKeyDown() then
        L.db.autoPin=not L.db.autoPin
        if not L.db.autoPin then clearWaypoint() end
        refresh()
    elseif first and first.pin then
        if not mark(first) then print("Lantern · Enable Shortest Path Forever or TomTom.") end
    else print("Lantern · No verified coordinates for this step.") end
end)
waypoint:RegisterForClicks("LeftButtonUp","RightButtonUp")
tooltip(waypoint,"Route guidance",function()
    local current=marked and (marked.title.."  ·  "..marked.location.."\n") or ""
    return current.."Click to mark this step. Right-click to clear. Shift-click to toggle Auto pin."
end)
local function showRoute()
    if view=="route" then compact() else open("route") end
end
button(card,100,80,78,"Route >",showRoute)
local more=button(card,185,80,55,"...",function() open("details") end)
tooltip(more,"Details and controls","Rewards, progress, lock, defer, log, optional chat and appearance.")
local function renderCard()
    cardMode.label:SetText(L.db.mode)
    routeMode.label:SetText(L.db.mode)
    waypoint.label:SetText(L.db.autoPin and "Auto pin" or "Waypoint")
    if first then
        local text,amount,short=describe(first)
        title:SetText(first.title)
        task:SetText(text)
        countText:SetText((L.db.focus==first.key and "Locked · " or "")..(amount or ""))
        loc:SetText(bearing(first))
        miniName:SetText(short or (first.kind=="do" and text) or (first.pin and first.pin.name) or first.title)
        miniCount:SetText(progress(first.objective) or first.label)
    else
        local paused=next(L.db.later)~=nil
        title:SetText("Forever Lantern")
        task:SetText(paused and "Steps deferred" or "No open steps")
        countText:SetText(paused and "Use ... to restore" or "Try Solo or Explore")
        loc:SetText(state.zone)
        miniName:SetText("Lantern")
        miniCount:SetText("—")
    end
end

back(routes,"ROUTE")
local header=line(routes,10,34,270,18,muted)
local hint=line(routes,10,254,270,18,muted)
local routeScroll=CreateFrame("ScrollFrame",nil,routes)
routeScroll:SetPoint("TOPLEFT",routes,"TOPLEFT",10,-55)
routeScroll:SetSize(270,195)
local list=CreateFrame("Frame",nil,routeScroll)
list:SetSize(269,195)
routeScroll:SetScrollChild(list)
local thumb=rect(routes,283,55,2,195,.32,.65,.59)
local function scrollTo(y)
    local limit=math.max(0,list:GetHeight()-195)
    local pos=math.min(limit,math.max(0,y))
    routeScroll:SetVerticalScroll(pos)
    thumb:SetShown(limit>0)
    if limit>0 then
        local size=math.max(14,195*195/(limit+195))
        thumb:SetHeight(size)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPLEFT",routes,"TOPLEFT",283,-55-(195-size)*pos/limit)
    end
end
routeScroll:EnableMouseWheel(true)
routeScroll:SetScript("OnMouseWheel",function(self,by)
    scrollTo(self:GetVerticalScroll()-by*44)
end)
local function duration(sec)
    if not sec then return "?" end
    return sec<60 and "<1m" or ("~%dm"):format(math.ceil(sec/60))
end
local function focusStep(v)
    if v.forecast then
        for _,step in ipairs(steps) do
            if step.id==v.id and step.kind=="do" then v=step break end
        end
    end
    if not v.forecast then L.db.focus=v.key compact() refresh() end
end
local function makeRow()
    local b=CreateFrame("Button",nil,list)
    b:SetWidth(269)
    local r={button=b,heading=line(b,4,0,261,23,gold,"GameFontNormal")}
    local block=CreateFrame("Frame",nil,b)
    block:SetPoint("BOTTOMLEFT")
    block:SetSize(269,43)
    r.tint=rect(block,0,0,269,43,.08,.14,.17)
    r.text=line(block,4,3,214,18,white,"GameFontHighlight")
    r.eta=line(block,220,3,44,18,teal)
    r.eta:SetJustifyH("RIGHT")
    r.sub=line(block,4,22,261,17,muted)
    b:SetScript("OnClick",function() if r.step then focusStep(r.step) end end)
    b:SetScript("OnEnter",function(self)
        local v=r.step
        if not v then return end
        r.tint:SetAlpha(1)
        local data={v.detail,L.location(v),L.tripText(v)}
        if v.kind=="turn" then data[#data+1]=L.rewardText(v.quest) end
        data[#data+1]=v.forecast and "Preview · Click to lock the next objective." or "Click to lock this step."
        tip(self,v.title,table.concat(data,"\n"))
    end)
    b:SetScript("OnLeave",function() r.tint:SetAlpha(.55) GameTooltip:Hide() end)
    b:SetScript("OnHide",function(self) if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    return r
end
local function quantity(n,noun)
    return n.." "..noun..(n==1 and "" or "s")
end
local lines={}
renderRoute=function(reset)
    if not steps then return end
    local totals=steps.summary
    if totals then
        local xp=totals.turns>totals.missing and ((totals.estimate and "~" or "")..totals.xp..(totals.missing>0 and "+" or "").." XP") or "XP ?"
        header:SetText(("%s · %s · %s · %s"):format(
            quantity(totals.mapped,"stop"),quantity(totals.turns,"hand-in"),xp,duration(totals.mapped>0 and totals.seconds or nil)))
        hint:SetText(("%d/%d routed · %s · %d unplaced"):format(
            totals.measured,totals.mapped,quantity(totals.flights,"flight"),totals.unknown))
    else
        header:SetText("Nearby steps · Choose Fastest for travel times")
        hint:SetText("Click a step to lock it.")
    end
    if #steps==0 then header:SetText("No open steps") end
    -- Group only adjacent steps. Reordering here would change the actual trip.
    local y,previous=0,nil
    for i,v in ipairs(steps) do
        if not lines[i] then lines[i]=makeRow() end
        local r=lines[i]
        r.step=v
        local new=v.id~=previous
        local height=new and 68 or 45
        r.button:ClearAllPoints()
        r.button:SetPoint("TOPLEFT",list,"TOPLEFT",0,-y)
        r.button:SetHeight(height)
        r.button:Show()
        r.heading:SetShown(new)
        r.heading:SetText(new and v.title or "")
        r.tint:SetAlpha(.55)
        local text,_,short=describe(v)
        if short then text=short.." · "..progress(v.objective)
        elseif v.kind=="do" and v.objective and v.objective.text and v.objective.text~="" then
            text=v.objective.text
        end
        local p=v.pin
        local place=p and ("%.1f, %.1f"):format(p.x*100,p.y*100) or "No marker"
        if p and p.map~=state.map and p.zone then place=p.zone.."  "..place end
        local via=L.tripText(v)
        if v.kind=="turn" then
            text=(v.forecast and "Then turn in" or "Turn in").." · "..L.rewardText(v.quest)
            if p and p.name then place=p.name.." · "..place end
        elseif v.kind=="accept" then
            text="Accept"..(p and p.name and " · "..p.name or "")
        end
        r.text:SetText(i.."  "..text)
        r.text:SetTextColor(unpack(v.kind=="turn" and gold or i==1 and teal or white))
        r.eta:SetText(v.eta and duration(v.eta) or "")
        r.sub:SetText(place..(via~="" and (" · "..via) or ""))
        previous=v.id
        y=y+height
    end
    for i=#steps+1,#lines do lines[i].step=nil lines[i].button:Hide() end
    list:SetHeight(math.max(195,y))
    scrollTo(reset and 0 or routeScroll:GetVerticalScroll())
end

back(info,"DETAILS")
local units=button(info,157,7,74,"Yards",function()
    L.db.metric=not L.db.metric
    refresh()
end)
tooltip(units,"Distance units","Switch between yards and metres. Metric distances use kilometres from 1 km. Saved per character.")
button(info,237,7,57,"Hide",hide)
local xp=line(info,10,36,185,17,muted)
local spec=line(info,196,36,98,17,teal)
spec:SetJustifyH("RIGHT")
rect(info,10,56,284,2,.15,.22,.24)
local bar=rect(info,10,56,1,2,.23,.78,.67)
local infoScroll=CreateFrame("ScrollFrame",nil,info)
infoScroll:SetPoint("TOPLEFT",info,"TOPLEFT",10,-65)
infoScroll:SetSize(284,118)
local description=CreateFrame("Frame",nil,infoScroll)
description:SetSize(283,118)
infoScroll:SetScrollChild(description)
local explanation=label(description,0,0,282,118,"GameFontHighlight",white)
explanation:SetJustifyV("TOP")
infoScroll:EnableMouseWheel(true)
infoScroll:SetScript("OnMouseWheel",function(self,by)
    self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-by*32)))
end)
local lock=button(info,10,189,65,"Lock",function()
    if first then
        if L.db.focus==first.key then L.db.focus=nil else L.db.focus=first.key end
        compact() refresh()
    end
end)
button(info,81,189,65,"Later",function()
    if first then L.db.later[first.key]=time()+600 L.db.focus=nil chosen=nil compact() refresh() end
end)
button(info,152,189,72,"Restore",function()
    L.db.later={} L.db.focus=nil chosen=nil compact() refresh()
end)
button(info,230,189,64,"Log",function()
    if first and first.kind~="accept" and QuestMapFrame_OpenToQuestDetails then
        QuestMapFrame_OpenToQuestDetails(first.id)
    elseif ToggleQuestLog then ToggleQuestLog()
    elseif ToggleWorldMap then ToggleWorldMap() end
end)
local miniToggle=button(info,10,218,137,"",function()
    L.db.combatMini=L.db.combatMini==false
    layout() refresh()
end)
local ai=button(info,153,218,141,"Ask AI",function() if linked then open("chat") end end)
local off=line(info,153,218,141,23,muted)
off:SetJustifyH("CENTER")
off:SetText("Desktop link off")
local function appearance()
    frame:SetScale((L.db.scale or 100)/100)
    bg:SetColorTexture(.034,.059,.084,(L.db.opacity or 95)/100)
    anchor()
end
local function setting(y,name,key,default,lo,hi)
    local text=line(info,10,y,168,23,muted)
    local function adjust(delta)
        L.db[key]=math.max(lo,math.min(hi,(L.db[key] or default)+delta))
        appearance() refresh()
    end
    button(info,185,y,51,"-",function() adjust(-5) end)
    button(info,242,y,52,"+",function() adjust(5) end)
    return function() text:SetText(name.."  ·  "..(L.db[key] or default).."%") end
end
local showScale=setting(247,"Scale","scale",100,75,140)
local showOpacity=setting(276,"Background","opacity",95,40,100)
local lastDescription
renderDetails=function()
    if not state then return end
    local profile=state.profile
    local fraction=UnitXP("player")/math.max(1,UnitXPMax("player"))
    bar:SetWidth(math.max(1,284*math.min(1,fraction)))
    xp:SetText(("Lv %d · %.0f%% XP · %d done (+%d)"):format(
        state.level,fraction*100,L.db.turns,L.db.turns-sessionTurns))
    spec:SetText(profile and (profile.name..(profile.source=="default" and " ?" or "")) or "Class fallback")
    ai:SetShown(linked) off:SetShown(not linked)
    lock.label:SetText(L.db.focus and "Unlock" or "Lock")
    miniToggle.label:SetText(L.db.combatMini==false and "Combat mini · Off" or "Combat mini · On")
    units.label:SetText(L.db.metric and "m / km" or "Yards")
    showScale() showOpacity()
    local v=first
    local data={"No open steps. Restore deferred steps or try Solo."}
    if v then
        data={v.title,v.detail,L.location(v)}
        local trip=L.tripText(v)
        if trip~="" then data[#data+1]=trip end
        if v.trip and v.trip.tip then data[#data+1]=v.trip.tip end
        if v.kind~="accept" then data[#data+1]=L.rewardText(v.quest) end
        if v.quest.best and v.quest.best.points and profile then
            data[#data+1]="Estimated points against equipped gear for "..profile.name.."."
        end
    end
    explanation:SetHeight(0)
    explanation:SetText(table.concat(data,"\n"))
    local h=math.max(118,explanation:GetStringHeight()+6)
    description:SetHeight(h) explanation:SetHeight(h)
    local key=v and v.key
    if key~=lastDescription then infoScroll:SetVerticalScroll(0) end
    lastDescription=key
end

back(chat,"ASK AI")
local chatBody=CreateFrame("Frame",nil,chat)
chatBody:SetPoint("TOPLEFT",chat,"TOPLEFT",0,-34)
chatBody:SetSize(350,221)
rect(chatBody,14,0,322,1,.25,.30,.31)
local caption=label(chatBody,14,6,323,18,"GameFontNormalSmall",gold)
caption:SetText("ASK ABOUT THIS STEP")
local scroll=CreateFrame("ScrollFrame",nil,chatBody)
scroll:SetSize(320,106)
scroll:SetPoint("TOPLEFT",chatBody,"TOPLEFT",15,-28)
local body=CreateFrame("Frame",nil,scroll)
body:SetSize(318,106)
scroll:SetScrollChild(body)
local answer=label(body,0,0,316,106,"GameFontHighlight",white)
answer:SetJustifyV("TOP")
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel",function(self,by)
    self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-by*38)))
end)
function L.reply(text)
    answer:SetHeight(0)
    answer:SetText(text)
    local height=math.max(106,answer:GetStringHeight()+6)
    body:SetHeight(height) answer:SetHeight(height)
    scroll:SetVerticalScroll(0)
end
L.reply("Open Forever Lantern on your computer and choose Continue with ChatGPT. Use /lantern test to check the link offline. Send shares your question, level, class, zone and up to three steps.")
rect(chatBody,14,142,322,28,.087,.13,.16)
edit=CreateFrame("EditBox",nil,chatBody)
edit:SetPoint("TOPLEFT",chatBody,"TOPLEFT",20,-142)
edit:SetSize(310,28)
edit:SetFontObject("GameFontHighlight")
edit:SetMaxBytes(440)
edit:SetAutoFocus(false)
edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
local function ask(q,offline)
    if not linked then
        print("Lantern · The desktop link is off. No request sent.")
        return
    end
    if L.active() then return end
    if not q or not q:find("%S") then edit:SetFocus() return end
    if not state then refresh() end
    open("chat")
    edit:ClearFocus()
    caption:SetText(offline and "OFFLINE LINK TEST" or "Q  ·  "..q:gsub("|","||"))
    L.send(q,offline and "" or L.context(state,steps))
end
edit:SetScript("OnEnterPressed",function(self) ask(self:GetText()) end)
button(chatBody,14,176,107,"Explain step",function() ask("How do I complete step 1? Give precise short directions.") end)
button(chatBody,126,176,81,"Cancel",function() if L.active and L.active() then L.cancel("Stopped waiting. A sent request may still complete.") end end)
button(chatBody,212,176,124,"Send",function() ask(edit:GetText()) end)
label(chatBody,14,201,323,17,"GameFontHighlightSmall",muted):SetText("External link  ·  Shares your question and route on send")
local function setLink(on)
    if on and not L.send then
        print("Lantern · This guide-only installation has no desktop link.")
        return
    end
    linked=on
    L.linkEnabled=on
    if not on and L.active and L.active() then L.cancel("Stopped waiting.") end
    compact()
    if on then
        print("Lantern · Experimental link enabled until reload. External game data access has no confirmed Blizzard approval. /lantern link off disables it.")
    else
        print("Lantern · Desktop requests disabled. Quit the desktop app to stop its screen checks.")
    end
end
local function update()
    if not L.db or not frame:IsShown() or InCombatLockdown() then return end
    state=L.scan()
    local db=L.db
    steps=L.plan(state,db,chosen,time())
    first=steps[1]
    chosen=first and first.key
    if marked and stepEnded(marked,state,db) then clearWaypoint() end
    if db.autoPin and first and first.pin and not samePlace(first) then mark(first) end
    if chosen then db.previous=chosen end
    renderCard()
    if view=="route" then renderRoute(false)
    elseif view=="details" then renderDetails() end
end
-- In combat only refresh the counter of the last target, without scanning,
-- navigating or reranking the quest log. Ignore restricted objective data.
local function combatProgress()
    if not first or first.kind~="do" or not first.index then return end
    local objectives=C_QuestLog.GetQuestObjectives(first.id)
    local objective=objectives and objectives[first.index]
    local n=progress(objective)
    if n then miniCount:SetText(n) end
end
local reported
refresh=function()
    local ok,err=pcall(update)
    if not ok and not reported then
        reported=true print("Lantern · "..tostring(err))
    end
end
local queued
local function queue()
    if queued then return end
    queued=true
    C_Timer.After(.35,function() queued=nil refresh() end)
end
frame:SetScript("OnEvent",function(_,event,...)
    if event~="PLAYER_LOGIN" and not L.db then return end
    if marked and (event=="QUEST_REMOVED" or event=="QUEST_TURNED_IN" or event=="QUEST_ACCEPTED") then
        local id=...
        if id==marked.id and (event~="QUEST_ACCEPTED" or marked.kind=="accept") then
            marked.ended=true -- cleanup on the next out-of-combat refresh
        end
    end
    if event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" then
        fighting=event=="PLAYER_REGEN_DISABLED"
        layout()
        if fighting then return end
    elseif event=="QUEST_LOG_UPDATE" and fighting then
        pcall(combatProgress)
        return
    end
    if event=="TAXIMAP_OPENED" or event=="TAXIMAP_CLOSED" or event=="ZONE_CHANGED_NEW_AREA"
        or event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_MOUNT_DISPLAY_CHANGED" then L.forgetTravel() end
    if event=="TRAIT_CONFIG_UPDATED" or event=="PLAYER_TALENT_UPDATE" then L.resetSpec() end
    if event=="PLAYER_LOGIN" then
        ForeverLanternProgress=ForeverLanternProgress or {}
        L.db=ForeverLanternProgress
        local d=L.db
        d.mode=modes[(d.mode or ""):lower()] or "Fastest" d.later=d.later or {} d.turns=d.turns or 0
        sessionTurns=d.turns
        chosen=d.previous
        fighting=InCombatLockdown()
        appearance()
        if d.position and d.position[1]~="TOPLEFT" then remember() end
        layout()
        if not d.hidden then frame:Show() end
        C_Timer.NewTicker(4,function() if frame:IsShown() then refresh() end end)
        print("Lantern · /lantern opens your guide. /lantern route shows your itinerary.")
    elseif L.db and event=="QUEST_TURNED_IN" then
        local id,gain=...
        L.progress(L.db,event,id,gain,time())
        if state and state.quests[id] and L.db.history and L.db.history[1] then
            L.db.history[1].title=state.quests[id].title
        end
    end
    queue()
end)
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","QUEST_LOG_UPDATE","QUEST_TURNED_IN",
    "QUEST_ACCEPTED","QUEST_REMOVED","PLAYER_XP_UPDATE","PLAYER_EQUIPMENT_CHANGED","PLAYER_LEVEL_UP","ZONE_CHANGED_NEW_AREA","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do frame:RegisterEvent(e) end
for _,event in ipairs({"TAXIMAP_OPENED","TAXIMAP_CLOSED","PLAYER_MOUNT_DISPLAY_CHANGED","TRAIT_CONFIG_UPDATED","PLAYER_TALENT_UPDATE"}) do
    pcall(frame.RegisterEvent,frame,event)
end
SLASH_FOREVERLANTERN1="/lantern"
SLASH_FOREVERLANTERN2="/flan"
SlashCmdList.FOREVERLANTERN=function(text)
    if not L.db then return end
    text=text:match("^%s*(.-)%s*$")
    if text=="" and frame:IsShown() then hide() return end
    frame:Show() L.db.hidden=false
    local unit=text:lower():match("^units%s+(%S+)$")
    if unit=="metric" or unit=="yards" then
        L.db.metric=unit=="metric"
        refresh()
        print("Lantern · Distances in "..(L.db.metric and "metres and kilometres." or "yards."))
        return
    elseif text:lower()=="units" or unit then
        print("Lantern · "..(L.db.metric and "Metric" or "Yards").." · /lantern units metric or /lantern units yards")
        return
    end
    if text=="reset" then
        clearWaypoint()
        L.db.position=nil L.db.scale=nil L.db.opacity=nil L.db.combatMini=nil
        appearance() compact()
        L.db.later={} L.db.focus=nil chosen=nil
    end
    refresh()
    local pick=text:lower():match("^spec%s*(.*)$")
    if pick and (text:lower()=="spec" or text:lower():match("^spec%s")) then
        if pick=="auto" then L.db.tree=nil
        elseif pick:match("^[123]$") then L.db.tree=tonumber(pick) end
        L.resetSpec()
        refresh()
        local p=state and state.profile
        if p then
            print(("Lantern · %s · %s (%s) · %d/%d/%d"):format(p.class,p.name,p.source,unpack(p.points)))
            print("Lantern · /lantern spec auto or "..p.options)
        else print("Lantern · Class not available yet. Using item level.") end
    elseif text=="link on" then setLink(true)
    elseif text=="link off" then setLink(false)
    elseif modes[text:lower()] then setMode(modes[text:lower()])
    elseif text=="route" then showRoute()
    elseif text=="compact" then compact()
    elseif text=="details" then open("details")
    elseif text=="chat" and linked then open("chat")
    elseif text=="help" then
        print("Lantern · /lantern fastest, xp, items or balanced plans the current log. /lantern route displays every step.")
        print("Solo and Explore also suggest new quests. Click a route step to lock it.")
        print("Later defers a step for 10 minutes. Restore brings it back. Shift-click Waypoint for auto pins.")
        print("/lantern spec shows your weights profile. /lantern spec 1, 2, 3 or auto changes it.")
        print("/lantern units metric or /lantern units yards changes the distance display.")
        print("/lantern show, reset or stats. Use ... for details, controls and resizing.")
    elseif text=="test" then ask("LANTERN_PING",true)
    elseif text=="stats" then
        print(("Lantern · %d turn-ins · %d quest XP since installation"):format(L.db.turns,L.db.questXP or 0))
        for _,q in ipairs(L.db.history or {}) do
            local name=q.title or (C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(q.id)) or ("Quest #"..q.id)
            print(("%s  ·  %s  ·  +%d XP"):format(date("%d %b %H:%M",q.at),name,q.xp))
        end
    elseif text~="" and text~="reset" and text~="show" then ask(text) end
end
