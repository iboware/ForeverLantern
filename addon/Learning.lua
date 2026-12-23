-- Only aggregate counts go into per-character SavedVariables. No combat log,
-- names, positions, individual loot events or GUIDs are written to disk.
local _,L=...
local wanted,seen,encounter={},{}
local function readable(v)
    return not (issecretvalue and issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v))
end
function L.creature(guid)
    if readable(guid) and type(guid)=="string" then
        local id=guid:match("^Creature%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)%-")
        return id and tonumber(id)
    end
end
local function bucket(db,kind,key)
    db.samples=db.samples or {}
    local t=db.samples[kind] or {}
    db.samples[kind]=t
    if not t[key] then
        local n,oldest=0
        for k,r in pairs(t) do
            n=n+1
            if not oldest or r.at<t[oldest].at then oldest=k end
        end
        if n>=128 then t[oldest]=nil end
        t[key]={n=0,sum=0}
    end
    return t[key]
end
local function observe(db,kind,key,value)
    local r=bucket(db,kind,key)
    -- After 40 observations discount old samples to adapt as gear changes.
    if r.n==40 then r.sum=r.sum*39/40 else r.n=r.n+1 end
    r.sum=r.sum+value
    r.at=time()
end
function L.observeReturn(db,npc,age)
    observe(db,"returns",npc,age)
end
function L.stopFight()
    encounter=nil
end
function L.resetSamples(db)
    db.samples,db.gearVotes=nil,nil
    L.stopGear() L.resetSpec()
    L.resetDetours()
    L.clearHunt()
    L.stopFight()
end
function L.watchObjectives(s)
    wanted={}
    for _,q in pairs(s.quests) do
        if not (q.ready or q.failed or q.offer) then
            for _,p in ipairs(q.pins) do
                local o=q.objectives and q.objectives[p.index or 1]
                if p.npc and p.kind=="do" and o and not o.finished and
                    (not o.numRequired or o.numRequired==0 or (o.numFulfilled or 0)<o.numRequired) then
                    wanted[p.npc]=wanted[p.npc] or {}
                    if p.item then wanted[p.npc][p.item]=true end
                end
            end
        end
    end
    if not pcall(L.scanHunt,s,L.db,wanted) then L.clearHunt() end
end
local function endFight(db,guid)
    local f=encounter
    encounter=nil
    if not f or f.guid~=guid or (IsInGroup and IsInGroup()) then return end
    L.huntDeath(db,f.npc)
    local elapsed=GetTime()-f.start
    if elapsed>=1 and elapsed<=120 then observe(db,"kills",f.npc,elapsed) end
end
local function loot(db)
    -- One trial per distinct, readable corpse that gave *any* loot. Do not
    -- pretend an empty window, an unreadable slot or a chest was a missed drop.
    local sources={}
    for i=1,GetNumLootItems() do
        local link=GetLootSlotLink(i)
        if not readable(link) then return end
        local id=link and tonumber(link:match("item:(%d+)"))
        if not id then
            local kind=GetLootSlotType and GetLootSlotType(i)
            if not readable(kind) or not kind or kind==(LOOT_SLOT_ITEM or 1) then return end
        end
        local rows={GetLootSourceInfo(i)}
        if #rows<2 or #rows%2~=0 then return end
        for j=1,#rows,2 do
            local guid=rows[j]
            if not readable(guid) then return end
            local npc=L.creature(guid)
            if npc and wanted[npc] then
                local entry=sources[guid] or {npc=npc}
                sources[guid]=entry
                if id then entry[id]=true end
            end
        end
    end
    local now=GetTime()
    for guid,at in pairs(seen) do if now-at>600 then seen[guid]=nil end end
    for guid,row in pairs(sources) do
        if not seen[guid] then
            seen[guid]=now
            L.huntLoot(db,row.npc)
            for item in pairs(wanted[row.npc]) do
                observe(db,"drops",row.npc.."/"..item,row[item] and 1 or 0)
            end
        end
    end
end
function L.learnEvent(db,event,unit)
    if db.hidden or db.learning==false or event=="PLAYER_ENTERING_WORLD" then
        encounter=nil
        L.clearHunt()
        if event=="PLAYER_ENTERING_WORLD" then wanted,seen={},{} end
        return
    end
    if event=="PLAYER_REGEN_DISABLED" then
        encounter=nil
        if IsInGroup and IsInGroup() then return end
        local guid=UnitGUID("target")
        local npc=L.creature(guid)
        local dead=UnitIsDead("target")
        if npc and wanted[npc] and readable(dead) and not dead then
            encounter={npc=npc,guid=guid,start=GetTime()}
        end
    elseif event=="LOOT_READY" then
        if next(wanted) and not (IsInGroup and IsInGroup()) then loot(db) end
    elseif encounter and (event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_REGEN_ENABLED"
        or (event=="UNIT_HEALTH" and unit=="target")) then
        local guid=UnitGUID("target")
        if not readable(guid) and event=="UNIT_HEALTH" then return end
        if not readable(guid) or guid~=encounter.guid then encounter=nil return end
        local dead=UnitIsDead("target")
        if readable(dead) and dead then endFight(db,guid)
        elseif event=="PLAYER_REGEN_ENABLED" then encounter=nil end
    end
end
local function records(db,p)
    local samples=db.learning~=false and db.samples
    if not (samples and p and p.npc) then return end
    return samples.kills and samples.kills[p.npc],
        p.item and samples.drops and samples.drops[p.npc.."/"..p.item]
end
function L.observedText(db,p)
    local t,r=records(db,p)
    local back=db.learning~=false and p and p.npc and db.samples and db.samples.returns and db.samples.returns[p.npc]
    if not t and not r and not back then return end
    local details={}
    if t then details[1]=("%.1fs/kill (%d)"):format(t.sum/t.n,t.n) end
    if r then details[#details+1]=("%.1f%% drop (%d checks)"):format(100*r.sum/r.n,r.n) end
    if back then details[#details+1]=("~%.0fs to return (%d)"):format(back.sum/back.n,back.n) end
    return "Observed · "..table.concat(details," · ")
end
function L.personal(db,p,base)
    local chance=p.chance
    local t,r=records(db,p)
    local times,drops
    if t and t.n>=3 then
        base=(base*4+t.sum)/(4+t.n)
        times=t.n
    end
    if r and r.n>=5 then
        -- A prior prevents five unlucky pulls from implying an impossible drop.
        local prior=chance and chance>0 and chance/100
        chance=100*(r.sum+(prior and 12*prior or 1))/(r.n+(prior and 12 or 2))
        drops=r.n
    end
    return base,chance,times,drops
end
function L.sampleText(db)
    local t=db.samples or {}
    local kills,drops,returns=0,0,0
    for _,r in pairs(t.kills or {}) do kills=kills+r.n end
    for _,r in pairs(t.drops or {}) do drops=drops+r.n end
    for _,r in pairs(t.returns or {}) do returns=returns+r.n end
    if returns>0 then return ("%d kills · %d loot · %d returns"):format(kills,drops,returns) end
    return ("%d kill samples  ·  %d loot checks"):format(kills,drops)
end
L.registerLearning=function()
    local listener=CreateFrame("Frame")
    for _,e in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_TARGET_CHANGED","PLAYER_ENTERING_WORLD","LOOT_READY"}) do
        pcall(listener.RegisterEvent,listener,e)
    end
    pcall(listener.RegisterUnitEvent,listener,"UNIT_HEALTH","target")
    listener:SetScript("OnEvent",function(_,event,unit)
        if L.db and not pcall(L.learnEvent,L.db,event,unit) then encounter=nil end
    end)
end
