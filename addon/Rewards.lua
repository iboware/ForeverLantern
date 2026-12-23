local _,L=...
-- Never select a quest or item in the player's UI. Missing/cold cache values
-- stay unknown until a subsequent live scan fills them.
local slots={
    INVTYPE_HEAD={1},INVTYPE_NECK={2},INVTYPE_SHOULDER={3},INVTYPE_BODY={4},
    INVTYPE_CHEST={5},INVTYPE_ROBE={5},INVTYPE_WAIST={6},INVTYPE_LEGS={7},
    INVTYPE_FEET={8},INVTYPE_WRIST={9},INVTYPE_HAND={10},INVTYPE_FINGER={11,12},
    INVTYPE_TRINKET={13,14},INVTYPE_CLOAK={15},INVTYPE_WEAPONMAINHAND={16},
    INVTYPE_WEAPON={16},INVTYPE_2HWEAPON={16},INVTYPE_SHIELD={17},
    INVTYPE_WEAPONOFFHAND={17},INVTYPE_HOLDABLE={17},INVTYPE_RANGED={18},
    INVTYPE_RANGEDRIGHT={18},INVTYPE_THROWN={18},INVTYPE_RELIC={18},
}
local function read(f,...)
    if type(f)~="function" then return end
    local ok,a,b,c,d,e,g,h=pcall(f,...)
    if not ok then return end
    if issecretvalue and (issecretvalue(a) or issecretvalue(b) or issecretvalue(c) or
        issecretvalue(d) or issecretvalue(e) or issecretvalue(g) or issecretvalue(h)) then return end
    return a,b,c,d,e,g,h
end
local function number(v)
    if type(v)=="number" and v>=0 and v<100000000 then return v end
end
local function itemLevel(item)
    return number(read((C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo,item))
end
local function comparison(slot,cache)
    if cache[slot]~=nil then return cache[slot] or nil end
    local link=read(GetInventoryItemLink,"player",slot) or read(GetInventoryItemID,"player",slot)
    local level=link and itemLevel(link)
    if not link and GetInventoryItemTexture and not read(GetInventoryItemTexture,"player",slot) then
        level=0
    end
    cache[slot]=level or false
    return level
end
local function inspect(info,i,id,optional,cache)
    local name,icon,count,quality,usable,item,level=read(info,i,id)
    if not item and not name then return end
    local _,_,_,where=read((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant,item)
    local equip=slots[where]
    level=number(level)
    if not level or level==0 then level=item and itemLevel(item) end
    local diff
    if usable and equip and level and level>0 then
        local current=comparison(equip[1],cache)
        if equip[2] then
            local other=comparison(equip[2],cache)
            if other then current=math.min(current or other,other) end
        end
        if current then diff=level-current end
    end
    local points,relevant
    local value=0
    if usable==true then
        value=1+math.min(5,number(quality) or 0)
        if equip then value=value+2 end
        points,relevant=L.gearDelta(cache.profile,item,where,equip,cache)
        if points~=nil then
            if points>0 and relevant then value=value+12+math.min(100,points)
            else value=value*.2 end
        elseif diff and diff>0 then value=value+8+math.min(20,diff)*.5
        elseif diff and diff<=0 then value=value*.4 end
    end
    return {name=name or ("Item #"..item),id=item,icon=icon,quality=quality,usable=usable,
            count=count,choice=optional,level=level,delta=diff,points=points,value=value}
end
function L.rewards(q,xpDB,cache)
    q.money=number(read(GetQuestLogRewardMoney,q.id))
    q.xp=number(read(GetQuestLogRewardXP,q.id))
    if not q.xp and xpDB then
        local estimate=number(read(xpDB.GetQuestLogRewardXP,xpDB,q.id,false))
        if estimate and estimate>0 then q.xp=estimate q.estimated=true end
    end
    q.items={}
    local fixed,choice=0,0
    local function collect(num,info,isChoice)
        local n=number(read(num,q.id))
        if not n then return end
        for i=1,math.min(32,n) do
            local v=inspect(info,i,q.id,isChoice,cache)
            if v then
                q.items[#q.items+1]=v
                if isChoice then choice=math.max(choice,v.value) else fixed=fixed+v.value end
                if v.value>0 and (not q.best or v.value>q.best.value) then q.best=v end
            end
        end
    end
    collect(GetNumQuestLogRewards,GetQuestLogRewardInfo,false)
    collect(GetNumQuestLogChoices,GetQuestLogChoiceInfo,true)
    q.loot=fixed+choice
end
function L.rewardText(q)
    if not q then return "" end
    local xp=q.xp and ((q.estimated and "~" or "")..q.xp.." XP") or "XP unknown"
    local b=q.best
    if not b then return xp end
    local hint=b.delta and b.delta>0 and ("+"..b.delta.." ilvl · ") or ""
    if b.points~=nil then hint=("%+.1f pts · "):format(b.points) end
    return xp.."   /   "..hint..b.name..(b.choice and " (choice)" or "")
end

-- Questie Forever scales older quests to 80%, 60%, then 50% of base XP.
-- The live reward already reflects today's level, so use a ratio, not a
-- second absolute discount. Project one level using the client's known cap.
local function factor(diff)
    return math.max(5,math.min(10,20-2*diff))
end
function L.payout(s,level,xp,earned)
    if not xp then return end
    local nextLevel=s.level
    if s.xpLeft and s.xpLeft>0 and earned>=s.xpLeft then nextLevel=s.level+1 end
    level=tonumber(level)
    if not level or level<=0 or nextLevel==s.level then return xp,nextLevel end
    return math.floor(.5+xp*factor(nextLevel-level)/factor(s.level-level)),nextLevel
end
