-- Each visible cell represents three bits. Only explicit requests draw a
-- packet. A reply is text, accepted only for the outstanding request.
local _, L=...
local floor,char=math.floor,string.char
local function word(n) return char(floor(n/256)%256,n%256) end
function L.pack(slot,body)
    local s="FLN2"..char(slot)..word(#body)..body
    local a,b=1,0
    for i=1,#s do a=(a+s:byte(i))%65521 b=(b+a)%65521 end
    return s..word(b)..word(a)
end
-- A steady status card. The two dark bands carry the request, while the
-- icon and labels have a separate 24 physical pixels that are never decoded.
local canvas,rows,cells=nil,{},{}
local band,phase,lights
local function decorate(px)
    band=CreateFrame("Frame",nil,canvas)
    band:SetSize(240*px,24*px)
    local function fill(x,y,w,h,r,g,b)
        local t=band:CreateTexture(nil,"BACKGROUND")
        t:SetPoint("TOPLEFT",band,"TOPLEFT",x*px,-y*px)
        t:SetSize(w*px,h*px)
        t:SetColorTexture(r/255,g/255,b/255,1)
        return t
    end
    fill(0,0,240,24,14,25,34)
    fill(0,0,2,24,219,168,88)
    local icon=fill(10,2,20,20,255,255,255)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Lantern_01")
    icon:SetTexCoord(.07,.93,.07,.93)
    local function label(x,w,r,g,b)
        local t=band:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        if GameFontNormalSmall then
            local font=GameFontNormalSmall:GetFont()
            if font then t:SetFont(font,12*px,"") end
        end
        t:SetPoint("LEFT",band,"LEFT",x*px,0)
        t:SetSize(w*px,22*px)
        t:SetTextColor(r/255,g/255,b/255)
        t:SetJustifyH("LEFT")
        t:SetWordWrap(false)
        return t
    end
    label(37,61,249,204,127):SetText("Lantern")
    fill(98,5,1,14,50,73,81)
    phase=label(110,100,163,219,210)
    lights={}
    for i=1,3 do lights[i]=fill(201+i*7,10,4,4,106,223,191) end
end
local function draw(packet,test,tries)
    local px=GetPhysicalScreenSize and UIParent:GetWidth()/GetPhysicalScreenSize() or 1/UIParent:GetEffectiveScale()
    if not canvas then
        canvas=CreateFrame("Frame",nil,UIParent)
        canvas:SetFrameStrata("TOOLTIP")
        canvas:SetFrameLevel(400)
        canvas:SetPoint("TOPLEFT",UIParent,"TOPLEFT",0,0)
        decorate(px)
    end
    -- 120 two-pixel cells per row, 45 bytes. The two bands are symmetrical.
    local cell=2*px
    local n=2*math.max(4,math.ceil(#packet/90))
    canvas:SetSize(240*px,(24+n*2)*px)
    band:ClearAllPoints()
    band:SetPoint("TOPLEFT",canvas,"TOPLEFT",0,-n*px)
    phase:SetText(test and "Link test" or tries>0 and "Waiting" or "Sending")
    for i,t in ipairs(lights) do t:SetAlpha(i<=math.min(3,tries+1) and 1 or .24) end
    for i=1,math.max(#rows,n) do
        if not rows[i] then rows[i]=CreateFrame("Frame",nil,canvas) end
        local r=rows[i]
        if i<=n then
            r:SetSize(120*cell,cell)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT",canvas,"TOPLEFT",0,-(i-1)*cell-(i>n/2 and 24*px or 0))
            r:Show()
        else r:Hide() end
    end
    local acc,bits,o=0,0,1
    for j=1,120*n do
        if bits<3 then acc=acc*256+(packet:byte(o) or 0) o=o+1 bits=bits+8 end
        bits=bits-3
        local v=floor(acc/(2^bits))
        acc=acc%(2^bits)
        local r=rows[floor((j-1)/120)+1]
        local t=cells[j]
        if not t then
            t=r:CreateTexture(nil,"OVERLAY")
            if t.SetSnapToPixelGrid and t.SetTexelSnappingBias then t:SetSnapToPixelGrid(false) t:SetTexelSnappingBias(0) end
            cells[j]=t
        end
        t:SetSize(cell,cell)
        t:SetPoint("TOPLEFT",r,"TOPLEFT",((j-1)%120)*cell,0)
        t:SetColorTexture((10+8*floor(v/4))/255,(21+8*(floor(v/2)%2))/255,(30+8*(v%2))/255,1)
    end
    canvas:Show()
end
local slot,pending,seq=1,nil,0
local function now() return GetTime() end
local function active() return pending~=nil end
L.active=active
function L.cancel(msg)
    if canvas then canvas:Hide() end
    if pending and pending.timer then pending.timer:Cancel() end
    pending=nil
    if msg then L.reply(msg) end
end
function ForeverLanternReceive(id,answer)
    if pending and id==pending.id and type(answer)=="string" then
        L.cancel(answer:gsub("|","||"))
    end
end
local function paint()
    if slot>96 then
        L.cancel("No reply slots left. Type /reload to refresh them.")
        return
    end
    draw(L.pack(slot,pending.body),pending.test,pending.tries)
    pending.started=now()
    pending.wait=pending.test and 3 or math.min(18,4+pending.tries*3)
end
local function poll()
    if not pending then return end
    if InCombatLockdown() then canvas:Hide() return end
    local t=now()-pending.started
    if t>=pending.wait then
        local n=slot
        slot=slot+1
        local load=(C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
        local ok,loaded=pcall(load,("ForeverLantern_R%03d"):format(n))
        if not pending then return end
        if not ok or not loaded then
            L.cancel("Missing reply module. Install all Lantern folders, then restart WoW.")
            return
        end
        pending.tries=pending.tries+1
        if pending.test and pending.tries>=2 then
            L.cancel("No desktop reply. Open Forever Lantern on your computer, check the panel for WoW detected, then run /lantern test again.")
            return
        end
        if pending.tries==1 then
            L.reply("Still waiting. Open Forever Lantern on your computer and check the link. Click Cancel to stop waiting.")
        end
        if pending.tries>=8 then
            L.cancel("No reply. Check Lantern on your desktop, then try /lantern test.")
            return
        end
        paint()
    elseif not canvas:IsShown() then canvas:Show() end
end
local function clipped(s,n)
    if #s<=n then return s end
    while n>0 and s:byte(n+1)>=128 and s:byte(n+1)<192 do n=n-1 end
    return s:sub(1,n)
end
function L.send(question,context)
    if not L.linkEnabled or pending then return end
    if InCombatLockdown() then L.reply("Try again after combat.") return end
    question=question:gsub("[%c]"," "):match("^%s*(.-)%s*$")
    if question=="" then return end
    seq=seq+1
    local id=("%d-%d-%d"):format(GetServerTime(),floor(now()*1000),seq)
    local head=id.."\n"..clipped(question,440).."\n"
    pending={id=id,body=head..clipped(context,1120-#head),tries=0,test=question=="LANTERN_PING" and context==""}
    L.reply("Waiting for the Forever Lantern desktop app. Keep the small Lantern badge visible. Click Cancel to stop waiting.")
    paint()
    if pending then pending.timer=C_Timer.NewTicker(.2,poll) end
end
