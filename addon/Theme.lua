-- Only the four editable colors are saved. Derived colors and widget
-- references stay in memory, separate from character data.
local _,L=...
local T={names={"Lantern","Emerald","Frost","Horde","Alliance","Arcane","Minimal","Custom"}}
L.theme=T
local function rgb(hex)
    return {math.floor(hex/65536)/255,math.floor(hex/256)%256/255,hex%256/255}
end
local function palette(bg,button,heading,accent)
    return {background=rgb(bg),button=rgb(button),heading=rgb(heading),accent=rgb(accent)}
end
local presets={
    Lantern={background={.034,.059,.084},button={.12,.19,.22},heading={1,.79,.43},accent={.45,.91,.80}},
    Emerald=palette(0x080f0c,0x153326,0xb7f581,0x63efaa),
    Frost=palette(0x071325,0x162f4a,0xe2f8ff,0x81d8ff),
    Horde=palette(0x1b090b,0x501b20,0xffcf68,0xff9183),
    Alliance=palette(0x08142b,0x173568,0xffd479,0x92caff),
    Arcane=palette(0x150d23,0x372350,0xe6baff,0xbfb1ff),
    Minimal=palette(0x101010,0x303030,0xffffff,0xdddddd),
}
function T.name(db)
    return (presets[db.theme] or db.theme=="Custom") and db.theme or "Lantern"
end
local function valid(c)
    if type(c)~="table" then return false end
    for i=1,3 do
        if type(c[i])~="number" or not (c[i]>=0 and c[i]<=1) then return false end
    end
    return true
end
function T.copy(db,name)
    name=name or T.name(db)
    local source=presets[name] or db.customColors
    local result={}
    for role,base in pairs(presets.Lantern) do
        local c=type(source)=="table" and source[role]
        if not valid(c) then c=base end
        result[role]={c[1],c[2],c[3]}
    end
    return result
end
local function mix(a,b,t)
    return {a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t,a[3]+(b[3]-a[3])*t}
end
local function linear(v)
    return v<=.04045 and v/12.92 or ((v+.055)/1.055)^2.4
end
local function luminance(c)
    return .2126*linear(c[1])+.7152*linear(c[2])+.0722*linear(c[3])
end
-- Keep the dark surfaces readable with fixed warning and upgrade colors.
-- Preserve the actual picker values when adjusting display contrast.
local function bound(c,target,lighten)
    if (luminance(c)>=target)==lighten then return c end
    local toward=lighten and {1,1,1} or {0,0,0}
    local lo,hi=0,1
    for i=1,10 do
        local t=(lo+hi)/2
        if (luminance(mix(c,toward,t))>=target)==lighten then hi=t else lo=t end
    end
    return mix(c,toward,hi)
end
local function colors(db)
    local c=T.copy(db)
    c.background=bound(c.background,.022,false)
    c.button=bound(c.button,.045,false)
    local minimum=(math.max(luminance(c.background),luminance(c.button))+.05)*4.5-.05
    c.heading=bound(c.heading,minimum,true)
    c.accent=bound(c.accent,minimum,true)
    if T.name(db)=="Lantern" then
        c.edge,c.row,c.rule,c.thumb,c.progress={.81,.56,.22},{.08,.14,.17},{.19,.28,.31},{.32,.65,.59},{.23,.78,.67}
    else
        c.edge=c.heading
        c.row=mix(c.background,c.button,.6)
        c.rule=mix(c.button,c.accent,.19)
        c.thumb=mix(c.button,c.accent,.65)
        c.progress=c.accent
    end
    return c
end

-- Maintain stable color references for existing labels, hidden panels and
-- recycled list rows. Repaint on a theme change, never on a frame ticker.
local texts,fills={},{}
T.colors=colors({})
function T.text(widget,c)
    texts[widget]=c
    widget:SetTextColor(unpack(c))
end
function T.fill(widget,c)
    fills[widget]=c
    widget:SetColorTexture(c[1],c[2],c[3],1)
end
function T.apply(db)
    for role,c in pairs(colors(db)) do
        local dest=T.colors[role]
        dest[1],dest[2],dest[3]=unpack(c)
    end
    for widget,c in pairs(texts) do widget:SetTextColor(unpack(c)) end
    for widget,c in pairs(fills) do widget:SetColorTexture(c[1],c[2],c[3],1) end
end
