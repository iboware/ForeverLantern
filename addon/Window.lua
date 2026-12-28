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

local theme,colors=L.theme,L.theme.colors
local gold,teal,white,muted=colors.heading,colors.accent,{.96,.95,.90},{.69,.75,.80}
local function rect(parent,x,y,w,h,color)
    local t=parent:CreateTexture(nil,"BACKGROUND")
    t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    t:SetSize(w,h)
    theme.fill(t,color)
    return t
end
local function label(parent,x,y,w,h,font,color)
    local t=parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlight")
    t:SetSize(w,h)
    t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    theme.text(t,color or white)
    t:SetJustifyH("LEFT")
    t:SetJustifyV("MIDDLE")
    return t
end
local function button(parent,x,y,w,title,fn,h)
    h=h or 23
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(w,h)
    b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    b.fill=rect(b,0,0,w,h,colors.button)
    local t=label(b,1,0,w-2,h,"GameFontHighlightSmall",teal)
    t:SetJustifyH("CENTER")
    t:SetText(title)
    t:SetWordWrap(false)
    b.label=t
    b:SetScript("OnEnter",function() theme.text(t,gold) end)
    b:SetScript("OnLeave",function() theme.text(t,teal) end)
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
        theme.text(self.label,gold)
        tip(self,title,type(body)=="function" and body() or body)
    end)
    b:SetScript("OnLeave",function(self)
        theme.text(self.label,teal)
        GameTooltip:Hide()
    end)
    b:SetScript("OnHide",function(self)
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
end
local bg=frame:CreateTexture(nil,"BACKGROUND",nil,-8)
bg:SetAllPoints()
local rim=rect(frame,0,0,250,2,colors.edge)
local state,steps,chosen,first,sessionTurns,marked
local refresh,edit,renderRoute,renderDetails,renderAssist,renderSettings,renderNext,renderPerformance,renderGear
local showGuides,renderGuides,renderAppearance
local linked,fighting=false,false
local view="card"
local pages,history={},{}
local dock=CreateFrame("Frame",nil,frame)
dock:SetSize(284,23)
dock:SetPoint("BOTTOM",frame,"BOTTOM",0,7)
local shortcuts={}
local function page(id,w,h)
    local p=CreateFrame("Frame",nil,frame)
    p:SetPoint("TOPLEFT")
    p:SetSize(w,h)
    p:Hide()
    pages[id]={panel=p,w=w,h=h}
    return p
end
local card=page("card",250,108)
local directory=page("menu",304,310)
local routes=page("route",304,310)
local info=page("details",304,310)
local assist=page("assist",304,310)
local renderNav,showFinder,showQuest,renderFinder,renderQuest,searchInput
local navPanel=page("navigation",304,310)
local settings=page("settings",304,310)
local chat=page("chat",350,256)
local combat=page("combat",205,30)
local menu=CreateFrame("Frame",nil,frame)
menu:Hide()
menu:SetSize(148,172)
menu:EnableMouse(true)
menu:SetClampedToScreen(true)
rect(menu,0,0,148,172,colors.background)
local function layout()
    menu:Hide()
    local active=fighting and L.db and L.db.combatMini~=false and "combat" or view
    local pageInfo=pages[active]
    if active~="navigation" or fighting then L.navPreview(false) end
    if searchInput and (active~="finder" or fighting) then searchInput:ClearFocus() end
    if edit and active~="chat" then edit:ClearFocus() end
    local expanded=active~="card" and active~="combat"
    dock:SetShown(expanded)
    -- Keep HUD overlays below the whole open panel, including its backdrop
    -- and headings. The mode picker must also clear the route's scroll rows.
    frame:SetFrameStrata(expanded and "DIALOG" or "MEDIUM")
    menu:SetFrameStrata(expanded and "FULLSCREEN_DIALOG" or "DIALOG")
    for id,b in pairs(shortcuts) do
        theme.text(b.label,active==id and gold or teal)
        b.indicator:SetShown(active==id)
    end
    frame:SetSize(pageInfo.w,pageInfo.h+(expanded and 31 or 0))
    rim:SetWidth(pageInfo.w)
    for id,p in pairs(pages) do p.panel:SetShown(id==active) end
    if L.db then anchor() end
end
-- Each entry keeps just the local selection and scroll offset, never the
-- quest snapshot. Re-render live data before clamping a restored offset.
local function rememberPage()
    local p=pages[view]
    history[#history+1]={id=view,selection=p.save and p.save(),offset=p.position and p.position()}
    if #history>24 then table.remove(history,1) end
end
local function open(id,previous,change)
    if id=="card" then history={}
    elseif not previous and (view~=id or change) then rememberPage() end
    view=id
    local p=pages[id]
    if previous and p.restore then p.restore(previous.selection) end
    if change then change() end
    layout()
    if id=="finder" then renderFinder(not previous)
    elseif id=="quest" then renderQuest(true)
    elseif id=="guides" then renderGuides(true)
    elseif id=="route" then renderRoute(true)
    elseif id=="performance" then renderPerformance(true)
    elseif id=="gear" then renderGear(true)
    elseif id=="next" then renderNext(true)
    elseif id=="details" then renderDetails()
    elseif id=="assist" then renderAssist(true)
    elseif id=="navigation" then renderNav()
    elseif id=="appearance" then renderAppearance()
    elseif id=="settings" then renderSettings() end
    if previous and previous.offset and p.move then p.move(previous.offset) end
end
local function compact() open("card") end
local function goBack()
    local prior=table.remove(history)
    if prior then open(prior.id,prior) else compact() end
end
local function openTraining()
    open("assist",nil,function() pages.assist.restore({"class","now",1}) end)
end
local function back(parent,name)
    button(parent,10,7,52,"< Back",goBack)
    line(parent,70,8,(parent==chat or parent==navPanel) and 121 or 72,21,gold,"GameFontNormal"):SetText(name)
end
for i,spec in ipairs({{"card","Home"},{"route","Route"},{"assist","Training"},{"menu","Menu"}}) do
    local id=spec[1]
    local b=button(dock,(i-1)*72,0,68,spec[2],function() if view~=id then open(id) end end)
    b.indicator=rect(b,0,21,68,2,colors.edge)
    b.indicator:SetDrawLayer("BORDER")
    shortcuts[id]=b
end
local arrived
local arriveAt,leaveAt=L.arriveAt,L.leaveAt
local function clearWaypoint()
    if not marked then return end
    if fighting or InCombatLockdown() then marked.ended=true return end
    L.navigate(nil)
    marked=nil
end
local function hide()
    L.db.hidden=true frame:Hide()
    L.stopFight()
    L.clearHunt()
    L.stopClock() L.stopGear() L.traceTravel()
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
    L.db.chainGoal=nil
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
        if parent==card and L.db.chainGoal then showQuest(L.db.chainGoal) return end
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
    for i=0,3 do rect(b,60+i,10+i,7-2*i,1,colors.accent) end
    tooltip(b,"Route plan",function()
        if parent==card and L.db.chainGoal then return "Open the followed quest or stop following." end
        return "Four current-log plans and two pickup modes."
    end)
    return b
end
frame:SetScript("OnMouseDown",function() menu:Hide() end)
local cardMode=modeButton(card,166)
local routeMode=modeButton(routes,145)
-- Keep a small snapshot, not an entire previous quest scan. A manual click
-- selects a particular spot even if the optimizer later prefers another one.
local function mark(v,automatic)
    if fighting or InCombatLockdown() then return end
    local p=v.pin
    local ok=L.navigate(v,state)
    marked=ok and {automatic=automatic,key=v.key,id=v.id,kind=v.kind,index=v.index,map=p.map,x=p.x,y=p.y,
        title=v.title,location=L.location({pin=p}),pickup=v.pickup,caption=v.caption} or nil
    return ok
end
local function samePlace(m,v)
    local p=v and v.pin
    return m and p and m.key==v.key and m.map==p.map
        and math.abs(m.x-p.x)<.0001 and math.abs(m.y-p.y)<.0001
end
local function stepEnded(m,s,db)
    if m.ended then return true end
    if m.kind=="trainer" or m.kind=="guide" then return false end
    if db.later[m.key] then return true end
    if m.pickup and s.full then return true end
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
-- Keep the quest active on arrival. The wider departure radius prevents
-- flicker while looting or moving between nearby mobs at the same stop.
local function syncNavigation(v,s,db)
    if db.navigator=="off" then clearWaypoint() return end
    if marked and (stepEnded(marked,s,db) or L.navigationLost()) then clearWaypoint() end
    if marked and not marked.automatic then return end
    if not db.autoPin then clearWaypoint() return end
    if marked and marked.kind=="accept" then
        local offer=s.quests[marked.id]
        if offer and L.questRisk(offer,s.level,db) then clearWaypoint() end
    end
    if marked and steps.held then
        for _,step in ipairs(steps.held) do
            if marked.key==step.key then clearWaypoint() break end
        end
    end
    if not v or not v.pin or v.unreachable then
        if db.chainGoal or (v and v.unreachable) or (not v and s.total==0 and s.linked) then clearWaypoint() end
        return
    end
    local p=v.pin
    local radius=samePlace(arrived,v) and leaveAt or arriveAt
    if not L.keepsArrival() and v.dist and v.dist<=radius and p.map==s.map then
        arrived={key=v.key,map=p.map,x=p.x,y=p.y}
        clearWaypoint()
        return
    end
    arrived=nil
    if samePlace(marked,v) then return end
    clearWaypoint()
    if not L.navigationBusy() then mark(v,true) end
end
-- A four-second full scan can miss a nearby stop while running. Only read
-- position between scans and refresh once the arrival boundary is crossed.
local function checkArrival()
    if fighting or InCombatLockdown() or not frame:IsShown() or not L.db.autoPin then return end
    if L.keepsArrival() then return end
    if not first or not first.dist or first.dist>100 or not state.hbd then return end
    local away=samePlace(arrived,first)
    if marked and not marked.automatic then return end
    if not away and not samePlace(marked,first) then return end
    local ok,x,y,map=pcall(state.hbd.GetPlayerZonePosition,state.hbd)
    local p=first.pin
    if not ok or not x or not y or map~=state.map or p.map~=map then return end
    local dx,dy=(p.x-x)*state.w,(p.y-y)*state.h
    local range2=dx*dx+dy*dy
    if (away and range2>leaveAt^2) or (not away and range2<=arriveAt^2) then refresh() end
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
-- Use the selected source's blended rate. Rounding must not imply that
-- a rare drop is impossible or that a very likely drop is guaranteed.
local function dropLabel(v,compact)
    local rate=v.chance
    if v.kind~="do" or not v.kills or not rate or rate<=0 or rate>100 then return end
    local value=rate<1 and "<1" or (rate>99 and rate<100) and ">99" or math.floor(rate+.5)
    return value..(compact and "%" or "% drop")
end
local function bearing(v)
    if v.unreachable then return "No path" end
    if not v.pin then return "Check log" end
    if v.trip and v.trip.mode~="Walk" then return v.trip.mode end
    if v.heading=="Here" then return "Here" end
    if v.heading and v.dist then return ("%s  %s"):format(v.heading,L.distanceText(v.dist)) end
    return v.pin.zone or "See map"
end
local function deferStep()
    if not first or fighting or InCombatLockdown() then return end
    L.db.later[first.key]=time()+600
    L.db.chainGoal=nil L.db.focus=nil chosen=nil
    compact() refresh()
end
local function restoreSteps()
    L.db.chainGoal=nil L.db.later={} L.db.focus=nil chosen=nil
    compact() refresh()
end
local function skipHint()
    local hint="Skip this step for 10 minutes without abandoning the quest. Restore all steps in Menu > Details."
    return L.db.chainGoal and (hint.." This stops chain tracking.") or hint
end
local title=label(card,10,6,127,22,"GameFontNormal",gold)
local findButton=button(card,140,6,23,"|TInterface\\Icons\\INV_Misc_Spyglass_03:17:17|t",function() showFinder("") end)
tooltip(findButton,"Quest Finder","Search by quest name or ID. Browse prerequisites and saved quests.")
local task=label(card,10,28,230,33,"GameFontHighlight",white)
local countText=line(card,10,61,126,15,muted)
local loc=line(card,138,61,102,15,teal)
loc:SetJustifyH("RIGHT")
-- A manually pinned guide or pickup can cover an unrelated planned step.
local skip=button(card,200,58,40,"Skip",deferStep,19)
tooltip(skip,"Skip step",skipHint)
local restore=button(card,183,58,57,"Restore",restoreSteps,19)
tooltip(restore,"Restore all steps","Clear all skips and return to normal planning.")
local miniName=label(combat,9,5,141,20,"GameFontHighlight",white)
local miniCount=line(combat,151,5,45,20,teal)
miniCount:SetJustifyH("RIGHT")
-- Measure after reserving space for the visible action. Keep the title
-- and bottom controls anchored even when progress or directions wrap.
local actions=CreateFrame("Frame",nil,card)
actions:SetSize(250,23)
actions:SetPoint("BOTTOMLEFT",card,"BOTTOMLEFT",0,5)
for _,f in ipairs({title,task,countText,loc,miniName}) do
    f:SetWordWrap(true)
    if f.SetNonSpaceWrap then f:SetNonSpaceWrap(true) end
end
local function fitCard()
    local function measure(f)
        f:SetHeight(0)
        return math.ceil(f:GetStringHeight())
    end
    local function position(f,x,y,h)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT",card,"TOPLEFT",x,-y)
        f:SetHeight(h)
    end
    local pinned=marked and (marked.pickup or marked.caption)
    local action
    if not pinned then
        if first then action=skip
        elseif next(L.db.later) then action=restore end
    end
    skip:SetShown(action==skip)
    restore:SetShown(action==restore)
    local edge=action and 235-action:GetWidth() or 240
    local split=action==skip and 132 or action==restore and 112 or 138
    countText:SetWidth(split-14)
    loc:SetWidth(edge-split)
    local heading=math.max(22,measure(title)+4)
    local objective=math.max((action and 51 or 55)-heading,measure(task)+4)
    local status=math.max(action and 19 or 15,measure(countText)+2,measure(loc)+2)
    local y=6+heading+objective
    title:SetHeight(heading)
    position(task,10,6+heading,objective)
    position(countText,10,y,status)
    position(loc,split,y,status)
    if action then
        action:ClearAllPoints()
        action:SetPoint("RIGHT",card,"TOPRIGHT",-10,-y-status/2)
    end
    local mini=math.max(20,measure(miniName)+2)
    miniName:SetHeight(mini)
    local function resize(id,h)
        local page=pages[id]
        if page.h==h then return end
        page.h=h
        page.panel:SetHeight(h)
        if page.panel:IsShown() then frame:SetHeight(h) end
    end
    resize("card",y+status+32)
    resize("combat",mini+10)
end
local function setNavigation(enabled)
    L.db.autoPin=enabled
    refresh()
end
local function selectNav(key)
    if fighting or InCombatLockdown() then print("Lantern · Change guidance after combat.") return end
    if key~=L.navMode() then
        clearWaypoint()
        arrived=nil
        L.db.navigator=key
    end
    refresh()
end
local function navError()
    print("Lantern · "..(L.navNotice() or "No directions available. Check Navigation settings or finish the active journey."))
end
local waypoint=button(actions,10,0,36,"Pin",function(_,mouse)
    menu:Hide()
    if fighting or InCombatLockdown() then print("Lantern · Change guidance after combat.") return end
    if mouse=="RightButton" then
        clearWaypoint()
        setNavigation(false)
    elseif IsShiftKeyDown and IsShiftKeyDown() then
        setNavigation(not L.db.autoPin)
    elseif marked and not marked.automatic then
        clearWaypoint()
        refresh()
    elseif first and first.pin then
        if samePlace(marked,first) then marked.automatic=false
        elseif not mark(first) then navError() end
        refresh()
    else print("Lantern · No verified coordinates for this step.") end
end)
waypoint:RegisterForClicks("LeftButtonUp","RightButtonUp")
tooltip(waypoint,"Manual waypoint",function()
    local current=marked and (marked.title.."  ·  "..marked.location.."\n") or ""
    return current.."Pin holds a spot until you unpin, defer or finish the step. Right-click clears and pauses. Shift-click toggles automatic navigation."
end)
local navigation=button(actions,49,0,48,"Pause",function()
    if L.navMode()=="off" then open("navigation") return end
    menu:Hide()
    setNavigation(not L.db.autoPin)
end)
tooltip(navigation,"Auto navigation",function()
    if L.navMode()=="off" then return "Choose a provider to enable directions." end
    local status=L.db.autoPin and "Pause automatic directions." or "Resume automatic directions."
    return status.." Manual pins take priority. Changes apply outside combat. Choose a provider under Menu > Navigation."
end)
local function showRoute()
    if view=="route" then compact() else open("route") end
end
button(actions,100,0,40,"Route",showRoute)
local training=button(actions,143,0,57,"Train",openTraining)
local countLevel,countReady,countCheck
tooltip(training,"Training",function()
    return ("%d class ranks listed at your last visit. %d more to verify. Open a trainer with all filters visible to refresh."):format(countReady or 0,countCheck or 0)
end)
local more=button(actions,203,0,37,"Menu",function() open("menu") end)
tooltip(more,"Menu","Step details, guides, training, gear, session and settings.")
local function countSuffix(ready,check)
    if ready>0 then return " "..(ready>99 and "99+" or ready) end
    return check>0 and (" "..math.min(99,check).."?") or ""
end
local function renderTrainingCount()
    if countLevel~=state.level then
        -- A partially loaded book must never stop the live quest card.
        local ok,due=pcall(L.lessons,L.db,state.level)
        if not ok then training.label:SetText("Train") return end
        countLevel,countReady,countCheck=state.level,0,0
        for _,v in ipairs(due) do
            if v.source=="Listed" then countReady=countReady+1 else countCheck=countCheck+1 end
        end
    end
    local visible=L.db.reminders~=false
    local suffix=countSuffix(countReady,countCheck)
    training.label:SetText("Train"..(visible and suffix or ""))
    theme.text(training.label,visible and suffix~="" and gold or teal)
end
local function emptyGuide()
    if steps and steps.chainHint then return steps.chainHint,"Chain > to review" end
    if steps and steps.held then return "No solo steps in range","Route > Next zones" end
    if next(L.db.later) then return "Steps deferred","Up to 10 min" end
    if state.total==0 then return "Pick up a quest","Find a yellow !" end
    return "No open steps","Try Solo or Explore"
end
local function clockText(seconds)
    seconds=math.max(0,math.floor(seconds+.5))
    if seconds>=3600 then return ("%dh %02dm"):format(math.floor(seconds/3600),math.floor(seconds/60)%60) end
    return ("%d:%02d"):format(math.floor(seconds/60),seconds%60)
end
local function timerText(v,short)
    if not v or not v.quest.expires then return end
    local left=math.max(0,math.ceil(v.quest.expires-GetTime()))
    if left<=0 then return "Check timer" end
    local label=clockText(left)
    if not v.slack then return label.." left" end
    if short then return label..(v.slack<0 and " · At risk" or " left") end
    return label.." left · "..clockText(math.abs(v.slack))..(v.slack<0 and " short" or " spare")
end
local warning,danger={1,.79,.43},{1,.45,.32}
local function renderTimer()
    if not first or (marked and (marked.pickup or marked.caption)) then return end
    local t=timerText(first,true)
    if t then
        countText:SetText(t)
        theme.text(countText,first.slack and first.slack<0 and danger or warning)
        miniCount:SetText(clockText(first.quest.expires-GetTime()))
    end
end
local function renderCard()
    renderTrainingCount()
    theme.text(countText,muted)
    cardMode.label:SetText(L.db.chainGoal and "Chain >" or L.db.mode)
    routeMode.label:SetText(L.db.mode)
    waypoint.label:SetText(marked and not marked.automatic and "Unpin" or "Pin")
    navigation.label:SetText(L.navMode()=="off" and "Nav off" or L.db.autoPin and "Pause" or "Resume")
    if marked and marked.caption then
        title:SetText(marked.title)
        task:SetText(marked.caption)
        countText:SetText("Pinned stop")
        loc:SetText(marked.location)
        miniName:SetText(marked.title)
        miniCount:SetText("Pinned")
    elseif marked and marked.pickup then
        title:SetText(marked.title)
        task:SetText("Talk to "..marked.pickup)
        countText:SetText("Pinned pickup")
        loc:SetText(marked.location)
        miniName:SetText(marked.title)
        miniCount:SetText("Accept")
    elseif first then
        local text,amount,short=describe(first)
        title:SetText((first.risk and (first.risk.." · ") or "")..first.title)
        task:SetText(text)
        local locked=L.db.focus==first.key
        local rate=dropLabel(first,locked)
        if rate then
            local count=progress(first.objective)
            amount=count and not text:find(count,1,true) and (count.." · "..rate) or rate
        end
        countText:SetText((locked and "Locked · " or "")..(amount or ""))
        loc:SetText(bearing(first))
        miniName:SetText(short or (first.kind=="do" and text) or (first.pin and first.pin.name) or first.title)
        miniCount:SetText(progress(first.objective) or first.label)
        renderTimer()
    else
        local action,help=emptyGuide()
        title:SetText("Forever Lantern")
        task:SetText(action)
        countText:SetText(help)
        loc:SetText(state.zone)
        miniName:SetText("Lantern")
        miniCount:SetText("—")
    end
    fitCard()
end

-- Shared geometry for the three drill-down views. Only the list scrolls.
local green={.52,.91,.56}
local function right(parent,x,y,w,h,color)
    local f=line(parent,x,y,w,h,color)
    f:SetJustifyH("RIGHT")
    return f
end
local function panelHeader(parent,title)
    back(parent,title)
    local gear=C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("QuestLog-icon-setting")
    local caption=gear and "|A:QuestLog-icon-setting:13:13|a Settings" or "Settings"
    button(parent,225,7,69,caption,function()
        open("settings")
    end)
    rect(parent,10,35,284,1,colors.rule)
end
local function panelList(parent,top,height)
    local scroll=CreateFrame("ScrollFrame",nil,parent)
    scroll:SetPoint("TOPLEFT",parent,"TOPLEFT",10,-top)
    scroll:SetSize(284,height)
    local body=CreateFrame("Frame",nil,scroll)
    body:SetSize(283,height)
    scroll:SetScrollChild(body)
    local thumb=rect(parent,297,top,2,height,colors.thumb)
    local rows,n,y={},0,0
    local function move(pos)
        local limit=math.max(0,body:GetHeight()-height)
        pos=math.min(limit,math.max(0,pos))
        scroll:SetVerticalScroll(pos)
        thumb:SetShown(limit>0)
        if limit>0 then
            local size=math.max(14,height*height/(limit+height))
            thumb:SetHeight(size)
            thumb:ClearAllPoints()
            thumb:SetPoint("TOPLEFT",parent,"TOPLEFT",297,-top-(height-size)*pos/limit)
        end
    end
    for _,p in pairs(pages) do
        if p.panel==parent then
            p.position=function() return scroll:GetVerticalScroll() end
            p.move=move
        end
    end
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel",function(self,by) move(self:GetVerticalScroll()-by*42) end)
    local function make()
        local b=CreateFrame("Button",nil,body)
        b:SetWidth(283)
        local r={button=b}
        r.bg=rect(b,0,0,283,40,colors.row)
        r.accent=rect(b,0,0,2,40,colors.accent)
        r.accent:SetDrawLayer("BORDER")
        r.num=line(b,4,0,23,40,teal)
        r.num:SetJustifyH("CENTER")
        r.icon=b:CreateTexture(nil,"ARTWORK")
        r.icon:SetSize(28,28)
        r.icon:SetPoint("LEFT",b,"LEFT",8,0)
        r.icon:SetTexCoord(.07,.93,.07,.93)
        r.name=label(b,0,0,220,16,"GameFontHighlight",white)
        r.section=label(b,0,0,218,16,"GameFontNormalSmall",gold)
        r.sub=label(b,0,0,220,15,"GameFontHighlightSmall",muted)
        r.value=right(b,0,0,110,18,teal)
        r.value:ClearAllPoints()
        r.value:SetPoint("TOPRIGHT",b,"TOPRIGHT",-7,-5)
        b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b:SetScript("OnClick",function(_,mouse)
            if r.data and r.data.action and (mouse~="RightButton" or parent==pages.gear.panel) then r.data.action(r.data.step,mouse) end
        end)
        b:SetScript("OnEnter",function(self)
            if not r.data.help then return end
            r.bg:SetAlpha(1)
            tip(self,r.data.tipTitle or r.data.title,r.data.help)
        end)
        local function leave(self)
            r.bg:SetAlpha(.78)
            if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end
        b:SetScript("OnLeave",leave)
        b:SetScript("OnHide",leave)
        return r
    end
    -- Measure wrapped labels at their final width. The value has its own
    -- single-line anchor, so a long name cannot push a price to the next line.
    local function wrap(f,x,dy,width,text,minHeight)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT",x,-dy)
        f:SetWidth(width)
        f:SetHeight(0)
        f:SetText(text)
        local h=math.max(minHeight,math.ceil(f:GetStringHeight())+1)
        f:SetHeight(h)
        return h
    end
    local function add(d)
        n=n+1
        if not rows[n] then rows[n]=make() end
        local r=rows[n]
        r.data=d
        local section=d.section==true
        local b=r.button
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT",body,"TOPLEFT",0,-y)
        b:Show()
        r.bg:SetShown(not section)
        r.bg:SetAlpha(.78)
        r.accent:SetShown(not section)
        theme.fill(r.accent,d.accent or teal)
        r.num:SetShown(d.number~=nil)
        r.num:SetText(d.number or "")
        r.icon:SetShown(d.icon~=nil)
        if d.icon then
            r.icon:SetTexture(d.icon)
            r.icon:SetDesaturated(d.locked==true)
        end
        theme.text(r.value,d.valueColor or teal)
        r.value:SetWidth(0)
        r.value:SetText(d.value or "")
        local valueWidth=d.value and math.min(146,math.max(36,math.ceil(r.value:GetStringWidth())+4)) or 0
        r.value:SetWidth(math.max(1,valueWidth))
        local x=section and 0 or d.icon and 44 or d.number and 30 or 9
        local width=283-x-8-(valueWidth>0 and valueWidth+6 or 0)
        r.name:SetShown(not section)
        r.section:SetShown(section)
        theme.text(r.name,d.color or white)
        local h=5+wrap(section and r.section or r.name,x,5,width,d.title,16)
        r.sub:SetShown(d.sub~=nil)
        if d.sub then h=h+wrap(r.sub,x,h,275-x,d.sub,15) end
        h=math.max(h+5,d.icon and 42 or 0)
        b:SetHeight(h)
        r.num:SetHeight(h)
        r.bg:SetHeight(h)
        r.accent:SetHeight(h)
        y=y+h+(section and 0 or 3)
    end
    local function finish(reset)
        for i=n+1,#rows do rows[i].button:Hide() rows[i].data=nil end
        body:SetHeight(math.max(height,y))
        move(reset and 0 or scroll:GetVerticalScroll())
        n,y=0,0
    end
    return {row=add,section=function(title,value)
        add({section=true,title=title,value=value,valueColor=gold})
    end,finish=finish}
end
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
    if not v.forecast then L.db.chainGoal=nil L.db.focus=v.key compact() refresh() end
end
local function quantity(n,noun)
    return n.." "..noun..(n==1 and "" or "s")
end
do
    local panel=page("performance",304,310)
    panelHeader(panel,"SESSION")
    local list=panelList(panel,39,234)
    rect(panel,10,276,284,1,colors.rule)
    local confirm=0
    local reset=button(panel,178,280,116,"Reset session",function()
        if confirm>GetTime() then L.resetSession() confirm=0 refresh() else confirm=GetTime()+5 end
        renderPerformance(false)
    end)
    button(panel,10,280,78,"Gear",function() open("gear") end)
    renderPerformance=function(top)
        local m=L.sessionStats()
        reset.label:SetText(confirm>GetTime() and "Click to reset" or "Reset session")
        list.row({title="XP per hour",value=m.elapsed>=10 and ("%.0f"):format(m.rate) or "Measuring",
            sub=("%d XP gained · %s · %s"):format(m.xp,quantity(m.turns,"hand-in"),clockText(m.elapsed)),accent=green,
            help="All XP since login, UI reload or reset, including combat and exploration. Idle time counts."})
        list.section("TIME SPENT")
        for _,v in ipairs({{"Combat",m.combat},{"Travel",m.travel},{"Other",m.idle}}) do
            list.row({title=v[1],value=("%s · %.0f%%"):format(clockText(v[2]),100*v[2]/math.max(1,m.elapsed)),
                help="Combat takes priority. Travel counts sampled movement and taxi flights. Other includes stops and idle time."})
        end
        list.section("STEP TIMING",quantity(m.n,"sample"))
        list.row({title="Mean absolute error",value=m.mae and ("%.1fs"):format(m.mae) or "—",
            sub=m.mae and ("Estimated %s · Actual %s · %.0f%% error"):format(clockText(m.estimated),clockText(m.actual),m.errorPct)
                or "Finish a step with an ETA to start measuring.",
            help="Compares the first ETA with elapsed time while that step stayed first. Skips interrupted or manually diverted steps."})
        list.finish(top)
    end
end

do
    local panel=page("gear",304,310)
    panelHeader(panel,"GEAR")
    button(panel,145,7,74,"Session",function() open("performance") end)
    local list=panelList(panel,39,234)
    rect(panel,10,276,284,1,colors.rule)
    line(panel,10,280,284,22,muted):SetText("Left +   ·   Right −   ·   Shift-click resets stat")
    local function adjust(k,mouse)
        local profile=state.profile
        local value
        if not (IsShiftKeyDown and IsShiftKeyDown()) then
            local delta=mouse=="RightButton" and -.1 or .1
            value=math.max(0,math.min(10,math.floor((profile.weights[k]+delta)*100+.5)/100))
        end
        L.setStat(L.db,profile,k,value)
        refresh()
    end
    local function feedback(item,mouse)
        if not L.gearFeedback(L.db,state.profile,item.id,mouse=="RightButton" and -1 or 1) then
            print("Lantern · No adjustable stats found. Check Learning, manual overrides and item data.")
        end
        refresh()
    end
    renderGear=function(top)
        local profile=state and state.profile
        if not profile then
            list.row({title="Waiting for class information"})
            list.finish(true)
            return
        end
        local shown={}
        for _,step in ipairs(steps or {}) do
            if not shown[step.id] then
                shown[step.id]=true
                for _,item in ipairs(step.quest.items or {}) do
                    if item.id and item.usable and item.points~=nil and item.choice then
                        if not shown.header then list.section("RATE REWARDS",profile.name) shown.header=true end
                        list.row({title=item.name,value=("%+.1f pts"):format(item.points),icon=item.icon,step=item,action=feedback,
                            sub="Left to prefer · Right to avoid",help=step.title.."\nAdjust relevant stat weights in this spec. Manual weights stay fixed."})
                    end
                end
            end
        end
        list.section("STAT WEIGHTS",profile.name)
        local sorted={}
        for _,k in ipairs(L.statKeys) do sorted[#sorted+1]=k end
        table.sort(sorted,function(a,b)
            local x,y=profile.base[a]>0,profile.base[b]>0
            if x~=y then return x end
            return a<b
        end)
        for _,key in ipairs(sorted) do
            local source=profile.custom[key]~=nil and "Manual" or (profile.learned[key] or 0)~=0 and "Learned" or "Default"
            local label=key:lower():gsub("_"," "):gsub("^%l",string.upper)
            list.row({title=label,value=("%s · %.2f"):format(source,profile.weights[key]),action=adjust,step=key,
                valueColor=source=="Default" and muted or teal,accent=source=="Default" and colors.rule or gold,
                help=("Base %.2f · Left/right click changes by 0.1. Shift-click restores automatic weighting."):format(profile.base[key])})
        end
        list.finish(top)
    end
end

local function xpText(q)
    return q.xp and ((q.estimated and "~" or "")..q.xp.." XP") or "XP unknown"
end
local function stepHelp(v)
    local parts={v.detail or v.title,L.location(v),L.tripText(v)}
    parts[#parts+1]=L.observedText(L.db,v.pin)
    if v.trip then parts[#parts+1]=v.trip.tip end
    if v.quest.expires then parts[#parts+1]=timerText(v) end
    if v.kind~="accept" then parts[#parts+1]=L.rewardText(v.quest) end
    return table.concat(parts,"\n")
end

-- Directory and detail views share a single scroll surface. An explicit
-- click can pin a stop, browsing alone must not replace the current trip.
local function pinGuide(v)
    if not v or fighting or InCombatLockdown() then return end
    if marked and not marked.automatic then print("Lantern · Unpin your current location first.") return end
    if v.kind=="accept" and state.full then print("Lantern · Free a quest slot first.") return end
    if not marked and L.navigationBusy() then print("Lantern · Finish or clear the current journey first.") return end
    if mark(v) then compact() refresh()
    else navError() end
end
-- Two views share the normal Back stack. Search state stays local to the
-- panel. Only saved quest titles and a chosen chain goal survive logout.
do
    local panel=page("finder",304,310)
    local detail=page("quest",304,310)
    local list=panelList(panel,100,172)
    local rows=panelList(detail,39,231)
    local query,scope,filters,part="", "All",{},1
    local selected,job,results,loaded,filtering,signature,enterPending
    local pageSize=8
    local scopes={}
    local run,draw
    local function header(p,name)
        button(p,10,7,52,"< Back",goBack)
        line(p,70,7,137,23,gold,"GameFontNormal"):SetText(name)
        rect(p,10,35,284,1,colors.rule)
        rect(p,10,274,284,1,colors.rule)
    end
    header(panel,"QUEST FINDER")
    header(detail,"QUEST")
    pages.quest.save=function() return selected end
    pages.quest.restore=function(id) selected=id end
    showQuest=function(id)
        if not L.finderChain then showFinder("") return end
        open("quest",nil,function() selected=id end)
    end
    local function favorite(id) return L.db.savedQuests and L.db.savedQuests[id] end
    local function result(id)
        searchInput:ClearFocus()
        showQuest(id)
    end
    local function color(v)
        return v.status=="Done" and muted or v.active and green or v.status=="Pick up" and teal or gold
    end
    local function questRow(target,a,v,note)
        target.row({title=v.title,value=v.status,valueColor=color(v),accent=color(v),
            sub=note or L.finderMeta(a,v),action=result,step=v.id})
    end
    rect(panel,10,41,252,25,colors.row)
    searchInput=CreateFrame("EditBox",nil,panel)
    searchInput:SetPoint("TOPLEFT",panel,"TOPLEFT",16,-41)
    searchInput:SetSize(239,25)
    searchInput:SetAutoFocus(false)
    searchInput:SetMaxBytes(100)
    searchInput:SetFontObject("GameFontHighlight")
    local placeholder=line(panel,16,41,230,25,muted)
    placeholder:SetText("Quest name or ID")
    local reset=button(panel,267,42,27,"X",function() showFinder("") end)
    tooltip(reset,"Clear search","Reset the query and all filters.")
    local followed=button(panel,210,7,84,"My chain",function()
        if L.db.chainGoal then showQuest(L.db.chainGoal) end
    end)
    for i,name in ipairs({"All","In log","Saved","Done"}) do
        local key=name
        local b=button(panel,10+(i-1)*57,72,53,key,function()
            scope=key filtering=false part=1 run(true)
        end)
        b.bar=rect(b,0,21,53,2,colors.edge)
        b.bar:SetDrawLayer("BORDER")
        scopes[key]=b
    end
    local filter=button(panel,238,72,56,"Filter",function()
        searchInput:ClearFocus()
        filtering=not filtering
        run(true)
    end)
    local summary=line(panel,10,280,146,23,muted)
    local prev=button(panel,158,280,65,"Previous",function() part=math.max(1,part-1) draw(true) end)
    local nextPage=button(panel,229,280,65,"Next >",function() part=part+1 draw(true) end)
    local apply=button(panel,158,280,136,"Show results",function() filtering=false run(true) end)
    local options={{"level","Within 3 levels"},{"zone","Current zone"},{"dungeon","Dungeon quests"}}
    local function toggle(key)
        filters[key]=not filters[key] or nil
        part=1 draw(false)
    end
    draw=function(resetScroll)
        if view~="finder" then return end
        followed:SetShown(L.db.chainGoal~=nil)
        placeholder:SetShown(query=="")
        for key,b in pairs(scopes) do b.bar:SetShown(scope==key) end
        filter.label:SetText(next(filters) and "Filter +" or "Filter")
        prev:Hide() nextPage:Hide() apply:SetShown(filtering)
        if filtering then
            for _,opt in ipairs(options) do
                local on=filters[opt[1]]
                list.row({title=opt[2],value=on and "On" or "Off",valueColor=on and teal or muted,
                    accent=on and teal or muted,action=toggle,step=opt[1]})
            end
            summary:SetText("Combine filters")
        elseif not results then
            summary:SetText("Searching…")
        else
            local a=L.atlas(state)
            local total=#results
            local pages=math.max(1,math.ceil(total/pageSize))
            part=math.min(part,pages)
            prev:SetShown(part>1) nextPage:SetShown(part<pages)
            local start=(part-1)*pageSize+1
            for i=start,math.min(start+pageSize-1,total) do
                local r=results[i]
                local v=L.guideQuest(a,r.id)
                if v then questRow(list,a,v)
                else list.row({title=r.name,sub="#"..r.id,value="Unavailable",accent=muted,action=result,step=r.id}) end
            end
            local blank=query=="" and scope=="All" and not next(filters)
            if total==0 then
                local empty=scope=="Saved" and "Save quests from their details." or
                    blank and "Type a quest name or ID." or "Try a shorter name or clear filters."
                list.row({title=blank and "Find a quest" or "No matches",sub=empty})
            end
            if not loaded then list.row({title="Quest log only",sub="Enable Questie to search all quests."}) end
            summary:SetText(blank and "In log & saved" or pages>1 and
                ("%d–%d of %d"):format(start,math.min(start+pageSize-1,total),total) or quantity(total,"result"))
        end
        list.finish(resetScroll)
    end
    local function advance()
        if not job or view~="finder" or fighting or InCombatLockdown() then return end
        local ok,value,indexed=coroutine.resume(job)
        if coroutine.status(job)=="dead" then
            job=nil
            results,loaded=ok and value or {},indexed
            draw(false)
            if not ok then summary:SetText("Search unavailable")
            elseif enterPending and #results==1 then result(results[1].id) end
            enterPending=nil
        end
    end
    local function key()
        local log={}
        for id,q in pairs(state.quests) do if not q.offer then log[#log+1]=id end end
        table.sort(log)
        local a=L.atlas(state)
        return table.concat(log,",").."|"..tostring(state.map).."|"..state.level.."|"..tostring(a.db and a.db.QuestPointers)
    end
    run=function(resetScroll)
        if not state or view~="finder" then return end
        signature=key()
        job,results,enterPending=nil,nil,nil
        if not filtering then job=L.finderSearch(state,L.db,query,scope,filters) end
        draw(resetScroll)
        advance()
    end
    panel:SetScript("OnUpdate",function()
        if not job or fighting or InCombatLockdown() then return end
        -- Warm title lookups are cheap. Bound both elapsed work and batch count.
        local start=debugprofilestop and debugprofilestop()
        for i=1,8 do
            advance()
            if not job or not start or debugprofilestop()-start>=1.5 then break end
        end
    end)
    panel:SetScript("OnHide",function() job=nil searchInput:ClearFocus() end)
    renderFinder=function(resetScroll)
        if not state then return end
        if resetScroll or key()~=signature or (not filtering and not results and not job) then run(resetScroll)
        elseif not job then draw(false) end
    end
    showFinder=function(text)
        if not L.finderSearch then
            print("Lantern · Restart WoW fully to load Quest Finder.")
            return
        end
        query,scope,filters,part,filtering=text or "","All",{},1,false
        searchInput:SetText(query)
        open("finder")
        if not fighting then searchInput:SetFocus() end
    end
    searchInput:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    searchInput:SetScript("OnEnterPressed",function(self)
        self:ClearFocus()
        if job then enterPending=true
        elseif results and #results==1 then result(results[1].id) end
    end)
    searchInput:SetScript("OnTextChanged",function(self,user)
        if not user then return end
        query=self:GetText()
        part,filtering=1,false
        run(true)
    end)

    local save=button(detail,210,7,84,"Save",function()
        local db=L.db
        db.savedQuests=db.savedQuests or {}
        local v=L.guideQuest(L.atlas(state),selected)
        if favorite(selected) then db.savedQuests[selected]=nil
        elseif v then db.savedQuests[selected]=v.title end
        signature=nil
        renderQuest(false)
    end)
    local function get()
        local chain=L.finderChain(state,selected)
        if not chain then return end
        local step,why=L.finderStep(state,chain.action,steps)
        return chain,step,why
    end
    local navigate=button(detail,10,280,135,"Navigate",function()
        local _,step=get()
        if step and step.pin and not step.unreachable then
            local caption=describe(step)
            pinGuide({id=step.id,key=step.key,title=step.title,index=step.index,kind=step.kind,
                pin=step.pin,dist=step.dist,caption=caption,pickup=step.kind=="accept" and step.pin.name})
        end
    end)
    local follow=button(detail,151,280,143,"Follow chain",function()
        if fighting or InCombatLockdown() then return end
        if L.db.chainGoal==selected then L.db.chainGoal=nil
        else
            local chain,step=get()
            if not chain or not step then return end
            if marked and not marked.automatic then print("Lantern · Unpin your current location first.") return end
            L.db.chainGoal=selected
            L.db.focus=nil
        end
        chosen=nil compact() refresh()
    end)
    local findMore=button(detail,10,280,135,"Find quest",function() showFinder("") end)
    renderQuest=function(resetScroll)
        if not state or not selected then return end
        local chain,step,why=get()
        local tracked=L.db.chainGoal==selected
        local canPin=step and step.pin and not step.unreachable and L.navMode()~="off"
        navigate:SetShown(not not canPin)
        findMore:SetShown(not canPin)
        follow:SetShown(tracked or step~=nil)
        follow.label:SetText(tracked and "Stop following" or chain and chain.root.active and "Prioritize" or "Follow chain")
        save:SetShown(chain~=nil or not not favorite(selected))
        save.label:SetText(favorite(selected) and "Unsave" or "Save")
        if not chain then
            rows.row({title=favorite(selected) or ("Quest #"..selected),sub="No current data. Check Questie."})
            rows.finish(resetScroll)
            return
        end
        local a=L.atlas(state)
        local v=chain.root
        rows.row({title=v.title,sub=L.finderMeta(a,v),value=v.status,accent=color(v),valueColor=color(v)})
        if chain.action and chain.action~=v then
            local parent=chain.action
            rows.section("DO FIRST")
            questRow(rows,a,parent)
        end
        if step then
            local text=describe(step)
            local pin=step.pin
            local rate=dropLabel(step)
            local info=step.unreachable and "No route" or pin and L.location(step) or why
            if rate then
                local source=pin and pin.name and (pin.name.." · ") or ""
                info=source..rate.." · "..(info or "")
            end
            if step.risk then info=step.risk.." · "..(info or "") end
            rows.row({title=text,value=progress(step.objective),sub=info,accent=step.risk and gold or green})
        elseif why or chain.reason then rows.row({title=why or chain.reason,accent=gold}) end
        if v.active and not v.logged.ready then
            for i,o in ipairs(v.logged.objectives or {}) do
                if (not step or step.index~=i) and o.text and o.text~="" then
                    rows.row({title=o.text,accent=o.finished and green or muted})
                end
            end
        end
        local reward=L.finderReward(v)
        if reward and (reward.xp or reward.best or (reward.items and #reward.items>0)) then
            rows.section("REWARDS",reward.xp and xpText(reward))
            for _,item in ipairs(reward.items or {}) do
                local score=item.points and ("%+.1f pts"):format(item.points) or item.delta and ("%+d ilvl"):format(item.delta)
                rows.row({title=item.name or "Item",icon=item.icon,sub=item.choice and "Choice" or "Guaranteed",
                    value=score,accent=item==reward.best and green or muted})
            end
        end
        if #chain.parents>0 then
            local heading=false
            for _,entry in ipairs(chain.parents) do
                local p=entry.quest
                if p~=chain.action then
                    if not heading then rows.section("REQUIRES") heading=true end
                    questRow(rows,a,p,entry.alternative and "Alternative" or nil)
                end
            end
        end
        if #chain.following>0 then
            rows.section("FOLLOW-UP")
            for _,p in ipairs(chain.following) do questRow(rows,a,p) end
        end
        rows.finish(resetScroll)
    end
end

do
    local panel=page("guides",304,310)
    local list=panelList(panel,39,234)
    local tab,selected,batch="leveling",nil,1
    local title=line(panel,69,7,128,23,gold,"GameFontNormal")
    rect(panel,10,35,284,1,colors.rule)
    rect(panel,10,276,284,1,colors.rule)
    local function canBatch()
        local line=tab=="professions" and selected and L.skills(state)[selected[1]]
        return line and line.rank<300 and selected[3]~="Gather" and selected[1]~=356 and selected[1]~=633
    end
    pages.guides.save=function() return {tab,selected,batch} end
    pages.guides.restore=function(saved)
        tab,selected,batch=saved[1],saved[2],saved[3]
        pages.guides.skills=tab=="professions"
    end
    local function choose(v)
        open("guides",nil,function() selected,batch=v,1 end)
    end
    local function show(id)
        open("guides",nil,function()
            tab,selected,batch=id,nil,1
            pages.guides.skills=id=="professions"
        end)
    end
    showGuides=show
    button(panel,10,7,52,"< Back",goBack)
    local mode=button(panel,199,7,95,"",function()
        if tab=="leveling" then
            L.db.followLevels=not L.db.followLevels
            refresh()
        elseif canBatch() then
            batch=batch==1 and 5 or batch==5 and 10 or 1
            renderGuides(false)
        else compact() end
    end)
    local tabs={}
    for i,link in ipairs({{"leveling","Level 1-60"},{"dungeons","Dungeons"},{"professions","Professions"}}) do
        local id=link[1]
        tabs[id]=button(panel,10+(i-1)*96,280,92,link[2],function() show(id) end)
    end
    local function travelRow(label,spot,value,sub)
        list.row({title=label,value=value,sub=(sub and sub.."\n" or "")..L.location(spot),
            step=spot,action=pinGuide,help="Click to pin this stop. Unpin to resume the live route."})
    end
    local function chapter(i)
        local c=L.chapters
        local hi=c[i+1] and c[i+1][1]-1 or 60
        return c[i][1]==hi and "60" or c[i][1].."-"..hi
    end
    local function levels()
        local plan=L.levelGuide(state,selected)
        local live=plan.index==plan.current
        mode.label:SetText(L.db.followLevels and "Follow · On" or "Follow · Off")
        list.section((live and "NOW" or "PREVIEW").." · LV "..chapter(plan.index),
            live and ("You · Lv "..state.level) or "Browse")
        list.row({title=table.concat(plan.zones," · "),sub=plan.advice,accent=gold})
        if live then
            if first then
                local text=describe(first)
                list.row({title=first.title,value="Current step",sub=text,action=compact,accent=green,
                    help="Return to your current step. Active quests stay with your chosen planner."})
            end
            if #plan.picks>0 then
                list.section("AVAILABLE",plan.held.." in log · "..plan.done.." done")
            end
            for i=1,math.min(6,#plan.picks) do
                local v=plan.picks[i]
                local hint=v.spot.pickup..(v.xp and v.xp>0 and (" · ~"..v.xp.." XP") or "")
                travelRow(v.quest.title,v.spot,"Lv "..v.quest.level,hint)
            end
            if plan.reason then list.row({title=plan.reason,accent=muted}) end
            list.row({title="Follow between quests",sub="When your log is empty and no local starter is visible, suggest a chapter pickup. Pin any listed quest to visit its giver."})
        else
            list.row({title="Return to your level",sub=plan.reason,action=function() choose(nil) end})
        end
        list.section("BROWSE CHAPTERS")
        for i,c in ipairs(L.chapters) do
            local a=L.atlas(state)
            local zones=a.side=="Alliance" and c[4] or c[3]
            local name=L.levelAreas[zones[1]].." · "..L.levelAreas[zones[2]]
            list.row({title=name,value="Lv "..chapter(i),accent=i==plan.current and gold or muted,action=choose,step=i})
        end
    end
    local function dungeons()
        mode.label:SetText("Compact")
        local a=L.atlas(state)
        if not selected then
            if not a.zones then list.row({title="Waiting for Questie Journey",sub="Quest lists and entrance pins need Questie.",accent=gold}) end
            local sets={{"NEAR YOUR LEVEL"},{"LATER"},{"EARLIER"},{"OTHER FACTION CITIES"}}
            for _,d in ipairs(L.dungeons) do
                local n=d[4] and d[4]~=a.side and 4 or d[2]>state.level+3 and 2 or d[2]<state.level-7 and 3 or 1
                local group=sets[n]
                group[#group+1]=d
            end
            for _,group in ipairs(sets) do
                if #group>1 then list.section(group[1]) end
                for i=2,#group do
                    local d=group[i]
                    local held,done,count=0,0,0
                    for id in pairs(L.dungeonIDs(a,d[1])) do
                        count=count+1
                        if state.quests[id] and not state.quests[id].offer then held=held+1
                        elseif L.guideDone(id) then done=done+1 end
                    end
                    local text=count>0 and ("%d in log · %d done · %d indexed"):format(held,done,count) or "No indexed quests"
                    list.row({title=d[3],value="~Lv "..d[2],sub=text,action=choose,step=d,accent=held>0 and green or teal})
                end
            end
            return
        end
        local p=L.dungeonGuide(state,selected)
        list.section(p.name,"~Lv "..p.level)
        local status=not p.loaded and "Waiting for Questie Journey" or #p.quests==0 and "No indexed quests"
            or p.ready and "Tracked quests prepared" or p.done==#p.quests and "Tracked quests complete" or "Quest checklist"
        list.row({title=status,sub=("%d held · %d pickups · %d blocked · %d done"):format(p.held,p.pickups,p.blocked,p.done),
            accent=p.ready and green or gold,help="Based on Questie's indexed quests. Check group, keys, attunements and entrance access separately."})
        if selected[4] and selected[4]~=a.side then
            list.row({title="Check faction access",sub="This entrance is in an opposing city.",accent=warning})
        elseif p.entrance then travelRow("Dungeon entrance",p.entrance,"Pin")
        else list.row({title="Entrance location unavailable",accent=muted}) end
        if state.full then list.row({title="Free a quest slot before pickups",accent=warning}) end
        for _,r in ipairs(p.quests) do
            local q,spot,parent=r.quest,r.spot,r.parent
            local text=parent and ("First · "..parent.title.." · "..parent.status) or q.note or r.reason
            local action,step
            if spot then
                text=(text and text.."\n" or "")..spot.pickup.." · "..L.location(spot)
                if not state.full then action,step=pinGuide,spot end
            elseif q.active or (parent and parent.active) then
                for _,v in ipairs(steps or {}) do
                    if v.id==(parent or q).id and not v.forecast then
                        if v.pin and not v.quest.failed then action,step=focusStep,v end
                        text=(text and text.."\n" or "")..(v.detail or v.label)
                        break
                    end
                end
            elseif q.status=="Locked" then text=text or "Check prerequisites and faction."
            elseif q.status=="Pick up" then text=text or "No verified starter location." end
            list.row({title=q.title,value=q.status,sub=text,accent=q.status=="Done" and green or action and teal or muted,
                step=step,action=action,help=action==pinGuide and "Click to pin the quest giver." or action and "Click to lock the current objective."})
        end
    end
    local function professions()
        local lines=L.skills(state)
        local _,class=L.guideRead(UnitClass,"player")
        mode.label:SetText("Compact")
        if not selected then
            for _,group in ipairs({"Your skills","Craft","Gather","Secondary","Rogue"}) do
                local firstRow=true
                for _,g in ipairs(L.professions) do
                    local line=lines[g[1]]
                    if (line and group=="Your skills") or (not line and group==g[3] and (group~="Rogue" or class=="ROGUE")) then
                        if firstRow then list.section(group:upper()) firstRow=false end
                        list.row({title=g[2],value=line and (line.rank.."/"..(line.cap or "?")) or "Browse",action=choose,step=g})
                    end
                end
            end
            return
        end
        local g=selected
        local p=L.professionGuide(state,g,batch)
        local recipe=canBatch()
        if recipe then mode.label:SetText("Batch ×"..batch) end
        list.section(g[2],p.rank>0 and (p.rank.."/"..(p.cap or "?")) or "Preview")
        list.row({title=p.nextRank or "Work toward 300",sub=g[4],accent=gold})
        if p.trainer then travelRow(p.trainer.title,p.trainer,"Pin trainer","Check available ranks with this trainer.") end
        local function milestone(i)
            local nextStage=g[i+1]
            list.row({title=g[i][2],value=g[i][1].."-"..(nextStage and nextStage[1]-1 or 300),
                accent=i==p.stage and teal or muted})
        end
        list.section(p.rank>=300 and "FINAL STAGE" or "CURRENT STAGE")
        milestone(p.stage)
        if p.nodes and #p.nodes>0 then
            list.section("LOCAL LOOP","Possible spawns")
            for i,spot in ipairs(p.nodes) do
                travelRow(i..". "..spot.title,spot,"Pin")
            end
        end
        if recipe then
            list.section("KNOWN RECIPES","Batch ×"..batch)
            if not p.recipes or #p.recipes==0 then
                list.row({title="Open your "..g[2].." window",sub="Only learned, non-grey recipes with a readable difficulty appear here."})
            else
                for i=1,math.min(5,#p.recipes) do
                    local r=p.recipes[i]
                    list.row({title=r.name,value=({"Orange","Yellow","Green"})[r.difficulty+1],
                        sub=r.materials or "Check reagents in the profession window.",accent=r.missing==0 and green or gold,
                        help="Bag counts for the selected number of crafts. Skill gains vary. Click Batch to change quantity."})
                end
            end
        end
        if p.stage<#g then list.section("UP NEXT") for i=p.stage+1,#g do milestone(i) end end
        if p.stage>5 then list.section("EARLIER") for i=5,p.stage-1 do milestone(i) end end
    end
    renderGuides=function(reset)
        if not state or fighting or InCombatLockdown() then return end
        for id,b in pairs(tabs) do theme.text(b.label,tab==id and gold or teal) end
        title:SetText(({leveling="LEVELING",professions="PROFESSIONS",dungeons="DUNGEONS"})[tab])
        if tab=="leveling" then levels()
        elseif tab=="dungeons" then dungeons()
        else professions() end
        list.finish(reset)
    end
end

do
    panelHeader(routes,"ROUTE")
    local header=line(routes,10,40,234,19,muted)
    local eta=right(routes,245,40,49,19,teal)
    local hint=line(routes,10,280,122,22,muted)
    local guides=button(routes,137,280,71,"Guides",function() showGuides("leveling") end)
    tooltip(guides,"Guides","Level 1-60, dungeon quest preparation and professions.")
    local nextZones=button(routes,214,280,80,"Next zones",function() open("next") end)
    tooltip(nextZones,"Smart progression","Compare your route with solo pickups and likely follow-ups by estimated quest XP per hour.")
    local list=panelList(routes,62,211)
    rect(routes,10,276,284,1,colors.rule)
    renderRoute=function(reset)
        if not steps then return end
        local totals=steps.summary
        eta:SetText("")
        if #steps==0 then
            local action,help=emptyGuide()
            header:SetText(action)
            hint:SetText(help)
        elseif totals then
            local xp=totals.turns>totals.missing and ((totals.estimate and "~" or "")..totals.xp..(totals.missing>0 and "+" or "").." XP") or "XP ?"
            header:SetText(("%s · %s · %s"):format(quantity(totals.mapped,"stop"),quantity(totals.turns,"hand-in"),xp))
            eta:SetText(duration(totals.mapped>0 and totals.seconds or nil))
            hint:SetText(("%d/%d · %s"):format(totals.measured,totals.mapped,
                totals.unknown>0 and (totals.unknown.." unplaced") or quantity(totals.flights,"flight")))
        elseif L.db.chainGoal then
            header:SetText("Following a quest chain")
            hint:SetText("/lantern chain")
        elseif steps.pickups then
            header:SetText("Nearby quest · Empty quest log")
            hint:SetText(L.db.mode.." resumes")
        else
            header:SetText("Nearby steps")
            hint:SetText("Fastest for ETAs")
        end
        local previous
        for i,v in ipairs(steps) do
            if v.id~=previous then list.section(v.title,v.risk) end
            previous=v.id
            local text,_,short=describe(v)
            local p=v.pin
            local place=p and ("%.1f, %.1f"):format(p.x*100,p.y*100) or "No marker"
            if p and p.map~=state.map and p.zone then place=p.zone.."  "..place end
            if short then text=short.." · "..progress(v.objective)
            elseif v.kind=="turn" then
                local reward=xpText(v.quest)
                if v.payout and v.atLevel and v.atLevel>state.level then reward=("~%d XP · Lv %d"):format(v.payout,v.atLevel) end
                text=(v.forecast and "Then turn in" or "Turn in").." · "..reward
                if p and p.name then place=p.name.." · "..place end
            elseif v.kind=="accept" then text="Accept"..(p and p.name and " · "..p.name or "")
            else text=v.detail or text end
            local travel=v.unreachable and "No path" or v.trip and (v.trip.learned and "Learned detour" or
                v.trip.mode=="Walk" and v.trip.terrain and "Terrain" or v.trip.via~="" and v.trip.via or v.trip.mode)
            local rate=dropLabel(v)
            if rate then place=rate.." · "..place end
            if v.quest.expires then place=timerText(v).."\n"..place end
            local color=i==1 and teal or v.kind=="turn" and gold or white
            local action=v.forecast and "Preview · Click to lock the next objective." or "Click to lock this step."
            list.row({number=tostring(i),title=text,color=color,accent=i==1 and teal or v.kind=="turn" and gold or colors.rule,
                sub=place..(travel and (" · "..travel) or ""),value=v.eta and duration(v.eta),
                action=focusStep,step=v,tipTitle=v.title,help=stepHelp(v).."\n"..action})
        end
        if steps.held then
            list.section("SET ASIDE","Click to lock")
            for _,v in ipairs(steps.held) do
                local level=v.level and v.level>0 and (" · Lv "..v.level) or ""
                local timer=v.quest.expires and (timerText(v).." · ") or ""
                list.row({title=v.title,value=v.risk..level,valueColor=gold,accent=gold,
                    sub=timer..v.detail,action=focusStep,step=v,tipTitle=v.title,
                    help="Outside your solo route. Click to lock just this step."})
            end
        end
        list.finish(reset)
    end
end

do
    local panel=page("next",304,310)
    panelHeader(panel,"NEXT")

    local list=panelList(panel,39,235)
    rect(panel,10,276,284,1,colors.rule)
    line(panel,10,280,284,22,muted):SetText("Quest XP estimates · Click a zone to pin")
    local function rate(n) return ("~%d XP/h"):format(math.floor(n+.5)) end
    local function pinZone(v)
        pinGuide({kind="accept",id=v.id,key=v.id.."/accept/0",title=v.info.name,pin=v.pin,pickup=v.pin.name or "quest giver"})
    end
    renderNext=function(reset)
        if not state or fighting or InCombatLockdown() then return end
        local ok,plan=pcall(L.progression,state,steps)
        if not ok then plan={zones={},reason="Questie data unavailable. Try again shortly."} end
        local best=plan.zones[1]
        if plan.current then
            local keep=not best or plan.current>=best.rate
            list.row({title=keep and "Continue your route" or "Current route",value=rate(plan.current),
                accent=keep and green or muted,sub="Mapped hand-ins · "..duration(steps.summary.seconds)})
        end
        for _,q in ipairs(plan.unlocks or {}) do
            list.row({title=q.title,sub="Possible follow-up after step "..q.step,accent=gold,value=q.xp and ("~"..q.xp.." XP")})
        end
        if plan.reason then list.row({title="No comparison yet",sub=plan.reason,accent=gold}) end
        for i,z in ipairs(plan.zones) do
            local recommended=i==1 and (not plan.current or z.rate>plan.current)
            local label=recommended and "BEST PICKUP" or i==1 and "TOP PICKUP" or "ALTERNATIVE"
            local delta=plan.current and ("%+.0f%% vs route"):format(100*(z.rate/plan.current-1)) or ""
            list.section(label,delta)
            local v=z.first
            local details={L.location({pin=v.pin}),"Approximate workload and travel. Excludes kill XP."}
            for _,p in ipairs(z.picks) do
                details[#details+1]=p.info.name.." · ~"..p.payout.." XP"
                if p.child then
                    local bonus=p.childPayout and (" · ~"..p.childPayout.." XP") or " · Possible follow-up"
                    details[#details+1]="  > "..p.child.name..bonus
                end
            end
            local advice=v.via and v.via~="" and ("\n"..v.via) or ""
            if z.after then
                advice=advice.."\nFinish through step "..z.after.." first · "..rate(z.combined)
                details[#details+1]="Via "..z.via.title.." · Click to pin the pickup now."
            end
            list.row({title=z.name,value=rate(z.rate),accent=recommended and green or muted,
                sub=quantity(#z.picks,"pickup").." · "..quantity(#z.chains,"follow-up").." · "..duration(z.travel).." travel\n"..v.info.name..advice,
                help=table.concat(details,"\n").."\nPin the first quest giver.",action=pinZone,step=v})
        end
        list.finish(reset)
    end
end

do
    panelHeader(info,"DETAILS")
    local units=button(info,145,7,74,"Yards",function()
        L.db.metric=not L.db.metric
        refresh()
    end)
    tooltip(units,"Distance units","Switch between yards and metres. Metric distances use kilometres from 1 km. Saved per character.")
    local xp=line(info,10,40,182,18,muted)
    local spec=right(info,194,40,100,18,teal)
    rect(info,10,61,284,2,colors.rule)
    local bar=rect(info,10,61,1,2,colors.progress)
    local list=panelList(info,67,175)
    rect(info,10,246,284,1,colors.rule)
    local lock=button(info,10,253,65,"Lock",function()
        if first then
            L.db.chainGoal=nil
            if L.db.focus==first.key then L.db.focus=nil else L.db.focus=first.key end
            compact() refresh()
        end
    end)
    tooltip(button(info,81,253,65,"Later",deferStep),"Skip step",skipHint)
    button(info,152,253,72,"Restore",restoreSteps)
    button(info,230,253,64,"Log",function()
        if first and first.kind~="accept" and QuestMapFrame_OpenToQuestDetails then
            QuestMapFrame_OpenToQuestDetails(first.id)
        elseif ToggleQuestLog then ToggleQuestLog()
        elseif ToggleWorldMap then ToggleWorldMap() end
    end)
    local guidesButton=button(info,10,282,214,"Guides",function() showGuides("leveling") end)
    tooltip(guidesButton,"Guides","Leveling, dungeons and professions.")
    local ai=button(info,152,282,72,"Ask AI",function() if linked then open("chat") end end)
    button(info,230,282,64,"Hide",hide)
    local last
    renderDetails=function()
        if not state then return end
        local profile=state.profile
        local fraction=UnitXP("player")/math.max(1,UnitXPMax("player"))
        bar:SetWidth(math.max(1,284*math.min(1,fraction)))
        xp:SetText(("Lv %d · %.0f%% XP · %d done (+%d)"):format(
            state.level,fraction*100,L.db.turns,L.db.turns-sessionTurns))
        spec:SetText(profile and (profile.name..(profile.source=="default" and " ?" or "")) or "Class fallback")
        ai:SetShown(linked)
        local width=linked and 136 or 214
        guidesButton:SetWidth(width)
        guidesButton.fill:SetWidth(width)
        guidesButton.label:SetWidth(width-2)
        lock.label:SetText(L.db.focus and "Unlock" or "Lock")
        units.label:SetText(L.db.metric and "m / km" or "Yards")
        local v=first
        if not v then
            local action,help=emptyGuide()
            list.row({title=action,sub=help})
        else
            local text,amount,short=describe(v)
            local q=v.quest
            list.section(v.title)
            local place=v.pin and L.location({pin=v.pin}) or "No verified marker"
            list.row({title=text,value=bearing(v),sub=(short and amount.." · " or "")..place,help=stepHelp(v),tipTitle=v.title})
            if q.expires then
                list.row({title=timerText(v),sub=v.slack and "Estimated through hand-in" or "Delivery time unknown",accent=v.slack and v.slack<0 and danger or warning})
            end
            if v.kind~="accept" then
                list.section("REWARD",xpText(q))
                local item=q.best
                if item then
                    local score=item.points and ("%+.1f pts"):format(item.points) or item.delta and ("%+d ilvl"):format(item.delta)
                    local subtitle=item.choice and "Best choice" or "Quest reward"
                    if profile and item.points then subtitle=subtitle.." · "..profile.name end
                    list.row({title=item.name,icon=item.icon,sub=subtitle,value=score,
                        valueColor=(item.points or item.delta or 0)>0 and green or muted,accent=gold,
                        help=L.rewardText(q).."\nEstimated against equipped gear. Check the item before choosing."})
                end
            end
            local trip=L.tripText(v)
            local observed=L.observedText(L.db,v.pin)
            if trip~="" or observed or v.eta then
                list.section("TRAVEL",v.eta and duration(v.eta))
                if v.trip and v.trip.segments and v.trip.mode~="Walk" then
                    for _,leg in ipairs(v.trip.segments) do
                        list.row({title=leg.title,sub=leg.text,value=leg.seconds and clockText(leg.seconds),help=stepHelp(v)})
                    end
                    if v.chance or v.times or v.wait and v.wait>0 then list.row({title=trip,help=stepHelp(v)}) end
                else
                    list.row({title=trip~="" and trip or "Direct estimate",sub=v.trip and v.trip.tip,help=stepHelp(v)})
                end
                if observed then list.row({title="Your observations",sub=observed:gsub("^Observed · ",""),accent=gold}) end
            end
        end
        local key=v and v.key
        list.finish(key~=last)
        last=key
    end
end

do
    panelHeader(assist,"TRAINING")
    local level=right(assist,148,7,70,23,muted)
    local nearest
    local name=line(assist,10,68,181,24,teal)
    local visit=button(assist,195,68,99,"Pin trainer",function()
        if InCombatLockdown() then return end
        if marked and marked.kind=="trainer" then clearWaypoint()
        elseif not nearest then print("Lantern · No verified class trainer nearby. Check Questie and map data.") return
        elseif not mark(nearest) then navError() end
        refresh()
    end)
    tooltip(visit,"Trainer guidance",function()
        return (nearest and nearest.title.." · "..L.location(nearest).."\n" or "")..
            "Nearest known class trainer. The selection can vary. Pinning pauses quest directions until you visit or clear the pin."
    end)
    local list=panelList(assist,123,150)
    rect(assist,10,276,284,1,colors.rule)
    local kind,filter,part="class","now",1
    local kinds,filters={},{}
    local names={class="class trainer",weapon="weapon master",profession="profession trainer",pet="pet trainer"}
    pages.assist.save=function() return {kind,filter,part} end
    pages.assist.restore=function(v) kind,filter,part=unpack(v) end
    pages.assist.visit=function(category)
        if category~=kind then
            kind,filter,part=category,"now",1
            renderAssist(true)
        end
    end
    local function selectPage(category,group)
        if kind==category and filter==group then return end
        open("assist",nil,function() kind,filter,part=category,group,1 end)
    end
    local function tabs(y,items,buttons,isKind)
        for i,spec in ipairs(items) do
            local key=spec[1]
            local b=button(assist,10+(i-1)*72,y,68,spec[2],function()
                if isKind then selectPage(key,"now") else selectPage(kind,key) end
            end)
            b.indicator=rect(b,0,21,68,2,colors.edge)
            b.indicator:SetDrawLayer("BORDER")
            buttons[key]=b
        end
    end
    tabs(40,{{"class","Class"},{"weapon","Weapon"},{"pet","Pet"},{"profession","Profession"}},kinds,true)
    tabs(96,{{"now","Now"},{"later","Later"},{"known","Known"},{"list","List"}},filters,false)
    tooltip(filters.list,"Shopping list","Listed lessons are included by default. Click a lesson to skip or restore it. Nothing is purchased.")
    local function turn(delta)
        part=math.max(1,part+delta)
        renderAssist(true)
    end
    local prev=button(assist,10,280,32,"<",function() turn(-1) end)
    local nextPage=button(assist,262,280,32,">",function() turn(1) end)
    local summary=button(assist,46,280,212,"",function() selectPage(kind,filter=="list" and "now" or "list") end)
    tooltip(summary,"Shopping list","Review the selected costs or return to current lessons. Pet training points are counted separately.")
    local function selectLesson(key)
        L.toggleLesson(L.db,kind,key)
        renderAssist(false)
    end
    local function lesson(v)
        local listed=v.source=="Listed" and (filter=="now" or filter=="list")
        local locked=filter=="later"
        local rank=v.rankText or (v.rank>0 and "Rank "..v.rank or nil)
        local info={}
        if rank then info[#info+1]=rank end
        if v.skill and v.skill~="" then info[#info+1]=v.skill.." "..(v.skillRank or "") end
        if v.trainer then info[#info+1]=v.trainer end
        local status=listed and (v.skipped and "Skipped" or "On list") or filter=="known" and "Known" or
            v.source=="Check requirements" and "Check requirements" or v.source
        table.insert(info,1,status)
        local price=v.points and v.cost and (v.cost.." TP") or L.lessonPrice(v.cost)
        local help=listed and "Available at last visit. Click to "..(v.skipped and "include in" or "remove from").." your shopping list."
            or filter=="known" and "Learned according to the spellbook or a trainer."
            or v.source=="Check requirements" and "Unavailable at last visit. Check prerequisites and earlier ranks."
            or "Suggestion only. Check with your trainer."
        list.row({title=v.name,icon=L.lessonIcon(v),locked=locked,
            sub=table.concat(info," · "),value=filter~="known" and price or nil,valueColor=locked and muted or gold,
            color=(locked or v.skipped) and muted or white,accent=listed and not v.skipped and green or locked and muted or gold,
            step=v.key,action=listed and selectLesson or nil,
            help=(v.level>0 and "Level "..v.level.." · " or "")..help})
    end
    local function budget(plan)
        if not plan.money then return end
        local funds=plan.money==0 and "0c" or L.lessonPrice(plan.money)
        list.section("TRAINING BUDGET",funds)
        if not plan.afford then
            list.row({title="No confirmed prices",sub="Visit a trainer to update costs.",accent=muted})
            return
        end
        local available=("%d/%d affordable"):format(plan.afford,#plan.prices)
        local title=plan.afford==0 and "Save for training" or "Check trainer location"
        local sub=plan.short>0 and ("Need "..L.lessonPrice(plan.short).." for all") or "All listed prices covered"
        if plan.after then
            title=plan.after==0 and "Train now" or ("Train after step "..plan.after)
            if plan.extra>120 then title="Wait for a closer visit" end
            local travel=plan.extra<60 and (math.ceil(plan.extra).."s") or duration(plan.extra)
            sub=sub.." · "..travel.." extra travel"
            if plan.after>0 then sub=sub.."\n"..plan.step.title end
            if plan.count>plan.afford then sub=sub.." · "..plan.count.." after rewards" end
            if plan.gear then sub=sub.."\nUpgrade · "..plan.gear.name end
        end
        list.row({title=title,value=available,sub=sub,accent=plan.afford>0 and green or gold,
            help="Cheapest listed ranks first. Prices, requirements and trainers may differ. Travel includes the detour back to your next stop when known."})
    end
    renderAssist=function(reset)
        if not state or fighting or InCombatLockdown() then return end
        local due,future,known,c=L.lessons(L.db,state.level,kind)
        nearest=kind=="class" and L.nearestTrainer(state) or nil
        local where=nearest and nearest.title..(nearest.dist and " · "..L.distanceText(nearest.dist) or "")
        name:SetText(where or (c.trainer and "Last · "..c.trainer) or (kind=="class" and "No trainer located" or "Visit a "..names[kind]))
        level:SetText("Lv "..state.level)
        local showPin=kind=="class" and (nearest~=nil or (marked and marked.kind=="trainer") or false)
        name:SetWidth(showPin and 181 or 284)
        visit:SetShown(showPin)
        visit.label:SetText(marked and marked.kind=="trainer" and "Clear trainer" or "Pin trainer")
        local ready,check,shopping={},{},{}
        local coins,points,unknown=0,0,0
        for i=#due,1,-1 do
            local v=due[i]
            if v.source=="Listed" then
                ready[#ready+1]=v
                if not v.skipped then
                    shopping[#shopping+1]=v
                    if type(v.cost)~="number" or v.cost<0 then unknown=unknown+1
                    elseif v.points then points=points+v.cost
                    else coins=coins+v.cost end
                end
            else check[#check+1]=v end
        end
        for id,b in pairs(kinds) do b.indicator:SetShown(kind==id) end
        for id,b in pairs(filters) do b.indicator:SetShown(filter==id) end
        filters.now.label:SetText("Now"..countSuffix(#ready,#check))
        filters.later.label:SetText("Later "..#future)
        filters.list.label:SetText("List "..#shopping)
        local rows=filter=="known" and known or filter=="later" and future or filter=="list" and shopping or ready
        local count=#rows+(filter=="now" and #check or 0)
        local pageSize=10
        local pagesCount=math.max(1,math.ceil(count/pageSize))
        part=math.min(part,pagesCount)
        prev:SetShown(part>1)
        nextPage:SetShown(part<pagesCount)
        local total=(coins>0 or points==0) and L.lessonPrice(coins) or ""
        if points>0 then total=total..(coins>0 and " + " or "")..points.." TP" end
        if unknown>0 then total=(unknown==#shopping and "Price unknown" or total.." + ?") end
        if #shopping==0 then total="Empty" end
        local pageText=pagesCount>1 and (part.."/"..pagesCount.." · ") or ""
        summary.label:SetText(pageText..(filter=="list" and "Now  ·  " or "List  ·  ")..total)
        if filter=="now" and part==1 then
            if not c.scanned and #ready==0 and not c.filtered then
                list.row({title="Visit a "..names[kind],accent=gold,
                    sub="Open training and show all ranks to save lessons and prices. Suggestions may be incomplete."})
            elseif c.filtered then
                list.row({title="Some ranks are hidden",sub="Show available and unavailable lessons at the trainer.",accent=gold})
            elseif #ready==0 and #check==0 then
                list.row({title="No lessons listed for now",sub="Check Later or revisit a trainer to update the list."})
            end
        elseif filter=="list" and part==1 then
            if #shopping==0 then list.row({title="Your list is empty",sub="Open Now and select a listed lesson."})
            else list.section("SHOPPING LIST",total) end
        elseif filter=="known" and count==0 then
            list.row({title="No learned ranks recorded",sub="Show learned skills at a "..names[kind].." to fill this list."})
        elseif filter=="later" and count==0 then
            list.row({title="No future ranks recorded",sub="Show unavailable skills at a "..names[kind].." to refresh."})
        end
        local group
        for i=(part-1)*pageSize+1,math.min(count,part*pageSize) do
            local v=rows[i] or check[i-#rows]
            local section
            if filter=="later" then section="Level "..v.level
            elseif filter=="now" then section=i<=#rows and "AVAILABLE AT LAST VISIT" or "CHECK WITH TRAINER" end
            if section and section~=group then list.section(section) group=section end
            lesson(v)
        end
        if filter=="now" and #ready>0 and part==1 then
            list.row({title="Edit your shopping list",sub="Click a listed lesson to skip or restore it. Purchases stay manual."})
        end
        if filter=="list" and #shopping>0 and part==1 then
            if kind=="class" then budget(L.economy(state,steps,nearest,shopping))
            else
                local wallet=GetMoney and GetMoney()
                if wallet and coins>0 then list.section("IN BAGS",L.lessonPrice(wallet)) end
            end
        end
        list.finish(reset)
    end
end

-- PlayerSpells is load-on-demand. The shortcut is a separate, unprotected
-- frame. Do not modify the book's tabs, key bindings or secure handlers.
do
    local book,shortcut
    local events=CreateFrame("Frame")
    local function sync()
        if not shortcut then return end
        shortcut:SetShown(not InCombatLockdown() and book:IsVisible())
    end
    local function attach()
        if book then sync() return end
        if not L.db or InCombatLockdown() then return end
        local host=PlayerSpellsFrame and PlayerSpellsFrame.SpellBookFrame or SpellBookFrame
        if not host or not host.HookScript or not host.IsVisible then return end
        book=host
        shortcut=button(UIParent,0,0,94,"Training",function()
            if InCombatLockdown() then return end
            L.db.hidden=false
            frame:Show()
            refresh()
            openTraining()
        end)
        shortcut:ClearAllPoints()
        shortcut:SetPoint("TOPLEFT",book,"TOPRIGHT",5,-40)
        shortcut:SetClampedToScreen(true)
        shortcut:SetFrameStrata("DIALOG")
        tooltip(shortcut,"Forever Lantern","Open class training, future ranks and your shopping list.")
        book:HookScript("OnShow",sync)
        book:HookScript("OnHide",function() shortcut:Hide() end)
        events:UnregisterEvent("ADDON_LOADED")
        sync()
    end
    for _,event in ipairs({"ADDON_LOADED","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent",attach)
    pages.assist.attachBook=attach
end

local function appearance()
    frame:SetScale((L.db.scale or 100)/100)
    local c=colors.background
    bg:SetColorTexture(c[1],c[2],c[3],(L.db.opacity or 95)/100)
    anchor()
end
do
    button(settings,10,7,52,"< Back",goBack)
    line(settings,70,8,117,21,gold,"GameFontNormal"):SetText("SETTINGS")
    button(settings,191,7,103,"Appearance",function() open("appearance") end)
    rect(settings,10,35,284,1,colors.rule)
    line(settings,10,40,284,18,gold):SetText("DISPLAY")
    local function setting(y,name,key,default,lo,hi)
        local text=line(settings,10,y,168,23,muted)
        local function adjust(delta)
            L.db[key]=math.max(lo,math.min(hi,(L.db[key] or default)+delta))
            appearance() refresh()
        end
        button(settings,185,y,51,"-",function() adjust(-5) end)
        button(settings,242,y,52,"+",function() adjust(5) end)
        return function() text:SetText(name.."  ·  "..(L.db[key] or default).."%") end
    end
    local showScale=setting(63,"Scale","scale",100,75,140)
    local showOpacity=setting(92,"Background","opacity",95,40,100)
    local function switch(x,y,key,title,help)
        local b=button(settings,x,y,139,"",function()
            L.db[key]=L.db[key]==false
            if key=="learning" then L.stopFight() L.clearHunt() L.stopGear() L.resetSpec() L.traceTravel() end
            layout() refresh()
        end)
        tooltip(b,title,help)
        return function() b.label:SetText(title.." · "..(L.db[key]==false and "Off" or "On")) end
    end
    local mini=switch(10,121,"combatMini","Combat mini","Reduce the card to one line in combat.")
    local units=button(settings,155,121,139,"",function() L.db.metric=not L.db.metric refresh() end)
    tooltip(units,"Distance units","Switch Lantern between yards and metric distances.")
    line(settings,10,155,139,18,gold):SetText("GUIDANCE")
    local limit=button(settings,155,150,139,"",function()
        L.db.levelGap=(L.levelGap(L.db)+1)%3
        refresh()
    end)
    tooltip(limit,"Quest level limit","Cycle between your level, +1 and +2. Elite and group steps need a manual lock. Ready hand-ins stay on the route.")
    local reminder=switch(10,178,"reminders","Level alerts","Show a class training reminder when you level up.")
    local stable=switch(155,178,"steady","Steady route","Favor the current step through small route changes. Explicit locks always win.")
    local learning=switch(10,207,"learning","Learning","Learn from solo fights, loot, creature returns, detours and equipped quest choices. Pausing also stops using existing samples.")
    local confirmUntil=0
    local forget=button(settings,155,207,139,"Forget samples",function()
        if confirmUntil>GetTime() then L.resetSamples(L.db) confirmUntil=0
        else confirmUntil=GetTime()+5 end
        refresh()
    end)
    tooltip(forget,"Forget samples","Click twice within five seconds to erase this character's fight times, loot checks, return estimates, detours and gear votes. Manual weights stay fixed.")
    local samples=line(settings,10,236,284,20,muted)
    rect(settings,10,267,284,1,colors.rule)
    local auto=button(settings,10,277,139,"",function() setNavigation(not L.db.autoPin) end)
    tooltip(auto,"Auto navigation","Pause or resume automatic quest waypoints. Manual pins keep priority.")
    button(settings,155,277,139,"Navigation",function() open("navigation") end)
    renderSettings=function()
        auto.label:SetText("Auto navigation · "..(L.db.autoPin and "On" or "Off"))
        local gap=L.levelGap(L.db)
        limit.label:SetText("Quest level · "..(gap==0 and "Mine" or "+"..gap))
        showScale() showOpacity() mini() reminder() stable() learning()
        units.label:SetText(L.db.metric and "Units · m / km" or "Units · Yards")
        forget.label:SetText(confirmUntil>GetTime() and "Click to confirm" or "Forget samples")
        samples:SetText(L.sampleText(L.db))
    end
end

do
    local panel=page("appearance",304,310)
    local choices,swatches={},{}
    local function apply()
        theme.apply(L.db)
        appearance()
        renderAppearance()
    end
    button(panel,10,7,52,"< Back",goBack)
    line(panel,70,8,134,21,gold,"GameFontNormal"):SetText("APPEARANCE")
    local reset=button(panel,211,7,83,"Defaults",function()
        L.db.theme,L.db.opacity,L.db.matchArrow=nil,nil,nil
        apply()
    end)
    tooltip(reset,"Restore appearance","Return to Lantern, 95% opacity and your manual arrow color. Keep saved custom colors.")
    rect(panel,10,35,284,1,colors.rule)
    line(panel,10,39,132,18,gold):SetText("THEME")
    local current=right(panel,144,39,150,18,teal)
    for i,name in ipairs(theme.names) do
        local key=name
        local x,y=10+(i-1)%4*72,61+math.floor((i-1)/4)*31
        local b=button(panel,x,y,68,key,function()
            if key=="Custom" and not L.db.customColors then L.db.customColors=theme.copy(L.db) end
            L.db.theme=key
            apply()
        end)
        b.heading=rect(b,0,22,34,3,gold)
        b.accent=rect(b,34,22,34,3,teal)
        b.check=rect(b,0,0,68,2,colors.edge)
        for _,t in ipairs({b.heading,b.accent,b.check}) do t:SetDrawLayer("BORDER") end
        choices[key]=b
    end
    line(panel,10,123,284,18,gold):SetText("CUSTOM COLORS")
    -- Work on a copy. Cancel restores both the previous selection and
    -- its saved Custom slot, even after multiple live swatch updates.
    local function pick(role)
        local picker=ColorPickerFrame
        if not picker or not picker.SetupColorPickerAndShow then
            print("Lantern · The game color picker is unavailable.") return
        end
        if picker:IsShown() then return end
        local db=L.db
        local old,custom=db.theme,db.customColors
        local draft=theme.copy(db)
        local c=draft[role]
        local function changed()
            local r,g,b=picker:GetColorRGB()
            if not (r and g and b) then return end
            local prior=draft[role]
            if prior[1]==r and prior[2]==g and prior[3]==b then return end
            draft[role]={r,g,b}
            db.theme,db.customColors="Custom",draft
            apply()
        end
        picker:SetupColorPickerAndShow({
            r=c[1],g=c[2],b=c[3],hasOpacity=false,swatchFunc=changed,
            cancelFunc=function()
                db.theme,db.customColors=old,custom
                apply()
            end,
        })
    end
    for i,item in ipairs({{"background","Background"},{"heading","Headings"},{"button","Buttons"},{"accent","Accent"}}) do
        local role,name=unpack(item)
        local b=button(panel,10+(i-1)%2*145,145+math.floor((i-1)/2)*28,139,name,function() pick(role) end)
        b.label:SetWidth(112)
        swatches[role]=rect(b,116,5,14,13,colors[role])
        swatches[role]:SetDrawLayer("BORDER")
        tooltip(b,name,"Edit this color to save the current palette as Custom. Cancel in the picker to undo.")
    end
    local opacity=line(panel,10,204,165,23,white)
    for i,delta in ipairs({-5,5}) do
        local amount=delta
        button(panel,185+(i-1)*57,204,51,i==1 and "-" or "+",function()
            L.db.opacity=math.max(40,math.min(100,(L.db.opacity or 95)+amount))
            appearance()
            renderAppearance()
        end)
    end
    local match=button(panel,10,233,284,"",function()
        L.db.matchArrow=not L.db.matchArrow
        renderAppearance()
    end)
    tooltip(match,"Match native arrow","Use this theme's accent for the Lantern Native arrow and distance. Other navigation add-ons keep their colors.")
    label(panel,10,262,284,42,"GameFontHighlightSmall",muted):SetText(
        "Changes preview and save for this character. Colors adjust for readable contrast.")
    renderAppearance=function()
        current:SetText(theme.name(L.db))
        for name,b in pairs(choices) do
            local sample=theme.copy(L.db,name)
            theme.fill(b.heading,sample.heading)
            theme.fill(b.accent,sample.accent)
            b.check:SetShown(theme.name(L.db)==name)
        end
        local raw=theme.copy(L.db)
        for role,t in pairs(swatches) do theme.fill(t,raw[role]) end
        opacity:SetText("Opacity · "..(L.db.opacity or 95).."%")
        match.label:SetText("Match native arrow · "..(L.db.matchArrow and "On" or "Off"))
    end
end

do
    back(navPanel,"NAVIGATION")
    rect(navPanel,10,35,284,1,colors.rule)
    local choices={}
    for i,entry in ipairs(L.navChoices) do
        local key,title=unpack(entry)
        local b=button(navPanel,10+((i-1)%2)*145,42+math.floor((i-1)/2)*27,139,title,function() selectNav(key) end)
        b.bar=rect(b,0,21,139,2,colors.edge)
        b.bar:SetDrawLayer("BORDER")
        choices[key]=b
    end
    local status=label(navPanel,10,122,284,42,"GameFontHighlightSmall",muted)
    rect(navPanel,10,168,284,1,colors.rule)
    line(navPanel,10,172,140,21,gold):SetText("NATIVE ARROW")
    local color=button(navPanel,155,172,139,"",function()
        if L.db.matchArrow then L.db.matchArrow=false
        else L.db.navColor=(L.db.navColor or 1)%#L.navColors+1 end
        renderNav()
    end)
    tooltip(color,"Native arrow color","Click to switch from the theme to your manual color or cycle manual colors. Link it under Settings > Appearance.")
    local function stepper(y,text,key,lo,hi)
        local f=line(navPanel,10,y,135,23,white)
        local function change(n)
            L.db[key]=math.max(lo,math.min(hi,(L.db[key] or 100)+n))
            renderNav()
        end
        button(navPanel,155,y,67,"-",function() change(-10) end)
        button(navPanel,227,y,67,"+",function() change(10) end)
        return function() f:SetText(text.." · "..(L.db[key] or 100).."%") end
    end
    local size=stepper(201,"Size","navScale",60,160)
    local opacity=stepper(229,"Opacity","navOpacity",30,100)
    button(navPanel,10,257,139,"Reset position",function()
        L.db.navX,L.db.navY=nil,nil
        renderNav()
    end)
    local auto=button(navPanel,155,257,139,"",function() setNavigation(not L.db.autoPin) end)
    line(navPanel,10,283,284,19,muted):SetText("Select Native and drag the preview to move it.")
    renderNav=function()
        local key=L.navMode()
        for id,b in pairs(choices) do b.bar:SetShown(id==key) end
        local provider=L.navProvider()
        local description={
            native="Lantern arrow with SPF turns when available. Direct means straight-line guidance.",
            daylight="Daylight styles the SPF arrow. Enable Show direction arrow in SPF.",
            spf="Shortest Path Forever handles the journey and arrow.",
            tomtom="TomTom points at the selected destination.",
        }
        local prefix=key=="auto" and "Auto · " or ""
        status:SetText(L.navNotice() or prefix..(description[provider] or ""))
        size() opacity()
        color.label:SetText("Color · "..(L.db.matchArrow and "Theme" or (L.navColors[L.db.navColor] or L.navColors[1])[1]))
        auto.label:SetText(L.db.autoPin and "Pause auto" or "Resume auto")
        L.navPreview(provider=="native" and not fighting and not InCombatLockdown())
    end
end

do
    panelHeader(directory,"MENU")
    local function links(y,title,items)
        line(directory,10,y,284,18,gold):SetText(title)
        for i,item in ipairs(items) do
            local id=item[2]
            button(directory,10+(i-1)%2*145,y+21+math.floor((i-1)/2)*29,139,item[1],function()
                if id=="leveling" or id=="dungeons" or id=="professions" then showGuides(id)
                elseif id=="hide" then hide()
                else open(id) end
            end)
        end
    end
    button(directory,10,41,284,"Quest Finder",function() showFinder("") end)
    links(67,"QUESTS",{{"Details","details"},{"Next zones","next"},{"Level 1-60","leveling"},{"Dungeons","dungeons"}})
    links(154,"CHARACTER",{{"Professions","professions"},{"Gear","gear"},{"Session","performance"},{"Navigation","navigation"}})
    button(directory,10,275,284,"Hide Lantern",hide)
    label(directory,10,237,284,33,"GameFontHighlightSmall",muted):SetText(
        "Details has Lock, Later and Restore. Home returns to your current step.")
end
back(chat,"ASK AI")
local chatBody=CreateFrame("Frame",nil,chat)
chatBody:SetPoint("TOPLEFT",chat,"TOPLEFT",0,-34)
chatBody:SetSize(350,221)
rect(chatBody,14,0,322,1,colors.rule)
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
rect(chatBody,14,142,322,28,colors.row)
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
    if not L.db or not frame:IsShown() or fighting or InCombatLockdown() then return end
    state=L.scan()
    local db=L.db
    L.watchObjectives(state)
    local previous=chosen and first and first.pin
    steps=db.chainGoal and L.chainRoute and L.chainRoute(state,db,chosen,time(),previous)
    if not steps then
        steps=L.plan(state,db,chosen,time(),previous)
        steps=L.followChapter(state,steps,db)
    end
    first=steps[1]
    chosen=first and first.key
    syncNavigation(first,state,db)
    L.navSnapshot(state)
    if marked and (marked.key~=chosen or not samePlace(marked,first)) then L.stopClock()
    else L.trackETA(state,first) end
    if chosen then db.previous=chosen end
    renderCard()
    if view=="finder" then renderFinder(false)
    elseif view=="quest" then renderQuest(false)
    elseif view=="guides" then renderGuides(false)
    elseif view=="route" then renderRoute(false)
    elseif view=="performance" then renderPerformance(false)
    elseif view=="gear" then renderGear(false)
    elseif view=="next" then renderNext(false)
    elseif view=="details" then renderDetails()
    elseif view=="assist" then renderAssist()
    elseif view=="navigation" then renderNav()
    elseif view=="settings" then renderSettings() end
end
-- In combat only refresh the counter of the last target, without scanning,
-- navigating or reranking the quest log. Ignore restricted objective data.
local function combatProgress()
    if marked and (marked.pickup or marked.caption) then return end
    if not first or first.kind~="do" or not first.index or first.quest.expires then return end
    local objectives=C_QuestLog.GetQuestObjectives(first.id)
    local objective=objectives and objectives[first.index]
    if marked and marked.key==first.key then L.navProgress(objective) end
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
    if event=="PLAYER_LEVEL_UP" or event=="SPELLS_CHANGED" or event=="LEARNED_SPELL_IN_TAB" then countLevel=nil end
    if event=="SKILL_LINES_CHANGED" or event=="TRADE_SKILL_SHOW" or event=="TRADE_SKILL_CLOSE"
        or event=="TRADE_SKILL_LIST_UPDATE" or event=="BAG_UPDATE_DELAYED" then
        if view=="guides" and frame:IsShown() and pages.guides.skills then queue() end
        return
    end
    if marked and marked.kind~="trainer" and marked.kind~="guide" and (event=="QUEST_REMOVED" or event=="QUEST_TURNED_IN" or event=="QUEST_ACCEPTED") then
        local id=...
        if id==marked.id and (event~="QUEST_ACCEPTED" or marked.kind=="accept") then
            marked.ended=true -- cleanup on the next out-of-combat refresh
        end
    end
    if event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" then
        fighting=event=="PLAYER_REGEN_DISABLED"
        L.sessionTick(fighting)
        L.traceTravel()
        layout()
        if fighting then return end
        if marked and marked.ended then clearWaypoint() end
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
        if d.autoPin==nil then d.autoPin=true end
        L.resetSession()
        C_Timer.NewTicker(1,function()
            local ok,m=pcall(L.sessionTick,fighting)
            if not ok then return end
            local track=frame:IsShown() and d.learning~=false and m.activity=="travel" and not m.taxi
                and (not marked or samePlace(marked,first))
            pcall(L.traceTravel,state,first,track)
            if view=="performance" and frame:IsShown() and not fighting then renderPerformance(false) end
            if frame:IsShown() and first and first.quest.expires then renderTimer() end
        end)
        L.watchArrow()
        L.startNavigation()
        sessionTurns=d.turns
        chosen=d.previous
        fighting=InCombatLockdown()
        pages.assist.attachBook()
        L.registerLearning()
        L.registerTrainer(function(kind)
            countLevel=nil
            if view=="assist" and frame:IsShown() then pages.assist.visit(kind) end
            if marked and marked.kind=="trainer" and kind=="class" then clearWaypoint() end
            queue()
        end)
        theme.apply(d)
        appearance()
        if d.position and d.position[1]~="TOPLEFT" then remember() end
        layout()
        if not d.hidden then frame:Show() end
        C_Timer.NewTicker(.5,checkArrival)
        C_Timer.NewTicker(4,function() if frame:IsShown() then refresh() end end)
        print("Lantern · /lantern opens your guide. /lantern route shows your itinerary.")
    elseif event=="PLAYER_EQUIPMENT_CHANGED" then
        pcall(L.equippedReward,L.db,...)
    elseif L.db and event=="QUEST_TURNED_IN" then
        local id,gain=...
        if id==L.db.chainGoal then L.db.chainGoal=nil end
        local turns=L.db.turns
        L.progress(L.db,event,id,gain,time())
        if turns~=L.db.turns then
            L.sessionTurn(id)
            if state and state.quests[id] then L.watchReward(L.db,state.profile,state.quests[id]) end
        end
        if state and state.quests[id] and L.db.history and L.db.history[1] then
            L.db.history[1].title=state.quests[id].title
        end
    end
    queue()
end)
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","QUEST_LOG_UPDATE","QUEST_TURNED_IN",
    "QUEST_ACCEPTED","QUEST_REMOVED","PLAYER_XP_UPDATE","PLAYER_EQUIPMENT_CHANGED","PLAYER_LEVEL_UP","ZONE_CHANGED_NEW_AREA","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do frame:RegisterEvent(e) end
for _,event in ipairs({"SKILL_LINES_CHANGED","TRADE_SKILL_SHOW","TRADE_SKILL_CLOSE","TRADE_SKILL_LIST_UPDATE","BAG_UPDATE_DELAYED",
    "SPELLS_CHANGED","LEARNED_SPELL_IN_TAB","PLAYER_MONEY","TAXIMAP_OPENED","TAXIMAP_CLOSED","PLAYER_MOUNT_DISPLAY_CHANGED","TRAIT_CONFIG_UPDATED","PLAYER_TALENT_UPDATE"}) do
    pcall(frame.RegisterEvent,frame,event)
end
SLASH_FOREVERLANTERN1="/lantern"
SLASH_FOREVERLANTERN2="/flan"
SlashCmdList.FOREVERLANTERN=function(text)
    if not L.db then return end
    text=text:match("^%s*(.-)%s*$")
    if text=="" and frame:IsShown() then hide() return end
    frame:Show() L.db.hidden=false
    if text=="pause" or text=="resume" then
        setNavigation(text=="resume")
        print(L.db.autoPin and "Lantern · Auto navigation on." or "Lantern · Auto navigation paused.")
        return
    end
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
        L.db.theme,L.db.matchArrow=nil,nil
        theme.apply(L.db)
        appearance() compact()
        L.db.chainGoal=nil L.db.later={} L.db.focus=nil chosen=nil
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
    elseif text=="performance" or text=="session" then open("performance")
    elseif text=="gear" then open("gear")
    elseif text:match("^gear%s") then
        local key,value=text:match("^gear%s+([%w_]+)%s+(%S+)$")
        local number=tonumber(value)
        if key and (number or value=="auto") and L.setStat(L.db,state and state.profile,key:upper(),number) then
            refresh() open("gear")
        else print("Lantern · /lantern gear INTELLECT 1.2 · Use 0 to 10 or auto.") end
    elseif text=="guides" or text=="leveling" then showGuides("leveling")
    elseif text=="dungeons" or text=="dungeon" then showGuides("dungeons")
    elseif text=="professions" or text=="profession" then showGuides("professions")
    elseif text=="next" then open("next")
    elseif text=="route" then showRoute()
    elseif text=="compact" then compact()
    elseif text=="details" then open("details")
    elseif text=="training" or text=="assist" or text=="trainer" then
        openTraining()
    elseif text=="settings" or text=="learning" then open("settings")
    elseif text=="theme" or text=="appearance" then open("appearance")
    elseif text=="menu" then open("menu")
    elseif text=="search" or text:match("^search%s") then showFinder(text:sub(7):match("^%s*(.*)"))
    elseif text=="chain" then
        if L.db.chainGoal then showQuest(L.db.chainGoal) else showFinder("") end
    elseif text=="chain stop" then L.db.chainGoal=nil compact() refresh()
    elseif text=="nav" or text=="navigation" then open("navigation")
    elseif text:match("^nav%s") then
        local key=text:match("^nav%s+(%S+)$")
        for _,entry in ipairs(L.navChoices) do
            if key==entry[1] then selectNav(key) return end
        end
        print("Lantern · /lantern nav auto, native, daylight, spf, tomtom or off.")
    elseif text=="chat" and linked then open("chat")
    elseif text=="help" then
        print("Lantern · /lantern search [name or ID] finds quests. /lantern chain shows your goal. /lantern chain stop ends guidance.")
        print("Lantern · /lantern fastest, xp, items or balanced plans the current log. /lantern route displays every step.")
        print("/lantern leveling for 1-60, /lantern dungeons for prep, /lantern professions for skill guides.")
        print("/lantern gear for preferences. /lantern performance for XP per hour, activity and ETA errors.")
        print("/lantern next compares nearby quest hubs and follow-ups by estimated XP per hour.")
        print("Solo and Explore also suggest new quests. Click a route step to lock it.")
        print("Skip or Later defers a step for 10 minutes. Restore brings it back. Use /lantern pause or /lantern resume for auto navigation.")
        print("/lantern spec shows your weights profile. /lantern spec 1, 2, 3 or auto changes it.")
        print("/lantern units metric or /lantern units yards changes the distance display.")
        print("/lantern training for skills and shopping lists. /lantern settings for display, route stability and learning.")
        print("/lantern theme for colors and opacity.")
        print("/lantern nav for direction arrows, positioning and provider settings.")
        print("/lantern show, reset or stats. Use /lantern menu for all panels.")
    elseif text=="test" then ask("LANTERN_PING",true)
    elseif text=="stats" then
        print(("Lantern · %d turn-ins · %d quest XP since installation"):format(L.db.turns,L.db.questXP or 0))
        for _,q in ipairs(L.db.history or {}) do
            local name=q.title or (C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(q.id)) or ("Quest #"..q.id)
            print(("%s  ·  %s  ·  +%d XP"):format(date("%d %b %H:%M",q.at),name,q.xp))
        end
    elseif text~="" and text~="reset" and text~="show" then ask(text) end
end
