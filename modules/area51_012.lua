-- NOVA / AREA51 v0.1.2 | local visual tools, no remote calls
local Players = game:GetService('Players')
local Lighting = game:GetService('Lighting')
local UIS = game:GetService('UserInputService')
local W = game:GetService('Workspace')
local P = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G
if type(env.NOVA_AREA51_STOP) == 'function' then pcall(env.NOVA_AREA51_STOP) end
local alive = true
local connections, marks, candidates = {}, {}, {}
local function connect(signal, fn)
    local c = signal:Connect(fn); table.insert(connections,c); return c
end
local function new(kind, parent, props)
    local o = Instance.new(kind)
    for k,v in pairs(props or {}) do o[k] = v end
    o.Parent = parent; return o
end
local function rgb(r,g,b) return Color3.fromRGB(r,g,b) end
local C = {bg=rgb(19,19,24), panel=rgb(31,31,39), red=rgb(233,54,76), text=rgb(245,245,249), muted=rgb(162,162,177)}
local gui = new('ScreenGui',nil,{Name='NOVA_AREA51',ResetOnSpawn=false,IgnoreGuiInset=false,DisplayOrder=120})
local parented = false
if gethui then parented = pcall(function() gui.Parent = gethui(); assert(gui.Parent) end) end
if not parented then parented = pcall(function() gui.Parent = game:GetService('CoreGui') end) end
if not parented then gui.Parent = P:WaitForChild('PlayerGui') end
local function corner(o,n) new('UICorner',o,{CornerRadius=UDim.new(0,n or 9)}) end
local function label(parent,text,size,pos,sz,color)
    return new('TextLabel',parent,{BackgroundTransparency=1,Text=text,TextColor3=color or C.text,Font=Enum.Font.Gotham,TextSize=size,Position=pos,Size=sz,TextXAlignment=Enum.TextXAlignment.Left})
end
local function button(parent,text,pos,sz)
    local b = new('TextButton',parent,{Text=text,Position=pos,Size=sz,BackgroundColor3=C.panel,TextColor3=C.text,Font=Enum.Font.GothamBold,TextSize=13,AutoButtonColor=true}); corner(b,8); return b
end
local panel = new('Frame',gui,{Position=UDim2.fromOffset(18,65),Size=UDim2.fromOffset(294,326),BackgroundColor3=C.bg,ClipsDescendants=true}); corner(panel,12)
new('UIStroke',panel,{Color=C.red,Transparency=.35,Thickness=1})
local header = new('Frame',panel,{Size=UDim2.new(1,0,0,45),BackgroundColor3=C.panel,Active=true})
label(header,'NOVA / AREA 51',17,UDim2.fromOffset(12,4),UDim2.fromOffset(190,22),C.red).Font=Enum.Font.GothamBold
label(header,'v0.1.2  //  FIELD TEST',10,UDim2.fromOffset(12,25),UDim2.fromOffset(190,15),C.muted)
local hide = button(header,'−',UDim2.new(1,-72,0,8),UDim2.fromOffset(28,28))
local close = button(header,'×',UDim2.new(1,-38,0,8),UDim2.fromOffset(28,28))
local mini = button(gui,'NOVA',UDim2.fromOffset(18,65),UDim2.fromOffset(76,38)); mini.BackgroundColor3=C.red; mini.Visible=false
local sc = new('ScrollingFrame',panel,{Position=UDim2.fromOffset(9,53),Size=UDim2.new(1,-18,1,-62),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.fromOffset(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y})
new('UIListLayout',sc,{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder})
local order=0
local function line(text,h)
    order=order+1
    local o=label(sc,text,12,UDim2.new(),UDim2.new(1,-5,0,h or 22),C.muted); o.LayoutOrder=order; o.TextWrapped=true; return o
end
local function row(text,fn)
    order=order+1
    local o=button(sc,text,UDim2.new(),UDim2.new(1,-5,0,34)); o.LayoutOrder=order
    connect(o.Activated,fn); return o
end
local settings={loot=false,enemy=false,truck=false,survivor=false,bright=false}
local colors={loot=rgb(255,209,93),enemy=rgb(255,76,88),boss=rgb(219,103,255),truck=rgb(90,202,255),survivor=rgb(113,240,153)}
local status=line('Готово. Включай функции по одной.',32)
-- Local night visibility: never modify the game's Lighting properties.
local nightEffect, nightLamp
local function restoreLight()
    if nightEffect then nightEffect:Destroy(); nightEffect=nil end
    if nightLamp then nightLamp:Destroy(); nightLamp=nil end
end
local function bright()
    if not settings.bright then restoreLight(); return end
    if not nightEffect or nightEffect.Parent~=Lighting then
        if nightEffect then nightEffect:Destroy() end
        nightEffect=new('ColorCorrectionEffect',Lighting,{
            Name='NOVA_AREA51_NightVision',Brightness=.12,Contrast=-.12,
            Saturation=-.08,TintColor=rgb(255,255,255),Enabled=true
        })
    end
    local char=P.Character
    local root=char and char:FindFirstChild('HumanoidRootPart')
    if nightLamp and nightLamp.Parent~=root then
        nightLamp:Destroy(); nightLamp=nil
    end
    if root and not nightLamp then
        nightLamp=new('PointLight',root,{
            Name='NOVA_AREA51_LocalLight',Brightness=2,Range=60,
            Color=rgb(255,255,255),Shadows=false,Enabled=true
        })
    end
end
local function toggle(key,text)
    local b
    local function refresh() b.Text=text..'  /  '..(settings[key] and 'ON' or 'OFF'); b.BackgroundColor3=settings[key] and C.red or C.panel end
    b=row(text,function() settings[key]=not settings[key]; refresh(); if key=='bright' then pcall(bright) end end); refresh()
end
toggle('loot','LOOT ESP')
toggle('enemy','ENEMY / BOSS ESP')
toggle('truck','TRUCK TRACKER')
toggle('survivor','SURVIVOR ESP')
toggle('bright','FULLBRIGHT')
local range=350
local rangeBtn
rangeBtn=row('RANGE / 350 studs',function() range=({[150]=350,[350]=600,[600]=150})[range] or 350; rangeBtn.Text='RANGE / '..range..' studs' end)
local function norm(s) return string.lower(s):gsub('[^%w]','') end
local rules={
    {'boss',{'ironback','stiltwalker','patientzero','sandworm','overseer','schoolbusboss','killnest'}},
    {'truck',{'oldfaithful','skoolie','dunerunner','bulwark','engine51','playertruck','crewtruck','flatbedtruck'}},
    {'survivor',{'survivornpc','rescuenpc','stranded','survivor'}},
    {'enemy',{'alien','crawler','mutant','enemy','hostile','raider','zombie','monster'}},
    {'loot',{'gascan','fuelcan','jerrycan','gasoline','scrap','medkit','bandage','ammobox','ammo','lootcrate','lootbox','supplycrate','rifle','shotgun','pistol','revolver','alienartifact','alientech','food','waterbottle','cash','moneybag'}}
}
local function isPlayerObject(o)
    local a=o
    while a and a~=W do
        if a:IsA('Model') and Players:GetPlayerFromCharacter(a) then return true end
        a=a.Parent
    end
    return false
end
local function category(o)
    if not (o:IsA('Model') or o:IsA('Tool') or o:IsA('BasePart')) then return end
    local n=norm(o.Name)
    -- Ignore decorative rounds and belt assemblies, including their descendants.
    local a=o
    while a and a~=W do
        local an=norm(a.Name)
        if an:find('ammobelt',1,true) then return end
        a=a.Parent
    end
    if o:IsA('Model') and (n=='truck' or n=='tractor' or n=='vehicle') then return 'truck' end
    if n:find('alienartifact',1,true) or n:find('alientech',1,true) then return 'loot' end
    for _,rule in ipairs(rules) do
        for _,k in ipairs(rule[2]) do
            if string.find(n,k,1,true) then
                if rule[1]=='enemy' or rule[1]=='boss' or rule[1]=='survivor' or rule[1]=='truck' then
                    if o:IsA('Model') then return rule[1] end
                elseif o:IsA('Tool') or o:IsA('Model') or o:IsA('BasePart') then return rule[1] end
            end
        end
    end
end
local function anchor(o)
    if o:IsA('BasePart') then return o end
    if o:IsA('Model') and o.PrimaryPart then return o.PrimaryPart end
    return o:FindFirstChild('HumanoidRootPart') or o:FindFirstChild('Handle') or o:FindFirstChildWhichIsA('BasePart',true)
end
local function inspect(o)
    if not alive or not o:IsDescendantOf(W) then return end
    local cat=category(o)
    if cat and not isPlayerObject(o) then candidates[o]=cat end
end
local function drop(o)
    local m=marks[o]; if m then m.gui:Destroy(); if m.h then m.h:Destroy() end; marks[o]=nil end
end
local visualFolder=new('Folder',gui,{Name='Markers'})
local function mark(o,cat,p,dist,highlight)
    local m=marks[o]
    if m and m.p~=p then drop(o); m=nil end
    if not m then
        local b=new('BillboardGui',visualFolder,{Name='NOVA_Marker',Adornee=p,Size=UDim2.fromOffset(170,38),StudsOffsetWorldSpace=Vector3.new(0,3,0),AlwaysOnTop=true,LightInfluence=0,MaxDistance=650})
        local l=new('TextLabel',b,{BackgroundColor3=C.bg,BackgroundTransparency=.2,TextColor3=colors[cat],TextStrokeTransparency=.7,TextSize=12,Font=Enum.Font.GothamBold,Size=UDim2.fromScale(1,1),TextWrapped=true}); corner(l,6)
        m={gui=b,l=l,p=p}; marks[o]=m
    end
    m.l.Text=string.sub(o.Name,1,30)..'\n'..math.floor(dist+.5)..' st'
    if highlight and not m.h then m.h=new('Highlight',visualFolder,{Adornee=o:IsA('Tool') and p or o,DepthMode=Enum.HighlightDepthMode.AlwaysOnTop,FillColor=colors[cat],OutlineColor=colors[cat],FillTransparency=.84,OutlineTransparency=.12}) end
    if not highlight and m.h then m.h:Destroy(); m.h=nil end
end
local scanQueue={}; local head=1; local tail=0; local scanning=false
local function enqueue(o) tail=tail+1; scanQueue[tail]=o end
local function rescan()
    if scanning or not alive then return end
    scanning=true
    task.spawn(function()
        local items=W:GetDescendants()
        for i,o in ipairs(items) do if not alive then break end; inspect(o); if i%400==0 then task.wait() end end
        scanning=false
    end)
end
connect(W.DescendantAdded,function(o) enqueue(o) end)
connect(W.DescendantRemoving,function(o) candidates[o]=nil; drop(o) end)
local function enabled(cat) return settings[cat=='boss' and 'enemy' or cat] end
local function nested(o,cat)
    local a=o.Parent
    while a and a~=W do if candidates[a]==cat then return true end; a=a.Parent end
    return false
end
local function tick()
    local char=P.Character; local root=char and char:FindFirstChild('HumanoidRootPart')
    if not root then for o in pairs(marks) do drop(o) end; return end
    local list={}; local nearestTruck=nil
    for o,cat in pairs(candidates) do
        if not o:IsDescendantOf(W) or isPlayerObject(o) then candidates[o]=nil; drop(o)
        elseif enabled(cat) and not nested(o,cat) then
            local p=anchor(o)
            if p and p:IsA('BasePart') then
                local d=(p.Position-root.Position).Magnitude
                if cat=='truck' and (not nearestTruck or d<nearestTruck.d) then nearestTruck={o=o,d=d} end
                if d<=range then table.insert(list,{o=o,cat=cat,p=p,d=d}) end
            end
        end
    end
    table.sort(list,function(a,b) return a.d<b.d end)
    local keep={}; local n=math.min(35,#list)
    for i=1,n do local v=list[i]; keep[v.o]=true; mark(v.o,v.cat,v.p,v.d,i<=12) end
    for o in pairs(marks) do if not keep[o] then drop(o) end end
    status.Text='Метки: '..n..(scanning and '  /  сканирование' or '')..(nearestTruck and ('  /  Truck: '..math.floor(nearestTruck.d)..' st') or '')
end
row('RESCAN / обновить поиск',function() rescan() end)
local reportBox=nil
row('DIAGNOSTICS / имена объектов',function()
    if reportBox then reportBox:Destroy(); reportBox=nil; return end
    local f=new('Frame',gui,{Size=UDim2.new(.8,0,.72,0),Position=UDim2.fromScale(.1,.14),BackgroundColor3=C.bg,ZIndex=10}); corner(f,10); reportBox=f
    local b=button(f,'Закрыть',UDim2.new(1,-88,0,5),UDim2.fromOffset(80,30)); b.ZIndex=12
    connect(b.Activated,function() f:Destroy(); reportBox=nil end)
    local out=new('TextBox',f,{Position=UDim2.fromOffset(9,42),Size=UDim2.new(1,-18,1,-52),BackgroundColor3=C.panel,TextColor3=C.text,TextSize=12,Font=Enum.Font.Code,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,TextWrapped=true,MultiLine=true,ClearTextOnFocus=false,TextEditable=true,Text='Scanning...',ZIndex=12})
    task.spawn(function()
        local lines={'NOVA AREA51 v0.1.2 / PlaceId '..game.PlaceId,'WORKSPACE ROOT:'}
        for _,o in ipairs(W:GetChildren()) do if #lines>=35 then break end; table.insert(lines,o.ClassName..' '..o.Name) end
        table.insert(lines,'MATCHES:'); local counts={}; local examples={}
        for o,cat in pairs(candidates) do if o.Parent then counts[cat]=(counts[cat] or 0)+1; examples[cat]=examples[cat] or {}; if #examples[cat]<5 then table.insert(examples[cat],o.Name) end end end
        for cat,n in pairs(counts) do table.insert(lines,cat..' '..n..': '..table.concat(examples[cat],', ')) end
        table.insert(lines,'NEARBY MODELS / TOOLS:'); local root=P.Character and P.Character:FindFirstChild('HumanoidRootPart'); local seen={}; local nearby={}
        for i,o in ipairs(W:GetDescendants()) do
            if not alive or not f.Parent then return end
            if root and (o:IsA('Model') or o:IsA('Tool')) and not isPlayerObject(o) then
                local p=anchor(o); if p and p:IsA('BasePart') then local d=(p.Position-root.Position).Magnitude; if d<240 then local path=(o.Parent and o.Parent.Name or '?')..'/'..o.Name; if not seen[path] then seen[path]=true; table.insert(nearby,{s=path,d=d}) end end end
            end
            if i%400==0 then task.wait() end
        end
        table.sort(nearby,function(a,b) return a.d<b.d end)
        for i=1,math.min(24,#nearby) do table.insert(lines,nearby[i].s) end
        if f.Parent then out.Text=table.concat(lines,'\n'); if setclipboard then pcall(setclipboard,out.Text) end end
    end)
end)
line('Локальные метки • без HTTP и автодействий',25)
connect(hide.Activated,function() panel.Visible=false; mini.Position=panel.Position; mini.Visible=true end)
connect(mini.Activated,function() panel.Visible=true; mini.Visible=false end)
local drag=nil
connect(header.InputBegan,function(i)
    if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then drag={input=i,start=i.Position,pos=panel.Position,touch=i.UserInputType==Enum.UserInputType.Touch} end
end)
connect(UIS.InputChanged,function(i)
    if drag and ((drag.touch and i==drag.input) or (not drag.touch and i.UserInputType==Enum.UserInputType.MouseMovement)) then
        local d=i.Position-drag.start; local camera=W.CurrentCamera; local v=camera and camera.ViewportSize or Vector2.new(1000,700)
        panel.Position=UDim2.fromOffset(math.clamp(drag.pos.X.Offset+d.X,0,math.max(0,v.X-80)),math.clamp(drag.pos.Y.Offset+d.Y,0,math.max(0,v.Y-65)))
    end
end)
connect(UIS.InputEnded,function(i) if drag and (i==drag.input or (not drag.touch and i.UserInputType==Enum.UserInputType.MouseButton1)) then drag=nil end end)
local function stop()
    if not alive then return end; alive=false; restoreLight(); for _,c in ipairs(connections) do c:Disconnect() end; for o in pairs(marks) do drop(o) end; gui:Destroy(); if env.NOVA_AREA51_STOP==stop then env.NOVA_AREA51_STOP=nil end
end
env.NOVA_AREA51_STOP=stop
connect(close.Activated,stop)
rescan()
task.spawn(function()
    local last=0
    while alive do
        for _=1,250 do if head>tail then head=1; tail=0; break end; local o=scanQueue[head]; scanQueue[head]=nil; head=head+1; if o then inspect(o) end end
        if os.clock()-last>=.65 then last=os.clock(); pcall(tick); if settings.bright then pcall(bright) end end
        task.wait(.18)
    end
end)
print('[NOVA] AREA51 v0.1.2 loaded | PlaceId '..game.PlaceId)
