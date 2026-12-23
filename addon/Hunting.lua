-- Recent sightings are local to this session. A return is an observation of
-- activity near a kill, not proof that the very same creature respawned.
local _,L=...
local sites,hbd={}
local function near(a,b,r)
    return a.inst and a.inst==b.inst and a.wx and b.wx and a.wy and b.wy
        and (a.wx-b.wx)^2+(a.wy-b.wy)^2<=r*r
end
local function read(fn,...)
    if not fn then return end
    local ok,x,y,z=pcall(fn,...)
    if not ok then return end
    for _,v in pairs({x,y,z}) do
        if (issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v)) then return end
    end
    return x,y,z
end
local function position(unit)
    if not hbd then return end
    local x,y,i=read(hbd.GetUnitWorldPosition,hbd,unit)
    if type(x)=="number" and type(y)=="number" and i then return {wx=x,wy=y,inst=i} end
end
function L.clearHunt()
    sites,hbd={},nil
end
local function cleared(db,npc,at,approx)
    if not at then return end
    for i=#sites,1,-1 do
        if sites[i].npc==npc and near(sites[i],at,20) then table.remove(sites,i) end
    end
    local stats=db.samples and db.samples.returns and db.samples.returns[npc]
    local delay=stats and stats.n>=2 and stats.sum/stats.n or 30
    at.npc,at.at,at.delay,at.approx=npc,GetTime(),delay,approx
    sites[#sites+1]=at
    if #sites>32 then table.remove(sites,1) end
end
function L.huntDeath(db,npc)
    cleared(db,npc,position("target"))
end
function L.huntLoot(db,npc)
    -- Some clients expose only the player's position. Looting is then a
    -- coarse signal of a recently visited patch, never a precise death.
    if not hbd then return end
    local x,y,i=read(hbd.GetPlayerWorldPosition,hbd)
    if type(x)~="number" or type(y)~="number" or not i then return end
    local at={wx=x,wy=y,inst=i}
    for _,site in ipairs(sites) do
        if site.npc==npc and near(site,at,40) and GetTime()-site.at<15 then return end
    end
    cleared(db,npc,at,true)
end
function L.scanHunt(s,db,wanted)
    if db.hidden or db.learning==false or (IsInGroup and IsInGroup()) then L.clearHunt() return end
    hbd=s.hbd
    if #sites==0 then return end
    local now=GetTime()
    local plates=read(C_NamePlate and C_NamePlate.GetNamePlates)
    local live={}
    local visible=type(plates)=="table" and read((C_CVar and C_CVar.GetCVarBool) or GetCVarBool,"nameplateShowEnemies")==true
    if type(plates)=="table" then
        for _,frame in ipairs(plates) do
            local unit=read(function() return frame.namePlateUnitToken end)
            if type(unit)=="string" then
                local id=L.creature(read(UnitGUID,unit))
                if id and wanted[id] and read(UnitIsDead,unit)==false then
                    live[id]=live[id] or {}
                    table.insert(live[id],position(unit) or {})
                end
            end
        end
    end
    for i=#sites,1,-1 do
        local site=sites[i]
        local age=now-site.at
        local watching=visible and near(site,s,site.approx and 12 or 35)
        if not wanted[site.npc] or age>300 then
            table.remove(sites,i)
        else
            local found,precise=false,false
            for _,p in ipairs(live[site.npc] or {}) do
                if near(site,p,22) then found,precise=true,true break end
                if not p.wx and near(site,s,20) then found=true end
            end
            -- Only learn while the patch remained in view. Walking away
            -- and coming back minutes later would bias the sample upward.
            if not watching or now-(site.last or site.at)>8 then site.interrupted=true end
            site.last=now
            if found then
                if not site.interrupted and site.empty and age>=12 and
                    (precise or near(site,s,12)) then
                    L.observeReturn(db,site.npc,age)
                end
                table.remove(sites,i)
            elseif watching then site.empty=true end
        end
    end
end
function L.huntWait(db,p,travel)
    if not p.npc or db.learning==false or #sites==0 then return 0 end
    local now,wait=GetTime(),0
    for _,site in ipairs(sites) do
        if site.npc==p.npc and near(p,site,site.approx and 30 or 22) then
            local left=site.delay-(now-site.at)-travel
            wait=math.max(wait,site.approx and math.min(20,left) or left)
        end
    end
    return wait
end
