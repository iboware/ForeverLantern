-- Only the finder scans quest titles. It never writes to Questie or changes
-- the watched quest. Detailed records are loaded for visible rows only.
local _,L=...
local read=L.guideRead
local function lower(s) return (strlower or string.lower)(s) end
local function normalize(s) return lower(s):gsub("^%s+",""):gsub("%s+$",""):gsub("%s+"," ") end
local function zone(a,id)
    if not id or id<=0 then return end
    return read(a.z and a.z.GetZoneName,id) or (L.levelAreas and L.levelAreas[id])
end
function L.finderMeta(a,v)
    local area=v.info.zoneOrSort
    local name=zone(a,area)
    local level=v.level
    return (level and level>0 and ("Lv "..level.." · ") or "")..(name and name.." · " or "").."#"..v.id
end
local names,pointers={},nil
function L.finderSearch(s,db,input,scope,filters)
    local a=L.atlas(s)
    local data=a.db or {}
    local ids=data.QuestPointers
    local corrections=L.questModule("QuestieCorrections")
    local hidden=corrections and corrections.hiddenQuests
    if pointers~=ids then pointers,names=ids,{} end
    local query=normalize(input)
    local exact=tonumber(query:match("^#?(%d+)$") or "")
    local saved=db.savedQuests or {}
    local log=s.quests
    local all=type(ids)=="table" and data.QueryQuestSingle
    local scanAll=all and (query~="" or scope=="Done" or next(filters))
    local function field(id,key) return read(data.QueryQuestSingle,id,key) end
    local function match(id,results,seen)
        if type(id)~="number" or id<=0 or seen[id] then return end
        seen[id]=true
        local q=log[id]
        local active=q and not q.offer
        if scope=="All" and query=="" and not next(filters) and not active and not saved[id] then return end
        if scope=="In log" and not active or scope=="Saved" and not saved[id] then return end
        if scope=="Done" and (active or not L.guideDone(id)) then return end
        if not active and hidden and hidden[id] then return end
        if not active and not (ids and ids[id]) and not q and not saved[id] then return end
        local name=q and q.title
        local text
        if not name and ids and ids[id] then
            local entry=names[id]
            if not entry then
                local raw=field(id,"name")
                if type(raw)=="string" then
                    entry={name=raw,text=normalize(raw)}
                    names[id]=entry
                end
            end
            if entry then name,text=entry.name,entry.text end
        end
        if not name and saved[id] then name=saved[id] end
        if type(name)~="string" then return end
        text=text or normalize(name)
        local pos=exact and 1 or text:find(query,1,true)
        if not pos then return end
        if filters.level then
            local level=q and q.level or field(id,"questLevel")
            if not level or level<1 or math.abs(level-s.level)>3 then return end
        end
        if filters.zone then
            local area=field(id,"zoneOrSort")
            local here=s.map and area and area>0 and L.guideMap(a,area)==s.map
            for _,p in ipairs(q and q.pins or {}) do if s.map and p.map==s.map then here=true end end
            if not here then return end
        end
        if filters.dungeon and not read(data.IsDungeonQuest,id) then return end
        if not active and a.player and ids and ids[id] then
            if read(a.player.HasRequiredRace,field(id,"requiredRaces"))==false or
                read(a.player.HasRequiredClass,field(id,"requiredClasses"))==false then return end
        end
        local rank=(text==query and 0 or pos==1 and 4 or 8)+(active and 0 or saved[id] and 1 or 2)
        results[#results+1]={id=id,name=name,rank=rank}
    end
    -- Yield between small batches even when the query matches nothing.
    -- Closing the panel or typing a new query drops the old coroutine.
    return coroutine.create(function()
        local results,seen={},{}
        if exact then match(exact,results,seen)
        else
            local n=0
            local function scan(t)
                for id in pairs(t) do
                    match(id,results,seen)
                    n=n+1
                    if n%80==0 then coroutine.yield() end
                end
            end
            scan(log)
            if scope=="Saved" or scope=="All" then scan(saved) end
            if scanAll and scope~="Saved" and scope~="In log" then scan(ids) end
        end
        table.sort(results,function(x,y)
            if x.rank~=y.rank then return x.rank<y.rank end
            if x.name~=y.name then return x.name<y.name end
            return x.id<y.id
        end)
        return results,not not all
    end)
end

local function actionable(v)
    return v.status=="In log" or v.status=="Deliver" or v.status=="Pick up"
end
local function preferred(old,new)
    if not new then return old end
    if not old or new.active and not old.active or new.status=="Deliver" and old.status~="Deliver" then return new end
    return old
end
-- Walk all mandatory parents. Alternative groups need just one completed
-- branch. A database edge alone never makes a quest available.
function L.finderChain(s,id)
    local a=L.atlas(s)
    a.chains=a.chains or {}
    if a.chains[id] then return a.chains[id] end
    local root=L.guideQuest(a,id)
    if not root then return end
    local chain={root=root,parents={},following={}}
    local seen,path={},{}
    local budget=64
    local function visit(v,depth,optional)
        if path[v.id] or depth>16 or budget<=0 then chain.partial=true return end
        if seen[v.id]~=nil then return seen[v.id] or nil end
        budget=budget-1
        path[v.id]=true
        local best
        local function group(list,any)
            if type(list)~="table" then return end
            local met=false
            if any then
                for _,pid in ipairs(list) do
                    if pid>0 and L.guideDone(pid) then met=true break end
                end
            end
            for _,pid in ipairs(list) do
                if pid>0 and (not met or L.guideDone(pid)) then
                    local parent=L.guideQuest(a,pid)
                    if parent then
                        local nextStep=visit(parent,depth+1,optional or (any and #list>1))
                        if not met then best=preferred(best,nextStep) end
                    elseif not any then chain.partial=true end
                end
            end
        end
        group(v.info.preQuestGroup,false)
        group(v.info.preQuestSingle,true)
        path[v.id]=nil
        if v~=root then chain.parents[#chain.parents+1]={quest=v,alternative=optional} end
        if actionable(v) then best=v
        elseif v.status~="Locked" then best=nil end
        seen[v.id]=best or false
        return best
    end
    chain.action=visit(root,0,false)
    if not chain.action and root.status~="Done" then
        local status=root.status
        if status:match("^Lv ") then chain.reason="Requires level "..root.info.requiredLevel
        elseif status=="Too high" then chain.reason="Above the maximum level"
        elseif status=="Failed" then chain.reason="Failed · Check your quest log"
        elseif chain.partial then chain.reason="Incomplete chain data"
        else
            local reason=read(a.db and a.db.IsDoableVerbose,id,true,true)
            chain.reason=type(reason)=="string" and reason~="" and reason or "No verified starting step"
        end
    end
    -- Questie's accessor resolves class/race-specific alternatives.
    local v=root
    for i=1,12 do
        local nextId=read(a.db and a.db.GetNextQuestInChain,v.id) or v.info.nextQuestInChain
        if not nextId or nextId<=0 or seen[nextId]~=nil then break end
        v=L.guideQuest(a,nextId)
        if not v then break end
        seen[v.id]=true
        chain.following[i]=v
    end
    a.chains[id]=chain
    return chain
end
function L.finderStep(s,v,steps)
    if not v then return end
    if v.status=="Pick up" then
        if s.full then return nil,"Free a quest slot first" end
        local spot=L.guideStarter(L.atlas(s),v)
        if not spot then return nil,v.note or "No known pickup location" end
        local _,trip=L.travelCost(s,s,spot.pin)
        if trip and trip.blocked then return nil,"No route to this pickup" end
        local q={id=v.id,offer=true,title=v.title,level=v.level,pins={spot.pin},
            hard=(s.quests[v.id] and s.quests[v.id].hard) or L.groupRisk(L.atlas(s).db,v.id,v.info)}
        return {key=spot.key,kind="accept",id=v.id,title=v.title,level=v.level,dist=spot.dist,
            pin=spot.pin,quest=q,risk=L.questRisk(q,s.level,L.db),
            detail="Talk to "..spot.pickup,label="Accept",why="Quest chain"}
    end
    if v.active and not v.logged.failed then
        local unplaced
        for _,step in ipairs(steps or {}) do
            if step.id==v.id and not step.forecast then
                if step.pin and not step.unreachable then return step end
                unplaced=step
            end
        end
        -- A direct Finder selection can still navigate to a held step.
        for _,step in ipairs(steps and steps.held or {}) do
            if step.id==v.id then
                if step.pin then return step end
                unplaced=unplaced or step
            end
        end
        -- A chain pickup can temporarily occupy the entire itinerary.
        -- Browsing another accepted quest must still offer its own destination.
        if not unplaced and L.db.chainGoal and steps and (steps.chainHint or steps[1] and steps[1].kind=="accept") then
            local q=v.logged
            local best
            for _,p in ipairs(q.pins or {}) do
                local i=q.ready and 0 or p.index or 1
                local o=q.objectives and q.objectives[i]
                local key=v.id.."/"..p.kind.."/"..i
                local valid=q.ready and p.kind=="turn" or not q.ready and p.kind=="do" and o and
                    not o.finished and ((o.numRequired or 0)<=0 or (o.numFulfilled or 0)<o.numRequired)
                if valid and not L.db.later[key] then
                    local d=L.yards(s,s,p)
                    if not best or (d or math.huge)<(best.dist or math.huge) then
                        best={id=v.id,title=v.title,key=key,kind=p.kind,pin=p,index=i,objective=o,dist=d,quest=q}
                    end
                end
            end
            if best then return best end
        end
        return unplaced,"Check your log or restore deferred steps"
    end
end
function L.finderReward(v)
    if v.active then return v.logged end
    local xp=L.questModule("QuestXP")
    local amount=read(xp and xp.GetQuestLogRewardXP,xp,v.id,false)
    if type(amount)=="number" and amount>0 then return {xp=amount,estimated=true} end
end

-- A followed goal is separate from the mode, step lock and manual waypoint.
-- Recompute its next prerequisite from the live log after each change.
function L.chainRoute(s,db,current,now,previous)
    local chain=L.finderChain(s,db.chainGoal)
    if chain and chain.root.status=="Done" then db.chainGoal=nil return end
    local action=chain and chain.action
    if action and action.active then
        local steps=L.plan(s,db,current,now,previous,action.id)
        if steps[1] and steps[1].id==action.id and not steps[1].forecast then return steps end
        for _,v in ipairs(steps.held or {}) do
            if v.id==action.id then return {chainHint="Chain paused · "..v.risk,held=steps.held} end
        end
        return {chainHint="Restore deferred steps"}
    end
    L.prepareTravel(s)
    local step,why=L.finderStep(s,action)
    if step and step.risk then return {chainHint="Chain paused · "..step.risk} end
    if step and s.travel then L.requestTrip(s,s,step.pin,1) L.flushTravel(s) end
    if step and (db.later[step.key] or 0)<=now then return {step} end
    return {chainHint=why or (chain and chain.reason) or (step and "Pickup deferred") or "Waiting for quest data"}
end
