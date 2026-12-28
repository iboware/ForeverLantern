local _,L=...
local read=L.guideRead
-- Area IDs are the stable bridge between the chapter, Journey and HBD.
-- Chapters are suggested loops. Live prerequisites decide actual pickups.
local areas={
    [1]="Dun Morogh",[3]="Badlands",[4]="Blasted Lands",[8]="Swamp of Sorrows",[10]="Duskwood",
    [11]="Wetlands",[12]="Elwynn Forest",[14]="Durotar",[15]="Dustwallow Marsh",[16]="Azshara",
    [17]="The Barrens",[28]="Western Plaguelands",[33]="Stranglethorn Vale",[36]="Alterac Mountains",
    [38]="Loch Modan",[40]="Westfall",[44]="Redridge Mountains",[45]="Arathi Highlands",
    [46]="Burning Steppes",[47]="The Hinterlands",[51]="Searing Gorge",[85]="Tirisfal Glades",
    [130]="Silverpine Forest",[139]="Eastern Plaguelands",[148]="Darkshore",[215]="Mulgore",
    [267]="Hillsbrad Foothills",[331]="Ashenvale",[357]="Feralas",[361]="Felwood",[400]="Thousand Needles",
    [405]="Desolace",[406]="Stonetalon Mountains",[440]="Tanaris",[490]="Un'Goro Crater",
    [616]="Mount Hyjal",[618]="Winterspring",[1377]="Silithus",[141]="Teldrassil",
    [16593]="Zephras Isle",[16591]="Riverglades",[16651]="Shen'dralas",
}
-- Start, common advice, Horde areas, optional Alliance alternatives.
local chapters={
    {1,"Clear your starting camp. Follow its first delivery to the next settlement. Skyborne can stay on Zephras Isle.",
        {14,85,215,16593},{12,1,141,16593}},
    {6,"Finish your home zone's short chains. Train in town and take the road out with a delivery quest.",
        {14,85,215,16593,17,130},{12,1,141,16593,40,38,148}},
    {10,"Choose one nearby hub. Collect its quick outdoor tasks together, then return for the follow-ups.",
        {17,130,14,85,215,16593},{40,148,38,12,1,141,16593}},
    {15,"Work the far end of your second zone. Check Dungeons for nearby groups before leaving.",
        {17,130,406},{44,148,40,38}},
    {20,"Collect the flight path first. Pair nearby hunts and return when both objectives are ready.",
        {267,331,406,17},{10,11,44,331,406}},
    {25,"Finish established chains. Check for nearby dungeon prerequisites before crossing the continent.",
        {400,267,331,406,17},{11,10,331,400,267}},
    {30,"Choose one coast or inland camp. Split long hunts into return trips and skip elites when solo.",
        {33,45,405,400,36,267}},
    {35,"Try the Riverglades once the local quests open. Finish older hunt chains on the way.",
        {16591,33,15,3,8,45,405}},
    {40,"Bundle the remaining Riverglades objectives or start a loop in Tanaris. Check travel time before switching.",
        {16591,440,357,16651,47,33,3}},
    {45,"Run a Tanaris or Feralas loop from town. Check Zul'Farrak and Maraudon pickups before grouping.",
        {440,357,47,51,16,15}},
    {50,"Combine crater collection quests or clear the northbound Felwood road. Bank deliveries before changing zones.",
        {490,361,4,46,16,51,28}},
    {55,"Work both Plaguelands from the border or follow the road into Winterspring. Prepare the final dungeon chains.",
        {28,139,618,361,490,16,46}},
    {58,"Finish the highest-value hand-ins. Fill gaps with Silithus or Winterspring and check the last dungeon pickups.",
        {139,618,1377,28,616}},
    {60,"Level cap reached. Finish outstanding chains and prepare level 60 dungeons or Mount Hyjal.",
        {616,139,1377,618,28}},
}
L.chapters=chapters
function L.chapterFor(level)
    for i=#chapters,1,-1 do if level>=chapters[i][1] then return i end end
    return 1
end
local raceStarts={Orc=14,Troll=14,Scourge=85,Tauren=215,Human=12,Gnome=1,Dwarf=1,NightElf=141,Skyborne=16593}
local function order(a,i)
    local c=chapters[i]
    local list=c[4] and a.side=="Alliance" and c[4] or c[3]
    local _,race=read(UnitRace,"player")
    local home=raceStarts[race]
    local current,chosen={},{}
    local function add(area)
        if not area or chosen[area] then return end
        chosen[area]=true
        current[#current+1]=area
    end
    for _,zone in ipairs(list) do
        if a.s.map and L.guideMap(a,zone)==a.s.map then add(zone) end
    end
    for _,zone in ipairs(list) do if zone==home then add(home) end end
    for _,zone in ipairs(list) do add(zone) end
    return current
end
local function candidate(a,id,area)
    local db,s=a.db,a.s
    if not db or not db.IsDoable or not id then return end
    if s.quests[id] and not s.quests[id].offer then return end
    if ((L.db.later or {})[id.."/accept/0"] or 0)>a.now then return end
    local level=read(db.QueryQuestSingle,id,"questLevel")
    if type(level)=="number" and level>0 and (level>s.level+L.levelGap(L.db) or level<s.level-5) then return end
    if not read(db.IsDoable,id) or read(db.IsPvPQuest,id) then return end
    local v=L.guideQuest(a,id,true)
    if not v or v.status~="Pick up" or L.groupRisk(db,id,v.info) or (s.quests[id] and s.quests[id].hard)
        or v.info.requiredSkill or v.info.IsRepeatable then return end
    level=v.level
    if not level or level<1 or level>s.level+L.levelGap(L.db) or level<s.level-5 then return end
    local spot=L.guideStarter(a,v)
    if not spot then return end
    local sec,route=L.travelCost(s,s,spot.pin)
    if route and route.blocked then return end
    local effort=sec or (spot.dist and spot.dist/(s.speed or 7)) or 1500
    local score=effort+20*math.abs(s.level-level)+(level>s.level and 25 or 0)
    if spot.pin.map~=L.guideMap(a,area) then score=score+90 end
    if v.info.preQuestSingle or v.info.preQuestGroup then score=score-25 end
    return {quest=v,spot=spot,score=score,reachable=sec~=nil or spot.dist~=nil}
end
function L.levelGuide(s,index)
    local a=L.atlas(s)
    local current=L.chapterFor(s.level)
    index=index or current
    if a.chapter and a.chapter.index==index then return a.chapter end
    local c=chapters[index]
    local plan={index=index,current=current,low=c[1],high=chapters[index+1] and chapters[index+1][1]-1 or 60,
        advice=c[2],zones={},picks={},held=0,done=0}
    a.chapter=plan
    local ids={}
    local list=order(a,index)
    for _,area in ipairs(list) do plan.zones[#plan.zones+1]=areas[area] end
    if index~=current then plan.reason="Preview · Return to your level for live pickups." return plan end
    if (a.side~="Horde" and a.side~="Alliance") or not a.db or not a.zones then plan.reason="Waiting for faction and Questie Journey data." return plan end
    a.now=time()
    for _,q in pairs(s.quests) do
        if q.timer then plan.reason="Finish your timed quest first." return plan end
    end
    if s.full then plan.reason="Turn in a quest to free a log slot." return plan end
    if not s.travel then L.prepareTravel(s) end
    for _,area in ipairs(list) do
        for id in pairs(a.zones[area] or {}) do
            if not ids[id] then
                ids[id]=true
                if s.quests[id] and not s.quests[id].offer then plan.held=plan.held+1
                elseif L.guideDone(id) then plan.done=plan.done+1
                else
                    local pick=candidate(a,id,area)
                    if pick then plan.picks[#plan.picks+1]=pick end
                end
            end
        end
    end
    table.sort(plan.picks,function(x,y)
        if x.score==y.score then return x.quest.id<y.quest.id end
        return x.score<y.score
    end)
    local xp=L.questModule("QuestXP")
    for i=1,math.min(6,#plan.picks) do
        local v=plan.picks[i]
        v.xp=xp and read(xp.GetQuestLogRewardXP,xp,v.quest.id,false)
        if s.travel then L.requestTrip(s,s,v.spot.pin,20+i) end
    end
    if s.travel then L.flushTravel(s) end
    if #plan.picks==0 then plan.reason="No eligible solo pickups here. Check Next zones or finish open chains." end
    return plan
end
-- Opt in to wider pickups only between quest logs. Keep the planner's
-- nearby starter, explicit locks and deferrals intact.
function L.followChapter(s,steps,db)
    if not db.followLevels or s.total~=0 or s.full or s.level>=60 or #steps>0 or db.focus or
        db.mode=="Log only" or next(db.later) then return steps end
    local best=L.levelGuide(s).picks[1]
    if not best or not best.reachable then return steps end
    local spot=best.spot
    local id=spot.id
    local q={id=id,offer=true,title=spot.title,level=best.quest.level,pins={spot.pin}}
    return {{kind="accept",id=id,key=spot.key,quest=q,title=q.title,level=q.level,dist=spot.dist,pin=spot.pin,
        detail="Talk to "..spot.pickup,label="Accept",why="Leveling guide"},pickups=true}
end
L.levelAreas=areas
