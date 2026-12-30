-- Steam demo 4379410 / 26911277. Read-only, game thread only.
-- Paths from this build's JMAP, validated against player-turn commands.
local M={app="4379410",build="26911277"}
local function valid(o) return o and o:IsValid() end
local function array(a,limit)
    if not a then return nil end
    local n=#a
    if n<0 or n>limit then return nil end
    return n
end
local function code(x)
    if type(x)=="string" then return x end
    if x then return x:ToString() end
end
local function argNumber(v)
    local s=code(v)
    if type(s)=="string" and #s<=16 and (s:match("^%-?%d+$") or s:match("^%-?%d+%.%d+$")) then
        local n=tonumber(s)
        if n and math.abs(n)<1e10 then return n end
    end
end

-- The only native calls below are final, const, BlueprintPure attribute
-- accessors verified on this build. Never ask the game to resolve a command.
local function onlyDoubleExecute(actor,a)
    -- Check the current component, never loose passive objects left in the pool.
    local key=FName("OverClock")
    if not a:IsExistPassiveStack(key) then return false end
    local stack=a:GetPassiveStack(key)
    if not valid(stack) or stack.Owner~=actor then return false end
    local effect=stack.ExtendData
    return valid(effect) and effect:GetClass():GetFName():ToString()=="RecBattlePassiveExtendData_DoubleExecute"
end
local function attributes(actor,player)
    local a=actor.AttributeComponent
    if not valid(a) then return {} end
    local v={
        HP=a:GetAttrHP(), MaxHP=a:GetAttrHPMax(), Block=a:GetAttrBlock(),
        Barrier=a:GetAttrBarrier(), Dead=a:GetIsDead(),
        BuffTypes=a:GetPassiveTypeNum(true), DebuffTypes=a:GetPassiveTypeNum(false),
    }
    if player and v.BuffTypes==1 and v.DebuffTypes==0 then
        local ok,known=pcall(onlyDoubleExecute,actor,a)
        v.OnlyDoubleExecute=ok and known==true
    end
    return v
end

local function commandData(cmd,actor)
    if not valid(cmd) then return {Valid=false} end
    local data=cmd.DataSet
    local info={ID=code(data.CommandID),Valid=data.bAvailable,OwnerMatches=cmd.Owner==actor,Level=data.Level,
        Category=data.BattleCommandRow.Category,Double=cmd.bDoubleExecute,
        RandomChoices=array(cmd.RandomApplyEffectIndices,64),
        EffectCount=array(data.BattleCommandEffectRows,32)}
    local effects={}
    for i=1,info.EffectCount or 0 do
        local e=data.BattleCommandEffectRows[i]
        local row={Type=e.EffectType,Target=e.Target,Condition=e.ActivateCondition,
            Additive=e.AdditiveEffectType,ArgCount=array(e.EffectArgs,32)}
        for j=1,row.ArgCount or 0 do row["Arg"..j]=argNumber(e.EffectArgs[j]) end
        if row.ArgCount==2 then
            local s=code(e.EffectArgs[2])
            row.Default=code(e.EffectArgs[1])=="default"
            row.Integer=type(s)=="string" and #s<=7 and s:match("^[1-9]%d*$")~=nil
        end
        effects[i]=row
    end
    return info,effects
end

local function enemyData(actor)
    local values=attributes(actor)
    -- CommandQueue was empty in the demo during player selection. The
    -- owned Hand is where one or more announced commands actually reside.
    values.QueueLength=array(actor.CommandQueue,8)
    local pool=actor.BattleCommandPool
    local hand=valid(pool) and pool.Hand or nil
    values.Commands=array(hand,8)
    values.Intents=array(actor.NextActionData.DisplayData,8)
    local commands={}
    for i=1,values.Commands or 0 do
        local cmd=hand[i]
        local info,effects=commandData(cmd,actor)
        if valid(cmd) and values.Intents and i<=values.Intents then
            local icon=code(cmd.DataSet.BattleCommandExtendRow.NextActionIconID)
            local shown=code(actor.NextActionData.DisplayData[i].NextActionIconID)
            info.IconMatches=icon~=nil and icon~="None" and icon==shown
        end
        commands[i]={info=info,effects=effects or {}}
    end
    return values,commands
end

local function collect(out,prefix,data)
    for k,v in pairs(data) do
        if type(v)=="boolean" or (type(v)=="number" and math.abs(v)<1e12) then out[prefix..k]=v end
    end
end

-- Use the actors referenced by this battle. HUD duplicates and inactive
-- objects in FindAllOf are not a roster. No UObject is cached across ticks.
function M.sample(id)
    local instances=FindAllOf("RecordBattleInstance") or {}
    local battle
    for _,candidate in ipairs(instances) do
        if valid(candidate) and valid(candidate.BattleManagerComponent) then
            if battle then return nil,"multiple" end
            battle=candidate
        end
    end
    if not battle then return nil,"outside" end
    local manager=battle.BattleManagerComponent
    local servant=battle.Servant
    if manager.BattleInstance~=battle or not valid(servant) or manager.BattleServant~=servant then
        return nil,"transition"
    end
    local round=manager.RoundInfo
    local state={Stage=manager.CurrentBattleStage,Control=manager.CurrentControlState,
        PlayerTurn=round.IsPlayerTurn,Round=round.RoundNumber,Phase=round.PhaseNumber,
        Event=manager.bIsPlayingEvent,Drama=round.IsActiveDramaModeUI,
        Queued=array(manager.QueuedCommand.QueuedCommand,32)}
    local sample={state=state,manager=manager,player=servant,enemies={},rosterComplete=true}
    if state.Stage~=6 or state.PlayerTurn~=true then return sample end
    sample.playerStats=attributes(servant,true)
    -- Field encounters also list the player's Master. EnemyMaster is a
    -- different property, typed as RecBattleEnemyBase, and must still count.
    local master=battle.Master
    if not valid(master) then master=nil end
    local roster,hasPlayer={},false
    local count=array(battle.BattleCharacters,64)
    if not count then sample.rosterComplete=false; return sample end
    for i=1,count do
        local actor=battle.BattleCharacters[i]
        if not valid(actor) then sample.rosterComplete=false
        elseif actor==servant then hasPlayer=true
        elseif actor==master then state.MasterInRoster=true
        else roster[id(actor)]=true end
    end
    local seen={}
    for _,actor in ipairs(FindAllOf("RecBattleEnemyBase") or {}) do
        if valid(actor) then
            if actor==master then sample.rosterComplete=false end
            local n=id(actor)
            if roster[n] and not seen[n] then
                seen[n]=true
                local stats,commands=enemyData(actor)
                sample.enemies[#sample.enemies+1]={actor=actor,id=n,stats=stats,commands=commands}
            end
        end
    end
    if not hasPlayer then sample.rosterComplete=false end
    for n in pairs(roster) do if not seen[n] then sample.rosterComplete=false end end
    return sample
end

-- The command ID limits the supported effects. All damage comes from the
-- current command, including unequal multi-hit attacks, never from icon tier.
local attacks={
    EnDol01_00_MiddelAttackF_1={count=1,category=1},
    EnDol00_00_WeakAttackF_1={count=3,category=0},
    EnDol00_00_HeavyAttackF_1={count=3,category=0},
}
local function amount(n)
    return type(n)=="number" and n>=0 and n<=9999999 and n%1==0
end
local function live(a)
    return a.Dead==false and amount(a.HP) and a.HP>0 and amount(a.MaxHP) and a.HP<=a.MaxHP
end
local function attack(enemy)
    local a=enemy.stats
    if not live(a) or a.BuffTypes~=0 or a.DebuffTypes~=0 or a.QueueLength~=0
        or a.Commands~=1 or a.Intents~=1 or #enemy.commands~=1 then return end
    local command=enemy.commands[1]
    local c=command.info
    local spec=attacks[c.ID]
    if not spec or c.Level~=1 or c.Category~=spec.category or c.Valid~=true or c.Double~=false
        or c.OwnerMatches~=true or c.IconMatches~=true or c.RandomChoices~=0
        or c.EffectCount~=spec.count or #command.effects~=spec.count then return end
    local parts,sum={},0
    for i,e in ipairs(command.effects) do
        if e.Type~=1 or e.Target~=2 or e.Condition~=0 or e.Additive~=0 or e.ArgCount~=2
            or e.Default~=true or e.Integer~=true or not amount(e.Arg2) or e.Arg2==0 then return end
        sum=sum+e.Arg2
        parts[i]=math.floor(e.Arg2)
    end
    if amount(sum) then return math.floor(sum),parts end
end

-- Pure projection, with no game calls. Returning nil clears the entire HUD.
function M.project(sample)
    if not sample or sample.rosterComplete~=true then return end
    local t,p=sample.state,sample.playerStats
    if t.Stage~=6 or t.PlayerTurn~=true or (t.Control~=1 and t.Control~=2)
        or t.Queued~=0 or t.Drama~=false or t.Event~=false or t.Phase~=1
        or not amount(t.Round) or t.Round<1 or not p or not live(p) then return end
    local safe=p.DebuffTypes==0 and (p.BuffTypes==0 or (p.BuffTypes==1 and p.OnlyDoubleExecute==true))
    local f={hp=p.HP,maxHP=p.MaxHP,round=t.Round,rows={}}
    -- Block matched the servant's guard counter, including nonzero values.
    -- Barrier is a separate, unverified effect. Never add the two together.
    if p.Barrier==0 and amount(p.Block) then f.shield=math.floor(p.Block) end
    local sum,complete,used=0,true,{}
    for _,enemy in ipairs(sample.enemies) do
        local a=enemy.stats
        if not (a.Dead==true and a.HP==0) then
            if not amount(enemy.id) or enemy.id<1 or used[enemy.id] then return end
            used[enemy.id]=true
            local row={id=enemy.id,hp=amount(a.HP) and a.HP or nil}
            if safe then row.d,row.parts=attack(enemy) end
            if row.d then sum=sum+row.d else complete=false end
            f.rows[#f.rows+1]=row
        end
    end
    if #f.rows<1 or #f.rows>16 then return end
    table.sort(f.rows,function(a,b) return a.id<b.id end)
    if complete then
        f.total=sum
        if f.shield then
            f.blocked=math.min(f.shield,sum)
            f.net=sum-f.blocked
        end
    end
    return f
end

function M.capture(id,visit)
    local sample,reason=M.sample(id)
    if not sample then return reason end
    local head={}
    collect(head,"Turn.",sample.state)
    head["Turn.RosterComplete"]=sample.rosterComplete
    visit(sample.manager,head)
    if sample.playerStats then
        local data={}
        collect(data,"Attr.",sample.playerStats)
        visit(sample.player,data)
    end
    for _,enemy in ipairs(sample.enemies) do
        local data={}
        collect(data,"Attr.",enemy.stats)
        for j,cmd in ipairs(enemy.commands) do
            local prefix="Hand"..j.."."
            collect(data,prefix,cmd.info)
            for k,effect in ipairs(cmd.effects) do
                collect(data,prefix.."Effect"..k..".",effect)
            end
        end
        visit(enemy.actor,data)
    end
end
return M
