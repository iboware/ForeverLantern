-- Live, read-only adapters. Journey already indexes quests by character and
-- parent area. Never rebuild its index or change the player's watched quests.
local _,L=...
local function read(f,...)
    if type(f)~="function" then return end
    local ok,a,b,c,d,e,g,h=pcall(f,...)
    if not ok then return end
    if issecretvalue or canaccessvalue then
        for _,v in pairs({a,b,c,d,e,g,h}) do
            if (issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v)) then return end
        end
    end
    return a,b,c,d,e,g,h
end
L.guideRead=read
local function atlas(s)
    if s.atlas then return s.atlas end
    local journey=L.questModule("QuestieJourney")
    local a={s=s,db=L.questModule("QuestieDB"),z=L.questModule("ZoneDB"),player=L.questModule("QuestiePlayer"),
        h=s.hbd or L.questModule("HBD"),zones=journey and journey.zoneMap,side=read(UnitFactionGroup,"player"),
        quests={},maps={}}
    s.atlas=a
    return a
end
L.atlas=atlas
local function mapOf(a,area)
    if not a.z or not area then return end
    if a.maps[area]==nil then a.maps[area]=read(a.z.GetUiMapIdByAreaId,a.z,area) or false end
    return a.maps[area] or nil
end
L.guideMap=mapOf
local function location(a,area,x,y,name)
    local map=mapOf(a,area)
    if not map or type(x)~="number" or type(y)~="number" or x<=0 or y<=0 or x>100 or y>100 then return end
    x,y=x/100,y/100
    local s=a.s
    local info=read(C_Map and C_Map.GetMapInfo,map)
    local p={map=map,x=x,y=y,name=name,zone=info and info.name or read(a.z.GetZoneName,area) or ""}
    local dist=L.yards(s,s,p)
    if not dist and a.h and s.map and s.x and s.y then
        dist=read(a.h.GetZoneDistance,a.h,s.map,s.x,s.y,map,x,y)
    end
    return {pin=p,dist=dist}
end
local function nearer(best,v)
    if v and (not best or (v.dist or math.huge)<(best.dist or math.huge)) then return v end
    return best
end
function L.guideNPC(a,ids,objects)
    if not a.db then return end
    local best
    local getter=a.db.GetNPC
    if objects then getter=a.db.GetObject end
    for _,id in ipairs(ids or {}) do
        local npc=read(getter,a.db,id)
        local f=npc and npc.friendlyToFaction
        if npc and npc.name and (not f or f=="AH" or (a.side and f==a.side:sub(1,1))) then
            for area,points in pairs(npc.spawns or {}) do
                for _,p in ipairs(points) do best=nearer(best,location(a,area,p[1],p[2],npc.name)) end
            end
        end
    end
    return best
end
function L.guideStop(key,title,spot,caption)
    if not spot then return end
    return {key=key,kind="guide",title=title,dist=spot.dist,pin=spot.pin,caption=caption}
end
local function done(id)
    return read(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted,id)
        or (Questie and Questie.db and Questie.db.char and Questie.db.char.complete and Questie.db.char.complete[id])
end
L.guideDone=done
local function compatible(a,q)
    if not q or q.isHidden then return false end
    local player=a.player
    if player then
        if read(player.HasRequiredRace,q.requiredRaces)==false or read(player.HasRequiredClass,q.requiredClasses)==false then return false end
    end
    return true
end
local function quest(a,id,available)
    if a.quests[id]~=nil then return a.quests[id] or nil end
    local db=a.db
    local logged=a.s.quests[id]
    local active=logged and not logged.offer
    local q=db and read(db.GetQuest,id)
    if not active and not compatible(a,q) then a.quests[id]=false return end
    q=q or logged
    local status
    if active then status=logged.failed and "Failed" or logged.ready and "Deliver" or "In log"
    elseif done(id) then status="Done"
    elseif (q.requiredLevel or 0)>a.s.level then status="Lv "..q.requiredLevel
    elseif (q.requiredMaxLevel or 0)>0 and q.requiredMaxLevel<a.s.level then status="Too high"
    elseif available or read(db.IsDoable,id) or (logged and logged.offer and not db.IsDoable) then status="Pick up"
    else status="Locked" end
    local v={id=id,info=q,title=q.name or q.title or ("Quest "..id),level=q.level or q.questLevel,
        status=status,active=active,logged=logged}
    a.quests[id]=v
    return v
end
L.guideQuest=quest
local function starter(a,v)
    if v.start~=nil then return v.start or nil end
    local starts=v.info.startedBy or {}
    local best
    for _,p in ipairs(v.logged and v.logged.pins or {}) do
        if p.kind=="accept" then best=nearer(best,{pin=p,dist=L.yards(a.s,a.s,p)}) end
    end
    best=best or nearer(L.guideNPC(a,starts[1]),L.guideNPC(a,starts[2],true))
    if best then
        best.title,best.id,best.key,best.kind=v.title,v.id,v.id.."/accept/0","accept"
        best.pickup=best.pin.name or "quest giver"
    elseif starts[3] and starts[3][1] then
        local item=starts[3][1]
        v.note="Starts from "..(read(C_Item and C_Item.GetItemNameByID or GetItemInfo,item) or ("item #"..item))
    end
    v.start=best or false
    return best
end
L.guideStarter=starter

-- Recommended starting levels, not instance access restrictions. Area IDs
-- address the live Questie index (including its alternate instance zones).
L.dungeons={
    {2437,13,"Ragefire Chasm","Horde"},{16919,13,"Hall of Thanes","Alliance"},
    {16611,15,"Ruins of Lordaeron","Horde"},{1581,16,"The Deadmines"},
    {718,17,"Wailing Caverns"},{209,18,"Shadowfang Keep"},{719,22,"Blackfathom Deeps"},
    {717,23,"The Stockade","Alliance"},{491,24,"Razorfen Kraul"},{16732,24,"Excavation Site"},
    {721,25,"Gnomeregan"},{16544,28,"City of Dalaran"},{796,30,"Scarlet Monastery"},
    {722,34,"Razorfen Downs"},{1337,35,"Uldaman"},{16550,35,"The Drowned City"},
    {16842,40,"Krol'dok Stronghold"},{1176,42,"Zul'Farrak"},{2100,42,"Maraudon"},
    {1477,45,"Sunken Temple"},{1584,48,"Blackrock Depths"},{16620,48,"Alcaz Prison"},
    {1583,53,"Blackrock Spire"},{2557,54,"Dire Maul"},{2017,55,"Stratholme"},
    {16554,55,"Blackmaw Hold"},{2057,57,"Scholomance"},{16667,58,"Shaper's Terrace"},
}
local function priority(v)
    return ({["Pick up"]=1,["In log"]=2,Deliver=3,Failed=4,Locked=5,Done=7})[v.status] or 6
end
-- Walk back through AND/OR prerequisites. Show one actionable branch at
-- a time, then recompute after each hand-in. Never infer eligibility.
local function prerequisite(a,v,seen,depth)
    if depth>10 or seen[v.id] then return end
    seen[v.id]=true
    local best
    for k,ids in ipairs({v.info.preQuestGroup or {},v.info.preQuestSingle or {}}) do
        local satisfied=false
        if k==2 then for _,id in ipairs(ids) do if done(id) then satisfied=true break end end end
        if not satisfied then
            for _,id in ipairs(ids) do
                if id>0 and not done(id) then
                    local parent=quest(a,id)
                    if parent and parent.status=="Locked" then parent=prerequisite(a,parent,seen,depth+1) end
                    if parent and (parent.active or parent.status=="Pick up") and
                        (not best or (parent.active and not best.active)) then best=parent end
                end
            end
        end
    end
    return best
end
local function dungeonIDs(a,area)
    local ids={}
    local function add(zone)
        for id in pairs(a.zones and a.zones[zone] or {}) do ids[id]=true end
    end
    add(area)
    local data=a.z and read(a.z.GetDungeons,a.z)
    for _,alt in ipairs(data and data[area] and data[area][2] or {}) do add(alt) end
    if not a.logged then
        a.logged={}
        for id,q in pairs(a.s.quests) do
            if not q.offer then
                local v=quest(a,id)
                local zone=v and v.info.zoneOrSort
                if zone then
                    local parent=(a.z and read(a.z.GetParentZoneId,a.z,zone)) or zone
                    a.logged[parent]=a.logged[parent] or {}
                    a.logged[parent][id]=true
                end
            end
        end
    end
    for id in pairs(a.logged[area] or {}) do ids[id]=true end
    return ids
end
function L.dungeonGuide(s,d)
    local a=atlas(s)
    local area,level,title=unpack(d)
    local plan={quests={},name=title,level=level,done=0,held=0,pickups=0,blocked=0,loaded=a.zones~=nil}
    local best
    for _,p in ipairs(a.z and read(a.z.GetDungeonLocation,a.z,area) or {}) do
        best=nearer(best,location(a,p[1],p[2],p[3],title))
    end
    plan.entrance=L.guideStop("instance/"..area,title,best,"Travel to the entrance")
    for id in pairs(dungeonIDs(a,area)) do
        local v=quest(a,id)
        if v and not (a.db and read(a.db.IsRaidQuest,id)) then
            local row={quest=v}
            if v.status=="Done" then plan.done=plan.done+1
            elseif v.status=="Pick up" then
                plan.pickups=plan.pickups+1
                row.spot=starter(a,v)
            elseif v.active and v.status~="Failed" then plan.held=plan.held+1
            else
                plan.blocked=plan.blocked+1
                if v.status=="Locked" then
                    row.parent=prerequisite(a,v,{},0)
                    if row.parent and row.parent.status=="Pick up" then row.spot=starter(a,row.parent) end
                    if not row.parent then row.reason=read(a.db.IsDoableVerbose,id,true,true) end
                end
            end
            plan.quests[#plan.quests+1]=row
        end
    end
    table.sort(plan.quests,function(x,y)
        local a,b=priority(x.quest),priority(y.quest)
        if a~=b then return a<b end
        local dx,dy=x.spot and x.spot.dist or math.huge,y.spot and y.spot.dist or math.huge
        if dx~=dy then return dx<dy end
        return x.quest.id<y.quest.id
    end)
    plan.ready=plan.loaded and s.level>=level and plan.held>0 and plan.pickups==0 and plan.blocked==0
    return plan
end
L.dungeonIDs=dungeonIDs
