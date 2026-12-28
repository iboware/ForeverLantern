-- Pure planner. Coordinates are normalized. Rank in yards, keep one target
-- per objective and never change a player's quest watch list.
local _, L = ...
local abs, sqrt = math.abs, math.sqrt
local function distance(a,b,w,h)
    local dx, dy = (b.x-a.x)*w, (b.y-a.y)*h
    return sqrt(dx*dx+dy*dy)
end
local function angle(a,b,w,h)
    local x,y=(b.x-a.x)*w,(b.y-a.y)*h
    local octant = math.floor(math.atan2(x, -y)*4/math.pi+.5)%8
    return ({"N","NE","E","SE","S","SW","W","NW"})[octant+1]
end
-- Apply the solo limit before any optimizer, timer or chain preference.
function L.levelGap(db)
    local gap=db and db.levelGap
    return (gap==0 or gap==2) and gap or 1
end
function L.questRisk(q,level,db)
    if q.hard then return type(q.hard)=="string" and q.hard or "Group" end
    if q.level and level>0 and q.level>level+L.levelGap(db) then return "High level" end
end
function L.plan(s, db, current, now, previousPin, priorityId)
    local steps, known, held = {}, {}, {}
    local function finish(out)
        if #held>0 then
            table.sort(held,function(a,b) return a.key<b.key end)
            out.held=held
        end
        return out
    end
    -- Suggest a starter only for a genuinely empty log. A nonempty log may
    -- have no visible steps while loading, or after the player chose Later.
    local mode=db.mode
    local pickups=L.routeModes[mode] and mode~="Log only" and s.total==0
    if pickups then
        for _,q in pairs(s.quests) do
            if not q.offer then pickups=false break end
        end
    end
    if pickups then mode="Solo" end
    local routing=L.routeModes[mode]
    local function stage(q,kind,i,obj)
        local k = q.id.."/"..kind.."/"..i
        known[k] = true
        if db.later[k] and db.later[k]>now then return end
        local gap = (q.level or 0) - s.level
        local risk=kind~="turn" and L.questRisk(q,s.level,db) or nil
        if kind=="accept" and (q.blocked or s.full or routing or (risk and db.focus~=k)) then return end
        local best, range, bestCost
        for _,p in ipairs(not q.failed and q.pins or {}) do
            local eligible=not pickups or (s.x and s.y and p.map==s.map and (not p.starter or p.starter=="NPC"))
            if eligible and p.kind==kind and (kind~="do" or p.index==i or (p.index==nil and i==1)) then
                local d = p.map==s.map and s.x and distance(s,p,s.w,s.h) or 90000
                local cost=d
                if not routing and kind=="do" then cost=cost+7*L.huntWait(db,p,d/7) end
                if not routing and db.steady~=false and current==k and previousPin and previousPin.map==p.map
                    and distance(previousPin,p,s.w,s.h)<3 then cost=d-42 end
                -- Prefer a normal source even when an elite has a better drop rate.
                if not best or (best.elite and not p.elite) or
                    ((not best.elite)==(not p.elite) and cost<bestCost) then
                    best,range,bestCost=p,d,cost
                end
            end
        end
        if kind=="accept" and (not best or best.map~=s.map) then return end
        if pickups and range>350 then return end
        local here = best and best.map==s.map
        local d = here and s.x and range or nil
        local score = d or (here and 500 or best and 5400 or 3600)
        local wait=best and d and kind=="do" and L.huntWait(db,best,d/7) or 0
        score=score+7*wait
        if kind=="turn" then score=score-160
        else
            if kind=="accept" then score=score+(mode=="Explore" and -60 or 140) end
            if obj and (obj.numFulfilled or 0)>0 then score=score-100 end
            if gap>1 then score=score+(gap-1)*300 end
            if kind=="accept" and q.level and q.level>0 and gap < -5 then score=score+800 end
        end
        if current==k and db.steady~=false then score=score-84 end
        local label = kind=="accept" and "Accept" or kind=="turn" and "Turn in" or "Objective"
        local detail = obj and obj.text or nil
        if not detail or detail=="" then
            detail = best and best.name and ("Talk to "..best.name) or
                (kind=="turn" and "Return to the quest giver" or "Read the quest in your log")
        elseif best and best.name and best.name~="" and not detail:find(best.name,1,true) then
            detail=detail.."  ·  "..best.name
        end
        local reason = kind=="turn" and "Ready to hand in" or kind=="accept" and "Available in this area" or
            obj and (obj.numFulfilled or 0)>0 and "Already underway" or "In your quest log"
        if kind=="do" and best and best.elite then risk="Elite" end
        local step={key=k,id=q.id,quest=q,index=i,objective=obj,title=q.title,kind=kind,label=label,detail=detail,
            pin=best, wait=wait, score=score, dist=d, why=risk or reason, risk=risk, level=q.level}
        if risk and db.focus~=k then
            held[#held+1]=step
            return
        end
        if not routing and kind=="do" and best and best.item then
            local _,chance,_,drops=L.personal(db,best,14)
            if chance and chance>0 then
                local left=math.max(1,(obj.numRequired or 1)-(obj.numFulfilled or 0))
                step.chance,step.kills,step.drops=chance,left*100/chance,drops
            end
        end
        if d then step.heading=d<12 and "Here" or angle(s,best,s.w,s.h) end
        steps[#steps+1]=step
    end
    for _,q in pairs(s.quests) do
        if q.ready then stage(q,"turn",0)
        elseif q.offer then stage(q,"accept",0)
        else
            local any=false
            q.remaining=0
            for i,obj in ipairs(q.objectives or {}) do
                if not obj.finished and not ((obj.numRequired or 0)>0 and (obj.numFulfilled or 0)>=obj.numRequired) then
                    q.remaining=q.remaining+1
                    stage(q,"do",i,obj)
                    any=true
                end
            end
            if not any then stage(q,"do",1,{text=q.hint or "Check the quest description"}) end
        end
    end
    for k,t in pairs(db.later) do if t<=now then db.later[k]=nil end end
    if db.focus and not known[db.focus] and (s.linked or not db.focus:find("/accept/")) then db.focus=nil end
    -- Apply a chain preference for this scan only. Use the planner's normal
    -- first-step lock so ETA and future hand-ins account for the detour.
    if priorityId then
        local best
        for _,v in ipairs(steps) do
            if v.id==priorityId and (not best or (v.pin and not best.pin) or
                ((not v.pin)==(not best.pin) and v.score<best.score)) then best=v end
        end
        if best then db=setmetatable({focus=best.key},{__index=db}) end
    end
    if routing then
        table.sort(steps,function(a,b)
            if db.focus==a.key then return db.focus~=b.key end
            if db.focus==b.key then return false end
            if current==a.key then return current~=b.key end
            if current==b.key then return false end
            return a.key<b.key
        end)
        return finish(L.route(s,steps,db,now,current,previousPin))
    end
    if pickups then
        -- Show one nearby NPC, without ranking unaccepted quests as XP payouts.
        local best
        for _,v in ipairs(steps) do
            if v.key==db.focus then best=v break end
            if not best or v.score<best.score or (v.score==best.score and v.id<best.id) then best=v end
        end
        return finish({best,pickups=true})
    end
    for _,step in ipairs(steps) do
        if step.pin and step.pin.map==s.map then
            local count=0
            for _,other in ipairs(steps) do
                if other~=step and other.pin and other.pin.map==s.map and
                    distance(step.pin,other.pin,s.w,s.h)<130 then count=count+1 end
            end
            if count>0 then
                step.score=step.score-math.min(4,count)*35
                step.why=step.why.."  ·  "..count.." nearby"
            end
        end
    end
    table.sort(steps,function(a,b)
        if a.key==db.focus then return b.key~=db.focus end
        if b.key==db.focus then return false end
        local ta,tb=a.quest.timer or math.huge,b.quest.timer or math.huge
        if ta~=tb then return ta<tb end
        if a.score==b.score then return a.key<b.key end
        return a.score<b.score
    end)
    -- Present a short route, selecting nearby follow-ups before a long detour.
    for i=2,math.min(3,#steps) do
        if steps[i].quest.timer then break end
        local prev=steps[i-1].pin
        if prev and prev.map==s.map then
            local best,cost=i,math.huge
            for j=i,#steps do
                local v=steps[j]
                local c=v.score
                if v.pin and v.pin.map==s.map then c=c-(v.dist or 0)+distance(prev,v.pin,s.w,s.h) end
                if c<cost then best,cost=j,c end
            end
            steps[i],steps[best]=steps[best],steps[i]
        end
    end
    return finish(steps)
end

function L.progress(db, event, id, xp, now)
    if event=="QUEST_TURNED_IN" and type(id)=="number" and not (db.lastID==id and now-(db.lastTime or 0)<3) then
        db.lastID,db.lastTime=id,now
        db.turns=(db.turns or 0)+1
        local gain=math.max(0,tonumber(xp) or 0)
        db.questXP=(db.questXP or 0)+gain
        db.history=db.history or {}
        table.insert(db.history,1,{id=id,at=now,xp=gain})
        if #db.history>10 then table.remove(db.history) end
    end
end
