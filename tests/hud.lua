-- Simulated UMG panels. No game process or real HUD is touched.
local hud=dofile("Mods/FERIntent/Scripts/fer_hud.lua")
local objects,players,enemies={},{},{}
local nextId=0
local function widget(class)
    nextId=nextId+1
    local w={id=nextId,Visibility=3,Font={},children={},class=class}
    function w:IsValid()return not self.gone end
    function w:GetFullName()return self.class.." "..self.id end
    function w:GetAddress()return self.id end
    function w:GetChildAt(idx)return self.children[idx+1]end
    function w:GetChildrenCount()return #self.children end
    function w:SetVisibility(mode)assert(self.ours); self.Visibility=mode end
    function w:SetText(value)assert(self.ours); self.text=value end
    function w:SetShadowOffset(offset)assert(self.ours)end
    function w:SetShadowColorAndOpacity(color)assert(self.ours)end
    function w:SetBrushColor(color)assert(self.ours)end
    function w:SetPadding(p)assert(self.ours)end
    function w:SetRenderTranslation(p)assert(self.ours);self.translation=p end
    function w:RemoveFromParent()
        assert(self.ours)
        local kids=self.parent.children
        for i,k in ipairs(kids)do if k==self then table.remove(kids,i);self.parent=nil;return end end
        error("unexpected removal")
    end
    function w:AddChild(obj)
        assert(obj.ours and not obj.parent)
        obj.parent=self
        table.insert(self.children,obj)
        local slot=widget("Slot")
        function slot:SetHorizontalAlignment(v)self.h=v end
        function slot:SetVerticalAlignment(v)self.v=v end
        function slot:SetAnchors(v)self.a=v end
        function slot:SetAutoSize(v)self.auto=v end
        function slot:SetPosition(v)self.position=v end
        function slot:SetZOrder(v)self.z=v end
        obj.Slot=slot
        return slot
    end
    w.AddChildToOverlay=w.AddChild;w.AddChildToCanvas=w.AddChild
    if class=="Border" then table.insert(objects,w) end
    return w
end
function StaticFindObject(path)
    return {class=path:match("%.([%w_]+)$"),IsValid=function()return true end}
end
function StaticConstructObject(cls,tree,name,flags)
    assert(tree.class=="Tree" and flags==0x40)
    local w=widget(cls.class);w.ours=true;return w
end
function FindAllOf(cls)
    if cls=="Border" then return objects end
    if cls=="WBP_Battle_HUD_EnemyStatusScene_C" then return enemies end
    if cls=="WBP_Battle_HUD_ServantStatus_C" then return players end
    error(cls)
end
function FText(v)return v end
local function scene(id)
    local s=widget("Scene")
    s.WidgetTree=widget("Tree")
    s.NameHPPlate=widget("Overlay")
    s.BindBattleCharacterBase={IsValid=function()return true end,id=id}
    return s
end
local function player()
    local s=scene(1)
    s.CurrentHP=80;s.MaxHP=80
    s.WBP_BattleHUD_BlockLevel=widget("Block")
    s.Slot=widget("Slot");s.Slot.Parent=widget("Canvas");s.Slot.ZOrder=7
    s.Slot.LayoutData={Anchors={Minimum={X=0,Y=1},Maximum={X=0,Y=1}},Offsets={Left=90,Top=-500}}
    return s
end
local p=player();players={p,player()};players[2].Visibility=1
local a,b=scene(42),scene(15)
enemies={a,b,scene(15)};enemies[3].Visibility=1
local row={hp=80,maxHP=80,total=18,shield=0,blocked=0,net=18,rows={{id=15,d=12},{id=42,d=6}}}
local function update()hud.update(row,function(x)return x.id end)end
local function caption(panel)return panel.children[#panel.children].children[1].text end
local pane=p.Slot.Parent
local unrelated=widget("Border")
table.insert(a.NameHPPlate.children,unrelated)
update()
assert(#objects==4 and #pane.children==1 and #players[2].Slot.Parent.children==0)
assert(caption(a.NameHPPlate)=="6" and caption(b.NameHPPlate)=="12")
assert(caption(pane):find("HP -18",1,true))
assert(pane.children[1].Slot.a.Minimum.Y==1 and pane.children[1].Slot.z==8)
local pos=pane.children[1].Slot.position
assert(pos.X==90 and pos.Y==-872)
for _,height in ipairs({720,1080,1440,2160}) do
    local scale=height/2160
    local bottom=(pos.Y+64)*scale
    local guardTop=(p.Slot.LayoutData.Offsets.Top-270)*scale
    assert(bottom<guardTop,"summary intersects native guard")
end
for i=1,100 do update() end
assert(#objects==4)
row.shield=5;row.blocked=5;row.net=13
update()
assert(caption(pane)=="来袭 18    护盾 5    抵挡 5    HP -13")
row.shield=21;row.blocked=18;row.net=0
update()
assert(caption(pane)=="来袭 18    护盾 21    抵挡 18    HP 0" and #objects==4)
table.insert(a.NameHPPlate.children,1,widget("Other"))
row.rows[2].d=3;row.rows[1].d=nil;row.total=nil;row.blocked=nil;row.net=nil
update()
assert(caption(a.NameHPPlate)=="3" and caption(b.NameHPPlate)=="?" and #objects==4)
assert(caption(pane)=="来袭 ?    护盾 21    抵挡 ?    HP ?")
players[2].Visibility=3;enemies[3].Visibility=3;update()
assert(#pane.children==0 and #b.NameHPPlate.children==0)
players[2].Visibility=1;enemies[3].Visibility=1
row.rows={{id=15,d=12}};row.total=12;row.shield=0;row.blocked=0;row.net=12
update();assert(#a.NameHPPlate.children==2 and a.NameHPPlate.children[2]==unrelated)
assert(caption(b.NameHPPlate)=="12" and caption(pane):find("HP -12",1,true))
local fresh=scene(15);enemies={fresh}
update();assert(#b.NameHPPlate.children==0 and caption(fresh.NameHPPlate)=="12")
hud.update(nil)
assert(#pane.children==0 and #fresh.NameHPPlate.children==0)
hud.clear();assert(unrelated.Visibility==3)
io.write("HUD ownership, duplicate pool entries, reorder, stale cleanup and rebuilding passed.\n")
