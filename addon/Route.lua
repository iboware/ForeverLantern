local _,L=...
L.routeModes={Fastest=true,XP=true,Items=true,Balanced=true,["Log only"]=true}
local sqrt,floor,min,max=math.sqrt,math.floor,math.min,math.max
local function yards(s,a,b)
    if a.inst and a.inst==b.inst and a.wx and a.wy and b.wx and b.wy then
        local dx,dy=a.wx-b.wx,a.wy-b.wy
        return sqrt(dx*dx+dy*dy)
    end
    if a.map==s.map and a.map==b.map and a.x and b.x and a.y and b.y then
        local dx,dy=(a.x-b.x)*s.w,(a.y-b.y)*s.h
        return sqrt(dx*dx+dy*dy)
    end
end
L.yards=yards
local function direction(s,p,d)
    if not d then return end
    if d<12 then return "Here" end
    if p.map~=s.map or not s.x or not s.y then return end
    local octant=floor(math.atan2((p.x-s.x)*s.w,(s.y-p.y)*s.h)*4/math.pi+.5)%8
    return ({"N","NE","E","SE","S","SW","W","NW"})[octant+1]
end
-- Portable baseline in seconds. No hidden map distances or guessed transports.
local function work(v,p,db)
    if v.kind=="turn" then return 6 end
    local o=v.objective or {}
    local left=max(1,(o.numRequired or 1)-(o.numFulfilled or 0))
    local pace,chance,times,drops=L.personal(db,p,14*(v.quest.hard and 1.8 or 1))
    if chance and chance>0 then
        local kills=left*100/chance
        return kills*pace,kills,chance,times,drops
    end
    if o.type=="monster" then return min(100,left)*pace,nil,nil,times end
    local seconds=({item=19,object=9,event=30})[o.type] or 15
    return min(100,left)*seconds*(v.quest.hard and 1.8 or 1)
end
local function choices(s,v,db)
    local out={}
    for _,p in ipairs(v.quest.pins or {}) do
        if p.kind==v.kind and (not p.elite or (v.pin and v.pin.elite))
            and (v.kind=="turn" or p.index==v.index or (not p.index and v.index==1)) then
            local d=yards(s,s,p)
            local sec,route=L.travelCost(s,s,p)
            if route and route.blocked then
                if p==v.pin then v.unreachable=true end
            elseif not d and not sec then
                L.requestTrip(s,s,p,12)
            else
                local effort,kills,chance,times,drops=work(v,p,db)
                local walk=sec or d/(s.speed or 7)
                local wait=L.huntWait(db,p,walk)
                out[#out+1]={wait=wait,pin=p,range=d,seconds=walk,work=effort,kills=kills,chance=chance,times=times,drops=drops,priority=walk+effort+wait}
            end
        end
    end
    table.sort(out,function(a,b)
        if a.priority~=b.priority then return a.priority<b.priority end
        if a.pin.x~=b.pin.x then return a.pin.x<b.pin.x end
        return a.pin.y<b.pin.y
    end)
    -- Avoid spending the search budget on overlapping mob spawns.
    local unique={}
    for _,a in ipairs(out) do
        local keep=true
        for _,b in ipairs(unique) do
            if a.chance==b.chance and (yards(s,a.pin,b.pin) or math.huge)<15 then keep=false break end
        end
        if keep then unique[#unique+1]=a end
        if #unique>=6 then break end
    end
    return unique
end
local function tasks(s,steps,db,now)
    local jobs,other,groups={},{},{}
    local function add(v)
        v.points=v.quest.failed and {} or choices(s,v,db)
        if #v.points==0 then
            if v.unreachable then v.pin,v.heading,v.dist=nil,nil,nil end
            if not v.forecast then other[#other+1]=v end
            return false
        end
        v.unreachable=nil
        v.parents={}
        jobs[#jobs+1]=v
        return true
    end
    for _,v in ipairs(steps) do
        local q=v.quest
        if v.kind=="do" then
            local group=groups[q.id] or {q=q,parents={}}
            groups[q.id]=group
            if add(v) then group.parents[#group.parents+1]=#jobs end
        else add(v) end
    end
    for id,g in pairs(groups) do
        local q=g.q
        local k=id.."/turn/0"
        -- Never model a premature hand-in after a deferred, missing or failed objective.
        if #g.parents>0 and #g.parents==q.remaining and not q.failed and (db.later[k] or 0)<=now then
            local preview={id=id,key=k,kind="turn",title=q.title,quest=q,level=q.level,forecast=true,
                label="Then deliver",why="After all objectives",detail="Future hand-in"}
            if add(preview) then preview.parents=g.parents end
        end
    end
    return jobs,other
end
local function weights(jobs,mode,s)
    local xp,loot=0,0
    for _,v in ipairs(jobs) do
        if v.kind=="turn" then
            xp=xp+(v.quest.xp or 0)
            loot=loot+(v.quest.loot or 0)
        end
    end
    local cx=mode=="XP" and 4 or mode=="Balanced" and 1.2 or 0
    local ci=mode=="Items" and 4 or mode=="Balanced" and 1.2 or 0
    local sum=1
    for _,v in ipairs(jobs) do
        v.weight=0
        if v.kind=="turn" then
            local reward=v.quest.xp or 0
            local later=L.payout(s,v.quest.level,reward,xp-reward)
            v.weight=cx*(reward+math.max(0,reward-later))/max(1,xp)+ci*(v.quest.loot or 0)/max(1,loot)
            sum=sum+v.weight
        end
    end
    return sum
end
local function open(v,done)
    for _,i in ipairs(v.parents) do if not done[i] then return false end end
    return true
end
-- Minimize finish time + reward-weighted hand-in times. Each minute of
-- travel or work delays every reward that has not been collected yet.
local function exact(jobs,source,leg,weight,lock)
    local n=#jobs
    local finish=2^n-1
    local memo,done={},{}
    local function solve(mask,last,remaining)
        if mask==finish then return 0 end
        local key=mask*32+last.serial
        local cached=memo[key]
        if cached then return cached.cost end
        local best={cost=math.huge}
        for i,v in ipairs(jobs) do
            if not done[i] and (mask~=0 or not lock or i==lock) and open(v,done) then
                done[i]=true
                local nextMask=mask+2^(i-1)
                for _,p in ipairs(v.points) do
                    local cost=remaining*(leg(last,p)+p.work)+solve(nextMask,p,remaining-v.weight)
                    if cost<best.cost then best={cost=cost,i=i,p=p} end
                end
                done[i]=nil
            end
        end
        memo[key]=best
        return best.cost
    end
    solve(0,source,weight)
    local order,mask,last={},0,source
    while mask~=finish do
        local b=memo[mask*32+last.serial]
        jobs[b.i].point=b.p
        order[#order+1]=b.i
        mask=mask+2^(b.i-1)
        last=b.p
    end
    return order
end
-- Large logs use a bounded nearest-stop seed followed by order and spawn
-- improvements. Cost evaluation preserves all quest dependencies.
local function improve(jobs,source,leg,weight,lock)
    local order,done,last={},{},source
    local reward={}
    for _,v in ipairs(jobs) do reward[v.id]=max(reward[v.id] or 0,v.weight) end
    for pos=1,#jobs do
        local best,chosen,point=math.huge
        for i,v in ipairs(jobs) do
            if not done[i] and (pos~=1 or not lock or i==lock) and open(v,done) then
                for _,p in ipairs(v.points) do
                    local cost=(leg(last,p)+p.work*.2)/(1+(reward[v.id] or 0)*3)
                    if cost<best then best,chosen,point=cost,i,p end
                end
            end
        end
        done[chosen]=true
        order[pos]=chosen
        jobs[chosen].point=point
        last=point
    end
    local function score()
        local value,ratio,prev=0,weight,source
        for _,idx in ipairs(order) do
            local v=jobs[idx]
            value=value+ratio*(leg(prev,v.point)+v.point.work)
            ratio=ratio-v.weight
            prev=v.point
        end
        return value
    end
    local n=#order
    local budget=max(1,floor(12000/n))
    for pass=1,2 do
        local before,ratio=source,weight
        for j,i in ipairs(order) do
            local v=jobs[i]
            local after=j<n and jobs[order[j+1]].point
            local cost=math.huge
            for _,p in ipairs(v.points) do
                local c=ratio*(leg(before,p)+p.work)+(after and (ratio-v.weight)*leg(p,after) or 0)
                if c<cost then v.point=p cost=c end
            end
            before,ratio=v.point,ratio-v.weight
        end
        local best=score()
        local start=lock and 2 or 1
        -- A reversal is valid unless it would put a delivery ahead of
        -- a goal inside that same segment. Try these first to undo crossings.
        local function reverse(a,b)
            while a<b do
                order[a],order[b]=order[b],order[a]
                a=a+1 b=b-1
            end
        end
        local remaining=floor(9000/n)
        for a=start,n-2 do
            if remaining<=0 then break end
            local prior={}
            for b=a,n do
                local v=jobs[order[b]]
                if v.deadline~=jobs[order[a]].deadline or (v.forecast and prior[v.id]) then break end
                prior[v.id]=true
                if b-a>=2 then
                    reverse(a,b)
                    remaining=remaining-1
                    local cost=score()
                    if cost<best-.001 then best=cost break end
                    reverse(a,b)
                    if remaining<=0 then break end
                end
            end
        end
        for i=start+1,n do
            local j=i
            while j>start and budget>0 do
                local a,b=jobs[order[j-1]],jobs[order[j]]
                if a.deadline~=b.deadline or (b.forecast and b.id==a.id) then break end
                order[j],order[j-1]=order[j-1],order[j]
                budget=budget-1
                local value=score()
                if value>=best-.001 then
                    order[j],order[j-1]=order[j-1],order[j]
                    break
                end
                best=value j=j-1
            end
        end
    end
    return order
end
function L.route(s,steps,db,now,current,previousPin)
    L.prepareTravel(s)
    local jobs,other=tasks(s,steps,db,now)
    local weight=weights(jobs,db.mode,s)
    local lock,count=nil,0
    local source={pin=s,serial=0}
    for i,v in ipairs(jobs) do
        if v.key==db.focus and not v.forecast then lock=i end
        for _,p in ipairs(v.points) do count=count+1 p.serial=count end
    end
    -- Earliest deadline first, retaining each quest's own dependencies and
    -- an explicit first-step lock. A deferred or unplaced step stays out.
    local timed={}
    for i,v in ipairs(jobs) do
        v.deadline=v.quest.timer
        if v.deadline then timed[#timed+1]=i end
    end
    for i,v in ipairs(jobs) do
        if i~=lock then
            for _,j in ipairs(timed) do
                if jobs[j].deadline<(v.deadline or math.huge) then v.parents[#v.parents+1]=j end
            end
        end
    end
    -- Only charge the search for changing the first instruction. The reported
    -- travel and ETA below always use the physical leg, never this preference.
    if current and db.steady~=false and not db.focus then
        local keep,spot
        for _,v in ipairs(jobs) do
            if v.key==current and not v.forecast then
                keep=v
                for _,p in ipairs(v.points) do
                    if previousPin and (yards(s,previousPin,p.pin) or math.huge)<3 then spot=p break end
                end
                break
            end
        end
        if keep then
            for _,v in ipairs(jobs) do
                for _,p in ipairs(v.points) do
                    p.switch=v~=keep and 12 or (spot and p~=spot and 6 or 0)
                end
            end
        end
    end
    local cache={}
    local function leg(a,b)
        if a==source then return b.seconds+b.wait+(b.switch or 0) end
        local k=a.serial*(count+1)+b.serial
        if not cache[k] then
            local d=yards(s,a.pin,b.pin)
            local sec,trip=L.travelCost(s,a.pin,b.pin)
            if trip and trip.blocked then
                cache[k]=1e8
            else
                -- Disconnected maps need an actual connection. Prefer a
                -- known leg until the provider returns a plan.
                cache[k]=sec or (d and d/(s.speed or 7)) or 1e6
            end
        end
        return cache[k]
    end
    local small=#jobs<=8 and count<=14
    local order=(small and exact or improve)(jobs,source,leg,weight,lock)
    L.queueTravel(s,jobs,order)
    local out,prev,elapsed,total,paid={},source,0,0,0
    local measured,flights,blocked=0,0,false
    local xp,missing,estimate=0,0,false
    for _,idx in ipairs(order) do
        local v=jobs[idx]
        local p=v.point
        v.pin,v.dist=p.pin,p.range
        v.heading=direction(s,v.pin,v.dist)
        v.work,v.kills=p.work,p.kills
        v.chance,v.times,v.drops=p.chance,p.times,p.drops
        local travel=prev==source and p.seconds or leg(prev,p)
        local _,trip=L.travelCost(s,prev.pin,p.pin)
        if trip and trip.blocked then
            blocked=true
            v.unreachable=true
        elseif trip and trip.seconds then
            v.trip=trip
            if not trip.learned then measured=measured+1 end
            if trip.flight or trip.mode=="Flight" then flights=flights+1 end
        end
        -- Do not publish the search penalty as an ETA, or assume we
        -- can return to the player and use a teleport a second time.
        if travel>=1e6 then blocked=true end
        v.wait=L.huntWait(db,v.pin,elapsed+travel)
        if v.wait>0 then elapsed=elapsed+v.wait end
        v.leg=yards(s,prev.pin,p.pin)
        total=total+(v.leg or 0)
        elapsed=elapsed+travel+v.work
        if not blocked then v.eta=elapsed end
        if v.kind=="turn" then
            paid=paid+1
            v.payout,v.atLevel=L.payout(s,v.quest.level,v.quest.xp,xp)
            if v.payout then
                xp=xp+v.payout
                if v.payout~=v.quest.xp then estimate=true end
            else missing=missing+1 end
            estimate=estimate or v.quest.estimated
            v.detail=v.pin.name and ("Talk to "..v.pin.name) or "Return to the quest giver"
        elseif v.objective and v.objective.text and v.objective.text~="" then
            local t=v.objective.text
            if v.pin.name and not t:find(v.pin.name,1,true) then t=t.."  ·  "..v.pin.name end
            v.detail=t
        end
        out[#out+1]=v
        prev=p
    end
    -- If Questie cannot place a goal, let reward preferences still rank the
    -- unplaced tail. Never infer travel times or forecast a missing destination.
    if #other>1 then
        local maxXP,maxLoot=1,1
        for _,v in ipairs(other) do
            maxXP=max(maxXP,v.quest.xp or 0)
            maxLoot=max(maxLoot,v.quest.loot or 0)
        end
        local function preference(v)
            local xp=(v.quest.xp or 0)/maxXP
            local loot=(v.quest.loot or 0)/maxLoot
            if db.mode=="XP" then return xp end
            if db.mode=="Items" then return loot end
            if db.mode=="Balanced" then return xp+loot end
            return 0
        end
        table.sort(other,function(a,b)
            local x,y=preference(a),preference(b)
            if x~=y then return x>y end
            if a.kind~=b.kind then return a.kind=="turn" end
            return a.key<b.key
        end)
    end
    for _,v in ipairs(other) do
        if v.key==db.focus then table.insert(out,1,v) else out[#out+1]=v end
    end
    local deadlines={}
    for _,v in ipairs(out) do
        if v.quest.timer and v.kind=="turn" and v.eta then deadlines[v.id]=v.eta end
    end
    for _,v in ipairs(out) do
        if deadlines[v.id] then v.slack=v.quest.timer-deadlines[v.id] end
    end
    out.summary={yards=total,seconds=not blocked and elapsed or nil,measured=measured,flights=flights,turns=paid,xp=xp,missing=missing,estimate=estimate,mapped=#jobs,unknown=#other,small=small}
    return out
end
