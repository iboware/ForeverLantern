local _,L=...
local Q=C_QuestLog
local function safe(f,...)
    if not f then return end
    local ok,a,b,c=pcall(f,...)
    if ok and not (issecretvalue and (issecretvalue(a) or issecretvalue(b) or issecretvalue(c))) then return a,b,c end
end
local function module(name)
    if QuestieLoader and Questie and (not Questie.API or Questie.API.isReady) then
        return safe(QuestieLoader.ImportModule,QuestieLoader,name)
    end
end
local function eliteNPC(db,npc)
    local rank=safe(db.QueryNPCSingle,npc,"rank")
    -- Elite, rare elite or boss. Rank 4 is a normal rare.
    return rank==1 or rank==2 or rank==3
end
-- Log tags work even without map pins. Questie also carries tag corrections.
local tags={[1]="Elite",[62]="Raid",[81]="Dungeon",[85]="Heroic",[88]="Raid",[89]="Raid"}
function L.groupRisk(db,id,info)
    local tag=safe(C_QuestLog and C_QuestLog.GetQuestTagInfo,id)
    if type(tag)=="table" then
        if tag.isElite then return "Elite" end
        if tags[tag.tagID] then return tags[tag.tagID] end
    end
    if info and info.isElite then return "Elite" end
    if db then
        local code=safe(db.GetQuestTagInfo,id)
        if tags[code] then return tags[code] end
        -- In Questie these helpers all re-query the same tag.
        if not db.GetQuestTagInfo then
            if safe(db.IsGroupQuest,id) then return "Group" end
            if safe(db.IsDungeonQuest,id) then return "Dungeon" end
            if safe(db.IsRaidQuest,id) then return "Raid" end
            if safe(db.IsHeroicQuest,id) then return "Heroic" end
        end
        -- A required kill can be known before any pins appear. Item drops
        -- and shared kill credit have alternatives, so check those per pin.
        if db.QueryNPCSingle then
            local objectives=safe(db.QueryQuestSingle,id,"objectives")
            local kills=type(objectives)=="table" and objectives[1]
            if type(kills)=="table" then
                for _,kill in ipairs(kills) do
                    local npc=type(kill)=="table" and kill[1]
                    if type(npc)=="number" and npc>0 and eliteNPC(db,npc) then return "Elite" end
                end
            end
        end
    end
    if info and (tonumber(info.suggestedGroup) or 0)>1 then return "Group" end
end
local function questLevel(db,id,info)
    local level=tonumber(info.level or info.questLevel)
    if level and level>0 then return level end
    local fallback=safe(db and db.QueryQuestSingle,id,"questLevel")
    return tonumber(fallback)
end
-- Questie normally publishes the turn-in marker only once all objectives are
-- done. Read the actual finisher separately for route previews. Never assume
-- that the NPC who offered the quest is also the finisher.
local function addDestinations(s,db,h,zoneDB)
    if not (db and h and zoneDB and db.QueryQuestSingle) then return end
    local faction=safe(UnitFactionGroup,"player")
    local hostile=faction=="Horde" and "A" or faction=="Alliance" and "H" or ""
    for id,q in pairs(s.quests) do
        if not q.offer and not q.failed then
            local exists=false
            for _,p in ipairs(q.pins) do if p.kind=="turn" then exists=true break end end
            local enders=not exists and safe(db.QueryQuestSingle,id,"finishedBy")
            if type(enders)=="table" then
                for category=1,2 do
                    local get=({db.GetNPC,db.GetObject})[category]
                    local list=enders[category]
                    for _,target in ipairs(type(list)=="table" and list or {}) do
                        local npc=safe(get,db,target)
                        if npc and npc.friendlyToFaction~=hostile then
                            for area,points in pairs(npc.spawns or {}) do
                                local map=safe(zoneDB.GetUiMapIdByAreaId,zoneDB,area)
                                if map then
                                    local mi=safe(C_Map.GetMapInfo,map)
                                    for _,pt in ipairs(points) do
                                        local x,y=pt[1],pt[2]
                                        if x and y and x>0 and x<=100 and y>0 and y<=100 then
                                            local wx,wy,inst=safe(h.GetWorldCoordinatesFromZone,h,x/100,y/100,map)
                                            q.pins[#q.pins+1]={kind="turn",map=map,x=x/100,y=y/100,
                                                wx=wx,wy=wy,inst=inst,name=npc.name,zone=mi and mi.name or (map==s.map and s.zone or "Other zone")}
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end
L.questModule=module
-- Only pair an objective's required item with the NPC on this pin.
-- Questie rates are percentages, and a missing record is not a zero.
local function sourceIDs(data)
    local objective=data.ObjectiveData
    if not (objective and (objective.Type=="monster" or objective.Type=="killcredit" or (objective.Type=="item" and type(objective.Id)=="number"))
        and type(data.ObjectiveTargetId)=="number" and data.ObjectiveTargetId>0) then return end
    local entry=objective.spawnList and objective.spawnList[data.AlreadySpawnedId or data.ObjectiveTargetId]
    if entry and (entry.Type=="object" or entry.IsObject or
        (entry.TooltipKey and entry.TooltipKey~="m_"..data.ObjectiveTargetId)) then return end
    return data.ObjectiveTargetId,objective.Type=="item" and objective.Id or nil
end
function L.dropChance(db,data)
    local npc,item=sourceIDs(data)
    if not (db and item) then return end
    local result=safe(db.GetItemDroprate,item,npc)
    local pct=type(result)=="table" and result[1] or result
    if type(pct)=="number" and pct>0 and pct<=100 then return pct end
end
local function loadPins(s)
    local h,pins,db=module("HBD"),module("HBDPins"),module("QuestieDB")
    if not (h and pins and pins.EnumerateRegisteredWorldMapIcons) then return end
    s.hbd=h
    local px,py,zone=safe(h.GetPlayerZonePosition,h)
    if px and py and zone then s.x,s.y,s.map=px,py,zone end
    s.wx,s.wy,s.inst=safe(h.GetPlayerWorldPosition,h)
    local w,hgt=safe(h.GetZoneSize,h,s.map)
    if w and hgt and w>0 and hgt>0 then s.w,s.h=w,hgt end
    local elite={}
    for icon,p in pins.EnumerateRegisteredWorldMapIcons() do
        local data=icon.data
        if data and type(data.Id)=="number" and not icon.hidden and p.x and p.y then
            local id=data.Id
            local q=s.quests[id]
            local pickup=data.Type=="available"
            local kind=pickup and "accept" or data.Type=="complete" and "turn" or data.ObjectiveData and "do"
            if kind and (q or pickup and not s.full) then
                local map=s.map
                local x,y=safe(h.GetZoneCoordinatesFromWorldInstance,h,p.x,p.y,p.instanceID,map)
                if (not x or not y) and not pickup and p.uiMapID then
                    map=p.uiMapID
                    x,y=safe(h.GetZoneCoordinatesFromWorldInstance,h,p.x,p.y,p.instanceID,map)
                end
                if x and y and x>=0 and y>=0 and x<=1 and y<=1 then
                    if not q and pickup and not safe(Q.IsOnQuest,id) and not safe(Q.IsQuestFlaggedCompleted,id) then
                        local info=data.QuestData or {}
                        local title=info.name or safe(Q.GetTitleForQuestID,id)
                        if title then
                            q={id=id,title=title,level=questLevel(db,id,info),offer=true,pins={},
                               hard=L.groupRisk(db,id,info)}
                            s.quests[id]=q
                        end
                    end
                    if q and (not pickup or q.offer) then
                        if pickup and data.StarterInDungeon then q.hard="Dungeon" end
                        local mi = map~=s.map and safe(C_Map.GetMapInfo,map)
                        local npc,item=sourceIDs(data)
                        if kind=="do" and npc and db and elite[npc]==nil then
                            elite[npc]=eliteNPC(db,npc)
                        end
                        q.pins[#q.pins+1]={map=map,x=x,y=y,kind=kind,index=data.ObjectiveIndex,npc=npc,item=item,
                            starter=data.StarterType,elite=kind=="do" and elite[npc] or nil,
                            chance=L.dropChance(db,data),wx=p.x,wy=p.y,inst=p.instanceID,name=data.Name,zone=mi and mi.name or s.zone}
                    end
                end
            end
        end
    end
    s.linked=true
    addDestinations(s,db,h,module("ZoneDB"))
end
function L.scan()
    local s={quests={},map=C_Map.GetBestMapForUnit("player"),zone=GetRealZoneText() or "",
        level=UnitLevel("player"),class=UnitClass("player"),w=4000,h=2667}
    local _,_,z=safe(UnitPosition,"player")
    if type(z)=="number" then s.z=z end
    s.profile=L.profile(L.db)
    local pos=s.map and safe(C_Map.GetPlayerMapPosition,s.map,"player")
    if pos then s.x,s.y=pos:GetXY() end
    local xp,cap=safe(UnitXP,"player"),safe(UnitXPMax,"player")
    if xp and cap and cap>xp then s.xpLeft=cap-xp end
    local timers={}
    local list=safe(Q.GetQuestTimers)
    for _,row in ipairs(type(list)=="table" and list or {}) do
        local id,seconds=safe(function() return row.questID,row.questTimer end)
        if type(id)=="number" and type(seconds)=="number" and seconds>0 then timers[id]=seconds end
    end
    local db=module("QuestieDB")
    local count,total=Q.GetNumQuestLogEntries()
    s.total=total or count
    local capacity=safe(Q.GetMaxNumQuestsCanAccept)
    s.freeSlots=math.max(0,(capacity and capacity>0 and capacity or 25)-(s.total or 0))
    s.full=s.freeSlots==0
    for i=1,count or 0 do
        local v=safe(Q.GetInfo,i)
        if v and not v.isHeader and v.questID and v.questID>0 and not v.isHidden then
            local id=v.questID
            local ready=safe(Q.ReadyForTurnIn,id) or safe(Q.IsComplete,id)
            local failed=safe(Q.IsFailed,id)
            local timer=timers[id]
            if not Q.GetQuestTimers then timer=safe(GetQuestLogTimeLeft,i) end
            if type(timer)~="number" or timer<=0 or failed then timer=nil end
            s.quests[id]={timer=timer,expires=timer and GetTime()+timer,id=id,title=v.title or ("Quest "..id),level=questLevel(db,id,v),pins={},
                hard=L.groupRisk(db,id,v),
                failed=failed,ready=not failed and ready, objectives=not failed and safe(Q.GetQuestObjectives,id) or {},
                hint=failed and "Failed · check your log to restart" or nil}
        end
    end
    local ok=pcall(loadPins,s)
    if not ok then s.pinError=true end
    local xpDB,cache=module("QuestXP"),{profile=s.profile}
    for _,q in pairs(s.quests) do
        if not q.offer then
            local hasRewards=pcall(L.rewards,q,xpDB,cache)
            if not hasRewards then q.loot=nil end
        end
    end
    return s
end

-- Keep planning and travel costs in game yards. Only convert display text.
function L.distanceText(yards)
    if L.db and L.db.metric then
        local metres=yards*0.9144
        if metres>=999.5 then return ("%.1f km"):format(metres/1000) end
        return math.floor(metres+.5).." m"
    end
    return math.floor(yards+.5).." yd"
end
function L.location(v)
    if not v or not v.pin then return "No verified marker  ·  Check the quest log" end
    local p=v.pin
    return ("%s  %.1f, %.1f"):format(p.zone or "",p.x*100,p.y*100) ..
        (v.dist and ("  ·  %s%s"):format(v.heading and (v.heading.."  ") or "",L.distanceText(v.dist)) or "")
end
function L.context(s,steps)
    local parts={("Level %d %s in %s, %s."):format(s.level,s.class,s.zone,L.db.mode)}
    for i=1,math.min(3,#steps) do
        local v=steps[i]
        parts[#parts+1]=("%d. %s #%d %s / %s / %s"):format(i,v.label,v.id,v.title,v.detail,L.location(v))
    end
    return table.concat(parts,"\n")
end
