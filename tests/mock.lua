-- Lua 5.4, run from FER-Intent/: lua tests/mock.lua
-- Simulated objects only. Not the names or values of actual FER fields.
FER_TEST={app="42",build="100"}
local lines, keys, loop, profile, world
local function start(cfg)
    lines={}; keys={}; loop=nil; profile=cfg
    Key={F7=7,F8=8};ModifierKey={CONTROL=17}
    function print(line) if line:find("[FER1]",1,true) then lines[#lines+1]=line end end
    function RegisterKeyBind(key,mods,callback) assert(mods[1]==17); keys[key]=callback end
    function ExecuteInGameThread(callback) callback() end
    function LoopInGameThreadWithDelay(ms,callback) assert(ms==1250); loop=callback; return 12 end
    function CancelDelayedAction(handle) assert(handle==12);loop=nil end
    function FindAllOf(c) return world[c] end
    package.path="Mods/FERIntent/Scripts/?.lua;"..package.path
    package.loaded.fer_profile=profile or {confirmed=false}
    dofile("Mods/FERIntent/Scripts/main.lua")
end
local function named(k)
    return {GetFName=function() return {ToString=function() return k end} end,IsValid=function()return true end}
end
local function make(c,id,props,values)
    local cls=named(c)
    function cls:ForEachProperty(fn)
        for _,spec in ipairs(props) do
            local p=named(spec[1])
            function p:GetClass() return named(spec[2]) end
            fn(p)
        end
    end
    function cls:ForEachFunction(fn) fn(named("MockPreviewDamage")) end
    function cls:GetSuperStruct()return nil end
    local obj=values
    function obj:GetClass() return cls end
    function obj:IsValid()return true end
    function obj:GetFullName()return "/private/"..c.."/"..id end
    return obj
end
local function check(last)
    assert(lines[#lines]:find(last,1,true),lines[#lines].." expected: "..last)
end
local spec={{"IncomingDamage","IntProperty"},{"HitCount","IntProperty"},{"bActive","BoolProperty"},{"LastHit","IntProperty"},{"EnemyText","StrProperty"}}
local a=make("MockEnemy",1,spec,{IncomingDamage=6,HitCount=3,bActive=true,LastHit=74,EnemyText="never_export"})
local b=make("MockEnemy",2,spec,{IncomingDamage=8,HitCount=1,bActive=true})
local player=make("MockPlayerStatus",1,{{"Barrier","IntProperty"},{"HP","IntProperty"}},{Barrier=10,HP=50})
world={Actor={a,b,player},UserWidget={a},MockEnemy={a,b},MockPlayerStatus={player}}
local versions=dofile("Mods/FERIntent/Scripts/fer_build.lua")
local fakeManifest='"AppState"{ "appid" "42" "installdir" "Mock Demo" "buildid" "100" }'
assert(versions.parse(fakeManifest,"42","mock demo").build=="100")
assert(not versions.parse(fakeManifest,"41","Mock Demo"))
assert(not versions.parse(fakeManifest,"42","Different"))
assert(not versions.parse(fakeManifest:gsub("100","100x"),"42","Mock Demo"))
start({confirmed=true,app="42",build="99",enemy="MockEnemy",damage="IncomingDamage"})
assert(lines[1]:find("READY|discovery",1,true) and not loop)
keys[8]();check("UNBOUND");assert(not loop)
start(nil)
assert(lines[1]:find("READY|discovery",1,true) and not loop)
check("BUILD|42|100")
keys[8]();check("UNBOUND");assert(not loop)
keys[7]();check("E|1|3|0|0")
player.Barrier=16
keys[7]();check("E|2|3|0|0")
player.Barrier=0;player.HP=40;a.IncomingDamage=15;a.HitCount=1
keys[7]();check("E|3|3|0|0")
local text=table.concat(lines)
assert(not text:find("never_export") and not text:find("/private/"))
assert(text:find("P|MockEnemy|MockPreviewDamage|Function",1,true))
assert(text:find("V|MockEnemy|1|IncomingDamage=6",1,true))
if OUTPUT then local f=assert(io.open(OUTPUT,"w"));f:write(text);f:close() end
local config={confirmed=true,app="42",build="100",enemy="MockEnemy",damage="IncomingDamage",hits="HitCount",active="bActive",player="MockPlayerStatus",shield="Barrier"}
if PROFILE then config=dofile(PROFILE) end
a.IncomingDamage=6;a.HitCount=3;player.Barrier=10
start(config)
assert(loop);check("ON|auto")
loop();check("|10|1:6:3,2:8:1")
player.Barrier=16;loop();check("|16|1:6:3,2:8:1")
b.IncomingDamage=nil;loop();check("|16|1:6:3,2:?:?")
b.bActive=false;loop();check("|16|1:6:3|END")
config.known="IsCertain";loop();check("|16|1:?:?")
a.IsCertain=true;loop();check("|16|1:6:3|END");config.known=nil
a.HitCount=0;loop();check("|16|1:?:?")
a.HitCount=-1;loop();check("|16|1:?:?")
a.HitCount=3;a.IncomingDamage=6.5;loop();check("|16|1:?:?")
a.IncomingDamage=0;loop();check("|16|1:0:3")
world.MockPlayerStatus={player,player};loop();check("|?|1:0:3")
world.MockEnemy={};loop();check("|?|-")
keys[8]();check("OFF");assert(not loop)
world.MockEnemy={a};a.Next={Damage=12}
start({confirmed=true,app="42",build="100",enemy="MockEnemy",damage="Next.Damage"})
assert(loop);check("ON|auto");loop();check("|?|1:12:1")
keys[8]();check("OFF")
io.write("Lua mock discovery, privacy, changes, fail-closed reads and timer passed.\n")
