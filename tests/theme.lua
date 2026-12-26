local L={}
assert(loadfile("addon/Theme.lua"))("ForeverLantern",L)
local T=L.theme
local function lum(c)
    local function channel(v)
        return v<=.04045 and v/12.92 or ((v+.055)/1.055)^2.4
    end
    return .2126*channel(c[1])+.7152*channel(c[2])+.0722*channel(c[3])
end
local heading,accent=T.colors.heading,T.colors.accent
local function check(db)
    T.apply(db)
    assert(T.colors.heading==heading and T.colors.accent==accent)
    for _,text in ipairs({heading,accent}) do
        for _,surface in ipairs({T.colors.background,T.colors.button,T.colors.row}) do
            assert((lum(text)+.05)/(lum(surface)+.05)>=4.5)
        end
    end
end
for _,name in ipairs(T.names) do check({theme=name}) end
local custom={heading={0,0,0},accent={0,0,.1},background={1,1,1},button={1,.8,1}}
check({theme="Custom",customColors=custom})
assert(custom.heading[1]==0 and custom.background[1]==1)
check({theme="Custom",customColors={accent={3,0},button="invalid"}})
check({theme="Unknown"})
assert(heading[1]==1 and heading[2]==.79 and accent[1]==.45)
local saved=T.copy({theme="Emerald"})
saved.heading[1]=0
assert(T.copy({theme="Emerald"}).heading[1]~=0)
print("PASS · palette contrast on opaque surfaces, saved colors, fallback and preset isolation")
