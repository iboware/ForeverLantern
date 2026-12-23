local _,L=...
local read=L.guideRead
-- Skill brackets are planning checkpoints. The open profession window is
-- authoritative for learned recipes, their difficulty and the actual costs.
local skills={
    {171,"Alchemy","Craft","Pair with Herbalism. Save vials and make potions you can use.",
        {1,"Collect Peacebloom and Silverleaf for minor healing potions. Keep some for the next tier."},
        {55,"Use Briarthorn for lesser healing potions. Add Bruiseweed for the next healing tier."},
        {110,"Gather Bruiseweed and Wild Steelbloom. Check healing and defense recipes."},
        {155,"Stock Kingsblood and Liferoot for greater healing, then check mana potions."},
        {215,"Check superior healing recipes. Keep Sungrass and Khadgar's Whisker."},
        {260,"Gather Golden Sansam and Mountain Silversage for major healing. Compare vendor recipes."}},
    {164,"Blacksmithing","Craft","Pair with Mining. Carry a hammer and work beside an anvil.",
        {1,"Save rough stone for sharpening and grinding stones. Smelt copper for bracers."},
        {65,"Move to coarse stones and copper belts. Keep bronze for the next tier."},
        {105,"Use bronze for armor and heavy stone for grinding stones."},
        {150,"Work iron into bracers. Save steel and solid stone for later recipes."},
        {200,"Grind solid stone and compare mithril armor recipes before spending bars."},
        {250,"Stock dense stone and thorium. Check which plate patterns your trainer offers."}},
    {333,"Enchanting","Craft","Disenchant spare gear only if you want to destroy it. Keep your runed rod.",
        {1,"Collect Strange Dust. Start with a runed copper rod and minor bracer enchants."},
        {70,"Compare minor stamina and deflection enchants. Save silver for your rod upgrade."},
        {110,"Use Soul Dust on bracers. Keep essences for rod upgrades."},
        {155,"Compare cloak and boot enchants using Soul Dust or Vision Dust."},
        {205,"Stock Vision Dust and Dream Dust. Compare glove and bracer enchants."},
        {260,"Check vendor and trainer formulas using Dream Dust or Illusion Dust."}},
    {202,"Engineering","Craft","Pair with Mining. Keep components for later assemblies and carry tools.",
        {1,"Turn rough stone into powder. Keep copper bolts for assemblies."},
        {60,"Make coarse blasting powder and compare dynamite with copper components."},
        {105,"Prepare bronze tubes and heavy powder. Reuse earlier parts in bombs."},
        {150,"Stock iron and heavy powder. Check frameworks, grenades and tools."},
        {200,"Prepare mithril casings and solid powder before checking ammunition and bombs."},
        {250,"Use dense stone for powder. Compare thorium parts, shells and tubes."}},
    {165,"Leatherworking","Craft","Pair with Skinning. Buy thread as needed and keep hides for curing.",
        {1,"Convert scraps to light leather. Start with armor kits and small leather pieces."},
        {55,"Check embossed leather and handstitched items. Save medium hides."},
        {100,"Use medium leather for armor kits and belts. Check hide requirements first."},
        {150,"Stock heavy leather, hides and salt. Compare heavy armor kits and bracers."},
        {200,"Use thick leather for kits and Nightscape armor. Keep spare cloth."},
        {250,"Move to rugged leather. Check armor kits and trainer patterns for leather armor."}},
    {197,"Tailoring","Craft","Save cloth from humanoids. Make bolts before garments and share cloth with First Aid.",
        {1,"Turn linen into bolts. Sew simple linen garments with coarse thread."},
        {65,"Compare linen bags and reinforced garments. Start saving wool."},
        {90,"Bolt wool and check woolen shoulders and shirts. Keep silk for later."},
        {125,"Bolt silk, then compare silk headbands and robes. Check dye costs."},
        {175,"Bolt mageweave and make headbands or Black Mageweave pieces when available."},
        {250,"Bolt runecloth. Compare belts, bags and gloves against your available thread."}},
    {182,"Herbalism","Gather","Turn on Find Herbs. Circle a zone once before repeating the route.",
        {1,"Search open ground for Peacebloom, tree lines for Silverleaf and slopes for Earthroot."},
        {50,"Follow rivers for Mageroyal and tree lines for Briarthorn in the Barrens or Darkshore."},
        {100,"Try Hillsbrad or Stonetalon for Bruiseweed and Wild Steelbloom. Check ledges."},
        {150,"Search Arathi and Stranglethorn for Kingsblood. Follow water for Liferoot."},
        {200,"Sweep the Hinterlands and Feralas for Khadgar's Whisker and Sungrass."},
        {250,"Work Felwood and Un'Goro for late herbs. Move to Winterspring for Icecap when skilled."}},
    {186,"Mining","Gather","Carry a mining pick, track minerals and check smelting at a forge.",
        {1,"Circle rocky edges in your starting zone for Copper. Revisit caves only when safe."},
        {65,"Look for Tin along the Barrens or Loch Modan ridges. Save copper for bronze."},
        {125,"Follow the cliffs in Arathi or Thousand Needles for Iron. Check caves for extra veins."},
        {175,"Try the Badlands or Tanaris perimeter for Mithril. Keep solid stone."},
        {245,"Look for small Thorium veins in Un'Goro and Felwood alongside Mithril."},
        {275,"Circle Winterspring or the Eastern Plaguelands for rich Thorium veins."}},
    {393,"Skinning","Gather","Carry a skinning knife. Fully loot beasts, then check the skinning difficulty.",
        {1,"Start with low-level beasts near your home camp for scraps and light leather."},
        {50,"Move to raptors in the Barrens or beasts in Westfall. Switch packs when grey."},
        {100,"Check bears and cats in Ashenvale or Hillsbrad for medium leather."},
        {150,"Pair Stranglethorn hunt quests with heavy leather runs."},
        {200,"Skin beasts in Feralas and the Hinterlands for thick leather."},
        {250,"Try Un'Goro dinosaurs and Winterspring beasts for rugged leather as skill allows."}},
    {185,"Cooking","Secondary","Save quest meat and fish. Check for a cooking fire and vendor spices.",
        {1,"Cook starter meat or Brilliant Smallfish. Buy the fish recipe if needed."},
        {50,"Use boar meat or Longjaw Mud Snapper. Combine with early fishing catches."},
        {100,"Check Bristle Whisker Catfish and local wolf recipes before buying ingredients."},
        {150,"Compare raptor meat with local fish recipes. Check your next skill cap."},
        {200,"Save red wolf meat and yellowtail. Check coastal vendors for new recipes."},
        {250,"Try bear recipes in northern zones or cook high-level fish from inland pools."}},
    {129,"First Aid","Secondary","Save cloth for bandages. Switch to the heavy version when it becomes available.",
        {1,"Start with linen, then heavy linen bandages."},{80,"Use wool and heavy wool bandages."},
        {150,"Switch to silk. Check the next rank and heavy silk training."},
        {210,"Move to mageweave and check training before the 225 cap."},
        {240,"Use heavy mageweave. Reserve runecloth for the last stretch."},
        {260,"Make runecloth bandages, then heavy runecloth when learned."}},
    {356,"Fishing","Secondary","Equip your pole, bring lures and keep fish that match your Cooking recipes.",
        {1,"Start in a safe pond near town. Keep Brilliant Smallfish."},
        {50,"Try the Barrens or Loch Modan for snapper. Use a lure if fish escape."},
        {100,"Fish inland in Hillsbrad or Ashenvale. Save catfish."},
        {150,"Try Stranglethorn or Arathi. Check for a rank upgrade before your cap."},
        {200,"Move to Feralas or the Tanaris coast. Keep a lure active in difficult waters."},
        {250,"Try Azshara or the Plaguelands. Return to easier water if catches slow down."}},
    {633,"Lockpicking","Rogue","Learn Pick Lock from your class trainer. Skill is limited to five times your level.",
        {1,"Use practice boxes on the ship near Ratchet for Horde or at Alther's Mill for Alliance."},
        {80,"Check the footlockers at Zoram Strand or Durnholde Keep."},
        {150,"Look for footlockers in Angor Fortress in the Badlands."},
        {200,"Search the Slag Pit in Searing Gorge. Pick pocket humanoids for extra boxes."},
        {250,"Try Tyr's Hand in the Eastern Plaguelands with care, or open suitable junkboxes."}},
}
L.professions=skills
local names,ids={},{}
for _,g in ipairs(skills) do ids[g[1]]=g names[g[2]]=g end
local function skillLines()
    local lines={}
    local function add(id,name,rank,cap)
        local g=ids[id] or names[name]
        if not g or type(rank)~="number" or rank<1 then return end
        local old=lines[g[1]]
        if not old or rank>old.rank or (rank==old.rank and not old.cap) then
            lines[g[1]]={name=name or g[2],rank=rank,cap=cap and cap>0 and cap or nil}
        end
    end
    local api=C_SkillInfo or {}
    local function modern(row,id)
        if row and not row.isHeader then
            add(ids[row.skillID] and row.skillID or row.parentSkillLineID or id,row.name,row.rank,row.maxRank)
        end
    end
    for id in pairs(ids) do modern(read(api.GetSkillLineInfoByID,id),id) end
    local count=read(api.GetNumSkillLines or GetNumSkillLines) or 0
    for i=1,math.min(count,300) do
        if api.GetSkillLineInfo then modern(read(api.GetSkillLineInfo,i))
        else
            local name,header,_,rank,_,_,cap=read(GetSkillLineInfo,i)
            if not header then add(nil,name,rank,cap) end
        end
    end
    local prof=L.questModule("QuestieProfessions")
    for id,v in pairs(prof and read(prof.GetPlayerProfessions,prof) or {}) do add(id,v[1],v[2]) end
    return lines
end
function L.skills(s)
    if not s.skills then s.skills=skillLines() end
    return s.skills
end
local difficulty={optimal=0,medium=1,easy=2,trivial=3}
local function materials(api,id,batch)
    local schema=read(api.GetRecipeSchematic,id,false)
    if not schema then return end
    local needs,order={},{}
    for _,slot in ipairs(schema.reagentSlotSchematics or {}) do
        if slot.required then
            local items=slot.reagents or {}
            local item=items[1] and items[1].itemID
            -- Do not count mutually exclusive reagents or currencies twice.
            if #items~=1 or not item or not slot.quantityRequired then return end
            if not needs[item] then order[#order+1]=item end
            needs[item]=(needs[item] or 0)+slot.quantityRequired*batch
        end
    end
    if #order==0 then return end
    local lines,missing={},0
    for _,item in ipairs(order) do
        local name=read(C_Item and C_Item.GetItemNameByID or GetItemInfo,item) or ("Item #"..item)
        local count=read(C_Item and C_Item.GetItemCount or GetItemCount,item,false)
        if type(count)~="number" then return end
        local short=math.max(0,needs[item]-count)
        missing=missing+short
        lines[#lines+1]=("%s  %d/%d"):format(name,count,needs[item])..(short>0 and (" · need "..short) or "")
    end
    return table.concat(lines,"\n"),missing
end
local function recipes(g,line,batch)
    local api=C_TradeSkillUI or {}
    local base=read(api.GetBaseProfessionInfo)
    if not base or (base.professionID~=g[1] and base.skillLineID~=g[1] and
        base.professionName~=line.name and base.professionName~=g[2]) then return end
    if read(api.IsTradeSkillLinked) or read(api.IsTradeSkillGuild) then return end
    local list={}
    for _,id in ipairs(read(api.GetAllRecipeIDs) or {}) do
        local r=read(api.GetRecipeInfo,id)
        if r and r.learned and r.name then
            local d=r.relativeDifficulty or r.difficulty
            if type(d)=="string" then d=difficulty[d:lower()] end
            if d==0 or d==1 or d==2 then
                local text,missing=materials(api,id,batch)
                list[#list+1]={name=r.name,difficulty=d,materials=text,missing=missing,id=id}
            end
        end
    end
    table.sort(list,function(a,b)
        if a.missing~=b.missing then return (a.missing or math.huge)<(b.missing or math.huge) end
        if a.difficulty~=b.difficulty then return a.difficulty<b.difficulty end
        return a.id<b.id
    end)
    return list
end
-- Only IDs and skill thresholds live here. Cache the current area's static
-- spawn hints, never a player trail or a claim that a node is up right now.
local sources={
    [186]={{1,1731},{65,1732},{125,1735},{175,2040},{245,324},{275,175404}},
    [182]={{1,1617},{1,1618},{15,1619},{50,1620},{70,1621},{85,1622},{115,1623},
        {125,1624},{150,2041},{185,2043},{230,142142},{260,176583},{270,176584},{280,176586},{290,176588}},
    [633]={{1,123330,123331,123333,178244,178246},{80,179486,179487,179488,179489,179490,179491},
        {150,179492,179494,179496},{250,179498}},
}
local lastPatch
local function gather(a,id,rank)
    local s=a.s
    if not sources[id] or rank<1 or not a.z or not a.db or not a.db.GetObject or not s.map or not s.x or not s.y then return end
    local area=read(a.z.GetAreaIdByUiMapId,a.z,s.map)
    if not area then return end
    local patch=lastPatch
    if not patch or patch.db~=a.db or patch.area~=area or patch.id~=id or patch.rank~=rank then
        patch={db=a.db,area=area,id=id,rank=rank}
        for _,group in ipairs(sources[id]) do
            if rank>=group[1] then
                for j=2,#group do
                    local obj=read(a.db.GetObject,a.db,group[j])
                    for _,point in ipairs(obj and obj.spawns and obj.spawns[area] or {}) do
                        local x,y=point[1],point[2]
                        if x and y and x>0 and y>0 and x<=100 and y<=100 then
                            patch[#patch+1]={map=s.map,x=x/100,y=y/100,name=obj.name,zone=s.zone}
                        end
                    end
                end
            end
        end
        lastPatch=patch
    end
    local list,from={},s
    for i=1,4 do
        local best,cost
        for _,p in ipairs(patch) do
            local leg=L.yards(s,from,p)
            if leg and leg>15 and (not cost or leg<cost) then
                local clear=true
                for _,prev in ipairs(list) do
                    if L.yards(s,prev.pin,p)<60 then clear=false break end
                end
                if clear then best,cost=p,leg end
            end
        end
        if not best then break end
        local key=("gather/%d/%.5f/%.5f"):format(s.map,best.x,best.y)
        list[i]=L.guideStop(key,best.name or "Gather",{pin=best,dist=L.yards(s,s,best)},"Check this possible spawn")
        from=best
    end
    return list
end
function L.professionGuide(s,g,batch)
    local line=L.skills(s)[g[1]]
    local rank=line and line.rank or 0
    local p={rank=rank,cap=line and line.cap,stage=5,nodes=gather(L.atlas(s),g[1],rank)}
    for i=5,#g do if rank>=g[i][1] then p.stage=i end end
    if g[1]==633 then
        p.cap=math.min(300,s.level*5)
        p.nextRank=rank>=p.cap and "Level up to raise the cap." or "Open non-grey locks."
    else
        local town=L.questModule("Townsfolk")
        local trainers=town and town.professionTrainers
        local nearest=L.guideNPC(L.atlas(s),trainers and trainers[g[1]])
        if nearest then p.trainer=L.guideStop("skill/"..g[1],nearest.pin.name,nearest,"Visit the "..g[2].." trainer") end
        local upgrade=({[75]={50,"Journeyman"},[150]={125,"Expert"},[225]={200,"Artisan"}})[p.cap]
        if not line then p.nextRank="Check your Skills window or learn Apprentice."
        elseif upgrade then
            p.nextRank=(rank>=upgrade[1] and "Check training for " or "At "..upgrade[1].." skill check ")..upgrade[2].."."
        elseif not p.cap then p.nextRank="Check the cap in your Skills window." end
        if line and g[3]~="Gather" and g[1]~=356 and rank<300 then p.recipes=recipes(g,line,batch or 1) end
    end
    if rank>=300 then p.nextRank="Skill goal reached." end
    return p
end
