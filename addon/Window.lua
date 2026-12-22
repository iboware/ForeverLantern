local _,L=...
local frame=CreateFrame("Frame","ForeverLanternWindow",UIParent)
frame:SetSize(350,340)
frame:SetPoint("LEFT",UIParent,"LEFT",38,55)
frame:SetFrameStrata("MEDIUM")
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart",function(self) self:StartMoving() end)
frame:SetScript("OnDragStop",function(self)
    self:StopMovingOrSizing()
    local p,_,rp,x,y=self:GetPoint()
    L.db.position={p,rp,x,y}
end)
frame:Hide()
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
    b.label=t
    b:SetScript("OnEnter",function() t:SetTextColor(unpack(gold)) end)
    b:SetScript("OnLeave",function() t:SetTextColor(unpack(teal)) end)
    b:SetScript("OnClick",fn)
    return b
end
local bg=frame:CreateTexture(nil,"BACKGROUND",nil,-8)
bg:SetAllPoints()
bg:SetColorTexture(.034,.059,.084,.965)
rect(frame,0,0,350,2,.81,.56,.22)
local mark=rect(frame,13,10,24,24,1,1,1)
mark:SetTexture("Interface\\Icons\\INV_Misc_Lantern_01")
mark:SetTexCoord(.07,.93,.07,.93)
label(frame,45,7,128,26,"GameFontNormal",gold):SetText("L A N T E R N")
local state,steps,chosen,first,chatOpen,sessionTurns,marked
local refresh,waypoint
local function setMode(name)
    L.db.mode=name L.db.focus=nil chosen=nil refresh()
end
local modes={fastest="Fastest",xp="XP",items="Items",balanced="Balanced",solo="Solo",explore="Explore"}
local cycle={Fastest="XP",XP="Items",Items="Balanced",Balanced="Solo",Solo="Explore",Explore="Fastest"}
local mode=button(frame,169,9,93,"Fastest",function()
    setMode(cycle[L.db.mode] or "Fastest")
end)
mode:SetScript("OnEnter",function(self)
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
    GameTooltip:SetText("Click to change your plan")
    GameTooltip:AddLine("Current log only",1,.78,.47)
    GameTooltip:AddLine("Fastest · reduce total travel",.8,.85,.9)
    GameTooltip:AddLine("XP · collect experience earlier",.8,.85,.9)
    GameTooltip:AddLine("Items · favor usable gear and upgrades",.8,.85,.9)
    GameTooltip:AddLine("Balanced · combine time, XP and items",.8,.85,.9)
    GameTooltip:AddLine("Solo and Explore also suggest new quests.",.51,.85,.78)
    GameTooltip:Show()
end)
mode:SetScript("OnLeave",function() GameTooltip:Hide() end)
local function markerKey(v)
    local p=v and v.pin
    if p then return ("%s/%d/%.4f/%.4f"):format(v.key,p.map,p.x,p.y) end
end
local function hide()
    L.db.hidden=true frame:Hide()
    L.forgetTravel()
    L.navigate(nil) marked=nil
    if L.active and L.active() then L.cancel("Stopped waiting.") end
end
button(frame,311,9,26,"X",hide)
local xp=label(frame,14,39,207,15,"GameFontHighlightSmall",muted)
local spec=label(frame,220,39,116,15,"GameFontHighlightSmall",teal)
rect(frame,14,59,322,3,.15,.22,.24)
local bar=rect(frame,14,59,1,3,.23,.78,.67)
local action=label(frame,14,69,323,16,"GameFontNormalSmall",gold)
local title=label(frame,14,86,323,36,"GameFontNormalLarge",white)
local detail=label(frame,14,124,323,33,"GameFontHighlight",white)
local loc=label(frame,14,159,323,18,"GameFontHighlightSmall",teal)
local reward=label(frame,14,180,323,20,"GameFontHighlightSmall",gold)
local travelInfo=label(frame,14,200,322,17,"GameFontHighlightSmall",teal)
local focus=button(frame,14,225,69,"Lock",function()
    if first then
        if L.db.focus==first.key then L.db.focus=nil else L.db.focus=first.key end
        refresh()
    end
end)
button(frame,88,225,70,"Later",function()
    if first then L.db.later[first.key]=time()+600 L.db.focus=nil chosen=nil refresh() end
end)
waypoint=button(frame,163,225,78,"Waypoint",function()
    if IsShiftKeyDown and IsShiftKeyDown() then
        L.db.autoPin=not L.db.autoPin
        if not L.db.autoPin then L.navigate(nil) marked=nil end
        refresh()
        return
    end
    if first and first.pin then
        if L.navigate(first) then marked=markerKey(first) else print("Lantern · Enable Shortest Path Forever or TomTom.") end
    else print("Lantern · No verified coordinates for this step.") end
end)
waypoint:SetScript("OnEnter",function(self)
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
    GameTooltip:SetText("Route guidance")
    GameTooltip:AddLine("Click to mark this step. Shift-click to toggle automatic waypoints for new steps.",.8,.85,.9,true)
    GameTooltip:Show()
end)
waypoint:SetScript("OnLeave",function() GameTooltip:Hide() end)
local follow=label(frame,14,257,170,15,"GameFontNormalSmall",gold)
local nextRows={}
for i=1,2 do
    local n=i+1
    local row=button(frame,14,276+27*(i-1),322,"",function()
        local target=steps[n]
        if not target then return end
        if target.forecast then
            for _,v in ipairs(steps) do
                if v.id==target.id and v.kind=="do" then target=v break end
            end
        end
        if not target.forecast then L.db.focus=target.key refresh() end
    end)
    row.label:SetJustifyH("LEFT")
    nextRows[i]=row
end
button(frame,265,252,71,"Restore",function() L.db.later={} L.db.focus=nil chosen=nil refresh() end)
-- The guide works without the desktop integration files. Opt-in is per UI session.
local linked=false
local info=CreateFrame("Frame",nil,frame)
info:SetPoint("TOPLEFT",frame,"TOPLEFT",0,-339)
info:SetSize(350,221)
info:Hide()
rect(info,14,0,322,1,.25,.30,.31)
label(info,14,7,320,18,"GameFontNormalSmall",gold):SetText("STEP DETAILS")
local explanation=label(info,14,33,322,166,"GameFontHighlight",white)
explanation:SetJustifyV("TOP")
label(info,14,202,322,17,"GameFontHighlightSmall",teal):SetText("In-game guide  ·  Desktop link off")
local chat=CreateFrame("Frame",nil,frame)
chat:SetSize(350,221)
chat:SetPoint("TOPLEFT",frame,"TOPLEFT",0,-339)
chat:Hide()
local routes,routeOpen
local function layout()
    frame:SetHeight((chatOpen or routeOpen) and 570 or 340)
    routes:SetShown(routeOpen==true)
    chat:SetShown(chatOpen==true and linked)
    info:SetShown(chatOpen==true and not linked)
end
local function showChat(v)
    chatOpen=v
    if v then routeOpen=false end
    layout()
end
routes=CreateFrame("Frame",nil,frame)
routes:SetSize(350,227)
routes:SetPoint("TOPLEFT",frame,"TOPLEFT",0,-339)
routes:Hide()
rect(routes,14,0,322,1,.25,.30,.31)
local header=label(routes,14,5,322,18,"GameFontNormalSmall",gold)
local routeScroll=CreateFrame("ScrollFrame",nil,routes)
routeScroll:SetPoint("TOPLEFT",routes,"TOPLEFT",14,-28)
routeScroll:SetSize(322,171)
local list=CreateFrame("Frame",nil,routeScroll)
list:SetSize(321,171)
routeScroll:SetScrollChild(list)
routeScroll:EnableMouseWheel(true)
routeScroll:SetScript("OnMouseWheel",function(self,by)
    self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-by*56)))
end)
local hint=label(routes,14,202,322,20,"GameFontHighlightSmall",muted)
local lines={}
local function duration(sec)
    if not sec then return "?" end
    return sec<60 and "<1m" or ("~%dm"):format(math.ceil(sec/60))
end
local function renderRoute()
    if not routeOpen then return end
    local totals=steps.summary
    if totals then
        local known=totals.turns>totals.missing
        local xpText=known and ((totals.estimate and "~" or "")..totals.xp..(totals.missing>0 and "+" or "").." XP") or "XP ?"
        header:SetText(("%d stops  ·  %d hand-ins  ·  %s  ·  %s"):format(
            totals.mapped,totals.turns,xpText,duration(totals.mapped>0 and totals.seconds or nil)))
        hint:SetText(("%d/%d routed · %d flights · %d unplaced · * future"):format(
            totals.measured,totals.mapped,totals.flights,totals.unknown))
    else
        header:SetText("Choose Fastest to plan your current log")
        hint:SetText("Scroll to see more suggestions.")
    end
    list:SetHeight(math.max(171,#steps*57))
    for i=1,math.max(#steps,#lines) do
        if not lines[i] then
            local row=CreateFrame("Frame",nil,list)
            row:SetPoint("TOPLEFT",list,"TOPLEFT",0,-(i-1)*57)
            row:SetSize(321,56)
            if i%2==1 then rect(row,0,0,321,56,.07,.13,.16) end
            lines[i]={row=row,
                text=label(row,4,0,265,18,"GameFontHighlightSmall",white),
                eta=label(row,270,0,48,18,"GameFontHighlightSmall",teal),
                target=label(row,4,17,313,18,"GameFontHighlightSmall",muted),
                reward=label(row,4,34,313,18,"GameFontHighlightSmall",gold)}
        end
        local r,v=lines[i],steps[i]
        r.row:SetShown(v~=nil)
        if v then
            r.text:SetText(i..". "..(v.forecast and "Turn in*" or v.label).." · "..v.title)
            r.eta:SetText(duration(v.eta))
            local point=v.pin and ("%s %.1f, %.1f"):format(v.pin.zone or "",v.pin.x*100,v.pin.y*100) or "No marker"
            local via=L.tripText(v)
            r.target:SetText((via~="" and via.." / " or "")..point.."  ·  "..(v.pin and v.pin.name or v.detail))
            r.reward:SetText(v.kind=="accept" and "New quest" or L.rewardText(v.quest))
        end
    end
end
local function showRoute()
    routeOpen=not routeOpen
    if routeOpen then chatOpen=false routeScroll:SetVerticalScroll(0) end
    layout()
    refresh()
end
button(frame,186,252,74,"Route",showRoute)

local details=button(frame,246,225,90,"Details",function() showChat(not chatOpen) end)
button(frame,268,9,38,"Log",function()
    if first and first.kind~="accept" and QuestMapFrame_OpenToQuestDetails then
        QuestMapFrame_OpenToQuestDetails(first.id)
    elseif ToggleQuestLog then ToggleQuestLog()
    elseif ToggleWorldMap then ToggleWorldMap() end
end)
rect(chat,14,0,322,1,.25,.30,.31)
local caption=label(chat,14,6,323,18,"GameFontNormalSmall",gold)
caption:SetText("ASK ABOUT THIS STEP")
local scroll=CreateFrame("ScrollFrame",nil,chat)
scroll:SetSize(320,106)
scroll:SetPoint("TOPLEFT",chat,"TOPLEFT",15,-28)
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
rect(chat,14,142,322,28,.087,.13,.16)
local edit=CreateFrame("EditBox",nil,chat)
edit:SetPoint("TOPLEFT",chat,"TOPLEFT",20,-142)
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
    showChat(true)
    edit:ClearFocus()
    caption:SetText(offline and "OFFLINE LINK TEST" or "Q  ·  "..q:gsub("|","||"))
    L.send(q,offline and "" or L.context(state,steps))
end
edit:SetScript("OnEnterPressed",function(self) ask(self:GetText()) end)
button(chat,14,176,107,"Explain step",function() ask("How do I complete step 1? Give precise short directions.") end)
button(chat,126,176,81,"Cancel",function() if L.active and L.active() then L.cancel("Stopped waiting. A sent request may still complete.") end end)
button(chat,212,176,124,"Send",function() ask(edit:GetText()) end)
label(chat,14,201,323,17,"GameFontHighlightSmall",muted):SetText("External link  ·  Shares your question and route on send")
local function setLink(on)
    if on and not L.send then
        print("Lantern · This guide-only installation has no desktop link.")
        return
    end
    linked=on
    L.linkEnabled=on
    if not on and L.active and L.active() then L.cancel("Stopped waiting.") end
    details.label:SetText(on and "Ask AI" or "Details")
    showChat(false)
    if on then
        print("Lantern · Experimental link enabled until reload. External game data access has no confirmed Blizzard approval. /lantern link off disables it.")
    else
        print("Lantern · Desktop requests disabled. Quit the desktop app to stop its screen checks.")
    end
end
local function describeStep(v,profile)
    if not v then return "Choose a quest in your log or switch to Solo to find pickups." end
    local nextAction=v.kind=="turn" and "Turn in" or v.kind=="accept" and "Pick up" or "Work on"
    local lines={nextAction.." "..v.title,v.detail,L.location(v)}
    local trip=L.tripText(v)
    if trip~="" then lines[#lines+1]=trip end
    if v.kind~="accept" then
        lines[#lines+1]=L.rewardText(v.quest)
        if profile and v.quest.best and v.quest.best.points then
            lines[#lines+1]="Estimated points against equipped gear for "..profile.name.."."
        end
    end
    return table.concat(lines,"\n")
end
local function update()
    if not L.db or not frame:IsShown() or InCombatLockdown() then return end
    state=L.scan()
    local db=L.db
    steps=L.plan(state,db,chosen,time())
    first=steps[1]
    explanation:SetText(describeStep(first,state.profile))
    chosen=first and first.key
    if marked and markerKey(first)~=marked then L.navigate(nil) marked=nil end
    if db.autoPin and not marked and first and first.pin and L.navigate(first) then marked=markerKey(first) end
    waypoint.label:SetText(db.autoPin and "Auto pin" or "Waypoint")
    if chosen then db.previous=chosen end
    mode.label:SetText(db.mode.."  >")
    reward:SetText(first and (first.kind=="accept" and "New quest" or L.rewardText(first.quest)) or "")
    focus.label:SetText(db.focus and "Unlock" or "Lock")
    local fraction=UnitXP("player")/math.max(1,UnitXPMax("player"))
    bar:SetWidth(math.max(1,322*math.min(1,fraction)))
    xp:SetText(("Lv %d · %.0f%% XP · %d done (+%d)"):format(
        state.level,fraction*100,db.turns,db.turns-sessionTurns))
    local profile=state.profile
    spec:SetText(profile and (profile.name..(profile.source=="default" and " ?" or "")) or "Class fallback")
    local via=L.tripText(first)
    if first and first.trip and first.trip.tip and first.trip.mode~="Walk" then
        via=via.." · "..first.trip.tip
    end
    if via=="" and first then via=state.travel and "Direct estimate · checking routes" or "Direct estimate" end
    travelInfo:SetText(via)
    if first then
        action:SetText(first.label:upper().."   ·   "..first.why)
        title:SetText(first.title)
        detail:SetText(first.detail)
        loc:SetText(L.location(first))
    else
        local paused=next(db.later)~=nil
        action:SetText("ROUTE CHECK")
        title:SetText(paused and "Steps deferred" or "No open steps here")
        detail:SetText(paused and "Restore deferred steps or wait ten minutes." or
            L.routeModes[db.mode] and "Switch to Solo or Explore to include pickups." or
            state.linked and "Check the next quest hub or switch to Explore." or "Enable Questie for nearby quest suggestions.")
        loc:SetText(state.zone)
    end
    local totals=steps.summary
    follow:SetText(totals and totals.mapped>0 and ("NEXT  ·  %d stops  ·  %s"):format(totals.mapped,duration(totals.seconds)) or ("UP NEXT  ·  %d open"):format(#steps))
    renderRoute()
    for i,row in ipairs(nextRows) do
        local v=steps[i+1]
        row.label:SetText(v and ("   "..(i+1).."   "..v.label.."  ·  "..v.title) or
            (i==1 and (state.linked and "   Waiting for your next objective" or "   Quest log only  ·  Questie markers unavailable") or ""))
    end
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
    if event=="TAXIMAP_OPENED" or event=="TAXIMAP_CLOSED" or event=="ZONE_CHANGED_NEW_AREA"
        or event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_MOUNT_DISPLAY_CHANGED" then L.forgetTravel() end
    if event=="TRAIT_CONFIG_UPDATED" or event=="PLAYER_TALENT_UPDATE" then L.resetSpec() end
    if event=="PLAYER_LOGIN" then
        ForeverLanternProgress=ForeverLanternProgress or {}
        L.db=ForeverLanternProgress
        local d=L.db
        d.mode=cycle[d.mode] and d.mode or "Fastest" d.later=d.later or {} d.turns=d.turns or 0
        sessionTurns=d.turns
        chosen=d.previous
        if d.position then
            local p=d.position frame:ClearAllPoints() frame:SetPoint(p[1],UIParent,p[2],p[3],p[4])
        end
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
    "QUEST_ACCEPTED","QUEST_REMOVED","PLAYER_XP_UPDATE","PLAYER_EQUIPMENT_CHANGED","PLAYER_LEVEL_UP","ZONE_CHANGED_NEW_AREA","PLAYER_REGEN_ENABLED"}) do frame:RegisterEvent(e) end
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
    if text=="reset" then
        L.db.position=nil frame:ClearAllPoints() frame:SetPoint("LEFT",UIParent,"LEFT",38,55)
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
    elseif text=="help" then
        print("Lantern · /lantern fastest, xp, items or balanced plans the current log. /lantern route displays every step.")
        print("Solo and Explore also suggest new quests. Click a suggested row to lock its next available step.")
        print("Later defers a step for 10 minutes. Restore brings it back. Shift-click Waypoint for auto pins.")
        print("/lantern spec shows your weights profile. /lantern spec 1, 2, 3 or auto changes it.")
        print("/lantern show, reset or stats. Details explains the current step in game.")
    elseif text=="test" then ask("LANTERN_PING",true)
    elseif text=="stats" then
        print(("Lantern · %d turn-ins · %d quest XP since installation"):format(L.db.turns,L.db.questXP or 0))
        for _,q in ipairs(L.db.history or {}) do
            local name=q.title or (C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(q.id)) or ("Quest #"..q.id)
            print(("%s  ·  %s  ·  +%d XP"):format(date("%d %b %H:%M",q.at),name,q.xp))
        end
    elseif text~="" and text~="reset" and text~="show" then ask(text) end
end
