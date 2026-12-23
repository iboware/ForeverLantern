-- Session only. Wall time includes idle time. Combat takes priority over
-- movement so the three time buckets never overlap.
local _,L=...
local session
local function read(fn,...)
    if not fn then return end
    local ok,v=pcall(fn,...)
    if ok and not (issecretvalue and issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v)) then return v end
end
local function experience(m)
    local level=read(UnitLevel,"player")
    local value=read(UnitXP,"player")
    local cap=read(UnitXPMax,"player")
    if type(level)~="number" or type(value)~="number" or type(cap)~="number"
        or level<1 or value<0 or cap<0 or value>cap then return end
    if m.level and level==m.level then
        -- A rollover can arrive one event before the level update.
        if value<m.value then return end
        m.xp=m.xp+value-m.value
    elseif m.level and level==m.level+1 then
        m.xp=m.xp+math.max(0,m.cap-m.value)+value
    end
    m.level,m.value,m.cap=level,value,cap
end
function L.resetSession()
    local now=GetTime()
    session={start=now,last=now,xp=0,turns=0,combat=0,travel=0,elapsed=0,
        errors=0,actual=0,estimated=0,n=0,activity="idle",idle=0}
    experience(session)
    return session
end
function L.sessionTick(combat)
    local m=session or L.resetSession()
    local now=GetTime()
    local dt=math.max(0,now-m.last)
    m[m.activity]=m[m.activity]+dt
    m.taxi=read(UnitOnTaxi,"player")
    local speed=read(GetUnitSpeed,"player")
    local moving=m.taxi or (type(speed)=="number" and speed>0)
    m.activity=combat and "combat" or moving and "travel" or "idle"
    m.last,m.elapsed=now,now-m.start
    experience(m)
    return m
end
local function finish(m)
    local elapsed=GetTime()-m.goal.start
    if elapsed>=1 then
        m.n=m.n+1
        m.errors=m.errors+math.abs(elapsed-m.goal.eta)
        m.actual=m.actual+elapsed
        m.estimated=m.estimated+m.goal.eta
    end
    m.goal=nil
end
function L.sessionTurn(id)
    if not session then return end
    session.turns=session.turns+1
    local goal=session.goal
    if goal and goal.id==id and goal.kind=="turn" then finish(session) end
end
function L.stopClock()
    if session then session.goal=nil end
end
function L.trackETA(s,v)
    local m=session
    if not m then return end
    local last=m.goal
    if last then
        local q=s.quests[last.id]
        local obj=q and q.objectives and q.objectives[last.index]
        if last.kind=="do" and q and not q.failed and (q.ready or (obj and (obj.finished or
            ((obj.numRequired or 0)>0 and (obj.numFulfilled or 0)>=obj.numRequired)))) then
            finish(m)
        elseif v and v.key==last.key and not v.unreachable then
            return
        else
            m.goal=nil
        end
    end
    if v and v.eta and v.eta>0 and not v.forecast and not v.unreachable and (v.kind=="turn" or v.kind=="do") then
        m.goal={key=v.key,id=v.id,index=v.index,kind=v.kind,start=GetTime(),eta=v.eta}
    end
end
function L.sessionStats()
    local m=session or L.resetSession()
    m.rate=m.elapsed>0 and m.xp*3600/m.elapsed or 0
    m.mae=m.n>0 and m.errors/m.n or nil
    m.errorPct=m.actual>0 and 100*m.errors/m.actual or nil
    return m
end
