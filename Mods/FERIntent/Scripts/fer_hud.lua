-- Display only. Own transient labels on the current UMG panels. Never write
-- to the game's text, bindings, visibility, character or command objects.
local M={}
local labels={}
local function valid(x) return x and x:IsValid() end
local function visible(x)
    if not valid(x) then return false end
    local v=x.Visibility
    return v==0 or v==3 or v==4
end
local function own(label,box)
    return valid(box) and box:GetFullName()==label.name and box:GetAddress()==label.address
end
local function remove(box)
    box:SetVisibility(1)
    box:RemoveFromParent()
end
-- Retain identity and index only, never a UObject pointer for later use.
-- When an old panel has been detached it may no longer be in the HUD tree.
local function retire(keep)
    local old={}
    for k,v in pairs(labels) do
        if not keep[k] then old[v.name]=v end
    end
    if not next(old) then return end
    for _,box in ipairs(FindAllOf("Border") or {}) do
        if valid(box) then
            local label=old[box:GetFullName()]
            if label and own(label,box) then remove(box) end
        end
    end
    for k in pairs(labels) do if not keep[k] then labels[k]=nil end end
end
function M.clear() retire({}) end
local function construct(class,outer)
    local cls=StaticFindObject("/Script/UMG."..class)
    assert(valid(cls),"Missing UMG class "..class)
    local obj=StaticConstructObject(cls,outer,0,0x40,0) -- RF_Transient
    assert(valid(obj),"No transient "..class)
    return obj
end
local function child(panel,label)
    local n=panel:GetChildrenCount()
    if label.index<n then
        local b=panel:GetChildAt(label.index)
        if own(label,b) then return b end
    end
    for i=0,n-1 do
        local b=panel:GetChildAt(i)
        if own(label,b) then label.index=i;return b end
    end
end
local function make(scene,panel,key,enemy,value)
    local tree=scene.WidgetTree
    assert(valid(tree),"No HUD widget tree")
    local box=construct("Border",tree)
    local text=construct("TextBlock",tree)
    box:SetVisibility(1)
    text:SetVisibility(3)
    text.Font.Size=enemy and 40 or 30
    text:SetShadowOffset({X=1.5,Y=1.5})
    text:SetShadowColorAndOpacity({R=0,G=0,B=0,A=0.95})
    text:SetText(FText(value))
    box:SetBrushColor({R=0.008,G=0.026,B=0.066,A=0.91})
    assert(valid(box:AddChild(text)),"No label content")
    box:SetPadding({Left=enemy and 14 or 18,Top=4,Right=enemy and 14 or 18,Bottom=5})
    local label={name=box:GetFullName(),address=box:GetAddress(),index=panel:GetChildrenCount(),value=value}
    labels[key]=label
    if enemy then
        local slot=panel:AddChildToOverlay(box)
        assert(valid(slot),"Enemy panel unavailable")
        slot:SetHorizontalAlignment(2)
        slot:SetVerticalAlignment(2)
        -- The observed HUD uses a 3840x2160 design canvas. UMG scales these
        -- offsets along with the enemy's own plate at the display resolution.
        box:SetRenderTranslation({X=132,Y=-116})
    else
        local slot=panel:AddChildToCanvas(box)
        assert(valid(slot),"Player panel unavailable")
        local a=scene.Slot.LayoutData
        slot:SetAnchors({Minimum={X=a.Anchors.Minimum.X,Y=a.Anchors.Minimum.Y},
            Maximum={X=a.Anchors.Maximum.X,Y=a.Anchors.Maximum.Y}})
        slot:SetAutoSize(true)
        -- The native guard and status icons extend above the HP panel.
        -- Keep the summary above both, in the panel's own canvas units.
        slot:SetPosition({X=a.Offsets.Left,Y=a.Offsets.Top-372})
        slot:SetZOrder(scene.Slot.ZOrder+1)
    end
    box:SetVisibility(3) -- HitTestInvisible, children included.
end
local function place(scene,panel,enemy,value,keep)
    if not valid(panel) then return end
    local key=panel:GetFullName()
    local label=labels[key]
    keep[key]=true
    local b=label and child(panel,label)
    if not b then
        make(scene,panel,key,enemy,value)
    elseif label.value~=value then
        local t=b:GetChildAt(0)
        assert(valid(t),"Lost label")
        t:SetText(FText(value))
        label.value=value
    end
end
local function summary(f)
    local net=f.net and ("-"..f.net) or "?"
    if f.net==0 then net="0" end
    return "来袭 "..(f.total or "?").."    护盾 "..(f.shield or "?").."    抵挡 "..(f.blocked or "?").."    HP "..net
end
function M.update(frame,id)
    if not frame then M.clear();return end
    local keep,byActor,counts={},{},{}
    for _,scene in ipairs(FindAllOf("WBP_Battle_HUD_EnemyStatusScene_C") or {}) do
        if visible(scene) and valid(scene.BindBattleCharacterBase) then
            local n=id(scene.BindBattleCharacterBase)
            byActor[n]=scene
            counts[n]=(counts[n] or 0)+1
        end
    end
    for _,row in ipairs(frame.rows) do
        if counts[row.id]==1 then
            local scene=byActor[row.id]
            local panel=scene.NameHPPlate
            if visible(panel) then place(scene,panel,true,tostring(row.d or "?"),keep) end
        end
    end
    local player
    for _,scene in ipairs(FindAllOf("WBP_Battle_HUD_ServantStatus_C") or {}) do
        if visible(scene) and scene.CurrentHP==frame.hp and scene.MaxHP==frame.maxHP
            and valid(scene.WBP_BattleHUD_BlockLevel) and valid(scene.Slot) then
            if player then player=nil;break end
            player=scene
        end
    end
    if player then place(player,player.Slot.Parent,false,summary(frame),keep) end
    retire(keep)
end
return M
