local _,L=...
-- Leveling preferences, not raid simulations. The three entries follow
-- Forever's talent group order. A character can override a hybrid build.
local classes={
    WARRIOR={"Arms","Fury","Protection","strength","strength","tank",1},
    WARLOCK={"Affliction","Demonology","Destruction","spell","spell","spell",1},
    MAGE={"Arcane","Fire","Frost","spell","spell","spell",3},
    PRIEST={"Discipline","Holy","Shadow","heal","heal","spell",3},
    ROGUE={"Assassination","Combat","Subtlety","agility","agility","agility",2},
    SHAMAN={"Elemental","Enhancement","Restoration","spell","strength","heal",2},
    PALADIN={"Holy","Protection","Retribution","heal","tank","strength",3},
    HUNTER={"Beast Mastery","Marksmanship","Survival","bow","bow","bow",1},
    DRUID={"Balance","Feral Combat","Restoration","spell","agility","heal",2},
}
local weights={
    spell={INTELLECT=.85,SPIRIT=.22,STAMINA=.35,SPELL_POWER=1.5,SPELL_DAMAGE_DONE=1.5,HIT_RATING=1.2,CRIT_RATING=.85,HASTE_RATING=.95,MANA_REGENERATION=.55},
    heal={INTELLECT=.95,SPIRIT=.85,STAMINA=.27,SPELL_POWER=1.1,SPELL_HEALING_DONE=1.4,MANA_REGENERATION=1.75,CRIT_RATING=.65,HASTE_RATING=.7},
    tank={STAMINA=1.5,STRENGTH=.6,AGILITY=.62,ARMOR=.035,DEFENSE_SKILL_RATING=1.65,DODGE_RATING=1.3,PARRY_RATING=1.2,BLOCK_VALUE=1,BLOCK_RATING=1,DAMAGE_PER_SECOND=1.3,HIT_RATING=.6},
    strength={STRENGTH=1.3,AGILITY=.7,STAMINA=.38,ATTACK_POWER=.58,HIT_RATING=1.25,CRIT_RATING=1,HASTE_RATING=.85,DAMAGE_PER_SECOND=3.6},
    agility={AGILITY=1.45,STRENGTH=.6,STAMINA=.4,ATTACK_POWER=.57,HIT_RATING=1.1,CRIT_RATING=1,HASTE_RATING=.85,DAMAGE_PER_SECOND=3.2},
    bow={AGILITY=1.4,STAMINA=.36,INTELLECT=.25,ATTACK_POWER=.53,RANGED_ATTACK_POWER=.58,HIT_RATING=1.15,CRIT_RATING=1,HASTE_RATING=.8,DAMAGE_PER_SECOND=3.7},
}
local tuning={
    WARLOCK={{SPELL_SHADOW_DAMAGE=1.55,STAMINA=.56,SPIRIT=.38},{STAMINA=.77,INTELLECT=1.05,SPELL_SHADOW_DAMAGE=1},{SPELL_FIRE_DAMAGE=1.45,CRIT_RATING=1.3,SPELL_SHADOW_DAMAGE=.95}},
    MAGE={{INTELLECT=1.2,SPELL_ARCANE_DAMAGE=1.5},{CRIT_RATING=1.4,SPELL_FIRE_DAMAGE=1.5},{SPELL_FROST_DAMAGE=1.5,INTELLECT=.95}},
    PRIEST={{INTELLECT=1.3,CRIT_RATING=1},{SPIRIT=1.2,SPELL_HEALING_DONE=1.6},{SPELL_SHADOW_DAMAGE=1.5,SPIRIT=.53}},
    SHAMAN={{SPELL_NATURE_DAMAGE=1.5},{INTELLECT=.43,AGILITY=1,HIT_RATING=1.5},{MANA_REGENERATION=2,INTELLECT=1.15}},
    PALADIN={{CRIT_RATING=1.2},{SPELL_POWER=.95,INTELLECT=.3},{SPELL_POWER=.45,CRIT_RATING=1.18}},
    WARRIOR={{DAMAGE_PER_SECOND=4.5},{HIT_RATING=1.65,CRIT_RATING=1.35},{BLOCK_VALUE=1.45}},
    HUNTER={{STAMINA=.5,AGILITY=1.5},{RANGED_ATTACK_POWER=.75,CRIT_RATING=1.28},{AGILITY=1.75}},
    ROGUE={{CRIT_RATING=1.4},{HIT_RATING=1.5,DAMAGE_PER_SECOND=4},{AGILITY=1.7}},
    DRUID={{SPELL_NATURE_DAMAGE=1,SPELL_ARCANE_DAMAGE=1},{STRENGTH=1.18,STAMINA=.77,ARMOR=.018,DAMAGE_PER_SECOND=0},{SPIRIT=1.15}},
}
local function read(f,...)
    if type(f)~="function" then return end
    local ok,a,b,c,d,e=pcall(f,...)
    if ok and not (issecretvalue and (issecretvalue(a) or issecretvalue(b) or issecretvalue(c) or issecretvalue(d))) then return a,b,c,d,e end
end
local function talents(t)
    local spec=C_SpecializationInfo or {}
    local group=read(spec.GetActiveSpecGroup)
    local config=(group and read(spec.GetCombatConfigIDForSpecGroup,group)) or read(C_ClassTalents and C_ClassTalents.GetActiveConfigID)
    if config and C_Traits then
        local c=read(C_Traits.GetConfigInfo,config)
        local tree=c and c.treeIDs and c.treeIDs[1]
        local groups=tree and read(C_Traits.GetGroupDisplayInfoByTreeID,tree)
        if groups and #groups==3 then
            local map={}
            for i,g in ipairs(groups) do map[g.groupID]=i end
            for _,id in ipairs(read(C_Traits.GetTreeNodes,tree) or {}) do
                local node=read(C_Traits.GetNodeInfo,config,id)
                if node and node.isVisible~=false then
                    for _,gid in ipairs(node.groupIDs or {}) do
                        local i=map[gid]
                        if i then t[i]=t[i]+(node.ranksPurchased or node.currentRank or 0) break end
                    end
                end
            end
            return
        end
    end
    if (read(GetNumTalentTabs) or 0)==3 then
        for i=1,3 do
            local _,_,a,b=read(GetTalentTabInfo,i)
            t[i]=type(a)=="number" and a or tonumber(b) or 0
        end
    end
end
local supported={}
local function register(group)
    for k in pairs(group) do supported[k]=true end
end
for _,group in pairs(weights) do register(group) end
for _,class in pairs(tuning) do for _,group in ipairs(class) do register(group) end end
L.statKeys={}
for k in pairs(supported) do L.statKeys[#L.statKeys+1]=k end
table.sort(L.statKeys)
local cached,refreshAt
function L.resetSpec() cached=nil end
function L.profile(db)
    local _,code=read(UnitClass,"player")
    local class=classes[code]
    if not class then return end
    local manual=db and tonumber(db.tree)
    local now=GetTime and GetTime() or 0
    if cached and cached.db==db and cached.learning==(db and db.learning) and cached.class==code and cached.manual==manual and now<refreshAt then return cached end
    local points={0,0,0}
    pcall(talents,points)
    local tree,source=class[7],"default"
    for i=1,3 do
        if points[i]>points[tree] then tree=i end
    end
    if points[tree]>0 then source="talents" end
    if manual and manual>=1 and manual<=3 and manual==math.floor(manual) then tree=manual source="manual" end
    local role=class[3+tree]
    local w={}
    for k,v in pairs(weights[role]) do w[k]=v end
    for k,v in pairs(tuning[code][tree]) do w[k]=v end
    local custom=db and db.statWeights and db.statWeights[tree] or {}
    local learned=db and db.learning~=false and db.gearVotes and db.gearVotes[tree] or {}
    local base={}
    for _,k in ipairs(L.statKeys) do
        base[k]=w[k] or 0
        local n=learned[k] or 0
        -- A manual choice, including zero, always wins. Automatic tuning
        -- only nudges a stat that is already relevant to this spec.
        w[k]=custom[k] or base[k]*(1+math.max(-.35,math.min(.35,n*.05)))
    end
    cached={class=code,db=db,learning=db and db.learning,custom=custom,learned=learned,base=base,tree=tree,name=class[tree],role=role,weights=w,source=source,points=points,manual=manual,
        options="1 "..class[1].." / 2 "..class[2].." / 3 "..class[3]}
    refreshAt=now+12
    return cached
end
local function stats(item)
    local f=(C_Item and C_Item.GetItemStats) or GetItemStats
    if not item or not f then return end
    if type(item)=="number" then
        local _,link=read((C_Item and C_Item.GetItemInfo) or GetItemInfo,item)
        item=link or ("item:"..item)
    end
    return read(f,item)
end
local function score(profile,item,where)
    local data=stats(item)
    if type(data)~="table" or not next(data) then return end
    local total,matched=0,false
    for k,n in pairs(data) do
        if type(k)=="string" and type(n)=="number" then
            local name=k:match("^ITEM_MOD_(.+)_SHORT$") or (k=="RESISTANCE0_NAME" and "ARMOR")
            if name then
                local weight=profile.weights[name] or 0
                if name=="DAMAGE_PER_SECOND" and profile.role=="bow" and where~="INVTYPE_RANGED" and where~="INVTYPE_RANGEDRIGHT" then weight=0 end
                if weight>0 then matched=true end
                total=total+n*weight
            end
        end
    end
    return total,matched
end
function L.gearDelta(profile,item,where,slots,cache)
    if not (profile and item and slots) then return end
    local candidate,relevant=score(profile,item,where)
    if not candidate then return end
    cache.gear=cache.gear or {}
    local worst
    for _,slot in ipairs(slots) do
        local current=cache.gear[slot]
        if current==nil then
            local equipped=read(GetInventoryItemLink,"player",slot) or read(GetInventoryItemID,"player",slot)
            if equipped then current=score(profile,equipped,where)
            elseif GetInventoryItemTexture and not read(GetInventoryItemTexture,"player",slot) then current=0 end
            cache.gear[slot]=current
        end
        if current and (not worst or current<worst) then worst=current end
    end
    if not worst then return end
    return candidate-worst,relevant
end

function L.setStat(db,profile,key,value)
    if not profile or not supported[key] then return false end
    if value~=nil and (type(value)~="number" or value~=value or value<0 or value>10) then return false end
    db.statWeights=db.statWeights or {}
    local row=db.statWeights[profile.tree] or {}
    db.statWeights[profile.tree]=row
    row[key]=value
    L.resetSpec()
    return true
end
local function itemKeys(id)
    local keys={}
    for stat,n in pairs(stats(id) or {}) do
        local k=type(stat)=="string" and (stat:match("^ITEM_MOD_(.+)_SHORT$") or (stat=="RESISTANCE0_NAME" and "ARMOR"))
        if k and supported[k] and type(n)=="number" and n>0 then keys[k]=true end
    end
    return keys
end
local pendingGear
function L.stopGear() pendingGear=nil end
function L.gearFeedback(db,profile,id,vote)
    if not profile or db.learning==false or db.hidden or not id then return false end
    local changed=false
    db.gearVotes=db.gearVotes or {}
    local votes=db.gearVotes[profile.tree] or {}
    for stat in pairs(itemKeys(id)) do
        if profile.base[stat]>0 and not profile.custom[stat] then
            votes[stat]=math.max(-7,math.min(7,(votes[stat] or 0)+vote))
            changed=true
        end
    end
    db.gearVotes[profile.tree]=votes
    L.resetSpec()
    return changed
end
-- Observe only a choice from a recent quest, when the item really went
-- into an equipment slot. A hand-in alone says nothing about preference.
function L.watchReward(db,profile,q)
    if db.learning==false or db.hidden or not profile then return end
    local ids={}
    for _,v in ipairs(q.items or {}) do
        if v.id and v.usable and v.choice and v.points~=nil then ids[v.id]=true end
    end
    if next(ids) then pendingGear={tree=profile.tree,ids=ids,untilTime=GetTime()+120} end
end
function L.equippedReward(db,slot)
    if not pendingGear then return end
    if db.learning==false or db.hidden or GetTime()>pendingGear.untilTime then L.stopGear() return end
    local id=read(GetInventoryItemID,"player",slot)
    if id and pendingGear.ids[id] then
        local profile=L.profile(db)
        if profile and profile.tree==pendingGear.tree then L.gearFeedback(db,profile,id,1) end
        L.stopGear()
    end
end
