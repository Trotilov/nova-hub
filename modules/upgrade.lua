-- NOVA // UPGRADE | field test 0.1
-- Client-side tools. No guessed game-specific RemoteEvent calls.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local W = game:GetService("Workspace")
local me = Players.LocalPlayer
if not me then return end
if game.GameId ~= 10776896401 and game.PlaceId ~= 111681148421900 then
    warn("[NOVA] Wrong experience")
    return
end
local env = (getgenv and getgenv()) or _G
if type(env.NOVA_UPGRADE_STOP) == "function" then pcall(env.NOVA_UPGRADE_STOP) end
local active = true
local con = {}
local opts = {shake=false,fps=false,reach=false,knock=false,aura=false,esp=false}
local ranges = {reach=12,aura=8}
local marks, saved, offsets = {}, {}, {}
local toolConnections = {}
local watchedTool
local lastRaw, lastOut, smoothPos, smoothOffset, lastRoot
local lastSwing, lastTouch = 0,0
local function connect(signal,fn)
    local c=signal:Connect(fn)
    table.insert(con,c)
    return c
end
local function new(kind,parent,props)
    local o=Instance.new(kind)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function rgb(r,g,b) return Color3.fromRGB(r,g,b) end
local C={bg=rgb(17,17,22),panel=rgb(29,29,37),red=rgb(232,57,79),text=rgb(245,245,249),muted=rgb(158,158,174)}
local function round(o,n) new("UICorner",o,{CornerRadius=UDim.new(0,n or 9)}) end
local gui=new("ScreenGui",nil,{Name="NOVA_UPGRADE",ResetOnSpawn=false,DisplayOrder=120})
local ok=false
if gethui then ok=pcall(function() gui.Parent=gethui(); assert(gui.Parent) end) end
if not ok then ok=pcall(function() gui.Parent=game:GetService("CoreGui") end) end
if not ok then gui.Parent=me:WaitForChild("PlayerGui") end
local function label(parent,text,size,pos,sz,color)
    return new("TextLabel",parent,{BackgroundTransparency=1,Text=text,TextColor3=color or C.text,Font=Enum.Font.Gotham,TextSize=size,Position=pos,Size=sz,TextXAlignment=Enum.TextXAlignment.Left})
end
local function button(parent,text,pos,sz)
    local b=new("TextButton",parent,{Text=text,Position=pos,Size=sz,BackgroundColor3=C.panel,TextColor3=C.text,Font=Enum.Font.GothamBold,TextSize=13})
    round(b,8)
    return b
end
local panel=new("Frame",gui,{Position=UDim2.fromOffset(18,55),Size=UDim2.fromOffset(284,402),BackgroundColor3=C.bg,ClipsDescendants=true})
round(panel,13)
new("UIStroke",panel,{Color=C.red,Transparency=.3})
local header=new("Frame",panel,{Size=UDim2.new(1,0,0,48),BackgroundColor3=C.panel,Active=true})
label(header,"NOVA // UPGRADE",16,UDim2.fromOffset(12,5),UDim2.fromOffset(193,22),C.red).Font=Enum.Font.GothamBold
label(header,"BUILD 01  /  FIELD TEST",10,UDim2.fromOffset(12,26),UDim2.fromOffset(193,15),C.muted)
local hide=button(header,"–",UDim2.new(1,-64,0,10),UDim2.fromOffset(25,27))
local close=button(header,"×",UDim2.new(1,-33,0,10),UDim2.fromOffset(25,27))
local mini=button(gui,"N /",panel.Position,UDim2.fromOffset(53,42))
mini.BackgroundColor3=C.red
mini.Visible=false
local sc=new("ScrollingFrame",panel,{Position=UDim2.fromOffset(9,54),Size=UDim2.new(1,-18,1,-62),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
new("UIListLayout",sc,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
local order=0
local function line(s,h)
    order=order+1
    local x=label(sc,s,11,UDim2.new(),UDim2.new(1,-5,0,h or 20),C.muted)
    x.LayoutOrder=order; x.TextWrapped=true
    return x
end
local function row()
    order=order+1
    local x=new("Frame",sc,{Size=UDim2.new(1,-5,0,36),BackgroundColor3=C.panel,LayoutOrder=order})
    round(x,8)
    return x
end
local function drag(handle,object)
    local start,base,token
    connect(handle.InputBegan,function(i)
        if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then
            start=i.Position; base=object.Position; token=i
        end
    end)
    connect(UIS.InputChanged,function(i)
        if not token then return end
        if i==token or (token.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement) then
            local d=i.Position-start
            local size=gui.AbsoluteSize
            if size.X<=0 or size.Y<=0 then return end
            object.Position=UDim2.fromOffset(math.clamp(base.X.Offset+d.X,0,math.max(0,size.X-object.AbsoluteSize.X)),math.clamp(base.Y.Offset+d.Y,0,math.max(0,size.Y-object.AbsoluteSize.Y)))
        end
    end)
    connect(UIS.InputEnded,function(i) if i==token then token=nil end end)
end
drag(header,panel); drag(mini,mini)
connect(hide.Activated,function() mini.Position=panel.Position; panel.Visible=false; mini.Visible=true end)
connect(mini.Activated,function() if not mini.Visible then return end; panel.Position=mini.Position; mini.Visible=false; panel.Visible=true end)

local function char(p)
    local c=p.Character
    local h=c and c:FindFirstChildOfClass("Humanoid")
    local r=c and c:FindFirstChild("HumanoidRootPart")
    if c and h and r and h.Health>0 then return c,h,r end
end
local function targetList(radius)
    local _,_,root=char(me)
    local list={}
    if not root then return list end
    for _,p in ipairs(Players:GetPlayers()) do
        if p~=me then
            local c,h,r=char(p)
            if r and not c:FindFirstChildOfClass("ForceField") then
                local d=(r.Position-root.Position).Magnitude
                if d<=radius then
                    local params=RaycastParams.new()
                    params.FilterType=Enum.RaycastFilterType.Exclude
                    params.FilterDescendantsInstances={me.Character,c}
                    local obstruction=W:Raycast(root.Position,r.Position-root.Position,params)
                    if not obstruction then table.insert(list,{c=c,r=r,d=d}) end
                end
            end
        end
    end
    table.sort(list,function(a,b) return a.d<b.d end)
    return list
end
local function equipped()
    local c=me.Character
    return c and c:FindFirstChildOfClass("Tool")
end
local function handleOf(t)
    local h=t and t:FindFirstChild("Handle")
    return h and h:IsA("BasePart") and h or nil
end
local function touchReach(t)
    if not opts.reach or type(firetouchinterest)~="function" or os.clock()-lastTouch<.18 then return end
    local handle=handleOf(t)
    if not handle then return end
    local target=targetList(ranges.reach)[1]
    if not target then return end
    lastTouch=os.clock()
    local part=target.c:FindFirstChild("UpperTorso") or target.c:FindFirstChild("Torso") or target.r
    pcall(function() firetouchinterest(handle,part,0); firetouchinterest(handle,part,1) end)
end
local function watch(t)
    if watchedTool==t then return end
    for _,c in ipairs(toolConnections) do c:Disconnect() end
    table.clear(toolConnections)
    watchedTool=t
    if t then table.insert(toolConnections,t.Activated:Connect(function() if active then touchReach(t) end end)) end
end

local function saveSet(o,k,v)
    local values=saved[o]
    if not values then values={}; saved[o]=values end
    if values[k]==nil then
        local good,old=pcall(function() return o[k] end)
        if not good then return end
        values[k]=old
    end
    pcall(function() o[k]=v end)
end
local function reduce(o)
    if not opts.fps then return end
    if o:IsA("ParticleEmitter") or o:IsA("Trail") or o:IsA("Beam") or o:IsA("Smoke") or o:IsA("Fire") or o:IsA("Sparkles") or o:IsA("PostEffect") then
        saveSet(o,"Enabled",false)
    elseif o:IsA("BasePart") then
        if o.CastShadow then saveSet(o,"CastShadow",false) end
    end
end
local function restoreFPS()
    for o,props in pairs(saved) do
        for k,v in pairs(props) do pcall(function() o[k]=v end) end
    end
    table.clear(saved)
end
local function fps(on)
    if on then
        saveSet(Lighting,"GlobalShadows",false)
        task.spawn(function()
            for _,root in ipairs({W,Lighting}) do
                for i,o in ipairs(root:GetDescendants()) do
                    if not active or not opts.fps then return end
                    reduce(o)
                    if i%250==0 then task.wait() end
                end
            end
        end)
    else restoreFPS() end
end
connect(W.DescendantAdded,reduce)
connect(Lighting.DescendantAdded,reduce)
connect(W.DescendantRemoving,function(o) if saved[o] then for k,v in pairs(saved[o]) do pcall(function() o[k]=v end) end; saved[o]=nil end end)

local function clearMark(p)
    local m=marks[p]
    if m then m.highlight:Destroy(); m.bill:Destroy(); marks[p]=nil end
end
local function clearESP()
    for p in pairs(marks) do clearMark(p) end
end
local function updateESP()
    local _,_,root=char(me)
    for _,p in ipairs(Players:GetPlayers()) do
        if p~=me then
            local c,h,r=char(p)
            if not r then clearMark(p) else
                local m=marks[p]
                if not m or m.c~=c then
                    clearMark(p)
                    local highlight=new("Highlight",gui,{Adornee=c,FillColor=C.red,OutlineColor=C.red,FillTransparency=.84,OutlineTransparency=.1,DepthMode=Enum.HighlightDepthMode.AlwaysOnTop})
                    local bill=new("BillboardGui",gui,{Adornee=c:FindFirstChild("Head") or r,Size=UDim2.fromOffset(160,38),StudsOffset=Vector3.new(0,2.4,0),AlwaysOnTop=true,MaxDistance=350})
                    local txt=label(bill,"",12,UDim2.new(),UDim2.fromScale(1,1))
                    txt.TextXAlignment=Enum.TextXAlignment.Center; txt.TextStrokeTransparency=.25; txt.Font=Enum.Font.GothamBold
                    m={c=c,highlight=highlight,bill=bill,txt=txt}; marks[p]=m
                end
                local dist=root and math.floor((r.Position-root.Position).Magnitude) or 0
                m.txt.Text=p.DisplayName.."\n"..math.floor(h.Health).."/"..math.floor(h.MaxHealth).." HP  |  "..dist.."m"
                m.txt.TextColor3=Color3.fromRGB(255,235,235)
            end
        end
    end
end
connect(Players.PlayerRemoving,clearMark)

local function resetShake()
    local camera=W.CurrentCamera
    if camera and lastRaw and lastOut and camera.CFrame==lastOut then camera.CFrame=lastRaw end
    lastRaw,lastOut,smoothPos,smoothOffset,lastRoot=nil,nil,nil,nil,nil
    for h,v in pairs(offsets) do pcall(function() if h.CameraOffset==Vector3.zero then h.CameraOffset=v end end) end
    table.clear(offsets)
end
local preName="NOVA_UPGRADE_PRE"
local postName="NOVA_UPGRADE_POST"
Run:BindToRenderStep(preName,Enum.RenderPriority.Camera.Value-1,function()
    if not opts.shake then return end
    local cam=W.CurrentCamera
    if cam and lastRaw and lastOut and cam.CFrame==lastOut then cam.CFrame=lastRaw end
    local _,h=char(me)
    if h and h.CameraOffset.Magnitude>0.015 then offsets[h]=h.CameraOffset; h.CameraOffset=Vector3.zero end
end)
Run:BindToRenderStep(postName,Enum.RenderPriority.Last.Value-1,function(dt)
    if not opts.shake then return end
    local cam=W.CurrentCamera
    local _,_,root=char(me)
    if not cam or not root or cam.CameraType==Enum.CameraType.Scriptable then smoothOffset=nil; return end
    local raw=cam.CFrame
    local rel=raw.Position-root.Position
    if not smoothOffset or (lastRoot and (root.Position-lastRoot).Magnitude>8) or (rel-smoothOffset).Magnitude>2.5 then
        smoothOffset=rel
    else
        local alpha=1-math.exp(-math.min(dt,.1)*20)
        smoothOffset=smoothOffset:Lerp(rel,alpha)
    end
    lastRoot=root.Position
    lastRaw=raw
    lastOut=CFrame.new(root.Position+smoothOffset)*raw.Rotation
    cam.CFrame=lastOut
end)

local knockUntil=0
local lastVel
connect(me.CharacterAdded,function() lastVel=nil; knockUntil=0; lastTouch=0; lastSwing=0; watch(nil); resetShake() end)
local accum=0
connect(Run.Heartbeat,function(dt)
    if not active then return end
    local _,h,r=char(me)
    if opts.knock and r then
        local vel=r.AssemblyLinearVelocity
        local horizontal=Vector3.new(vel.X,0,vel.Z)
        local move=h.MoveDirection*math.max(h.WalkSpeed,0)
        local excess=horizontal-move
        local jumped=lastVel and (horizontal-lastVel).Magnitude>14
        if excess.Magnitude>math.max(17,h.WalkSpeed*.9) and (jumped or horizontal.Magnitude>h.WalkSpeed+22) then knockUntil=os.clock()+.18 end
        if os.clock()<knockUntil and excess.Magnitude>12 then
            local corrected=move+excess.Unit*math.min(excess.Magnitude,8)
            r.AssemblyLinearVelocity=Vector3.new(corrected.X,vel.Y,corrected.Z)
            horizontal=corrected
        end
        lastVel=horizontal
    else lastVel=nil; knockUntil=0 end
    accum=accum+dt
    if accum<.12 then return end
    accum=0
    if opts.esp then updateESP() end
    local t=(opts.reach or opts.aura) and equipped() or nil
    watch(t)
    if opts.aura and t and t.Enabled and os.clock()-lastSwing>=.35 then
        local radius=opts.reach and math.min(ranges.reach,ranges.aura) or ranges.aura
        if targetList(radius)[1] then
            lastSwing=os.clock()
            pcall(function() t:Activate() end)
        end
    end
end)

local function toggle(key,name,fn)
    local frame=row()
    label(frame,name,13,UDim2.fromOffset(10,0),UDim2.new(1,-80,1,0))
    local b=button(frame,"OFF",UDim2.new(1,-63,0,4),UDim2.fromOffset(57,28))
    local function paint() b.Text=opts[key] and "ON" or "OFF"; b.BackgroundColor3=opts[key] and C.red or C.bg end
    paint()
    connect(b.Activated,function()
        opts[key]=not opts[key]
        paint()
        if fn then fn(opts[key]) end
    end)
end
local function rangeRow(key,name,lo,hi)
    local f=row()
    local l=label(f,name.."  "..ranges[key],12,UDim2.fromOffset(10,0),UDim2.new(1,-92,1,0),C.muted)
    local minus=button(f,"–",UDim2.new(1,-76,0,4),UDim2.fromOffset(32,28))
    local plus=button(f,"+",UDim2.new(1,-38,0,4),UDim2.fromOffset(32,28))
    local function adjust(d) ranges[key]=math.clamp(ranges[key]+d,lo,hi); l.Text=name.."  "..ranges[key] end
    connect(minus.Activated,function() adjust(-1) end)
    connect(plus.Activated,function() adjust(1) end)
end
line("VISUAL")
toggle("shake","No Shake",function(on) if not on then resetShake() end end)
toggle("fps","FPS Boost",fps)
toggle("esp","Player ESP",function(on) if not on then clearESP() end end)
line("COMBAT  /  EXPERIMENTAL")
toggle("reach","Reach")
rangeRow("reach","Reach / studs",6,20)
toggle("knock","Anti Knockback")
toggle("aura","Kill Aura")
rangeRow("aura","Aura / studs",4,15)
local status=line("Waiting for character...",32)
task.spawn(function()
    while active do
        local t=equipped()
        status.Text="Tool: "..(t and t.Name or "none").." | Touch: "..(type(firetouchinterest)=="function" and "available" or "unavailable")
        task.wait(.5)
    end
end)
local function stop()
    if not active then return end
    active=false
    for k in pairs(opts) do opts[k]=false end
    watch(nil)
    Run:UnbindFromRenderStep(preName)
    Run:UnbindFromRenderStep(postName)
    resetShake()
    restoreFPS()
    clearESP()
    for _,c in ipairs(con) do pcall(function() c:Disconnect() end) end
    gui:Destroy()
    env.NOVA_UPGRADE_STOP=nil
end
env.NOVA_UPGRADE_STOP=stop
connect(close.Activated,stop)
print("[NOVA] UPGRADE build 01 loaded")
