-- FER Intent | UE4SS v4.0 Lua | No game-state writes or combat calls.
-- Only use on your local game. F7/F8 require Ctrl. See README.
local loaded, profile = pcall(require, "fer_profile")
if not loaded or type(profile) ~= "table" then profile = {confirmed=false} end

-- Keep a separate log next to enabled.txt. If Windows denies access or
-- the script path is unavailable, the same records go to UE4SS.log.
local logPath, modDir, batch
pcall(function()
    local path=package.searchpath("fer_profile",package.path)
    if not path and debug and debug.getinfo then
        local source=debug.getinfo(1,"S").source
        path=source:match("^@(.*/)main%.lua$") or source:match("^@(.+\\)main%.lua$")
        if path then path=path.."fer_profile.lua" end
    end
    if not path then return end
    path=path:gsub("\\","/")
    local dir=path:match("^(.*FERIntent/)[Ss]cripts/fer_profile%.lua$")
    modDir=dir
    if dir and not _G.FER_TEST then logPath=dir.."FER-Intent.log" end
end)
local buildReader=require("fer_build")
local current
if type(_G.FER_TEST)=="table" then
    current=_G.FER_TEST
else
    local ok,result=pcall(buildReader.detect,modDir,profile.app or "4379410")
    if ok then current=result end
end
local compatible=buildReader.matches(profile,current)
local record=require("fer_record")
local demoBuild=buildReader.matches(record,current)
local useRecord=profile.adapter=="record" and demoBuild
if (profile.app or profile.build or profile.confirmed) and not compatible then
    -- Never apply field paths from another build, even when investigating.
    profile={confirmed=false}
end
local function writeLog(text)
    if logPath then
        local ok=pcall(function()
            local file=assert(io.open(logPath,"a"))
            local wrote=file:write(text)
            local closed=file:close()
            assert(wrote and closed)
        end)
        if ok then return end
        logPath=nil
    end
    for line in text:gmatch("[^\n]+") do print(line.."\n") end
end
local function emit(...)
    local parts = {...}
    for i=1,#parts do
        parts[i] = tostring(parts[i]):gsub("[|%c]", "_")
    end
    local line="[FER1] " .. table.concat(parts, "|") .. "\n"
    if batch then batch[#batch+1]=line else writeLog(line) end
end
local function nameOf(x) return x:GetFName():ToString() end
local function matches(s, keys)
    s = s:lower()
    for _,k in ipairs(keys) do if s:find(k,1,true) then return true end end
    return false
end
local function symbol(s)
    return type(s) == "string" and #s <= 180 and s:match("^[%a_][%w_]*$") ~= nil
end
local function fieldPath(s)
    if type(s)~="string" or #s>360 or s:match("^%.") or s:match("%.$") or s:find("..",1,true) then return false end
    local n=0
    for segment in s:gmatch("[^.]+") do
        if not symbol(segment) then return false end
        n=n+1
    end
    return n>0 and n<=4
end
local function scalar(obj, key)
    if not fieldPath(key) then return nil end
    local ok, value = pcall(function()
        local cur = obj
        for k in key:gmatch("[^.]+") do cur = cur[k] end
        return cur
    end)
    if not ok then return nil end
    if type(value)=="boolean" or (type(value)=="number" and math.abs(value)<1e12) then return value end
end
local function whole(n, cap)
    return type(n)=="number" and n>=0 and n<=cap and n%1==0
end
local bound=profile.confirmed==true and compatible and (useRecord or
    (profile.adapter==nil and symbol(profile.enemy) and fieldPath(profile.damage)))
local hud
if bound and useRecord and profile.nativeHud then
    local ok,module=pcall(require,"fer_hud")
    if ok then hud=module else print("[FERIntent] HUD unavailable. Log only.\n") end
end

local classKeys={"actioncue","actionicon","damageinfo","foretell","attackinfo","battlesign","enmaction","enmstatus","battle","enemy","monster","foe","intent","attack","damage","combat","opponent","servant","combatant","fighter","boss","btl","btlen","btlui","battler","turnmanager","btlchara","battlesign","barrier","playerstatus","playerside","playerparam","playerstate","characterstatus","targetinfo","gamestate","gameinstance"}
local fieldKeys={"cue","indicator","forecast","times","damage","dmg","attack","atk","power","hit","combo","repeat","count","times","num","multi","intent","sign","predict","forecast","expect","estimate","preview","incoming","action","plan","next","command","skill","target","enemy","turn","buff","debuff","status","effect","guard","shield","barrier","block","defense","defence","hp","health","alive","dead","valid","active","ready","visible","phase","result","param","state","value","cost","order","sequence","rate","level","critical","weak","strong","selected","chosen","index","amount","total","player","servant","chara","current","cancel","enabled","limit","stun","evade","dodge","avoid","absorb","invinc","resist","reduce","card"}
local skipSupers={Object=true,Actor=true,ActorComponent=true,SceneComponent=true,Widget=true,UserWidget=true,Pawn=true,Character=true,PlayerController=true,Controller=true,GameInstance=true}
local allowedTypes={IntProperty=true,Int8Property=true,Int16Property=true,Int64Property=true,UInt16Property=true,UInt32Property=true,UInt64Property=true,FloatProperty=true,DoubleProperty=true,BoolProperty=true,EnumProperty=true,ByteProperty=true}
local ids, nextId, seq = {},0,0
local function objectId(obj)
    -- Full paths stay in memory and are never written to the report.
    local key=obj:GetFullName()
    if not ids[key] then nextId=nextId+1; ids[key]=nextId end
    return ids[key]
end
local function describe(cls, cname)
    local fields, seen = {},{}
    for depth=1,8 do
        if not cls or not cls:IsValid() or skipSupers[nameOf(cls)] then break end
        cls:ForEachProperty(function(p)
            local n=nameOf(p)
            if symbol(n) and not seen[n] and matches(n,fieldKeys) and #fields<80 then
                seen[n]=true
                local t=nameOf(p:GetClass())
                fields[#fields+1]={key=n,kind=t,read=allowedTypes[t]}
            end
        end)
        cls:ForEachFunction(function(f)
            local n=nameOf(f)
            if symbol(n) and matches(n,fieldKeys) and not seen[n] and #fields<100 then
                seen[n]=true
                fields[#fields+1]={key=n,kind="Function"}
            end
        end)
        cls=cls:GetSuperStruct()
    end
    for _,key in ipairs((profile.extraFields or {})[cname] or {}) do
        if fieldPath(key) and not seen[key] then fields[#fields+1]={key=key,kind="Custom",read=true} end
    end
    return fields
end
local function newFrame() seq=seq+1; return seq end
local function capture()
    local token=newFrame()
    batch={}
    emit("S",token)
    local roots={"UserWidget","Actor","ActorComponent","GameInstance","GameInstanceSubsystem"}
    local extra={}
    for _,k in ipairs(profile.extraClasses or {}) do
        if symbol(k) and #roots<18 and k~="Object" then
            table.insert(roots,1,k)
            extra[k]=true
        end
    end
    local desc,seen,counts,reported = {},{},{},{}
    local amount, errors, cut, lines=0,0,0,0
    local function visit(obj,observed)
        if not obj:IsValid() then return end
        local cls=obj:GetClass()
        local cn=nameOf(cls)
        if not symbol(cn) or not (observed or extra[cn] or matches(cn,classKeys)) then return end
        local id=objectId(obj)
        if seen[id] then return end
        seen[id]=true
        counts[cn]=(counts[cn] or 0)+1
        if counts[cn]>18 or amount>=240 or lines>=3200 then cut=cut+1; return end
        if not desc[cn] then
            desc[cn]=describe(cls,cn)
            reported[cn]={}
            for _,p in ipairs(desc[cn]) do
                emit("P",cn,p.key,p.kind)
                reported[cn][p.key]=true
                lines=lines+1
            end
        end
        local data={}
        for _,p in ipairs(desc[cn]) do
            if p.read then
                local v=scalar(obj,p.key)
                if v~=nil then data[#data+1]=p.key.."="..tostring(v) end
            end
        end
        if observed then
            local names={}
            for k in pairs(observed) do if fieldPath(k) then names[#names+1]=k end end
            table.sort(names)
            for i,k in ipairs(names) do
                if i>180 or lines>=3200 then cut=cut+1; break end
                if not reported[cn][k] then
                    emit("P",cn,k,"Observation")
                    reported[cn][k]=true
                    lines=lines+1
                end
                data[#data+1]=k.."="..tostring(observed[k])
            end
        end
        emit("V",cn,id,table.concat(data,","))
        amount=amount+1
        lines=lines+1
    end
    if demoBuild then
        local success,reason=pcall(record.capture,objectId,visit)
        if not success then
            errors=errors+1
            print("[FERIntent] Record observation failed, continuing discovery.\n")
        elseif reason then
            print("[FERIntent] No actionable battle ("..reason..").\n")
        end
    end
    for _,k in ipairs(roots) do
        local ok,objs=pcall(FindAllOf,k)
        if not ok then errors=errors+1
        elseif objs then
            for _,obj in ipairs(objs) do
                local success=pcall(visit,obj)
                if not success then errors=errors+1 end
            end
        end
    end
    emit("E",token,amount,errors,cut)
    local content=table.concat(batch)
    batch=nil
    writeLog(content)
    print("[FERIntent] Snapshot "..token.." | candidates "..amount.." | errors "..errors.." | omitted "..cut.."\n")
end

-- The live reader accepts ONLY explicitly selected fields. Damage must be
-- final incoming damage BEFORE barrier and AFTER other applicable effects.
local function readFrame()
    if useRecord then
        local f=record.project(record.sample(objectId))
        if not f then return "?","-" end
        local rows,details={},{}
        for i,r in ipairs(f.rows) do
            rows[i]=r.id..":"..(r.d and r.d..":1" or "?:?")
            details[i]=r.id..":"..(r.hp or "?")..":"..(r.parts and table.concat(r.parts,"+") or "?")
        end
        return f.shield or "?",table.concat(rows,","),f,table.concat(details,",")
    end
    local p=profile
    local cache={}
    local function instances(c)
        if not symbol(c) or c=="Object" then error("class") end
        if not cache[c] then
            local list={}
            for _,o in ipairs(FindAllOf(c) or {}) do
                if o:IsValid() and nameOf(o:GetClass())==c then list[#list+1]=o end
            end
            cache[c]=list
        end
        return cache[c]
    end
    local shield="?"
    if p.player and p.shield then
        local list=instances(p.player)
        if #list==1 then
            local v=scalar(list[1],p.shield)
            if whole(v,9999999) then shield=v end
        end
    end
    local rows={}
    for _,o in ipairs(instances(p.enemy)) do
        local id=objectId(o)
        local active=true
        if p.active then active=scalar(o,p.active) end
        if active~=false then
            local n=1
            if p.hits then n=scalar(o,p.hits) end
            local d=scalar(o,p.damage)
            local known=not p.known or scalar(o,p.known)==true
            if known and active==true and whole(d,9999999) and whole(n,99) and n>0 then
                rows[#rows+1]=id..":"..math.floor(d)..":"..math.floor(n)
            else
                rows[#rows+1]=id..":?:?"
            end
        end
    end
    if #rows>16 or #rows==0 then return "?", "-" end
    table.sort(rows)
    return shield,table.concat(rows,",")
end
local sampler
local function draw(frame)
    if not hud then return end
    local ok,err=pcall(hud.update,frame,objectId)
    if not ok then
        pcall(hud.clear)
        print("[FERIntent] Native HUD stopped. Log remains active. "..tostring(err):sub(-180).."\n")
        hud=nil
    end
end
local readFailed=false
local function tick(run)
    -- An already queued callback may outlive a stop and a subsequent restart.
    if sampler~=run then return end
    local ok,shield,rows,f,details=pcall(readFrame)
    -- Publish the first empty frame to clear stale previews. Do not keep
    -- appending identical empty frames throughout menus and cutscenes.
    if run.idle and ok and rows=="-" then return end
    run.idle=ok and rows=="-"
    local token=newFrame()
    if not ok then
        if not readFailed then print("[FERIntent] Read failed. Previous preview cleared.\n") end
        readFailed=true
        emit("L",token,os.time(),"?","-","END")
        draw(nil)
        return
    end
    readFailed=false
    if f then
        batch={}
        emit("D",token,f.round,f.hp,details,"END")
    end
    emit("L",token,os.time(),shield,rows,"END")
    if batch then local out=table.concat(batch);batch=nil;writeLog(out) end
    draw(f)
end
local function startPreview(automatic)
    if not bound then emit("UNBOUND");return end
    if sampler then return end
    local run={}
    run.timer=assert(LoopInGameThreadWithDelay(useRecord and 500 or 1250,function()
        tick(run)
    end))
    sampler=run
    emit("ON",automatic and "auto" or "manual")
    -- Initial script loading can happen before the game thread is ready.
    -- A manual toggle is already dispatched to the game thread by bind().
    if not automatic then tick(run) end
end
local function toggle()
    if sampler then
        local run=sampler
        sampler=nil
        CancelDelayedAction(run.timer)
        draw(nil)
        emit("OFF")
    else
        startPreview(false)
    end
end
local pending=false
local function bind(key,action)
    RegisterKeyBind(key,{ModifierKey.CONTROL},function()
        if pending then return end
        pending=true
        local queued=pcall(ExecuteInGameThread,function()
            local ok=pcall(action)
            pending=false
            if not ok then batch=nil; emit("ERROR") end
        end)
        if not queued then pending=false; emit("ERROR") end
    end)
end
bind(Key.F7,capture)
bind(Key.F8,toggle)
emit("READY",bound and "bound" or "discovery")
emit("BUILD",current and current.app or "?",current and current.build or "?")
if bound and not pcall(startPreview,true) then
    emit("ERROR")
    print("[FERIntent] Could not start preview. Ctrl+F8 to retry.\n")
end
print("[FERIntent] Ctrl+F7 snapshot; Ctrl+F8 toggle bound profile. Output: "..(logPath and "FER-Intent.log" or "UE4SS.log").."\n")
