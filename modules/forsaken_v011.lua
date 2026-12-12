-- NOVA HUB /// FORSAKEN v0.2.1
-- Client visual build. No server remotes or game-specific combat adapters.
local P=game:GetService("Players")
local L=game:GetService("Lighting")
local W=game:GetService("Workspace")
local U=game:GetService("UserInputService")
local H=game:GetService("HttpService")
local R=game:GetService("RunService")
local me=P.LocalPlayer
if not me then error("NOVA: LocalPlayer unavailable") end
local pg=me:WaitForChild("PlayerGui",15)
if not pg then error("NOVA: PlayerGui unavailable") end
for _,previous in ipairs(pg:GetChildren()) do
 if previous.Name=="NOVA_Forsaken" then
  local shutdown=previous:FindFirstChild("Shutdown")
  if shutdown and shutdown:IsA("BindableEvent") then
   pcall(function() shutdown:Fire() end)
   for i=1,15 do
    if not previous.Parent then break end
    task.wait()
   end
  end
  if previous.Parent then previous:Destroy() end
 end
end
local function new(c,p,a)
 local o=Instance.new(c)
 if o:IsA("GuiObject") then pcall(function() o.AutoLocalize=false end) end
 for k,v in pairs(a or {}) do o[k]=v end
 o.Parent=p
 return o
end
local C={bg=Color3.fromRGB(14,12,16),panel=Color3.fromRGB(25,22,27),row=Color3.fromRGB(35,30,36),red=Color3.fromRGB(245,43,64),white=Color3.fromRGB(245,242,244),muted=Color3.fromRGB(166,157,166),line=Color3.fromRGB(70,48,55)}
local function corner(o,r) new("UICorner",o,{CornerRadius=UDim.new(0,r or 8)}) end
local function border(o,col) new("UIStroke",o,{Color=col or C.line,Thickness=1,ApplyStrokeMode=Enum.ApplyStrokeMode.Border}) end
local alive=true
local con={}
local function on(s,f) local c=s:Connect(f); con[#con+1]=c; return c end
local configPath="NOVA_forsaken_v011.json"
local cfg={light=false,fog=false,filter=false,fov=false,shadows=false,players=false,hp=false,medkits=false,gears=false,gifts=false,generators=false,genIcons=true,genHideDone=true,genFake=true,genPalette=1,brightness=25,saturation=25,angle=90}
local defaults=table.clone(cfg)
if type(readfile)=="function" then
 pcall(function()
  local v=H:JSONDecode(readfile(configPath))
  for k,d in pairs(defaults) do if type(v[k])==type(d) then cfg[k]=v[k] end end
 end)
end
cfg.brightness=math.clamp(cfg.brightness,0,50)
cfg.saturation=math.clamp(cfg.saturation,0,70)
cfg.angle=math.clamp(cfg.angle,60,120)
cfg.genPalette=math.clamp(math.floor(cfg.genPalette),1,3)
local fovBinding="NOVA_Forsaken_FOV"
local function save() if type(writefile)=="function" then pcall(function() writefile(configPath,H:JSONEncode(cfg)) end) end end
local gui=new("ScreenGui",pg,{Name="NOVA_Forsaken",ResetOnSpawn=false,DisplayOrder=70,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local stop=new("BindableEvent",gui,{Name="Shutdown"})
local errors={}
local function log(t) table.insert(errors,1,os.date("%H:%M:%S").." "..t); if #errors>20 then table.remove(errors) end end
local own={}
local function set(g,o,k,v)
 own[g]=own[g] or {}; local b=own[g]
 b[o]=b[o] or {}; if b[o][k]==nil then b[o][k]=o[k] end
 if o[k]~=v then o[k]=v end
end
local function restore(g)
 for o,props in pairs(own[g] or {}) do for k,v in pairs(props) do pcall(function() o[k]=v end) end end
 own[g]=nil
end
local fx=new("ColorCorrectionEffect",L,{Name="NOVA_Color",Enabled=false})
local function applyFov()
 if cfg.fov and W.CurrentCamera then
  set("camera",W.CurrentCamera,"FieldOfView",cfg.angle)
 else restore("camera") end
end
local function visual()
 if cfg.light then
  set("light",L,"Ambient",Color3.fromRGB(165,165,165))
  set("light",L,"OutdoorAmbient",Color3.fromRGB(170,170,170))
  set("light",L,"Brightness",2+cfg.brightness/50)
 else restore("light") end
 if cfg.fog then
  set("fog",L,"FogEnd",100000)
  for _,v in ipairs(L:GetChildren()) do if v:IsA("Atmosphere") then set("fog",v,"Density",0); set("fog",v,"Haze",0) end end
 else restore("fog") end
 if cfg.shadows then set("shadows",L,"GlobalShadows",false) else restore("shadows") end
 applyFov()
 fx.Enabled=cfg.light or cfg.filter
 fx.Brightness=cfg.light and cfg.brightness/200 or 0
 fx.Saturation=cfg.filter and -cfg.saturation/100 or 0
end
local marks={}
local markFolder=new("Folder",gui,{Name="NOVA_Marks"})
local function clearMark(o)
 local m=marks[o]; if not m then return end
 if m.h then m.h:Destroy() end
 if m.b then m.b:Destroy() end
 if m.g then m.g:Destroy() end
 marks[o]=nil
end
local function mark(o,color,health)
 local m=marks[o]
 if not m then
  m={h=new("Highlight",markFolder,{Adornee=o,FillTransparency=1,OutlineTransparency=0.15,DepthMode=Enum.HighlightDepthMode.AlwaysOnTop})}
  marks[o]=m
 end
 if m.h.OutlineColor~=color then m.h.OutlineColor=color end
 local part
 if health then part=o:IsA("BasePart") and o or o:FindFirstChild("Head") or o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart",true) end
 if health and part then
  if not m.b then
   m.b=new("BillboardGui",markFolder,{Adornee=part,Size=UDim2.fromOffset(50,16),StudsOffset=Vector3.new(0,2.8,0),AlwaysOnTop=true,MaxDistance=450})
   m.t=new("TextLabel",m.b,{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,TextSize=11,Font=Enum.Font.GothamBold,TextColor3=C.white,TextStrokeTransparency=0.25})
  end
  if m.b.Adornee~=part then m.b.Adornee=part end
  local txt=tostring(math.ceil(health)); if m.t.Text~=txt then m.t.Text=txt end
 elseif m.b then m.b:Destroy(); m.b=nil; m.t=nil end
end
local function role(o)
 local a=o
 while a and a~=W do
  local n=string.lower(a.Name)
  if n=="killers" or n=="killer" then return "killer" end
  if n=="survivors" or n=="survivor" then return "survivor" end
  a=a.Parent
 end
 return nil
end
-- Cache candidate names; avoid full map traversal on periodic UI updates.
local itemNames={
 medkit="medkits",medickit="medkits",medkitpickup="medkits",
 gear="gears",gearpickup="gears",cog="gears",
 gift="gifts",present="gifts",eventgift="gifts",
 giftpickup="gifts",presentpickup="gifts",eventgiftpickup="gifts"
}
local function norm(v)
 return string.lower(tostring(v)):gsub("[^%w]","")
end
local function generatorName(n)
 return n=="generator" or n=="fakegenerator" or n=="hallucinationgenerator"
  or n:match("^generator%d+$") or n:match("^fakegenerator%d+$")
  or n=="dotgenerator" or n=="blobgenerator" or n=="geargenerator" or n=="lockgenerator"
  or n=="generatordot" or n=="generatorblob" or n=="generatorgear" or n=="generatorlock"
  or n=="numberlinkgenerator" or n=="blobnumberlinkgenerator"
end
local function generatorModel(o,map)
 if not o:IsA("Model") then return false end
 if generatorName(norm(o.Name)) then
  local a=o.Parent
  while a and a~=map do
   if a:IsA("Model") and generatorName(norm(a.Name)) then return false end
   a=a.Parent
  end
  return true
 end
 local parent=o.Parent
 return parent and parent:IsA("Folder") and norm(parent.Name)=="generators"
end
local function genValue(o,keys)
 for _,k in ipairs(keys) do
  local v=o:GetAttribute(k)
  if v~=nil then return v end
  local child=o:FindFirstChild(k)
  if child and (child:IsA("BoolValue") or child:IsA("StringValue") or child:IsA("NumberValue") or child:IsA("IntValue")) then return child.Value end
 end
 return nil
end
local function genInfo(o)
 local fake=genValue(o,{"IsFake","Fake","IsHallucination"})
 local name=norm(o.Name)
 if name:find("fakegenerator",1,true) or name:find("hallucinationgenerator",1,true) then fake=true end
 if type(fake)~="boolean" then fake=nil end
 local done=genValue(o,{"Completed","IsCompleted","Finished","IsFinished","Repaired","IsRepaired"})
 if type(done)~="boolean" then done=nil end
 local typ=genValue(o,{"PuzzleType","GeneratorType","MinigameType","Puzzle","Minigame"})
 local t=norm(typ or o.Name)
 local icon="?"
 if t:find("blob",1,true) then icon="≈"
 elseif t:find("dot",1,true) or t=="numberlink" or t=="numberlinkgenerator" then icon="●"
 elseif t:find("gear",1,true) or t:find("cog",1,true) then icon="⚙"
 elseif t:find("lock",1,true) then icon="◉" end
 return fake,done,icon
end
local palettes={
 {Color3.fromRGB(255,205,80),Color3.fromRGB(255,80,175),Color3.fromRGB(160,160,170)},
 {Color3.fromRGB(75,225,255),Color3.fromRGB(255,110,60),Color3.fromRGB(150,160,170)},
 {Color3.fromRGB(150,255,100),Color3.fromRGB(195,100,255),Color3.fromRGB(165,165,175)}
}
local function genMark(o,fake,done,icon)
 local palette=palettes[cfg.genPalette] or palettes[1]
 local color=done==true and palette[3] or fake==true and palette[2] or palette[1]
 mark(o,color,nil)
 local m=marks[o]
 if cfg.genIcons then
  local part=o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart",true)
  if not part then return end
  if not m.g then
   m.g=new("BillboardGui",markFolder,{Adornee=part,Size=UDim2.fromOffset(86,22),StudsOffset=Vector3.new(0,4,0),AlwaysOnTop=true,MaxDistance=600})
   m.gt=new("TextLabel",m.g,{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,TextSize=13,Font=Enum.Font.GothamBold,TextStrokeTransparency=.25})
  end
  local txt=icon..(done==true and "  ГОТОВ" or fake==true and "  ФЕЙК" or fake==nil and "  ?" or "")
  if m.gt.Text~=txt then m.gt.Text=txt end
  m.gt.TextColor3=color
 elseif m.g then m.g:Destroy(); m.g=nil; m.gt=nil end
end
local itemCache={}
local cachedMap=nil
local mapLinks={}
local scanEpoch=0
local function resetItemCache()
 scanEpoch=scanEpoch+1
 for _,c in ipairs(mapLinks) do c:Disconnect() end
 table.clear(mapLinks)
 table.clear(itemCache)
 cachedMap=nil
end
local function cacheItem(o)
 if not (o:IsA("Model") or o:IsA("BasePart")) then return end
 local n=string.lower(o.Name):gsub("[%s_%-]","")
 if itemNames[n] then itemCache[o]=n
 elseif generatorModel(o,cachedMap) then itemCache[o]="@generator" end
end
local function syncItemCache()
 local map=(cfg.medkits or cfg.gears or cfg.gifts or cfg.generators) and (W:FindFirstChild("Map") or W:FindFirstChild("GameMap")) or nil
 if map==cachedMap then return end
 resetItemCache()
 if not map then return end
 cachedMap=map
 local epoch=scanEpoch
 mapLinks[1]=map.DescendantAdded:Connect(cacheItem)
 mapLinks[2]=map.DescendantRemoving:Connect(function(o) itemCache[o]=nil; clearMark(o) end)
 task.spawn(function()
  local stack={map}
  local count=0
  while alive and epoch==scanEpoch and #stack>0 do
   local o=table.remove(stack)
   if o==map or o:IsDescendantOf(map) then
    if o~=map then cacheItem(o) end
    for _,child in ipairs(o:GetChildren()) do stack[#stack+1]=child end
   end
   count=count+1
   if count>=80 then count=0; R.Heartbeat:Wait() end
  end
 end)
end
local function inspectGenerator()
 local c=me.Character
 local root=c and c:FindFirstChild("HumanoidRootPart")
 if not root then return "Персонаж не найден" end
 local nearest,best=nil,math.huge
 for o,n in pairs(itemCache) do
  if n=="@generator" and o.Parent then
   local p=o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart",true)
   if p then
    local d=(p.Position-root.Position).Magnitude
    if d<best then nearest,best=o,d end
   end
  end
 end
 if not nearest or best>35 then return "Подойди к генератору (до 35 стад.)" end
 local lines={}
 local function put(t) if #lines<45 then lines[#lines+1]=t end end
 local function attrs(o)
  for k,v in pairs(o:GetAttributes()) do
   if type(v)=="number" or type(v)=="boolean" or type(v)=="string" then
    put(o.Name.." @"..k.."="..string.sub(tostring(v),1,90))
   end
  end
 end
 local fake,done,icon=genInfo(nearest)
 put("Generator: "..nearest.Name.." | type="..icon.." | done="..tostring(done).." | fake="..tostring(fake))
 attrs(nearest)
 for _,o in ipairs(nearest:GetDescendants()) do
  if #lines>=45 then break end
  attrs(o)
  if o:IsA("BoolValue") or o:IsA("StringValue") or o:IsA("NumberValue") or o:IsA("IntValue") then
   put(o.Name.."="..string.sub(tostring(o.Value),1,90))
  elseif o:IsA("ProximityPrompt") then
   put(o.Name.." prompt enabled="..tostring(o.Enabled))
  elseif o:IsA("BasePart") then
   local n=norm(o.Name)
   if n:find("light",1,true) or n:find("progress",1,true) or n:find("bar",1,true) or n:find("indicator",1,true) then
    put(o.Name.." RGB="..tostring(o.Color).." size="..tostring(o.Size))
   end
  end
 end
 local report=table.concat(lines,"\n")
 print("[NOVA GEN] "..report)
 if type(setclipboard)=="function" then
  local ok=pcall(setclipboard,report)
  if ok then return "Снимок скопирован и выведен в консоль" end
 end
 return "Снимок выведен в консоль: [NOVA GEN]"
end
local function updateMarks()
 syncItemCache()
 local keep={}
 local character=me.Character
 local origin=character and character:FindFirstChild("HumanoidRootPart")
 local inRound=character and role(character)~=nil
 local function distant(o)
  local target=o:FindFirstChild("HumanoidRootPart") or o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart",true)
  if not origin or not target then return false end
  local dist=(target.Position-origin.Position).Magnitude
  -- Hysteresis prevents HP blinking near the threshold.
  return dist >= ((marks[o] and marks[o].b) and 27 or 30)
 end
 local function collectibleGift(o,n)
  if not inRound then return false end
  local a=o
  while a and a~=W do
   local key=string.lower(a.Name)
   if string.find(key,"lobby",1,true) or string.find(key,"decor",1,true) then return false end
   a=a.Parent
  end
  if n=="giftpickup" or n=="presentpickup" or n=="eventgiftpickup" then return true end
  if n~="gift" and n~="present" and n~="eventgift" then return false end
  local prompt=o:FindFirstChildWhichIsA("ProximityPrompt",true)
  if prompt and prompt.Enabled then return true end
  return false
 end
 if cfg.players or cfg.hp then
  for _,p in ipairs(P:GetPlayers()) do
   local o=p.Character
   if p~=me and o and o:IsA("Model") then
    local h=o:FindFirstChildOfClass("Humanoid")
    if h and h.Health>0 then
     local r=role(o)
     if r=="killer" or r=="survivor" then
      local health=cfg.hp and r=="survivor" and distant(o) and h.Health or nil
      if cfg.players or health then
       local color=r=="killer" and Color3.fromRGB(255,65,80) or Color3.fromRGB(80,230,135)
       mark(o,color,health); marks[o].h.Enabled=cfg.players; keep[o]=true
      end
     end
    end
   end
  end
 end
 -- Only revisit cached candidates; preserve existing gift validation.
 if cachedMap then
  for o,n in pairs(itemCache) do
   if not o.Parent or not o:IsDescendantOf(cachedMap) then
    itemCache[o]=nil
   elseif not keep[o.Parent] then
    local col
    if n=="@generator" and cfg.generators and inRound then
     local fake,done,icon=genInfo(o)
     if (not cfg.genHideDone or done~=true) and (cfg.genFake or fake~=true) then genMark(o,fake,done,icon); keep[o]=true end
    elseif cfg.medkits and itemNames[n]=="medkits" then col=Color3.fromRGB(245,245,245)
    elseif cfg.gears and itemNames[n]=="gears" then col=Color3.fromRGB(255,190,60)
    elseif cfg.gifts and itemNames[n]=="gifts" and collectibleGift(o,n) then col=Color3.fromRGB(192,100,255) end
    if col then mark(o,col,nil); keep[o]=true end
   end
  end
 end
 for o in pairs(marks) do if not keep[o] or not o.Parent then clearMark(o) end end
end
local function safe(fn) local ok,e=pcall(fn); if not ok then log(tostring(e)); warn("[NOVA] "..tostring(e)) end end
local function startCameraBinding()
 R:UnbindFromRenderStep(fovBinding)
 R:BindToRenderStep(fovBinding,Enum.RenderPriority.Last.Value,function()
  if alive and gui.Parent and cfg.fov and W.CurrentCamera and W.CurrentCamera.FieldOfView~=cfg.angle then applyFov() end
 end)
end
local base=new("Frame",gui,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.fromOffset(760,360),BackgroundColor3=C.bg,BorderSizePixel=0})
corner(base,14); border(base,C.red)
local sc=new("UIScale",base,{Scale=1})
local function fit()
 local v=W.CurrentCamera and W.CurrentCamera.ViewportSize or Vector2.new(850,400)
 sc.Scale=math.min(1,math.max(.2,math.min((v.X-20)/760,(v.Y-24)/360)))
end
local vc
local function camera()
 if vc then vc:Disconnect() end
 restore("camera")
 if W.CurrentCamera then vc=W.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit) end
 fit(); safe(visual)
end
on(W:GetPropertyChangedSignal("CurrentCamera"),function() safe(camera) end); safe(camera)
local function label(p,t,x,y,w,h,size,col,bold)
 return new("TextLabel",p,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundTransparency=1,Text=t,TextSize=size or 14,TextColor3=col or C.white,Font=bold and Enum.Font.GothamBold or Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function btn(p,t,x,y,w,h,f)
 local b=new("TextButton",p,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundColor3=C.row,Text=t,TextColor3=C.white,Font=Enum.Font.GothamMedium,TextSize=13,BorderSizePixel=0})
 corner(b); b.Activated:Connect(f); return b
end
local head=new("Frame",base,{Size=UDim2.fromOffset(760,54),BackgroundColor3=Color3.fromRGB(48,13,22),BorderSizePixel=0})
corner(head,12); new("UIGradient",head,{Color=ColorSequence.new(Color3.fromRGB(92,18,30),C.bg)})
label(head,"NOVA",15,5,80,27,24,C.white,true)
label(head,"HUB ///",94,5,130,27,24,C.red,true)
label(head,"FORSAKEN  /  ВЕРСИЯ КЛИЕНТА",16,31,245,17,10,C.muted)
label(head,"v0.2.1",593,12,70,28,14,C.red,true)
local who=label(head,"Роль: —",275,12,300,28,13,C.muted)
local dock=new("Frame",gui,{Size=UDim2.fromOffset(280,42),Position=UDim2.new(.5,-140,1,-52),BackgroundColor3=C.bg,BorderSizePixel=0})
corner(dock,10); border(dock,C.red)
local open=btn(gui,"N///",12,66,48,40,function() base.Visible=not base.Visible end); border(open,C.red); open.TextColor3=C.red
btn(head,"—",676,10,34,34,function() base.Visible=false end)
local cleanup
btn(head,"×",716,10,34,34,function() cleanup() end)
local side=new("Frame",base,{Position=UDim2.fromOffset(0,54),Size=UDim2.fromOffset(154,306),BackgroundColor3=Color3.fromRGB(19,15,20),BorderSizePixel=0})
local search=new("TextBox",side,{Position=UDim2.fromOffset(9,8),Size=UDim2.fromOffset(136,30),Text="",PlaceholderText="Поиск функций…",ClearTextOnFocus=false,BackgroundColor3=C.row,TextColor3=C.white,PlaceholderColor3=C.muted,Font=Enum.Font.Gotham,TextSize=13}); corner(search)
local title=label(base,"Главная",169,57,580,30,19,C.white,true)
local scroll=new("ScrollingFrame",base,{Position=UDim2.fromOffset(164,92),Size=UDim2.fromOffset(586,258),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,ScrollBarImageColor3=C.red,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
local listLayout=new("UIListLayout",scroll,{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder})
local gridLayout=new("UIGridLayout",nil,{CellSize=UDim2.new(.5,-4,0,78),CellPadding=UDim2.fromOffset(7,7),FillDirectionMaxCells=2,SortOrder=Enum.SortOrder.LayoutOrder})
new("UIPadding",scroll,{PaddingRight=UDim.new(0,8),PaddingBottom=UDim.new(0,6)})
local defs={
 {"Освещение","Яркость карты","Visuals","light","brightness",0,50},
 {"Убрать туман","Настройка атмосферы","Visuals","fog"},
 {"Цветовой фильтр","Приглушённые цвета","Visuals","filter","saturation",0,70},
 {"Угол обзора (FOV)","Без растягивания экрана","Visuals","fov","angle",60,120},
 {"Уменьшить тени","Настройка графики","Visuals","shadows"},
 {"Подсветка игроков","Только убийцы и выжившие","ESP","players"},
 {"Цифры здоровья","Только выжившие издалека","ESP","hp"},
 {"Аптечки","Экспериментальное распознавание","ESP","medkits"},
 {"Шестерёнки","Экспериментальное распознавание","ESP","gears"},
 {"Подарки","Только в раунде; тестовый фильтр","ESP","gifts"},
 {"Генераторы","Экспериментальное распознавание","Generators","generators"},
 {"Значки типов","● точки / ≈ линии / ⚙ / ◉","Generators","genIcons"},
 {"Скрывать готовые","Только подтверждённое завершение","Generators","genHideDone"},
 {"Показывать фейковые","Только подтверждённые фейки","Generators","genFake"}
}
local names={Dashboard="Главная",ESP="Подсветка",Visuals="Графика",Generators="Генераторы",Killers="Убийцы",Survivors="Выжившие",Utility="Утилиты",Settings="Настройки"}
local function lower(t)
 local out={}
 for _,cp in utf8.codes(t) do
  if cp>=1040 and cp<=1071 then cp=cp+32 elseif cp==1025 then cp=1105 end
  out[#out+1]=utf8.char(cp)
 end
 return string.lower(table.concat(out))
end
local tabs={}
local tab="Dashboard"
local render
local qbuttons={}
local activeSlider=nil
local function refreshQuick()
 for k,b in pairs(qbuttons) do b.BackgroundColor3=cfg[k] and Color3.fromRGB(118,23,39) or C.row end
end
local function change(k)
 cfg[k]=not cfg[k]; safe(visual); safe(updateMarks); save(); refreshQuick(); render()
end
for i,n in ipairs({"Dashboard","ESP","Visuals","Generators","Killers","Survivors","Utility","Settings"}) do
 tabs[n]=btn(side,names[n],9,44+(i-1)*31,136,28,function() tab=n; search.Text=""; render() end)
end
local function add(d,index)
 local name,desc,section,key,sk,lo,hi=table.unpack(d)
 local row=new("Frame",scroll,{Size=UDim2.new(1,0,0,sk and 74 or 51),BackgroundColor3=C.panel,BorderSizePixel=0,LayoutOrder=index})
 corner(row); border(row)
 local nameLabel=label(row,name,10,4,180,24,14,C.white,true)
 nameLabel.Size=UDim2.new(1,-76,0,24)
 local descLabel=label(row,desc,10,27,180,18,11,C.muted)
 descLabel.Size=UDim2.new(1,-75,0,18)
 local b=btn(row,"",0,9,49,28,function() change(key) end)
 b.Position=UDim2.new(1,-59,0,9)
 b.BackgroundColor3=cfg[key] and C.red or Color3.fromRGB(64,60,68)
 local dot=new("Frame",b,{Position=UDim2.fromOffset(cfg[key] and 25 or 4,4),Size=UDim2.fromOffset(20,20),BackgroundColor3=C.white,BorderSizePixel=0}); corner(dot,20)
 if sk then
  local value=label(row,tostring(cfg[sk])..(sk=="angle" and "°" or "%"),0,48,48,20,12,C.red,true)
  value.Position=UDim2.new(1,-54,0,48)
  local track=btn(row,"",12,51,100,17,function() end)
  track.Size=UDim2.new(1,-76,0,17)
  local fill=new("Frame",track,{Size=UDim2.fromScale((cfg[sk]-lo)/(hi-lo),1),BackgroundColor3=C.red,BorderSizePixel=0}); corner(fill,6)
  local function update(x)
   cfg[sk]=math.floor(lo+math.clamp((x-track.AbsolutePosition.X)/math.max(track.AbsoluteSize.X,1),0,1)*(hi-lo)+.5)
   fill.Size=UDim2.fromScale((cfg[sk]-lo)/(hi-lo),1); value.Text=tostring(cfg[sk])..(sk=="angle" and "°" or "%"); safe(visual)
  end
  track.InputBegan:Connect(function(i)
   if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then
    activeSlider={input=i,touch=i.UserInputType==Enum.UserInputType.Touch,update=update,track=track}; update(i.Position.X)
   end
  end)
 end
end
render=function()
 activeSlider=nil
 for _,o in ipairs(scroll:GetChildren()) do if o:IsA("GuiObject") then o:Destroy() end end
 local q=lower(search.Text)
 local grid=tab=="Dashboard" and q==""
 if grid then listLayout.Parent=nil; gridLayout.Parent=scroll else gridLayout.Parent=nil; listLayout.Parent=scroll end
 title.Text=q=="" and names[tab] or "Результаты поиска"
 for n,b in pairs(tabs) do b.BackgroundColor3=n==tab and Color3.fromRGB(100,22,34) or C.row end
 local count=0
 for _,d in ipairs(defs) do
  if (q~="" and string.find(lower(d[1].." "..d[2]),q,1,true)) or (q=="" and (tab=="Dashboard" or d[3]==tab)) then count=count+1; add(d,count) end
 end
 if tab=="Generators" and q=="" then
  local pal=btn(scroll,({"Цвет: золото / розовый","Цвет: голубой / оранжевый","Цвет: лайм / фиолетовый"})[cfg.genPalette],0,0,565,36,function()
   cfg.genPalette=cfg.genPalette%3+1; save(); safe(updateMarks); render()
  end); pal.LayoutOrder=100
  local countGen=0
  for _,n in pairs(itemCache) do if n=="@generator" then countGen=countGen+1 end end
  label(scroll,"Кандидатов в кэше: "..countGen.."  |  ? — тип или статус неизвестен",0,0,565,24,12,C.muted).LayoutOrder=101
  local status
  local inspect=btn(scroll,"Диагностика ближайшего генератора",0,0,565,36,function()
   local ok,result=pcall(inspectGenerator)
   if status then status.Text=ok and result or "Ошибка диагностики: "..tostring(result) end
  end); inspect.LayoutOrder=102
  status=label(scroll,"Подойди к генератору и нажми кнопку",0,0,565,24,12,C.muted); status.LayoutOrder=103
 elseif tab=="Settings" and q=="" then
  local b=btn(scroll,"Сбросить настройки и вернуть графику",0,0,565,36,function()
   for k,v in pairs(defaults) do cfg[k]=v end; safe(visual); safe(updateMarks); save(); refreshQuick(); render()
  end); b.LayoutOrder=100
  label(scroll,type(writefile)=="function" and "Настройки сохраняются на устройстве" or "Настройки действуют только до выхода",0,0,565,24,12,C.muted).LayoutOrder=101
  for i,e in ipairs(errors) do label(scroll,e,0,0,565,21,11,C.muted).LayoutOrder=102+i end
 elseif count==0 then
  label(scroll,q~="" and "Ничего не найдено" or "Модуль пока не подключён в этой версии.",0,0,565,32,13,C.muted)
 end
end
on(search:GetPropertyChangedSignal("Text"),render)
on(U.InputChanged,function(i)
 local a=activeSlider
 if a and a.track.Parent and ((a.touch and i==a.input) or (not a.touch and i.UserInputType==Enum.UserInputType.MouseMovement)) then a.update(i.Position.X) end
end)
on(U.InputEnded,function(i)
 local a=activeSlider
 if a and ((a.touch and i==a.input) or (not a.touch and i.UserInputType==Enum.UserInputType.MouseButton1)) then activeSlider=nil; save() end
end)
for i,k in ipairs({"players","light","fog","fov"}) do
 qbuttons[k]=btn(dock,({"ESP","Свет","Туман","FOV"})[i],5+(i-1)*69,5,65,32,function() change(k) end)
end
local function drag(frame,handle)
 local start,orig,touch,active
 on(handle.InputBegan,function(i)
  if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then start=i.Position; orig=frame.Position; touch=i.UserInputType==Enum.UserInputType.Touch and i or nil; active=true end
 end)
 on(U.InputChanged,function(i)
  if active and (i==touch or (not touch and i.UserInputType==Enum.UserInputType.MouseMovement)) then
   local d=i.Position-start; frame.Position=UDim2.new(orig.X.Scale,orig.X.Offset+d.X,orig.Y.Scale,orig.Y.Offset+d.Y)
  end
 end)
 on(U.InputEnded,function(i) if i==touch or i.UserInputType==Enum.UserInputType.MouseButton1 then active=false end end)
end
drag(base,head); drag(dock,dock)
cleanup=function()
 if not alive then return end
 alive=false; save()
 resetItemCache()
 pcall(function() R:UnbindFromRenderStep(fovBinding) end)
 listLayout:Destroy(); gridLayout:Destroy()
 for g in pairs(own) do restore(g) end
 for o in pairs(marks) do clearMark(o) end
 for _,c in ipairs(con) do c:Disconnect() end
 if vc then vc:Disconnect() end
 fx:Destroy(); gui:Destroy()
end
on(stop.Event,cleanup)
on(U.InputBegan,function(i,p) if not p and i.KeyCode==Enum.KeyCode.Insert then base.Visible=not base.Visible end end)
on(L.ChildAdded,function(o) if o:IsA("Atmosphere") and cfg.fog then task.defer(function() if alive then safe(visual) end end) end end)
render(); refreshQuick()
safe(startCameraBinding)
safe(visual)
task.defer(function() if alive and gui.Parent then safe(updateMarks) end end)
task.spawn(function()
 while alive and gui.Parent do
  task.wait(1)
  if not alive or not gui.Parent then break end
  safe(updateMarks)
  safe(function() local r=me.Character and role(me.Character); who.Text="Роль: "..(r=="killer" and "Убийца" or r=="survivor" and "Выживший" or "Не определена") end)
 end
end)
log("Клиент запущен. Игровые модули ещё не проверены.")
