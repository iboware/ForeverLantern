local _,L=...
-- A short discovery list, not a curriculum. Use the client's own names and
-- levels. A trainer's observed services take precedence over spellbook hints.
local hints={
    WARLOCK={172,348,702,980,1454,5782,6201,1120,755,705,689,704,6222,5697,693,706,5740,698,1714,710,6229,5484,6789},
    MAGE={116,118,122,130,1449,1953,2136,2139,5143,6143,7302,12051},
    PRIEST={17,139,527,528,585,586,588,589,596,605,8092,8122,9484},
    DRUID={99,339,740,768,774,1079,1126,1850,2637,2908,5176,5185,5215,8921},
    WARRIOR={72,100,355,772,1160,1715,2457,5246,5308,6343,6546,6673,7384},
    ROGUE={53,408,703,921,1725,1752,1766,1776,1784,1833,1856,1966,2983},
    HUNTER={75,136,781,883,982,1130,1494,1513,1543,1978,2643,3044,5116,5384},
    PALADIN={1022,1044,1152,498,635,853,879,19740,19742,20154,20271,21084},
    SHAMAN={331,370,403,421,546,556,974,1064,1535,2484,2645,3599,8042,8050},
}
-- Some builds return zero until a spell is known. Keep these early
-- Warlock suggestions explicitly marked as estimates.
local earlyWarlock={[755]=12,[689]=14,[704]=14,[5697]=16,[693]=18,[706]=20,[5740]=20,[698]=20}
local starter={[925]=8,[926]=8}
for _,id in ipairs({198,375,459,460,837,895,911,912,915,916,944,2119,2122,2123,2124,2126,
    3059,3060,3061,3062,3153,3154,3155,3156,3157,3593,3594,3595,3596,3597,3707,5884}) do starter[id]=6 end

local function safe(f,...)
    if type(f)~="function" then return end
    local ok,a,b,c,d,e=pcall(f,...)
    if not ok then return end
    for _,v in pairs({a,b,c,d,e}) do
        if (issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v)) then return end
    end
    return a,b,c,d,e
end
local function trainers()
    local town=L.questModule("Townsfolk")
    local _,token=safe(UnitClass,"player")
    local list=town and safe(town.GetClassTrainers)
    return list and list[token] or {}
end
-- Questie groups pet and demon trainers in the same list as class trainers.
local companion={}
for _,id in ipairs({543,2878,2879,3306,3545,3620,3622,3624,3688,3698,4320,10086,10088,10089,10090,
    5520,5749,5750,5753,5815,6027,6328,6373,6374,6376,6382,12776,12807}) do companion[id]=true end
local function classNPC(id)
    if companion[id] then return false end
    local actual=safe(C_Trainer and C_Trainer.GetTrainerType)
    if actual and Enum and Enum.TrainerType and (actual==Enum.TrainerType.Pet or actual==Enum.TrainerType.Tradeskills) then return false end
    for _,npc in pairs(trainers()) do if id==npc then return true end end
    local kind=Enum and Enum.TrainerType and Enum.TrainerType.Class
    return kind~=nil and kind==actual
end
function L.nearestTrainer(s)
    if not (s and s.map and s.x and s.y) then return end
    local db,h,z=L.questModule("QuestieDB"),L.questModule("HBD"),L.questModule("ZoneDB")
    if not (db and h and z) then return end
    local team=safe(UnitFactionGroup,"player")
    local friendly=team=="Horde" and "H" or team=="Alliance" and "A"
    local best
    for _,id in pairs(trainers()) do
        local npc=safe(db.GetNPC,db,id)
        local side=npc and npc.friendlyToFaction
        if not companion[id] and npc and npc.name and (not side or side=="AH" or side==friendly)
            and (not starter[id] or s.level<=starter[id]) then
            for area,points in pairs(npc.spawns or {}) do
                local map=safe(z.GetUiMapIdByAreaId,z,area)
                if map then
                    for _,point in ipairs(points) do
                        local x,y=point[1],point[2]
                        if x and y and x>0 and y>0 and x<=100 and y<=100 then
                            x,y=x/100,y/100
                            local dist=safe(h.GetZoneDistance,h,s.map,s.x,s.y,map,x,y)
                            if dist and (not best or dist<best.dist or (dist==best.dist and id<best.id)) then
                                local info=safe(C_Map and C_Map.GetMapInfo,map)
                                best={kind="trainer",id=id,key="trainer/"..id,title=npc.name,dist=dist,
                                    pin={map=map,x=x,y=y,name=npc.name,zone=info and info.name or ""}}
                            end
                        end
                    end
                end
            end
        end
    end
    return best
end

local function rankOf(text)
    return tonumber(tostring(text or ""):match("%d+")) or 0
end
local function lessonKey(name,rank) return name.."#"..rankOf(rank) end
-- Both trainer signatures are in use. Never switch filters or buy training.
function L.readTrainer(db)
    local guid=safe(UnitGUID,"npc")
    local id=L.creature(guid)
    if not id or not classNPC(id) then return end
    local offers=db.lessons or {}
    local n=safe(GetNumTrainerServices) or 0
    for i=1,math.min(400,n) do
        local name,rank,state,level,last=safe(GetTrainerServiceInfo,i)
        if rank=="available" or rank=="unavailable" or rank=="used" then
            rank,state=last,rank
        else
            level=safe(GetTrainerServiceLevelReq,i)
        end
        if type(name)=="string" and name~="" and state~="header" then
            local k=lessonKey(name,rank)
            if state=="used" then offers[k]=nil
            elseif (state=="available" or state=="unavailable") and type(level)=="number" and level>=0 then
                local t=safe(C_TooltipInfo and C_TooltipInfo.GetTrainerService,i)
                local spell=t and Enum and Enum.TooltipDataType and t.type==Enum.TooltipDataType.Spell and t.id or nil
                offers[k]={name=name,rank=rankOf(rank),level=level,spell=spell,
                    cost=safe(GetTrainerServiceCost,i),icon=safe(GetTrainerServiceIcon,i),
                    npc=id,available=state=="available"}
            end
        end
    end
    db.lessons=offers
    return id
end
local function readBook()
    local known,ranks,future={},{},{}
    local b=C_SpellBook
    local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    if not (b and bank) then return known,ranks,future end
    for i=1,safe(b.GetNumSpellBookSkillLines) or 0 do
        local tab=safe(b.GetSpellBookSkillLineInfo,i)
        if tab and not tab.shouldHide and (tab.offSpecID or 0)==0 then
            for j=1,tab.numSpellBookItems or 0 do
                local v=safe(b.GetSpellBookItemInfo,(tab.itemIndexOffset or 0)+j,bank)
                if v and v.name and v.spellID and not v.isOffSpec then
                    if v.itemType==1 then
                        known[v.spellID]=true
                        ranks[v.name]=math.max(ranks[v.name] or 0,rankOf(v.subName))
                    elseif v.itemType==2 and not v.isPassive then future[v.spellID]=v end
                end
            end
        end
    end
    return known,ranks,future
end
function L.lessons(db,level)
    local known,ranks,future=readBook()
    local _,class=safe(UnitClass,"player")
    local due,nextUp,seen,ids,listed={},{},{},{},{}
    local function add(name,rank,id,req,cost,source,icon)
        if not name or not req or req<0 or (id and (known[id] or ids[id] or safe(IsPlayerSpell,id))) then return end
        if ranks[name] and ranks[name]>=rank then return end
        local key=lessonKey(name,rank)
        if seen[key] or (source=="Estimate" and listed[name] and (rank==0 or listed[name]==0)) then return end
        listed[name]=math.min(listed[name] or rank,rank)
        seen[key]=true
        if id then ids[id]=true end
        local list=req<=level and due or nextUp
        list[#list+1]={level=req,name=name,rank=rank,cost=cost,source=source,spell=id,icon=icon}
    end
    for _,entry in pairs(db.lessons or {}) do
        add(entry.name,entry.rank,entry.spell,entry.level,entry.cost,entry.available and "Listed" or "Check requirements",entry.icon)
    end
    if C_Spell then
        for id,v in pairs(future) do
            local req=safe(C_Spell.GetSpellLevelLearned,id)
            if req and req>0 then add(v.name,rankOf(v.subName),id,req,nil,"Spellbook") end
        end
        for _,id in ipairs(hints[class] or {}) do
            local name=safe(C_Spell.GetSpellName,id)
            local req=safe(C_Spell.GetSpellLevelLearned,id)
            if class=="WARLOCK" and (not req or req==0) then req=earlyWarlock[id] end
            if name and req and req>0 then
                add(name,rankOf(safe(C_Spell.GetSpellSubtext,id)),id,req,nil,"Estimate")
            end
        end
    end
    local function order(a,b)
        if a.level~=b.level then return a.level<b.level end
        if a.name~=b.name then return a.name<b.name end
        return a.rank<b.rank
    end
    table.sort(due,order) table.sort(nextUp,order)
    return due,nextUp
end
-- Older saved services may have only a localized name. Try that before
-- falling back to the client's question mark icon.
function L.lessonIcon(v)
    local texture=(C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
    return v.icon or (v.spell and safe(texture,v.spell)) or safe(texture,v.name)
        or "Interface\\Icons\\INV_Misc_QuestionMark"
end
function L.lessonPrice(copper)
    if type(copper)~="number" or copper<0 then return "—" end
    if copper==0 then return "Free" end
    local money=safe((C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or GetCoinTextureString,copper,12)
    if type(money)=="string" and money~="" then return money end
    local parts={}
    local gold,silver=math.floor(copper/10000),math.floor(copper/100)%100
    if gold>0 then parts[#parts+1]=gold.."g" end
    if silver>0 then parts[#parts+1]=silver.."s" end
    if copper%100>0 then parts[#parts+1]=(copper%100).."c" end
    return table.concat(parts," ")
end
-- Spending is advisory. Only priced, last-listed services can consume the
-- budget. Consider detours now and after each of the next five mapped stops.
local function journey(s,a,b)
    local seconds,route=L.travelCost(s,a,b)
    if route and route.blocked then return end
    if seconds then return seconds end
    local h=s.hbd
    local yards=L.yards(s,a,b) or (h and safe(h.GetZoneDistance,h,a.map,a.x,a.y,b.map,b.x,b.y))
    return yards and yards/(s.speed or 7)
end
local function upgrade(q)
    local best
    for _,item in ipairs(q.items or {}) do
        if item.usable and (item.points or item.delta or 0)>0 and (not best or item.value>best.value) then best=item end
    end
    return best
end
function L.economy(s,steps,near,due)
    local budget=safe(GetMoney)
    local plan={money=budget,prices={},total=0}
    for _,v in ipairs(due) do
        if v.source=="Listed" and type(v.cost)=="number" and v.cost>=0 then
            plan.prices[#plan.prices+1]=v.cost
            plan.total=plan.total+v.cost
        end
    end
    table.sort(plan.prices)
    if not budget or #plan.prices==0 then return plan end
    local function count(wallet)
        for i,price in ipairs(plan.prices) do
            if price>wallet then return i-1 end
            wallet=wallet-price
        end
        return #plan.prices
    end
    plan.afford=count(budget)
    plan.short=math.max(0,plan.total-budget)
    if not near or not near.pin then return plan end
    if not s.travel then L.prepareTravel(s) end
    local from,earned,gear=s,0,nil
    for i=0,math.min(5,#steps) do
        local v,nextStep=steps[i],steps[i+1]
        if v then
            if not v.pin or v.unreachable or v.kind=="accept" then break end
            from=v.pin
            if v.kind=="turn" and not v.quest.failed then
                earned=earned+(v.quest.money or 0)
                gear=gear or upgrade(v.quest)
            end
        end
        local to=nextStep and not nextStep.unreachable and nextStep.pin
        local extra=journey(s,from,near.pin)
        if extra and to then
            local back,direct=journey(s,near.pin,to),journey(s,from,to)
            if back and direct then extra=math.max(0,extra+back-direct) else extra=nil end
        end
        local n=count(budget+earned)
        if n>0 and extra then
            -- Favor a short detour, earlier training, extra affordable ranks
            -- and collecting a known class upgrade on the way.
            local score=extra+12*i-30*(n-plan.afford)-(gear and 45 or 0)
            if not plan.score or score<plan.score then
                plan.score,plan.after,plan.extra,plan.count=score,i,extra,n
                plan.gear,plan.earned,plan.step=gear,earned,v
                plan.from,plan.to=from,to
            end
        end
    end
    if plan.from then
        L.requestTrip(s,plan.from,near.pin,13)
        if plan.to then L.requestTrip(s,near.pin,plan.to,14) end
        L.flushTravel(s)
    end
    return plan
end

L.registerTrainer=function(onVisit)
    local listener=CreateFrame("Frame")
    local pending,open,level
    local function check()
        if not L.db or InCombatLockdown() then return end
        if level then
            local n=level
            level=nil
            if L.db.reminders~=false and not L.db.hidden then
                local due=L.lessons(L.db,n)
                local short={}
                for i=#due,math.max(1,#due-2),-1 do
                    local v=due[i]
                    short[#short+1]=v.name..(v.rank>0 and " R"..v.rank or "")..(v.source=="Estimate" and " (est.)" or "")
                end
                local snapshot=L.scan()
                local near=L.nearestTrainer(snapshot)
                local wallet=safe(GetMoney)
                if wallet then
                    local lowest
                    for _,v in ipairs(due) do
                        if v.source=="Listed" and v.cost and v.cost>=0 then lowest=math.min(lowest or v.cost,v.cost) end
                    end
                    if lowest and wallet<lowest then
                        short={"training budget · need "..L.lessonPrice(lowest-wallet).." more"}
                        near=nil
                    end
                end
                local text=#short>0 and ("Check "..table.concat(short,", ")) or "Check class training"
                print("Lantern · Lv "..n.." · "..text..(near and (" · "..near.title.." · "..L.location(near)) or "").." · /lantern trainer")
            end
        end
        if open and L.readTrainer(L.db) then onVisit() end
    end
    for _,event in ipairs({"PLAYER_LEVEL_UP","PLAYER_REGEN_ENABLED","TRAINER_SHOW","TRAINER_UPDATE",
        "TRAINER_SERVICE_INFO_NAME_UPDATE","TRAINER_CLOSED"}) do pcall(listener.RegisterEvent,listener,event) end
    listener:SetScript("OnEvent",function(_,event,value)
        if event=="TRAINER_CLOSED" then open=false return end
        if event=="TRAINER_SHOW" then open=true end
        if event=="PLAYER_LEVEL_UP" then level=tonumber(value) end
        if pending or not (level or open) then return end
        pending=true
        C_Timer.After(.4,function() pending=false pcall(check) end)
    end)
end
