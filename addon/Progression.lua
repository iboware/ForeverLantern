-- Optional look-ahead. Keep speculative rewards and remote offers out of the
-- active log. Work on a bounded shortlist only while the Next panel is open.
local _,L=...
local function read(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d=pcall(fn,...)
    if not ok then return end
    for _,v in pairs({a,b,c,d}) do
        if (issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v)) then return end
    end
    return a,b,c,d
end
local function active(id)
    local q=C_QuestLog or {}
    return read(q.IsOnQuest,id) or read(q.IsQuestFlaggedCompleted,id)
end
local function suitable(db,id,q,level)
    local target=tonumber(q.level or q.questLevel)
    return target and target>0 and target<=level+2 and target>=level-6
        and (q.requiredLevel or 0)<=level and not q.isHidden
        and not active(id) and not read(db.IsDungeonQuest,id)
        and not read(db.IsGroupQuest,id) and not read(db.IsRaidQuest,id)
end
local function contains(ids,id)
    for _,v in ipairs(ids or {}) do if v==id then return true end end
end
-- Forecast only a direct successor which Questie says is waiting on this
-- prerequisite. Never activate or offer the successor as an actual pickup.
local function successor(db,q,level)
    local id=read(db.GetNextQuestInChain,q.Id) or q.nextQuestInChain
    if not id or id<=0 or id==q.Id then return end
    local child=read(db.GetQuest,id)
    if not child or not suitable(db,id,child,level) then return end
    local _,_,why,requirements=read(db.IsDoableVerbose,id,true,true,true)
    local states=db.DoableStates
    if not states or not why or type(requirements)~="table" then return end
    if why==states.NO_PREQUESTSINGLE then
        if not contains(child.preQuestSingle,q.Id) then return end
    elseif why==states.NO_PREQUESTGROUP then
        if not contains(child.preQuestGroup,q.Id) then return end
        for _,other in ipairs(child.preQuestGroup) do
            if other~=q.Id and not read(C_QuestLog.IsQuestFlaggedCompleted,other) then return end
        end
    else return end
    for _,r in ipairs(requirements) do
        if not r.isMet and r.field~="preQuestSingle" and r.field~="preQuestGroup" then return end
    end
    return child
end
local function xpFor(xp,id)
    local n=read(xp.GetQuestLogRewardXP,xp,id,false)
    if type(n)=="number" and n>0 then return n end
end
local function cost(s,a,b)
    local seconds,route=L.travelCost(s,a,b)
    if route and route.blocked then return end
    local d=L.yards(s,a,b)
    return seconds or (d and d/(s.speed or 7))
end
local function nearer(a,b)
    if a.distance~=b.distance then return a.distance<b.distance end
    if a.id~=b.id then return a.id<b.id end
    if a.pin.map~=b.pin.map then return a.pin.map<b.pin.map end
    if a.pin.x~=b.pin.x then return a.pin.x<b.pin.x end
    return a.pin.y<b.pin.y
end
local function offers(s,db,pins,later,now)
    local byID={}
    for icon,p in pins.EnumerateRegisteredWorldMapIcons() do
        local d=icon.data
        local info=d and d.QuestData
        local id=d and d.Id
        local map=p.uiMapID or icon.UiMapID
        if d and d.Type=="available" and not icon.hidden and not d.StarterInDungeon
            and (not d.StarterType or d.StarterType=="NPC") and type(id)=="number"
            and info and info.name and map and p.instanceID and (p.instanceID==s.inst or s.travel) and p.x and p.y
            and (not s.quests[id] or s.quests[id].offer) and (later[id.."/accept/0"] or 0)<=now then
            local x,y=p.mapX,p.mapY
            if not x or not y then
                x,y=read(s.hbd.GetZoneCoordinatesFromWorldInstance,s.hbd,p.x,p.y,p.instanceID,map)
            end
            if x and y and x>=0 and x<=1 and y>=0 and y<=1 then
                local point={map=map,x=x,y=y,wx=p.x,wy=p.y,inst=p.instanceID,name=d.Name}
                local dist=L.yards(s,s,point)
                local remote=p.instanceID~=s.inst
                if remote or (dist and dist<=14000) then
                    -- Remote candidates are shortlisted by level. They only
                    -- enter the comparison after a real transport plan arrives.
                    local delta=math.abs(s.level-(tonumber(info.level) or 0))
                    local v={id=id,pin=point,distance=dist or 15000+delta,info=info,remote=remote}
                    if not byID[id] or nearer(v,byID[id]) then byID[id]=v end
                end
            end
        end
    end
    local all={}
    for _,v in pairs(byID) do all[#all+1]=v end
    table.sort(all,nearer)
    local zones,ordered={},{}
    local localMaps,remoteMaps=0,0
    for _,v in ipairs(all) do
        local map=v.pin.map
        local zone=zones[map]
        local room=(v.remote and remoteMaps<2) or (not v.remote and localMaps<6)
        if (zone or room) and (not zone or #zone<(v.remote and 3 or 8))
            and suitable(db,v.id,v.info,s.level) and (not db.IsDoable or read(db.IsDoable,v.id)) then
            if not zone then
                local mi=read(C_Map and C_Map.GetMapInfo,map)
                zone={name=mi and mi.name or (map==s.map and s.zone or tostring(map)),map=map}
                if v.remote then remoteMaps=remoteMaps+1 else localMaps=localMaps+1 end
                zones[map]=zone
                ordered[#ordered+1]=zone
            end
            v.pin.zone=zone.name
            zone[#zone+1]=v
        end
    end
    return ordered
end
-- Questie has target types but generally no reliable counts before acceptance.
-- Use a time allowance per objective plus a round-trip allowance for the area.
local function finishTime(s,db,q,origin)
    local zones=L.questModule("ZoneDB")
    if not zones or not s.hbd.GetWorldCoordinatesFromZone then return end
    local best,destination,known
    for _,id in ipairs((q.finishedBy or {})[1] or {}) do
        local npc=read(db.GetNPC,db,id)
        for area,points in pairs(npc and npc.spawns or {}) do
            local map=read(zones.GetUiMapIdByAreaId,zones,area)
            if map then
                for _,pt in ipairs(points) do
                    if pt[1] and pt[2] and pt[1]>0 and pt[1]<=100 and pt[2]>0 and pt[2]<=100 then
                        local x,y=pt[1]/100,pt[2]/100
                        local wx,wy,inst=read(s.hbd.GetWorldCoordinatesFromZone,s.hbd,x,y,map)
                        if wx and wy and inst then
                            known=true
                            local point={x=x,y=y,map=map,wx=wx,wy=wy,inst=inst}
                            local leg=cost(s,origin,point)
                            if leg and (not best or leg<best) then best,destination=leg,point end
                        end
                    end
                end
            end
        end
    end
    return best,destination,known
end
local function effort(q,db,travel)
    local work=0
    for _,o in ipairs(q.ObjectiveData or {}) do
        if o.Type=="monster" then
            local pace=L.personal(db,{npc=o.Id},14)
            work=work+8*pace
        elseif o.Type=="item" then work=work+150
        else work=work+75 end
    end
    return math.max(75,travel or 0)+math.max(105,work)
end
local function evaluate(zone,s,db,xp,slots)
    for _,v in ipairs(zone) do
        v.xp=xpFor(xp,v.id)
        if v.remote then L.requestTrip(s,s,v.pin,17) end
        v.travel=cost(s,s,v.pin)
        local _,route=L.travelCost(s,s,v.pin)
        v.via=route and route.via
        local leg,finish,known
        if v.xp and v.travel then leg,finish,known=finishTime(s,db,v.info,v.pin) end
        if v.xp and v.travel and (not known or leg) then
            v.work=effort(v.info,L.db,leg)
            v.child=successor(db,v.info,s.level)
            if v.child then
                -- Only credit the extra leg if it starts at the same NPC
                -- where the parent ends. Other chains remain informational.
                for _,npc in ipairs((v.info.finishedBy or {})[1] or {}) do
                    if contains((v.child.startedBy or {})[1],npc) then
                        local extra,_,located=finishTime(s,db,v.child,finish or v.pin)
                        if extra or not located then
                            v.bonus=xpFor(xp,v.child.Id)
                            v.childWork=effort(v.child,L.db,extra)
                        end
                        break
                    end
                end
            end
        end
    end
    local best
    for _,start in ipairs(zone) do
        if start.work then
            local seconds,total,last=start.travel,0,start.pin
            local picks,seen,chains={},{},{}
            local nextPick=start
            while nextPick and #picks<slots do
                local v=nextPick
                -- Each candidate order can cross the level threshold at a
                -- different pickup. Keep its payouts separate from the offer.
                local pick={info=v.info,xp=v.xp,child=v.child,payout=L.payout(s,v.info.level,v.xp,total)}
                picks[#picks+1]=pick
                seen[v.id]=true
                seconds=seconds+(last~=v.pin and cost(s,last,v.pin) or 0)+v.work
                last=v.pin
                total=total+pick.payout
                if v.bonus and not seen[v.child.Id] then
                    seen[v.child.Id]=true
                    chains[#chains+1]=v.child
                    pick.bonus=v.bonus
                    pick.childPayout=L.payout(s,v.child.level,v.bonus,total)
                    total=total+pick.childPayout
                    seconds=seconds+v.childWork
                end
                local rate=total*3600/seconds
                if not best or rate>best.rate then
                    best={name=zone.name,map=zone.map,rate=rate,seconds=seconds,travel=start.travel,
                        first=start,xp=total,picks={unpack(picks)},chains={unpack(chains)}}
                end
                nextPick=nil
                local highest=0
                for _,other in ipairs(zone) do
                    if other.work and not seen[other.id] and (L.yards(s,start.pin,other.pin) or math.huge)<=250 then
                        local leg=cost(s,last,other.pin)
                        local gain=L.payout(s,other.info.level,other.xp,total)
                        if leg and gain/(leg+other.work)>highest then
                            highest=gain/(leg+other.work)
                            nextPick=other
                        end
                    end
                end
            end
        end
    end
    return best
end
-- Compare leaving now with finishing a short, already planned prefix.
-- A preview never changes the active route or marks a future turn-in complete.
local function beforeLeaving(s,steps,z)
    local xp=0
    for i=1,math.min(5,#steps) do
        local v=steps[i]
        if not v.eta or not v.pin or v.unreachable then break end
        if v.kind=="turn" then
            if not v.quest.xp then break end
            xp=xp+(v.payout or v.quest.xp)
            local travel=cost(s,v.pin,z.first.pin)
            if travel then
                local seconds=z.seconds-z.travel+v.eta+travel
                local earned=xp
                for _,p in ipairs(z.picks) do
                    earned=earned+L.payout(s,p.info.level,p.xp,earned)
                    if p.bonus then earned=earned+L.payout(s,p.child.level,p.bonus,earned) end
                end
                local rate=earned*3600/seconds
                if rate>(z.combined or z.rate)*1.05 then
                    z.after,z.combined,z.via=i,rate,v
                end
            end
        end
    end
end
function L.progression(s,steps)
    local result={zones={},unlocks={}}
    local totals=steps.summary
    local complete,deliveries=true,{}
    for _,v in ipairs(steps) do
        if v.kind=="turn" and v.id then deliveries[v.id]=true end
    end
    for _,v in ipairs(steps) do
        if v.kind=="do" and not deliveries[v.id] then complete=false break end
    end
    if complete and totals and totals.mapped==#steps and totals.missing==0 and totals.unknown==0 and totals.seconds and totals.seconds>0 and totals.xp>0 then
        result.current=totals.xp*3600/totals.seconds
    end
    local db,pins,xp=L.questModule("QuestieDB"),L.questModule("HBDPins"),L.questModule("QuestXP")
    if not (s.linked and s.hbd and s.inst and s.wx and s.wy and db and pins and xp) then
        result.reason="Waiting for Questie map and XP data."
        return result
    end
    local seen={}
    for i=1,math.min(12,#steps) do
        local step=steps[i]
        if step.kind=="turn" and step.id and not step.unreachable then
            local parent=read(db.GetQuest,step.id)
            local follow=parent and successor(db,parent,s.level)
            if follow and not seen[follow.Id] then
                seen[follow.Id]=true
                result.unlocks[#result.unlocks+1]={step=i,title=follow.name,xp=xpFor(xp,follow.Id)}
            end
        end
    end
    for _,quest in pairs(s.quests) do
        if quest.timer then result.reason="Finish timed quests before leaving." return result end
    end
    if s.full then result.reason="Free a quest slot to compare pickups." return result end
    if not s.travel then L.prepareTravel(s) end
    local slots=math.min(3,s.freeSlots or 1)
    for _,zone in ipairs(offers(s,db,pins,L.db.later,time())) do
        local v=evaluate(zone,s,db,xp,slots)
        if v then
            beforeLeaving(s,steps,v)
            result.zones[#result.zones+1]=v
            L.requestTrip(s,s,v.first.pin,14)
        end
    end
    L.flushTravel(s)
    table.sort(result.zones,function(a,b)
        if a.rate==b.rate then return a.map<b.map end
        return a.rate>b.rate
    end)
    if #result.zones==0 then result.reason="No nearby solo offers with known XP." end
    return result
end
