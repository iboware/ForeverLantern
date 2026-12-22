-- Each visible cell represents three bits. Only explicit requests draw a
-- packet. A reply is text, accepted only for the outstanding request.
local _, L=...
local floor,char=math.floor,string.char
local function word(n) return char(floor(n/256)%256,n%256) end
function L.pack(slot,body)
    local s="FLN1"..char(slot)..word(#body)..body
    local a,b=1,0
    for i=1,#s do a=(a+s:byte(i))%65521 b=(b+a)%65521 end
    return s..word(b)..word(a)
end
local canvas,rows,cells=nil,{},{}
local function draw(packet)
    if not canvas then
        canvas=CreateFrame("Frame",nil,UIParent)
        canvas:SetFrameStrata("TOOLTIP")
        canvas:SetFrameLevel(400)
        canvas:SetPoint("TOPLEFT",UIParent,"TOPLEFT",0,0)
    end
    local px=GetPhysicalScreenSize and UIParent:GetWidth()/GetPhysicalScreenSize() or 1/UIParent:GetEffectiveScale()
    local cell=3*px
    local n=math.ceil(#packet/36)
    canvas:SetSize(96*cell,n*cell)
    for i=1,math.max(#rows,n) do
        if not rows[i] then rows[i]=CreateFrame("Frame",nil,canvas) end
        local r=rows[i]
        if i<=n then
            r:SetSize(96*cell,cell)
            r:SetPoint("TOPLEFT",canvas,"TOPLEFT",0,-(i-1)*cell)
            r:Show()
        else r:Hide() end
    end
    local acc,bits,o=0,0,1
    for j=1,96*n do
        if bits<3 then acc=acc*256+(packet:byte(o) or 0) o=o+1 bits=bits+8 end
        bits=bits-3
        local v=floor(acc/(2^bits))
        acc=acc%(2^bits)
        local r=rows[floor((j-1)/96)+1]
        local t=cells[j]
        if not t then
            t=r:CreateTexture(nil,"OVERLAY")
            if t.SetSnapToPixelGrid and t.SetTexelSnappingBias then t:SetSnapToPixelGrid(false) t:SetTexelSnappingBias(0) end
            cells[j]=t
        end
        t:SetSize(cell,cell)
        t:SetPoint("TOPLEFT",r,"TOPLEFT",((j-1)%96)*cell,0)
        t:SetColorTexture(floor(v/4),floor(v/2)%2,v%2,1)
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
    draw(L.pack(slot,pending.body))
    pending.started=now()
    pending.wait=math.min(18,4+pending.tries*3)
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
        if pending.tries>=8 then
            L.cancel("No reply. Check Lantern on your desktop, then try /lantern test.")
            return
        end
        paint()
    elseif t%2.5<0.7 then canvas:Show() else canvas:Hide() end
end
local function clipped(s,n)
    if #s<=n then return s end
    while n>0 and s:byte(n+1)>=128 and s:byte(n+1)<192 do n=n-1 end
    return s:sub(1,n)
end
function L.send(question,context)
    if pending then return end
    if InCombatLockdown() then L.reply("Try again after combat.") return end
    question=question:gsub("[%c]"," "):match("^%s*(.-)%s*$")
    if question=="" then return end
    seq=seq+1
    local id=("%d-%d-%d"):format(GetServerTime(),floor(now()*1000),seq)
    local head=id.."\n"..clipped(question,440).."\n"
    pending={id=id,body=head..clipped(context,1120-#head),tries=0}
    L.reply("Waiting for Lantern…  Keep the top-left corner clear.")
    paint()
    if pending then pending.timer=C_Timer.NewTicker(.2,poll) end
end
