-- Synthetic objects shaped like the locally observed reflection declarations.
-- Values are fabricated test inputs. No client or user profile is needed.
local path="Mods/FERIntent/Scripts/"
package.path=path.."?.lua;"..package.path
local record=require("fer_record")
local function actor(id)
    local o={id=id}
    function o:IsValid() return not self.invalid end
    return o
end
local function stats(hp,block)
    local a=actor(100)
    function a:GetAttrHP() return hp end
    function a:GetAttrHPMax() return 99 end
    function a:GetAttrBlock() return block end
    function a:GetAttrBarrier() return 0 end
    function a:GetIsDead() return hp<=0 end
    function a:GetPassiveTypeNum(buff) return buff and 1 or 0 end
    return a
end
local function makeEnemy(id)
    local o=actor(id)
    o.AttributeComponent=stats(31,0)
    o.NextActionData={DisplayData={{NextActionIconID="FakeIcon"}}}
    local cmd=actor(id+100)
    cmd.Owner=o
    cmd.RandomApplyEffectIndices={}
    cmd.bDoubleExecute=false
    cmd.DataSet={bAvailable=true,Level=1,BattleCommandRow={Category=1},BattleCommandExtendRow={NextActionIconID="FakeIcon"},BattleCommandEffectRows={
        {EffectType=1,Target=2,ActivateCondition=0,AdditiveEffectType=0,EffectArgs={
            {ToString=function() return "21" end},"2","default","-1.25", "private", "1e4"}},
        {EffectType=9,Target=1,ActivateCondition=3,AdditiveEffectType=1,EffectArgs={}},
    }}
    o.CommandQueue={}
    o.BattleCommandPool=actor(id+200)
    o.BattleCommandPool.Hand={cmd}
    return o
end
local a,b,pooled=makeEnemy(7),makeEnemy(8),makeEnemy(9)
local manager,game,player=actor(1),actor(2),actor(3)
manager.CurrentControlState=1
manager.CurrentBattleStage=6
manager.RoundInfo={RoundNumber=2,PhaseNumber=1,IsPlayerTurn=true,IsActiveDramaModeUI=false}
manager.QueuedCommand={QueuedCommand={}}
manager.bIsPlayingEvent=false
manager.BattleInstance=game
manager.BattleServant=player
player.AttributeComponent=stats(40,17)
game.Servant=player
game.BattleManagerComponent=manager
game.BattleCharacters={player,a,b}
local world={RecordBattleInstance={game},RecBattleEnemyBase={a,a,pooled,b}}
function FindAllOf(name) return world[name] end
local function id(o) return o.id end
local function read()
    local result={}
    record.capture(id,function(o,data)
        assert(not result[o.id])
        result[o.id]=data
        for _,v in pairs(data) do assert(type(v)=="number" or type(v)=="boolean") end
    end)
    return result
end
local r=read()
assert(r[1]["Turn.PlayerTurn"] and r[1]["Turn.Stage"]==6 and r[1]["Turn.Round"]==2)
assert(r[3]["Attr.Block"]==17 and r[3]["Attr.HP"]==40 and r[3]["Attr.BuffTypes"]==1)
assert(r[7] and r[8] and not r[9])
assert(r[7]["Hand1.Effect1.Arg1"]==21 and r[7]["Hand1.Effect1.Arg2"]==2)
assert(not r[7]["Hand1.Effect1.Arg3"] and r[7]["Hand1.Effect1.Arg4"]==-1.25)
assert(not r[7]["Hand1.Effect1.Arg5"] and not r[7]["Hand1.Effect1.Arg6"])
assert(r[7]["Hand1.Effect2.Condition"]==3 and r[7]["Hand1.OwnerMatches"]==true)
a.BattleCommandPool.Hand[1].Owner=b
assert(read()[7]["Hand1.OwnerMatches"]==false)
local cmd=a.BattleCommandPool.Hand[1]
for i=2,9 do a.BattleCommandPool.Hand[i]=cmd end
assert(not read()[7]["Attr.Commands"] and not read()[7]["Hand1.Effect1.Arg1"])
a.BattleCommandPool.Hand={}
assert(read()[7]["Attr.Commands"]==0 and not read()[7]["Hand1.Effect1.Arg1"])
b.invalid=true
assert(not read()[8])
manager.CurrentBattleStage=9
assert(not read()[7] and not read()[3])
manager.CurrentBattleStage=6
manager.RoundInfo.IsPlayerTurn=false
assert(not read()[7])
manager.BattleServant=a
assert(not record.sample(id))
world.RecordBattleInstance={game,game}
assert(select(2,record.sample(id))=="multiple")
world.RecordBattleInstance={}
assert(select(2,record.sample(id))=="outside")
-- Integration through the real key handler. The installed Lua profile is not loaded.
world.RecordBattleInstance={game}
manager.BattleServant=player
manager.RoundInfo.IsPlayerTurn=true
cmd.Owner=a
a.BattleCommandPool.Hand={cmd}
local function decorate(obj,cls)
    local c={IsValid=function()return true end,ForEachProperty=function()end,ForEachFunction=function()end,GetSuperStruct=function()end}
    function c:GetFName() return {ToString=function() return cls end} end
    function obj:GetClass() return c end
    function obj:GetFullName()return "/local/secret/"..self.id end
end
decorate(a,"MockUnit")
decorate(manager,"MockBattleManager")
decorate(player,"MockServant")
decorate(b,"MockRetired")
decorate(pooled,"MockPooled")
local log,hotkeys={},{}
FER_TEST={app=record.app,build=record.build}
Key={F7=7,F8=8}
ModifierKey={CONTROL=17}
function print(line) if line:find("[FER1]",1,true) then log[#log+1]=line end end
function RegisterKeyBind(k,mods,fn)hotkeys[k]=fn end
function ExecuteInGameThread(fn)fn()end
package.loaded.fer_profile={confirmed=false}
dofile(path.."main.lua")
hotkeys[7]()
local frame=table.concat(log)
assert(frame:find("E|1|3|0|0",1,true),frame)
assert(frame:find("Hand1.Effect1.Arg1=21",1,true))
assert(frame:find("Attr.Block=17",1,true))
assert(not frame:find("private") and not frame:find("secret") and not frame:find("MockPooled"))
hotkeys[8]()
assert(log[#log]:find("UNBOUND",1,true))
io.write("Record typed observations, owner, roster, array bounds, privacy and phase tests passed.\n")

-- Sanitized shapes from the demo. The changed numeric arguments below
-- deliberately differ from the observed values to detect hard-coded tiers.
local function health(hp)
    local attr=stats(hp,0)
    function attr:GetPassiveTypeNum()return 0 end
    return attr
end
local function setAttack(o,name,category,parts)
    o.invalid=false
    o.AttributeComponent=health(32)
    local data=o.BattleCommandPool.Hand[1].DataSet
    data.CommandID={ToString=function()return name end}
    data.BattleCommandRow.Category=category
    data.BattleCommandEffectRows={}
    for i,n in ipairs(parts) do
        data.BattleCommandEffectRows[i]={EffectType=1,Target=2,ActivateCondition=0,AdditiveEffectType=0,
            EffectArgs={"default",tostring(n)}}
    end
end
local function view()return record.project(record.sample(id))end
local single="EnDol01_00_MiddelAttackF_1"
local weak="EnDol00_00_WeakAttackF_1"
local heavy="EnDol00_00_HeavyAttackF_1"
player.AttributeComponent=health(80)
setAttack(a,single,1,{12})
setAttack(b,weak,0,{2,1,3})
local c=makeEnemy(10)
decorate(c,"AnotherEnemy")
setAttack(c,weak,0,{2,1,3})
game.BattleCharacters={player,a,b,c}
world.RecBattleEnemyBase={b,pooled,c,a,a}
local f=view()
assert(f.total==24 and f.shield==0 and f.blocked==0 and f.net==24)
assert(#f.rows==3 and f.rows[2].id==8 and table.concat(f.rows[2].parts,"+")== "2+1+3")
-- In field encounters the player's Master occupies a roster slot, unlike
-- the opening fight. Only the exact friendly reference can be excluded.
local master=actor(20)
game.Master=master
game.EnemyMaster=b
game.BattleCharacters={master,a,player,b,c}
assert(view().total==24 and #view().rows==3)
local observation=read()[1]
assert(observation["Turn.MasterInRoster"] and observation["Turn.RosterComplete"])
game.BattleCharacters[1]=actor(21)
assert(not view() and not read()[1]["Turn.RosterComplete"])
game.BattleCharacters[1]=master
master.invalid=true;assert(not view());master.invalid=nil
game.Master=b;game.BattleCharacters={player,a,b,c}
assert(not view(),"a conflicting master reference must not hide an enemy")
game.Master=nil;game.EnemyMaster=nil
-- The same guard pool is consumed once, even for unequal multi-hit attacks.
local guard,barrier=5,0
function player.AttributeComponent:GetAttrBlock()return guard end
function player.AttributeComponent:GetAttrBarrier()return barrier end
f=view()
assert(f.total==24 and f.shield==5 and f.blocked==5 and f.net==19)
for _,n in ipairs({21,24,37}) do
    guard=n;f=view()
    assert(f.shield==n and f.blocked==math.min(24,n) and f.net==math.max(0,24-n))
end
for _,n in ipairs({-1,0.5,10000000,"5",false}) do
    guard=n;f=view()
    assert(f.total==24 and not f.shield and not f.net and not f.blocked)
end
guard=nil;assert(not view().shield)
guard=5;barrier=2;assert(not view().shield and not view().net)
barrier=nil;assert(not view().shield)
player.AttributeComponent=health(80)
manager.CurrentControlState=2
setAttack(b,heavy,0,{3,3,6})
setAttack(c,heavy,0,{3,3,6})
assert(view().net==36)
c.AttributeComponent=health(0)
assert(view().net==24 and #view().rows==2)
setAttack(b,weak,0,{2,1,3})
assert(view().net==18)
setAttack(b,weak,0,{1,7,5})
assert(view().net==25)
local function unknown()
    local s=view()
    assert(s.total==nil and s.net==nil and s.rows[1].d==12 and s.rows[2].d==nil)
end
local bc=b.BattleCommandPool.Hand[1]
local effect=bc.DataSet.BattleCommandEffectRows[1]
for _,args in ipairs({{"default","0"},{"default","1.0"},{"other","1"},{"default","-1"},
    {"default","2","3"},{"default",""},{"default","1e4"},{"default","99999999"}}) do
    effect.EffectArgs=args;unknown()
end
effect.EffectArgs={"default","1"}
for k,v in pairs({EffectType=11,Target=1,ActivateCondition=1,AdditiveEffectType=2}) do
    local old=effect[k];effect[k]=v;unknown();effect[k]=old
end
bc.Owner=a;unknown();bc.Owner=b
bc.RandomApplyEffectIndices={0};unknown();bc.RandomApplyEffectIndices={}
bc.bDoubleExecute=true;unknown();bc.bDoubleExecute=false
b.CommandQueue={cmd};unknown();b.CommandQueue={}
b.NextActionData.DisplayData[1].NextActionIconID="Changed";unknown()
b.NextActionData.DisplayData[1].NextActionIconID="FakeIcon"
setAttack(b,"Unverified",0,{2,1,3});unknown()
setAttack(b,weak,0,{2,1,3})
function b.AttributeComponent:GetPassiveTypeNum(buff)return buff and 1 or 0 end
unknown()
function player.AttributeComponent:GetPassiveTypeNum(buff)return buff and 0 or 1 end
assert(not view().rows[1].d)
player.AttributeComponent=health(32)
b.AttributeComponent=health(0)
assert(#view().rows==1 and view().net==12)
function player.AttributeComponent:GetAttrBarrier() return 3 end
assert(view().total==12 and not view().net and not view().shield)
player.AttributeComponent=health(32)
function player.AttributeComponent:GetAttrBlock() return 6 end
assert(view().total==12 and view().shield==6 and view().blocked==6 and view().net==6)
-- A player passive or an unfamiliar command can conceal incoming damage
-- without concealing the actual shield. This also exercises the field roster.
game.Master=master;game.BattleCharacters={master,player,a,b,c}
player.AttributeComponent=stats(92,5)
f=view()
assert(f.shield==5 and not f.total and not f.net and not f.blocked and not f.rows[1].d)
-- Same-turn guard change with a debuff and an AddCommand effect: the
-- numeric argument is not an attack. Keep the shield, but never show 0 HP loss.
setAttack(a,"Unverified",0,{1})
local special=a.BattleCommandPool.Hand[1].DataSet.BattleCommandEffectRows[1]
special.EffectType=16
special.EffectArgs={"unrelated","1","a","b","c","d"}
local function fieldView(n)
    player.AttributeComponent=stats(77,n)
    function player.AttributeComponent:GetPassiveTypeNum() return 1 end
    local result=view()
    assert(result.hp==77 and result.shield==n and #result.rows==1)
    assert(not result.rows[1].d and not result.net and not result.blocked and not result.total)
end
manager.CurrentControlState=1;fieldView(0)
manager.CurrentControlState=2;fieldView(16);fieldView(26)
manager.CurrentControlState=10;assert(not view())
manager.CurrentControlState=2
player.AttributeComponent=health(92)
function player.AttributeComponent:GetAttrBlock() return 21 end
setAttack(a,"Unverified",1,{13})
f=view()
assert(f.shield==21 and not f.net and not f.total and not f.blocked)
setAttack(a,single,1,{12})
game.Master=nil;game.BattleCharacters={player,a,b,c}
player.AttributeComponent=health(32)
manager.CurrentBattleStage=9;assert(not view());manager.CurrentBattleStage=6
manager.RoundInfo.IsPlayerTurn=false;assert(not view());manager.RoundInfo.IsPlayerTurn=true
manager.bIsPlayingEvent=true;assert(not view());manager.bIsPlayingEvent=false
manager.QueuedCommand.QueuedCommand={cmd};assert(not view());manager.QueuedCommand.QueuedCommand={}
manager.CurrentControlState=18;assert(not view());manager.CurrentControlState=1
game.BattleCharacters[5]=actor(99);assert(not view());game.BattleCharacters[5]=nil
-- Exercise both the observed build and a changed manifest with the real profile.
local timer,lastHUD
local failStart=false
function LoopInGameThreadWithDelay(ms,fn)
    assert(not timer and ms==500)
    if failStart then error("timer unavailable") end
    timer=fn;return 123
end
function CancelDelayedAction(h) assert(timer and h==123);timer=nil end
package.loaded.fer_profile=dofile(path.."fer_profile.lua")
package.loaded.fer_hud={update=function(f)lastHUD=f end}
log={}
dofile(path.."main.lua")
assert(log[1]:find("READY|bound",1,true))
assert(log[2]:find("BUILD|4379410|26911277",1,true))
assert(timer and #log==3 and log[3]:find("ON|auto",1,true) and not lastHUD)
timer()
assert(lastHUD.net==12)
assert(timer and log[#log]:match("L|1|%d+|0|%d+:12:1|END"))
assert(log[#log-1]:match("D|1|2|32|%d+:32:12|END"))
game.Master=master;game.BattleCharacters={master,player,a,b,c}
decorate(master,"MockMaster")
function player.AttributeComponent:GetAttrBlock() return 5 end
timer()
assert(lastHUD.shield==5 and lastHUD.net==7 and log[#log]:match("|5|%d+:12:1|END"))
player.AttributeComponent=stats(32,5)
timer()
assert(lastHUD.shield==5 and not lastHUD.net and log[#log]:match("|5|%d+:%?:%?|END"))
game.Master=nil;game.BattleCharacters={player,a,b,c}
player.AttributeComponent=health(32)
setAttack(b,weak,0,{2,1,3})
timer();assert(log[#log-1]:find(":2+1+3",1,true))
local old=timer
manager.CurrentControlState=6;timer();assert(log[#log]:find("|?|-|END",1,true))
local count=#log
for i=1,120 do timer() end
assert(not lastHUD and #log==count)
manager.CurrentControlState=1;timer();assert(lastHUD.net==18)
hotkeys[8]();old();assert(not timer and not lastHUD and log[#log]:find("OFF"))
hotkeys[8]()
assert(timer and lastHUD.net==18 and log[#log-2]:find("ON|manual",1,true))
count=#log;old();assert(#log==count,"a cancelled callback emitted another frame")
hotkeys[8]();assert(not timer and not lastHUD)
-- An explicit off lasts only until the next load, including an early
-- keypress before the very first scheduled game-thread tick.
log={};dofile(path.."main.lua")
assert(timer and log[3]:find("ON|auto",1,true))
old=timer;hotkeys[8]();old();assert(not timer and #log==4 and log[4]:find("OFF"))
hotkeys[8]();assert(timer and lastHUD.net==18)
hotkeys[8]();assert(not timer and not lastHUD)
-- Starting the timer can fail on an unsupported loader. Keep F8 usable.
log={};failStart=true;dofile(path.."main.lua")
assert(not timer and log[#log]:find("ERROR"))
failStart=false;hotkeys[8]();assert(timer and lastHUD.net==18)
hotkeys[8]();assert(not timer)
FER_TEST.build="1";log={}
dofile(path.."main.lua")
assert(not timer and #log==2)
hotkeys[8]();assert(log[1]:find("READY|discovery",1,true) and not timer)
io.write("Automatic start, idle suppression, F8 off/on, reload and cancelled callbacks passed.\n")
io.write("Friendly Master, mixed rosters, guard absorption and unknown effects passed.\n")
io.write("Demo forecast, uneven hits, death, unknown actions, guard, real profile and live frames passed.\n")
