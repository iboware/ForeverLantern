local _,L=...
-- Only the navigation controls and automatic guidance call NavigateRoute.
-- Travel estimates never change the active journey.
local owner="ForeverLantern"
local cache,queue,pending={}, {}, {}
local active,generation,prune=nil,0,0
local function api()
    local a=ShortestPathForever and ShortestPathForever.API
    if a and a.version==2 and (a.minor or 0)>=15 and a.PlanRoute then return a end
end
L.travelAPI=api
local function place(p)
    return {map=p.map,x=p.x,y=p.y,z=p.z}
end
local function key(s,p)
    if not p or not p.map or not p.x or not p.y then return end
    if p==s then
        return ("p%d:%d:%d:%d"):format(s.map,math.floor(s.x*s.w/40),math.floor(s.y*s.h/40),math.floor((s.z or 0)/10))
    end
    if not p.travelKey then p.travelKey=("%d:%.5f:%.5f"):format(p.map,p.x,p.y) end
    return p.travelKey
end
local function valid(n) return type(n)=="number" and n>=0 and n<1e6 end
local function schedule()
    if C_Timer and C_Timer.After then C_Timer.After(.08,L.pumpTravel) end
end
function L.forgetTravel()
    generation=generation+1
    if active and active.cancel then pcall(active.cancel) end
    active=nil
    cache,queue,pending={},{},{}
end
function L.prepareTravel(s)
    s.travel=nil
    s.learnTravel=not L.db or L.db.learning~=false
    local a=api()
    if not a or not s.x or not s.y or not s.map then return end
    local now=GetTime()
    if now>prune then
        prune=now+20
        for k,r in pairs(cache) do if r.expires<now then cache[k]=nil end end
    end
    local _,speed=0,7
    if GetUnitSpeed then _,speed=GetUnitSpeed("player") end
    s.speed=valid(speed) and speed>0 and speed or 7
    s.travel={now=now,requests={},count=0,start=key(s,s)}
    -- Routes from a previous map or player cell are no longer relevant.
    for i=#queue,1,-1 do
        local r=queue[i]
        if r.player and r.player~=s.travel.start then
            pending[r.key]=nil table.remove(queue,i)
        end
    end
    if active and now-active.started>20 then
        if active.cancel then pcall(active.cancel) end
        pending[active.key]=nil active=nil
    end
end
local function lookup(s,a,b)
    if not s.travel then return end
    local f,t=key(s,a),key(s,b)
    if not f or not t then return end
    local k=f..">"..t
    local v=cache[k]
    if v and s.travel.now<v.expires then return v,k end
    return nil,k
end
-- A directed, session-only patch around the origin of a measured detour.
-- Retain distances, never a breadcrumb trail. A fresh provider answer wins.
local detours,trace={},nil
function L.resetDetours()
    detours,trace={},nil
end
local function cell(map,x,y,z)
    if map and x and y then
        return ("%d/%d/%d/%d"):format(map,math.floor(x*150),math.floor(y*150),math.floor((z or 0)/10))
    end
end
local function detourKey(a,b)
    if a.map~=b.map then return end
    local from,to=cell(a.map,a.x,a.y,a.z),cell(b.map,b.x,b.y,b.z)
    if from and to and from~=to then return from..">"..to end
end
local function remember(k,direct,actual,walked)
    if not k or not direct or direct<35 or not valid(actual) then return end
    if actual<direct*1.25 or actual-direct<25 then detours[k]=nil return end
    local count,oldest=0
    for id,r in pairs(detours) do
        count=count+1
        if not oldest or r.at<detours[oldest].at then oldest=id end
    end
    if count>=128 and not detours[k] then detours[oldest]=nil end
    local previous=detours[k]
    if walked and previous then actual=math.min(actual,previous.yards) end
    detours[k]={at=GetTime(),yards=actual}
end
function L.traceTravel(s,v,moving)
    if not moving or not s or not s.hbd or not v or not v.pin or not v.dist or v.pin.map~=s.map
        or (v.trip and v.trip.mode~="Walk") then trace=nil return end
    local ok,x,y,map=pcall(s.hbd.GetPlayerZonePosition,s.hbd)
    if not ok or not x or not y or map~=s.map then trace=nil return end
    local pos={map=map,x=x,y=y,z=s.z}
    local now=GetTime()
    local left=L.yards(s,pos,v.pin)
    if not left then trace=nil return end
    local tag=v.key..("/%.5f/%.5f"):format(v.pin.x,v.pin.y)
    if not trace or tag~=trace.tag or now-trace.at>2.5 then
        trace={tag=tag,key=detourKey(pos,v.pin),pos=pos,start=left,len=0,at=now}
        return
    end
    local d=L.yards(s,pos,trace.pos)
    if not d or d>math.max(35,25*(now-trace.at)) or left>trace.start*1.6 then trace=nil return end
    trace.len=trace.len+d
    trace.pos,trace.at=pos,now
    if left<=12 then
        if trace.len<4*trace.start then remember(trace.key,trace.start,trace.len+left,true) end
        trace=nil
    end
end
function L.travelCost(s,a,b)
    local r=lookup(s,a,b)
    if r and r.seconds then return r.seconds,r end
    if r and r.blocked then return nil,r end
    if not next(detours) or s.learnTravel==false then return end
    local prev=detours[detourKey(a,b)]
    if prev and GetTime()-prev.at<1800 then
        local seconds=prev.yards/(s.speed or 7)
        return seconds,{mode="Walk",seconds=seconds,learned=true,tip="Recent detour between these map cells"}
    end
end
function L.requestTrip(s,a,b,priority)
    if not s.travel then return end
    local r,k=lookup(s,a,b)
    if r or not k or pending[k] or s.travel.requests[k] or s.travel.count>=120 then return end
    s.travel.count=s.travel.count+1
    s.travel.requests[k]={key=k,from=place(a),to=place(b),priority=priority,
        learn=s.learnTravel,speed=s.speed,player=a==s and s.travel.start or nil,hbd=s.hbd}
end
local function straight(hbd,a,b)
    if not (a and b and hbd and hbd.GetZoneDistance) then return end
    local ok,d=pcall(hbd.GetZoneDistance,hbd,a.map,a.x,a.y,b.map,b.x,b.y)
    if ok and valid(d) then return d end
end
local function inspect(r,route)
    local sec,mode,tip=route.seconds,"Walk",nil
    local terrain=false
    local names={flight="Flight",boat="Boat",zeppelin="Zeppelin",tram="Tram",lift="Lift",
        teleport="Teleport",hearth="Hearthstone",hearthstone="Hearthstone",portal="Portal"}
    local segments,labels={},{}
    local flight,teleport=false,false
    for _,v in ipairs(route.legs or {}) do
        local title=names[v.mode] or v.mode or "Travel"
        if v.mode=="walk" then
            title="Walk"
            local points=v.waypoints
            if points and #points>1 then
                local len,good=0,true
                for j=2,#points do
                    local d=straight(r.hbd,points[j-1],points[j])
                    if d then len=len+d else good=false break end
                end
                if good then
                    terrain=true
                    -- An unrefined walk time may be a straight line. Charge
                    -- only the excess over the provider's existing estimate.
                    sec=sec+math.max(0,len/r.speed-(v.seconds or sec))
                end
            end
        elseif v.mode then
            if v.mode=="teleport" and v.text then
                local item=C_Item and C_Item.GetItemNameByID
                local ok,name=pcall(item or GetItemInfo,6948)
                if v.text:find("Hearthstone",1,true) or (ok and name and name~="" and v.text:find(name,1,true)) then
                    title="Hearthstone"
                end
            end
            flight=flight or v.mode=="flight"
            teleport=teleport or v.mode=="teleport" or title=="Hearthstone"
            if mode=="Walk" then mode=title end
            labels[#labels+1]=title
        end
        segments[#segments+1]={title=title,text=v.text,seconds=valid(v.seconds) and v.seconds or nil}
    end
    if #labels>0 then
        local lines={}
        for _,v in ipairs(segments) do lines[#lines+1]=v.text or v.title end
        tip=table.concat(lines,"\n")
    end
    return {seconds=sec,mode=mode,tip=tip,terrain=terrain,flight=flight,teleport=teleport,
        segments=segments,via=table.concat(labels," > ")}
end
function L.pumpTravel()
    local a=api()
    if not a or active or #queue==0 or (InCombatLockdown and InCombatLockdown()) then return end
    local r=table.remove(queue,1)
    local id=generation
    active=r r.started=GetTime()
    local function finish(result,ttl)
        if generation~=id or active~=r then return end
        active=nil pending[r.key]=nil
        -- Never spend a player cooldown on a speculative later leg.
        if result.teleport and not r.player then result,ttl={},10 end
        if result.terrain and result.mode=="Walk" and r.learn and (not L.db or L.db.learning~=false) then
            remember(detourKey(r.from,r.to),straight(r.hbd,r.from,r.to),result.seconds*r.speed)
        end
        result.expires=GetTime()+(ttl or (result.mode~="Walk" and 12 or r.player and 25 or 180))
        cache[r.key]=result
        schedule()
    end
    local origin=r.from
    if r.player and (not origin.z or (a.minor or 0)<17) then origin="player" end
    local function planned(route,reason)
        if active~=r or id~=generation then return end
        if not route or not valid(route.seconds) then
            finish({blocked=reason=="unreachable"},reason=="unreachable" and 30 or 8)
            return
        end
        local fit=inspect(r,route)
        -- WalkPath measures running cost over ramps, walls and passes, including
        -- paths whose endpoints are close but far apart on the walking mesh.
        if fit.mode=="Walk" and a.WalkPath then
            local function measured(path,why)
                if path and valid(path.yards) then
                    fit.seconds=path.yards/r.speed fit.terrain=true
                elseif why=="unreachable" then
                    finish({blocked=true},30) return
                end
                finish(fit)
            end
            local ok,cancel=pcall(a.WalkPath,owner,origin,r.to,measured)
            if ok and type(cancel)=="function" then r.cancel=cancel return end
        end
        finish(fit)
    end
    local ok,cancel=pcall(a.PlanRoute,owner,origin,r.to,planned)
    if ok and type(cancel)=="function" then r.cancel=cancel else finish({},6) end
end
function L.queueTravel(s,jobs,order)
    if not s.travel then return end
    local prev=s
    for i,idx in ipairs(order) do
        local p=jobs[idx].point.pin
        L.requestTrip(s,prev,p,i<=5 and i or 30+i)
        if i<=12 then L.requestTrip(s,s,p,5+i) end
        prev=p
    end
    -- Refine nearby alternatives before exploring the rest of the matrix.
    for i=1,math.min(8,#order) do
        local v=jobs[order[i]]
        for j=1,math.min(3,#v.points) do
            L.requestTrip(s,s,v.points[j].pin,18+i+j)
        end
        for j=1,math.min(8,#order) do
            if i~=j then L.requestTrip(s,v.point.pin,jobs[order[j]].point.pin,40+i+j) end
        end
    end
    L.flushTravel(s)
end
function L.flushTravel(s)
    if not s.travel then return end
    for k,r in pairs(s.travel.requests) do
        pending[k]=true queue[#queue+1]=r
    end
    s.travel.requests,s.travel.count={},0
    table.sort(queue,function(a,b)
        if a.priority==b.priority then return a.key<b.key end
        return a.priority<b.priority
    end)
    while #queue>64 do pending[table.remove(queue).key]=nil end
    L.pumpTravel()
end
local navigating=false
-- Called only before starting automatic guidance, after releasing our old
-- marker. A paused or still planning journey may also belong to the player.
function L.providerBusy()
    local a=api()
    if not a then return false end
    if a.JourneyState then
        local ok,state=pcall(a.JourneyState)
        return not ok or not state or state.busy or state.blocked
    end
    if a.Active then
        local ok,active=pcall(a.Active)
        return not ok or active
    end
    return false
end
function L.providerLost()
    local a=api()
    if navigating and a and a.CurrentStop then
        local ok,index,reason=pcall(a.CurrentStop,owner)
        return ok and not index and reason~="loading"
    end
end
function L.providerWaypoint(v)
    local a=api()
    if navigating and a and a.Cancel then pcall(a.Cancel,owner) end
    navigating=false
    if not (a and v and v.pin) then return false end
    local p=v.pin
    -- Reaching a spawn is not the same as finishing its objective. Let the
    -- quest log release this stop instead of the provider's arrival radius.
    if a.NavigateRoute then
        local stop={map=p.map,x=p.x,y=p.y,title=v.title,hold=true}
        local ok,accepted=pcall(a.NavigateRoute,owner,{stop})
        navigating=ok and accepted==true
    end
    if not navigating and a.Navigate then
        local ok,accepted=pcall(a.Navigate,owner,p.map,p.x,p.y,v.title)
        navigating=ok and accepted==true
    end
    return navigating
end
function L.tripText(v)
    if not v then return "" end
    if v.unreachable then return "No path · check the map" end
    local bits={}
    if v.trip then
        bits[1]=v.trip.mode=="Walk" and (v.trip.learned and "Learned detour" or v.trip.terrain and "Terrain" or "Walk estimate") or v.trip.via or v.trip.mode
    end
    if v.wait and v.wait>0 then bits[#bits+1]=("Recently cleared · ~%ds wait"):format(math.ceil(v.wait)) end
    local chance=v.chance or (v.pin and v.pin.chance)
    if v.kills and chance then
        bits[#bits+1]=("%.1f%% drop · ~%.1f kills"):format(chance,v.kills)
    end
    if v.times then bits[#bits+1]=("Your pace · %d kills"):format(v.times) end
    if v.drops then bits[#bits+1]=("Blended · %d loot checks"):format(v.drops) end
    return table.concat(bits," · ")
end
