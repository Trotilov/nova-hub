-- NOVA SKINWALKER v0.7 TEST (elevator auto-drop)
-- DON'T TRUST YOUR FRIENDS [SKINWALKER] (KAJA Survivals)
-- Static build: game object names and server behavior require live testing.
-- Never treats an unverified NPC as a confirmed skinwalker.
local Players=game:GetService("Players")
local Lighting=game:GetService("Lighting")
local UIS=game:GetService("UserInputService")
local RunService=game:GetService("RunService")
local player=Players.LocalPlayer
if not player then return end
local env=(type(getgenv)=="function" and getgenv()) or _G
if type(env.NOVA_SKINWALKER_STOP)=="function" then
 pcall(env.NOVA_SKINWALKER_STOP)
end
local active=true
local links={}
local visuals={}
local highlightsShown=0
local highlightsByKind={}
local highlightLimits={npc=24,loot=12,top=1,elevator=4,player=12}
local labelsShown=0
local visualPositions={}
local prompts={}
local promptTimes={}
local clickDetectors={}
local clickTimes={}
local lastBestLoot=nil
local latestLootCandidates={}
local liftZones={}
local manualLiftCenter=nil
local liftSkipped=0
local dropState="Автодроп выкл."
local dropAttempts=0
local dropConfirmed=0
local dropBusy=false
local lastDropAttempt=-100
local attemptedDropTools=setmetatable({},{__mode="k"})
local statusLine
local debugUntil=0
local cfg={
 monster=true,loot=true,topLoot=true,elevator=true,players=false,nearby=true,labels=false,
 collect=false,protectElevator=true,autoDrop=false,dropUnknown=false,dropMethod="Auto",fullbright=false,speed=false,speedValue=24,range=100
}
local counts={npcs=0,copies=0,monsters=0,loot=0,elevator=0,players=0,picked=0}
local colors={
 suspect=Color3.fromRGB(255,87,108),
 unknown=Color3.fromRGB(237,153,95),
 loot=Color3.fromRGB(255,225,0),
 top=Color3.fromRGB(235,75,255),
 elevator=Color3.fromRGB(117,204,255),
 player=Color3.fromRGB(115,231,184)
}
local function con(c) links[#links+1]=c return c end
local function obj(kind,properties,parent)
 local o=Instance.new(kind)
 for k,v in pairs(properties or {}) do o[k]=v end
 o.Parent=parent
 return o
end
local function corner(o,r)
 return obj("UICorner",{CornerRadius=UDim.new(0,r or 9)},o)
end
local function getChar() return player.Character end
local function getHum()
 local ch=getChar()
 return ch and ch:FindFirstChildOfClass("Humanoid")
end
local function getRoot()
 local ch=getChar()
 return ch and ch:FindFirstChild("HumanoidRootPart")
end
local function partOf(item)
 if not item then return nil end
 if item:IsA("BasePart") then return item end
 if item:IsA("Tool") then
  return item:FindFirstChild("Handle") or item:FindFirstChildWhichIsA("BasePart",true)
 end
 if item:IsA("Attachment") then return partOf(item.Parent) end
 if item:IsA("Model") then
  return item.PrimaryPart or item:FindFirstChild("HumanoidRootPart") or item:FindFirstChildWhichIsA("BasePart",true)
 end
 if item.Parent then
  local parent=item.Parent
  if parent:IsA("BasePart") or parent:IsA("Model") or parent:IsA("Attachment") then return partOf(parent) end
 end
 return nil
end
local function hasAny(s,words)
 s=tostring(s or ""):lower()
 for _,w in ipairs(words) do
  if s:find(w,1,true) then return true end
 end
 return false
end
local words={
 loot={"scrap","loot","chest","crate","treasure","pickup","collectible","coin","cash","money","valuable","supply","сундук","добыч","ящик","лут"},
 elevator={"elevator","lift","extract","exit zone","лифт","эвакуац"},
 monster={"skinwalker","mimic","monster","creature","impostor","enemy","entity","mutant","stalker","монстр"},
 collect={"collect","take","grab","pick up","pickup","loot","search","забрать","собрать","подобрать","взять"},
 noCollect={"buy","sell","upgrade","shop","trade","purchase","cost","coin shop","elevator","lift","exit","extract","open door","выйти","купить","продать","двер","лифт"}
}
local function promptInfo(p)
 return (tostring(p.Name).." "..tostring(p.ActionText).." "..tostring(p.ObjectText).." "..(p.Parent and p.Parent.Name or "")):lower()
end
local function isLootPrompt(p)
 -- Trust interactable pickup prompts, NOT generic object names like "crate".
 if not p or not p.Parent or not p.Enabled then return false end
 local action=(tostring(p.ActionText).." "..tostring(p.Name)):lower()
 local full=promptInfo(p)
 if hasAny(full,words.noCollect) then return false end
 if hasAny(action,words.collect) then return true end
 -- Some pickups use a generic "Interact" action and an item-specific prompt name.
 if hasAny(action,{"interact","use","взаимодейств"}) and
    hasAny(full,{"medkit","radio","briefcase","scrap","tool","item","phone","loot","предмет"}) then
  return true
 end
 return false
end

-- Only compare prices that the game actually replicates to the client.
local priceKeys={"SellValue","SellPrice","LootValue","ItemValue","Worth","Price","CashValue","MoneyValue","Value"}
local function validPrice(v)
 if type(v)=="string" then
  v=v:gsub(",",""):gsub("%s",""):gsub("%$","")
  v=tonumber(v)
 end
 if type(v)=="number" and v==v and v>0 and v<1e12 then return v end
 return nil
end
local function directPrice(node)
 if not node then return nil end
 for _,key in ipairs(priceKeys) do
  local x=validPrice(node:GetAttribute(key))
  if x then return x end
  local child=node:FindFirstChild(key)
  if child and child:IsA("ValueBase") then
   local ok,value=pcall(function()return child.Value end)
   if ok then
    local v=validPrice(value)
    if v then return v end
   end
  end
 end
 local folder=node:FindFirstChild("Stats") or node:FindFirstChild("Data") or node:FindFirstChild("Values")
 if folder then
  for _,key in ipairs(priceKeys) do
   local child=folder:FindFirstChild(key)
   if child and child:IsA("ValueBase") then
    local ok,value=pcall(function()return child.Value end)
    if ok then
     local v=validPrice(value)
     if v then return v end
    end
   end
  end
 end
 return nil
end
local function itemPrice(item)
 local node=item
 for i=1,4 do
  if not node or node==workspace then break end
  local v=directPrice(node)
  if v then return v end
  node=node.Parent
 end
 return nil
end
local function isLootClick(detector)
 if not detector or not detector.Parent then return false end
 local node=detector.Parent
 local parent=node.Parent
 local ownName=node.Name:lower()
 local name=(node.Name.." "..(parent and parent.Name or "")):lower()
 if hasAny(ownName,{"decor","decoration","door","elevator","button","switch","shop",
                    "crate","chest","table","desk","ящик","стол","двер","лифт"}) then
  return false
 end
 if itemPrice(node) then return true end
 local ancestor=node
 for i=1,5 do
  if not ancestor or ancestor==workspace then break end
  if ancestor:GetAttribute("IsLoot")==true or
     ancestor:GetAttribute("Pickup")==true or
     ancestor:GetAttribute("Collectible")==true or
     ancestor:GetAttribute("IsItem")==true then return true end
  if (ancestor:IsA("Folder") or ancestor:IsA("Model")) and
      hasAny(ancestor.Name,{"lootitems","loot_items","droppeditems",
                            "worlditems","collectibles","pickups"}) then
   return true
  end
  ancestor=ancestor.Parent
 end
 return hasAny(name,{"pickup","collectible","looseitem","loose_item","scrap","medkit",
                      "money","cash","valuable","itemdrop","item_drop","treasureitem"})
end
local function interactionPart(interaction)
 local p=interaction and interaction.Parent
 if p and p:IsA("Attachment") then return p.Parent end
 return partOf(p)
end
local function interactionPos(interaction)
 local p=interaction and interaction.Parent
 if not p then return nil end
 if p:IsA("Attachment") then return p.WorldPosition end
 local part=interactionPart(interaction)
 return part and part.Position or nil
end
local function interactionDistance(interaction,root)
 local pos=interactionPos(interaction)
 if not pos or not root then return math.huge end
 local d=(pos-root.Position).Magnitude
 local ch=getChar()
 local head=ch and ch:FindFirstChild("Head")
 if head and head:IsA("BasePart") then
  d=math.min(d,(pos-head.Position).Magnitude)
 end
 return d
end

local function isLiftName(name)
 local s=tostring(name or ""):lower()
 return s=="lift" or s=="elevator" or s=="лифт" or
   hasAny(s,{"elevatorfloor","elevatorplatform","liftfloor","liftplatform",
             "elevator_model","liftmodel","лифтов"})
end

local function hasLiftAncestor(instance)
 local node=instance
 while node and node~=workspace do
  if isLiftName(node.Name) then return true end
  node=node.Parent
 end
 return false
end

local function liftZoneInside(point,extra)
 extra=extra or 0
 if manualLiftCenter and (point-manualLiftCenter).Magnitude <= 16+extra then
  return true
 end
 for _,zone in ipairs(liftZones) do
  if zone.type=="box" then
   local p=zone.cf:PointToObjectSpace(point)
   if math.abs(p.X)<=zone.size.X*.5+3+extra and
      math.abs(p.Z)<=zone.size.Z*.5+3+extra and
      math.abs(p.Y)<=zone.size.Y*.5+7+extra then return true end
  elseif (point-zone.pos).Magnitude<=zone.radius+extra then
   return true
  end
 end
 return false
end

local function scanLiftZones(descendants)
 table.clear(liftZones)
 local count=0
 for _,thing in ipairs(descendants) do
  if count>=12 then break end
  if isLiftName(thing.Name) then
   if thing:IsA("Model") then
    local ok,cf,size=pcall(function()
     local f,sz=thing:GetBoundingBox()
     return f,sz
    end)
    if ok and size and size.X<=100 and size.Z<=100 and size.Y<=140 then
     liftZones[#liftZones+1]={type="box",cf=cf,size=size}
     count=count+1
    end
   elseif thing:IsA("BasePart") then
    if thing.Size.X<=100 and thing.Size.Z<=100 then
     liftZones[#liftZones+1]={type="box",cf=thing.CFrame,size=thing.Size}
     count=count+1
    end
   end
  end
 end
 -- Fallback: actual elevator-related prompts even if the lift model is named generically.
 if #liftZones==0 then
  for p in pairs(prompts) do
   if p.Parent and hasAny(promptInfo(p),{"elevator","lift","лифт"}) then
    local part=partOf(p.Parent)
    if part then
     liftZones[#liftZones+1]={type="sphere",pos=part.Position,radius=17}
     if #liftZones>=5 then break end
    end
   end
  end
 end
end
local function setStatus(s,hold)
 if statusLine then
  statusLine.Text=s
  debugUntil=os.clock()+(hold or 0)
 end
end
local gui=obj("ScreenGui",{
 Name="NOVA_SKINWALKER_V07",ResetOnSpawn=false,IgnoreGuiInset=true,
 DisplayOrder=1250,ZIndexBehavior=Enum.ZIndexBehavior.Sibling
},player:WaitForChild("PlayerGui"))
local W,H=workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.X or 850,
 workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.Y or 500
local panelH=math.max(245,math.min(338,H-22))
local panel=obj("Frame",{
 Name="Panel",BackgroundColor3=Color3.fromRGB(15,13,22),BorderSizePixel=0,
 Size=UDim2.fromOffset(250,panelH),
 Position=UDim2.new(0,14,.5,-panelH/2),Active=true
},gui)
corner(panel,13)
obj("UIStroke",{
 Color=Color3.fromRGB(235,62,91),Thickness=1,Transparency=.2
},panel)
local header=obj("Frame",{
 BackgroundTransparency=1,Size=UDim2.new(1,-13,0,36),
 Position=UDim2.fromOffset(8,5),Active=true
},panel)
obj("TextLabel",{
 BackgroundTransparency=1,Size=UDim2.new(1,-62,0,21),Position=UDim2.fromOffset(5,0),
 Font=Enum.Font.GothamBold,Text="NOVA / SKINWALKER",TextColor3=Color3.fromRGB(253,242,245),
 TextSize=13,TextXAlignment=Enum.TextXAlignment.Left
},header)
obj("TextLabel",{
 BackgroundTransparency=1,Size=UDim2.new(1,-65,0,12),Position=UDim2.fromOffset(5,20),
 Font=Enum.Font.Gotham,Text="KAJA Survivals  ·  v0.7 TEST",TextSize=10,
 TextColor3=Color3.fromRGB(242,101,124),TextXAlignment=Enum.TextXAlignment.Left
},header)
local openButton=obj("TextButton",{
 Visible=false,Size=UDim2.fromOffset(64,29),Position=UDim2.new(0,10,.5,-16),
 BackgroundColor3=Color3.fromRGB(213,52,79),BorderSizePixel=0,
 Text="NOVA",TextColor3=Color3.new(1,1,1),Font=Enum.Font.GothamBold,TextSize=12
},gui)
corner(openButton,8)
local stopped=false
local stop
local function headButton(text,offset,fn)
 local b=obj("TextButton",{
  Position=UDim2.new(1,offset,0,4),Size=UDim2.fromOffset(24,24),
  Text=text,TextSize=17,Font=Enum.Font.GothamBold,
  BackgroundColor3=Color3.fromRGB(42,34,46),
  TextColor3=Color3.new(1,1,1),BorderSizePixel=0
 },header)
 corner(b,7)
 con(b.MouseButton1Click:Connect(fn))
end
headButton("—",-55,function() panel.Visible=false openButton.Visible=true end)
headButton("×",-28,function() if stop then stop() end end)

-- Drag the collapsed button directly with a finger; tap without dragging to reopen.
local collapsedInput=nil
local collapsedStart=nil
local collapsedOrigin=nil
local collapsedMoved=false
con(openButton.InputBegan:Connect(function(input)
 if input.UserInputType==Enum.UserInputType.Touch or
    input.UserInputType==Enum.UserInputType.MouseButton1 then
  collapsedInput=input
  collapsedStart=Vector2.new(input.Position.X,input.Position.Y)
  collapsedOrigin=Vector2.new(openButton.AbsolutePosition.X,openButton.AbsolutePosition.Y)
  collapsedMoved=false
 end
end))
con(UIS.InputChanged:Connect(function(input)
 if not collapsedInput or not collapsedStart then return end
 if collapsedInput.UserInputType==Enum.UserInputType.Touch then
  if input~=collapsedInput then return end
 elseif input.UserInputType~=Enum.UserInputType.MouseMovement then
  return
 end
 local current=Vector2.new(input.Position.X,input.Position.Y)
 local delta=current-collapsedStart
 if delta.Magnitude>7 then collapsedMoved=true end
 if collapsedMoved then
  local camera=workspace.CurrentCamera
  local viewport=camera and camera.ViewportSize or Vector2.new(W,H)
  local x=math.clamp(collapsedOrigin.X+delta.X,0,math.max(0,viewport.X-openButton.AbsoluteSize.X))
  local y=math.clamp(collapsedOrigin.Y+delta.Y,0,math.max(0,viewport.Y-openButton.AbsoluteSize.Y))
  openButton.Position=UDim2.fromOffset(x,y)
 end
end))
con(UIS.InputEnded:Connect(function(input)
 if input==collapsedInput or (collapsedInput and
    collapsedInput.UserInputType==Enum.UserInputType.MouseButton1 and
    input.UserInputType==Enum.UserInputType.MouseButton1) then
  collapsedInput=nil
 end
end))
con(openButton.MouseButton1Click:Connect(function()
 if collapsedMoved then return end
 panel.Visible=true
 openButton.Visible=false
end))
local sub=obj("TextLabel",{
 BackgroundTransparency=1,Size=UDim2.new(1,-20,0,15),Position=UDim2.fromOffset(10,41),
 Text="NPC — вся карта · Лут — рядом",
 TextColor3=Color3.fromRGB(194,177,192),TextSize=9,Font=Enum.Font.Gotham,
 TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top
},panel)
local scroll=obj("ScrollingFrame",{
 BackgroundTransparency=1,BorderSizePixel=0,
 Size=UDim2.new(1,-16,1,-133),Position=UDim2.fromOffset(9,60),
 ScrollBarThickness=3,ScrollBarImageColor3=Color3.fromRGB(229,68,95),
 CanvasSize=UDim2.fromOffset(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y
},panel)
obj("UIListLayout",{SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,3)},scroll)
obj("UIPadding",{
 PaddingTop=UDim.new(0,4),PaddingBottom=UDim.new(0,6),
 PaddingRight=UDim.new(0,7),PaddingLeft=UDim.new(0,3)
},scroll)
statusLine=obj("TextLabel",{
 BackgroundColor3=Color3.fromRGB(35,29,39),BorderSizePixel=0,
 Size=UDim2.new(1,-18,0,62),Position=UDim2.new(0,9,1,-68),
 Text="Запуск...",TextSize=10,TextColor3=Color3.fromRGB(230,216,231),
 Font=Enum.Font.Code,TextWrapped=true,
 TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center
},panel)
corner(statusLine,8)
obj("UIPadding",{PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8)},statusLine)
local function row(label,click)
 local b=obj("TextButton",{
  BackgroundColor3=Color3.fromRGB(37,32,44),BorderSizePixel=0,
  Size=UDim2.new(1,-2,0,29),Text="  "..label,TextSize=11,
  TextColor3=Color3.fromRGB(247,238,244),
  Font=Enum.Font.GothamMedium,TextXAlignment=Enum.TextXAlignment.Left
 },scroll)
 corner(b,7)
 con(b.MouseButton1Click:Connect(function()
  local ok,err=pcall(click)
  if not ok then setStatus("Ошибка: "..tostring(err):sub(1,150),8) end
 end))
 return b
end
local function section(txt)
 local v=obj("TextLabel",{
  BackgroundTransparency=1,Size=UDim2.new(1,-4,0,20),Text="  "..txt,
  TextColor3=Color3.fromRGB(244,81,108),TextSize=11,
  Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Left
 },scroll)
 return v
end
local function toggle(label,key)
 local b
 local function draw()
  b.Text=(cfg[key] and "  ●  " or "  ○  ")..label
  b.TextColor3=cfg[key] and Color3.fromRGB(255,145,164) or Color3.fromRGB(247,238,244)
 end
 b=row("",function() cfg[key]=not cfg[key];draw() end)
 draw()
 return b
end
section("ПОДСВЕТКА")
toggle("Монстры и NPC: ESP по всей карте","monster")
toggle("Лут и предметы","loot")
toggle("Самый дорогой лут на этаже","topLoot")
toggle("Лифт / выход","elevator")
toggle("Настоящие игроки","players")
toggle("Предупреждение о близком NPC","nearby")
toggle("Небольшие подписи без фона (макс. 4)","labels")
section("УДОБСТВО")
toggle("Автоподбор лута","collect")
toggle("Не собирать в зоне лифта","protectElevator")
toggle("Автодроп лута в лифте (тест)","autoDrop")
toggle("Также выгружать обычные Tools","dropUnknown")
local dropMethodButton
dropMethodButton=row("Метод дропа: Auto",function()
 local values={"Auto","UI","Backspace","Q","G","X","R"}
 local index=1
 for i,v in ipairs(values) do if v==cfg.dropMethod then index=i break end end
 cfg.dropMethod=values[index%#values+1]
 dropMethodButton.Text="  Метод дропа: "..cfg.dropMethod
 setStatus("Дроп: "..cfg.dropMethod..
  "\nAuto — кнопка Drop, иначе Backspace.\nРаботает только в отмеченном лифте.",9)
end)
toggle("Fullbright","fullbright")
local speedToggle=toggle("Скорость ходьбы","speed")
local speedButton
speedButton=row("Скорость: 24",function()
 local values={20,24,28,32}
 local index=1
 for i,v in ipairs(values) do if v==cfg.speedValue then index=i break end end
 cfg.speedValue=values[index%#values+1]
 speedButton.Text="  Скорость: "..cfg.speedValue
end)
local speedChecking=false
row("Проверить РЕАЛЬНУЮ скорость",function()
 if speedChecking then
  setStatus("Измерение уже идёт. Двигайся прямо.",5)
  return
 end
 local hum=getHum()
 local root=getRoot()
 if not hum or not root then
  setStatus("Нет персонажа для измерения скорости",7)
  return
 end
 speedChecking=true
 setStatus("Иди или беги прямо, пока идёт измерение!",6)
 task.spawn(function()
  local lastPos=root.Position
  local lastTime=os.clock()
  local travel=0
  local movingTime=0
  for i=1,34 do
   if not active or not hum.Parent or not root.Parent then break end
   task.wait(.10)
   local now=os.clock()
   local newPos=root.Position
   local dx=Vector3.new(newPos.X-lastPos.X,0,newPos.Z-lastPos.Z).Magnitude
   local dt=now-lastTime
   if dt>0 and dt<.7 and hum.MoveDirection.Magnitude>.15 and
      hum.FloorMaterial~=Enum.Material.Air and dx/dt<80 then
    travel=travel+dx
    movingTime=movingTime+dt
   end
   lastPos=newPos
   lastTime=now
  end
  speedChecking=false
  if not active then return end
  if movingTime>.45 then
   local actual=travel/movingTime
   local configured=cfg.speed and ("NOVA "..cfg.speedValue) or "NOVA выкл."
   setStatus(string.format("WalkSpeed: %.1f | %s\nФактическое движение: %.1f studs/с\nИзмерено %.1f с во время ходьбы",
     hum.WalkSpeed,configured,actual,movingTime),16)
  else
   setStatus("Скорость не измерена: нужно идти по земле, а не стоять.",12)
  end
 end)
end)
local rangeButton
rangeButton=row("Радиус лута / лифта: 100 studs",function()
 local values={70,100,150}
 local index=1
 for i,v in ipairs(values) do if v==cfg.range then index=i break end end
 cfg.range=values[index%#values+1]
 rangeButton.Text="  Радиус лута / лифта: "..cfg.range.." studs"
end)
section("ДИАГНОСТИКА")
local manualLiftButton
manualLiftButton=row("Запомнить зону лифта здесь",function()
 if manualLiftCenter then
  manualLiftCenter=nil
  manualLiftButton.Text="  Запомнить зону лифта здесь"
  setStatus("Ручная зона лифта очищена",5)
 else
  local root=getRoot()
  if not root then setStatus("Персонаж не найден",5) return end
  manualLiftCenter=root.Position
  manualLiftButton.Text="  Убрать ручную зону лифта"
  setStatus("Лифт отмечен: защита подбора в радиусе 16 studs",7)
 end
end)
local manualReport=""
local diagnostics=row("Проверить игровые объекты",function()
 local me=getRoot()
 if not me then setStatus("Персонаж пока не загружен",5) return end
 local models,ps,keys={},0,{}
 local seen={}
 for _,it in ipairs(workspace:GetDescendants()) do
  if it:IsA("Model") and it:FindFirstChildOfClass("Humanoid") and
    not Players:GetPlayerFromCharacter(it) then
   if #models<5 then models[#models+1]=it.Name end
  elseif it:IsA("ProximityPrompt") then
   ps=ps+1
   local nm=(it.ActionText~="" and it.ActionText or it.Name)
   if not seen[nm] and #keys<5 then seen[nm]=true keys[#keys+1]=nm end
  end
 end
 local clicks=0
  local priced=0
  for c in pairs(clickDetectors) do if c.Parent then clicks=clicks+1 end end
  for _,c in ipairs(latestLootCandidates) do if c.price then priced=priced+1 end end
  manualReport="NPC: "..(#models>0 and table.concat(models,", ") or "нет")..
   "\nPrompts: "..ps.." | Click: "..clicks.." | Цены: "..priced..
   "\nЛифтовые зоны: "..#liftZones
 setStatus(manualReport:sub(1,290),12)
end)
local topDebug=row("Цена и предметы (проверка)",function()
 local best=lastBestLoot
 local total=#latestLootCandidates
 local withPrice=0
 local tableClicks=0
 for _,c in ipairs(latestLootCandidates) do if c.price then withPrice=withPrice+1 end end
 for c in pairs(clickDetectors) do
  if c.Parent and isLootClick(c) then tableClicks=tableClicks+1 end
 end
 if best then
  setStatus("Самый дорогой: "..tostring(best.name):sub(1,38)..
   "\nЦена: "..tostring(best.price).." | с ценой: "..withPrice.."/"..total..
   "\nClickAPI: "..(type(fireclickdetector)=="function" and "ДА" or "НЕТ").." | кликов: "..tableClicks,14)
 else
  setStatus("Цена лута не найдена в доступных данных."..
   "\nКандидатов: "..total.." | с ценой: "..withPrice..
   "\nClickAPI: "..(type(fireclickdetector)=="function" and "ДА" or "НЕТ").." | кликов: "..tableClicks,14)
 end
end)
local placeButton=row("Проверить PlaceId",function()
 setStatus("PlaceId: "..tostring(game.PlaceId)..
 "\nИзвестный стартовый PlaceId: 123104944483519\nВозможно, раунд проходит в другом Place.",10)
end)

-- Touch-friendly drag from header only.
local dragging=false
local dragStart,startPosition=nil,nil
con(header.InputBegan:Connect(function(input)
 if input.UserInputType==Enum.UserInputType.Touch or
   input.UserInputType==Enum.UserInputType.MouseButton1 then
  dragging=true dragStart=input.Position startPosition=panel.Position
 end
end))
con(UIS.InputChanged:Connect(function(input)
 if not dragging then return end
 if input.UserInputType~=Enum.UserInputType.Touch and
    input.UserInputType~=Enum.UserInputType.MouseMovement then return end
 local delta=input.Position-dragStart
 panel.Position=UDim2.new(startPosition.X.Scale,startPosition.X.Offset+delta.X,
  startPosition.Y.Scale,startPosition.Y.Offset+delta.Y)
end))
con(UIS.InputEnded:Connect(function(input)
 if input.UserInputType==Enum.UserInputType.Touch or
  input.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end
end))

local function addPrompt(v)
 if v:IsA("ProximityPrompt") then
  prompts[v]=true
 elseif v:IsA("ClickDetector") then
  clickDetectors[v]=true
 end
end
for _,v in ipairs(workspace:GetDescendants()) do addPrompt(v) end
con(workspace.DescendantAdded:Connect(addPrompt))
con(workspace.DescendantRemoving:Connect(function(v)
 prompts[v]=nil
 promptTimes[v]=nil
 clickDetectors[v]=nil
 clickTimes[v]=nil
end))
local function clearVisuals()
 for _,v in ipairs(visuals) do pcall(function()v:Destroy()end) end
 table.clear(visuals)
 highlightsShown=0
 table.clear(highlightsByKind)
 labelsShown=0
 table.clear(visualPositions)
end
local function mark(target,part,label,color,kind)
 -- No black label rectangles. High-visibility fill on loot only.
 if not part or not part.Parent then return false end
 kind=kind or "npc"
 if (highlightsByKind[kind] or 0)>=(highlightLimits[kind] or 4) then return false end
 local pos=part.Position
 for _,prior in ipairs(visualPositions) do
  if prior.kind==kind and (prior.pos-pos).Magnitude<(kind=="loot" and 1.2 or 3.5) then return false end
 end
 local isLoot=kind=="loot" or kind=="top"
 local h=obj("Highlight",{
  Adornee=target,FillColor=color,
  OutlineColor=kind=="top" and Color3.fromRGB(255,255,255) or color,
  FillTransparency=kind=="top" and .08 or (isLoot and .30 or .83),
  OutlineTransparency=isLoot and 0 or .12,
  DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
 },workspace)
 visuals[#visuals+1]=h
 highlightsShown=highlightsShown+1
 highlightsByKind[kind]=(highlightsByKind[kind] or 0)+1
 visualPositions[#visualPositions+1]={pos=pos,kind=kind}
 if cfg.labels and labelsShown<4 then
  local root=getRoot()
  local dist=root and (pos-root.Position).Magnitude or math.huge
  if dist<=35 then
   local b=obj("BillboardGui",{
    Adornee=part,AlwaysOnTop=false,
    MaxDistance=35,
    Size=UDim2.fromOffset(105,18),
    StudsOffset=Vector3.new(0,2.4,0)
   },gui)
   visuals[#visuals+1]=b
   labelsShown=labelsShown+1
   obj("TextLabel",{
    BackgroundTransparency=1,BorderSizePixel=0,
    Size=UDim2.fromScale(1,1),
    Font=Enum.Font.GothamBold,TextSize=10,
    TextStrokeColor3=Color3.fromRGB(30,18,30),
    TextStrokeTransparency=.30,
    TextTruncate=Enum.TextTruncate.AtEnd,
    Text=label,TextColor3=color
   },b)
  end
 end
 return true
end
local function identityMatch(model)
 local name=model.Name:lower()
 for _,p in ipairs(Players:GetPlayers()) do
  if model~=p.Character then
   if name==p.Name:lower() or name==p.DisplayName:lower() then return true end
  end
 end
 return false
end
local npcCandidates={}
local function scan()
 clearVisuals()
 counts.npcs=0 counts.copies=0 counts.monsters=0 counts.loot=0 counts.elevator=0 counts.players=0
 table.clear(npcCandidates)
 local root=getRoot()
 if not root then return end
 local me=root.Position
 local maxRange=cfg.range
 local already={}
 local models=workspace:GetDescendants()
 -- Pickable items can use ProximityPrompt, ClickDetector or a dropped Tool.
 -- Do not treat decorative boxes/crates as loot based on their names.
 scanLiftZones(models)
 local pickupCandidates={}
 local seenTargets={}
 local function offer(target,part,name,priceNode,position)
  if not part or not part.Parent then return end
  if seenTargets[part] then return end
  seenTargets[part]=true
  local p=position or part.Position
  local entry={
   target=target,part=part,name=name,
   label="ЛУТ: "..name,
   pos=p,dist=(p-me).Magnitude,
   price=itemPrice(priceNode or target) or itemPrice(part)
  }
  pickupCandidates[#pickupCandidates+1]=entry
 end
 if cfg.loot or cfg.topLoot then
  for p in pairs(prompts) do
   if p.Parent and isLootPrompt(p) then
    local part=interactionPart(p)
    local pos=interactionPos(p)
    if part and pos then
     offer(part,part,p.ObjectText~="" and p.ObjectText or part.Name,p.Parent,pos)
    end
   end
  end
  for detector in pairs(clickDetectors) do
   if detector.Parent and isLootClick(detector) then
    local part=interactionPart(detector)
    local pos=interactionPos(detector)
    if part and pos then
     offer(part,part,part.Name,detector.Parent,pos)
    end
   end
  end
  for _,thing in ipairs(models) do
   if thing:IsA("Tool") and thing:IsDescendantOf(workspace) then
    local part=partOf(thing)
    local owner=thing:FindFirstAncestorOfClass("Model")
    if part and (not owner or not owner:FindFirstChildOfClass("Humanoid")) then
     offer(thing,part,thing.Name,thing)
    end
   end
  end
 end
 table.clear(latestLootCandidates)
 for _,entry in ipairs(pickupCandidates) do
  latestLootCandidates[#latestLootCandidates+1]=entry
 end
 lastBestLoot=nil
 if cfg.topLoot then
  for _,entry in ipairs(pickupCandidates) do
   -- All replicated items on the current Y-level, including distant rooms.
   if entry.price and math.abs(entry.pos.Y-me.Y)<=16 and
     not liftZoneInside(entry.pos,1) then
    if not lastBestLoot or entry.price>lastBestLoot.price then
     lastBestLoot=entry
    end
   end
  end
  if lastBestLoot then
   mark(lastBestLoot.target,lastBestLoot.part,
    "ТОП: "..lastBestLoot.name.." ("..tostring(lastBestLoot.price)..")",
    colors.top,"top")
  end
 end
 if cfg.loot then
  table.sort(pickupCandidates,function(a,b)return a.dist<b.dist end)
  for _,entry in ipairs(pickupCandidates) do
   if counts.loot>=12 then break end
   if entry.dist<=maxRange and entry~=lastBestLoot then
    if mark(entry.target,entry.part,entry.label,colors.loot,"loot") then
     counts.loot=counts.loot+1
    end
   end
  end
 end
 -- Elevator ESP remains separate, still using the user's normal distance setting.
 if cfg.elevator then
  for _,thing in ipairs(models) do
   if counts.elevator>=3 then break end
   if (thing:IsA("Model") or thing:IsA("BasePart")) and
      isLiftName(thing.Name) then
    local part=partOf(thing)
    if part and (part.Position-me).Magnitude<=maxRange then
     if mark(thing,part,"ЛИФТ: "..thing.Name,colors.elevator,"elevator") then
      counts.elevator=counts.elevator+1
     end
    end
   end
  end
 end
 -- Player characters are confirmed by the Players service, not by their model names.
 if cfg.players then
  for _,p in ipairs(Players:GetPlayers()) do
   if p~=player and p.Character then
    local c=p.Character
    local part=partOf(c)
    if part and (part.Position-me).Magnitude<=maxRange then
     counts.players=counts.players+1
     mark(c,part,"ИГРОК: "..p.DisplayName,colors.player,"player")
     already[c]=true
    end
   end
  end
 end
 -- Monster/NPC models are checked globally without the loot ESP distance.
 -- StreamingEnabled can still hide distant models not replicated to client.
 if cfg.monster then
  local suspects={}
  for _,thing in ipairs(models) do
   if thing:IsA("Model") and thing~=getChar() and
       not Players:GetPlayerFromCharacter(thing) then
    local hum=thing:FindFirstChildOfClass("Humanoid")
    local danger=hasAny(thing.Name,words.monster)
    if (hum and hum.Health>0) or (danger and not hum) then
     local part=partOf(thing)
     if part then
      local matching=identityMatch(thing)
      suspects[#suspects+1]={
       model=thing,part=part,match=matching,danger=danger,
       rank=(matching or danger) and 0 or 1,
       dist=(part.Position-me).Magnitude
      }
     end
    end
   end
  end
  -- Favor suspected monsters/doubles over ordinary NPCs.
  table.sort(suspects,function(a,b)
   if a.rank~=b.rank then return a.rank<b.rank end
   return a.dist<b.dist
  end)
  for _,entry in ipairs(suspects) do
   if counts.npcs>=highlightLimits.npc then break end
   local thing=entry.model
   local part=entry.part
   local matching,dangerous=entry.match,entry.danger
   local col=(matching or dangerous) and colors.suspect or colors.unknown
   local label=matching and "ВОЗМОЖНЫЙ ДВОЙНИК: "..thing.Name or
     dangerous and "ПОДОЗРИТЕЛЬНАЯ МОДЕЛЬ: "..thing.Name or
     "NPC (НЕ ПРОВЕРЕН): "..thing.Name
   if mark(thing,part,label,col,"npc") then
    counts.npcs=counts.npcs+1
    npcCandidates[#npcCandidates+1]={model=thing,part=part}
    if matching then counts.copies=counts.copies+1 end
    if dangerous then counts.monsters=counts.monsters+1 end
   end
  end
 end

end
local function autoCollect()
 if not cfg.collect then return end
 local hasPromptAPI=type(fireproximityprompt)=="function"
 local hasClickAPI=type(fireclickdetector)=="function"
 if not hasPromptAPI and not hasClickAPI then return end
 local root=getRoot()
 if not root then return end
 local now=os.clock()
 if (cfg.protectElevator or cfg.autoDrop) and liftZoneInside(root.Position,2) then
  liftSkipped=liftSkipped+1
  return -- safe when standing in an identified elevator zone
 end
 local activated=0
 if hasPromptAPI then
  for p in pairs(prompts) do
   if activated>=4 then break end
   if p.Parent and p.Enabled and isLootPrompt(p) and
      now-(promptTimes[p] or -100)>3 and
      (not (cfg.protectElevator or cfg.autoDrop) or not hasLiftAncestor(p.Parent)) then
    local pos=interactionPos(p)
    if pos then
     local range=math.min(p.MaxActivationDistance or 10,13)
     if range>0 and interactionDistance(p,root)<=range+.75 and
        (not (cfg.protectElevator or cfg.autoDrop) or not liftZoneInside(pos,1)) then
      promptTimes[p]=now
      local ok=pcall(fireproximityprompt,p)
      if ok then counts.picked=counts.picked+1 activated=activated+1 end
     end
    end
   end
  end
 end
 -- Tabletop items sometimes expose a ClickDetector instead of a ProximityPrompt.
 if hasClickAPI and activated<4 then
  for click in pairs(clickDetectors) do
   if activated>=4 then break end
   if click.Parent and isLootClick(click) and
      now-(clickTimes[click] or -100)>3 and
      (not (cfg.protectElevator or cfg.autoDrop) or not hasLiftAncestor(click.Parent)) then
    local pos=interactionPos(click)
    if pos then
     local range=math.min(click.MaxActivationDistance or 10,13)
     if range>0 and interactionDistance(click,root)<=range+.75 and
        (not (cfg.protectElevator or cfg.autoDrop) or not liftZoneInside(pos,1)) then
      clickTimes[click]=now
      local ok=pcall(fireclickdetector,click)
      if ok then counts.picked=counts.picked+1 activated=activated+1 end
     end
    end
   end
  end
 end
end

-- Elevator unloading is opt-in. The player marks the elevator via the existing menu.
-- Do not guess Drop remotes. Only use visible game UI or ordinary Roblox tool dropping.
local dropGearWords={"flashlight","lantern","torch","gun","pistol","rifle","shotgun",
 "revolver","sword","knife","blade","scanner","weapon","ammo","bandage",
 "first aid","medkit","radio","walkie","backpack","keycard","фонар","оруж",
 "пистолет","винтов","меч","нож","аптеч","ключ"}
local dropLootWords={"loot","scrap","valuable","treasure","collectible","itemdrop",
 "artifact","cash","money","gold","diamond","gem","coin","luggage","чемодан",
 "добыч","ценност","монет","золот","алмаз","сокровищ","хлам"}
local function toolHasLootMarker(tool)
 if not tool or not tool:IsA("Tool") then return false end
 if tool:GetAttribute("IsLoot")==true or tool:GetAttribute("Loot")==true or
    tool:GetAttribute("Sellable")==true or tool:GetAttribute("IsValuable")==true then
  return true
 end
 if directPrice(tool) then return true end
 local name=tool.Name:lower()
 return hasAny(name,dropLootWords) and not hasAny(name,dropGearWords)
end
local function gearTool(tool)
 return tool and hasAny(tool.Name,dropGearWords) and not
     (tool:GetAttribute("IsLoot")==true or tool:GetAttribute("Loot")==true)
end
local function getDropTool()
 local ch=getChar()
 local bag=player:FindFirstChildOfClass("Backpack")
 -- Prefer already equipped loot: avoids messing with another held item.
 local function inspect(parent)
  if not parent then return nil end
  for _,tool in ipairs(parent:GetChildren()) do
   if tool:IsA("Tool") and not gearTool(tool) then
    if toolHasLootMarker(tool) or cfg.dropUnknown then
     if os.clock()-(attemptedDropTools[tool] or -100)>6 then
      return tool
     end
    end
   end
  end
  return nil
 end
 return inspect(ch) or inspect(bag)
end
local function heldGear()
 local ch=getChar()
 if not ch then return false end
 for _,tool in ipairs(ch:GetChildren()) do
  if tool:IsA("Tool") and gearTool(tool) then return true end
 end
 return false
end
local function customCarryHint()
 local ch=getChar()
 for _,parent in ipairs({ch,player}) do
  if parent then
   for _,key in ipairs({"Carrying","IsCarrying","Holding","HoldingItem","HasLoot","CarriedItem"}) do
    local v=parent:GetAttribute(key)
    if v==true or (type(v)=="string" and v~="") then return true end
   end
   for _,name in ipairs({"CarriedItem","HeldItem","HeldObject","CarriedObject","HoldingItem"}) do
    local obj=parent:FindFirstChild(name)
    if obj then
     if obj:IsA("ObjectValue") then
      if obj.Value then return true end
     elseif obj:IsA("BoolValue") then
      if obj.Value then return true end
     else return true end
    end
   end
  end
 end
 return false
end
local function visibleGuiButton(btn)
 if not btn or not btn.Parent then return false end
 local item=btn
 while item and item~=player.PlayerGui do
  if item:IsA("GuiObject") and not item.Visible then return false end
  if item:IsA("ScreenGui") and not item.Enabled then return false end
  item=item.Parent
 end
 return btn.AbsoluteSize.X>4 and btn.AbsoluteSize.Y>4
end
local function findGameDropButton()
 local best=nil
 local bestRank=0
 local guiRoot=player:FindFirstChildOfClass("PlayerGui")
 if not guiRoot then return nil end
 for _,button in ipairs(guiRoot:GetDescendants()) do
  if button:IsA("GuiButton") and not button:IsDescendantOf(gui) and
      visibleGuiButton(button) then
   local name=button.Name:lower():gsub("[%s_%-]","")
   local label=button:IsA("TextButton") and button.Text:lower():gsub("^%s+",""):gsub("%s+$","") or ""
   local score=0
   if label=="drop" or label=="drop item" or label=="throw" or
      label=="сбросить" or label=="выбросить" then
    score=3
   elseif name=="dropbutton" or name=="dropitem" or
       name=="throwbutton" or name=="drop" or name=="throwitem" then
    score=2
   elseif name:find("dropbutton",1,true) or name:find("throwbutton",1,true) then
    score=1
   end
   if score>bestRank then best=button bestRank=score end
  end
 end
 return best
end
local function sendDropKey(keyName)
 local key=Enum.KeyCode[keyName]
 if not key then return false,"unknown key" end
 local vimOk=pcall(function()
  local vim=game:GetService("VirtualInputManager")
  vim:SendKeyEvent(true,key,false,game)
  task.wait(.075)
  vim:SendKeyEvent(false,key,false,game)
 end)
 if vimOk then return true,"Key "..keyName end
 local codeMap={Backspace=8,Q=81,G=71,X=88,R=82}
 if type(keypress)=="function" and type(keyrelease)=="function" then
  local code=codeMap[keyName]
  if code then
   local ok=pcall(function()
    keypress(code)
    task.wait(.075)
    keyrelease(code)
   end)
   if ok then return true,"Key "..keyName end
  end
 end
 return false,"executor cannot send key"
end
local function pressDropUI(button)
 if not button or not button.Parent or not visibleGuiButton(button) then
  return false,"Drop UI not visible"
 end
 local pos=button.AbsolutePosition
 local size=button.AbsoluteSize
 local x=math.floor(pos.X+size.X*.5)
 local y=math.floor(pos.Y+size.Y*.5)
 local ok=pcall(function()
  local vim=game:GetService("VirtualInputManager")
  vim:SendMouseButtonEvent(x,y,0,true,game,0)
  task.wait(.07)
  vim:SendMouseButtonEvent(x,y,0,false,game,0)
 end)
 if ok then return true,"Drop UI" end
 if type(firesignal)=="function" then
  local success=pcall(function()firesignal(button.MouseButton1Click)end)
  if success then return true,"Drop UI firesignal" end
 end
 return false,"executor cannot press Drop UI"
end
local function tryElevatorDrop()
 if not cfg.autoDrop or dropBusy then return end
 local root=getRoot()
 if not root then return end
 if not manualLiftCenter then
  dropState="Отметь лифт в диагностике"
  return
 end
 if not liftZoneInside(root.Position,-3) then
  dropState="Жду входа в лифт"
  return
 end
 if os.clock()-lastDropAttempt<2.2 then return end
 local tool=getDropTool()
 local ui=findGameDropButton()
 local method=cfg.dropMethod
 local ch=getChar()
 local bag=player:FindFirstChildOfClass("Backpack")
 -- Never drop an equipped weapon or flashlight via a generic UI button.
 if heldGear() and not tool then
  dropState="Экипировка защищена"
  return
 end
 if not tool and (not ui or (method~="Auto" and method~="UI")) and
    not customCarryHint() then
  dropState="Не нашла переносимый лут"
  return
 end
 lastDropAttempt=os.clock()
 dropBusy=true
 dropAttempts=dropAttempts+1
 if tool then attemptedDropTools[tool]=os.clock() end
 task.spawn(function()
  local tried=false
  local description="не удалось"
  local item=tool
  if item and item.Parent and ch and bag and
     item.Parent==bag then
   local hum=getHum()
   if hum then pcall(function()hum:EquipTool(item)end) end
   task.wait(.20)
  end
  local stillInElevator=active and cfg.autoDrop and root.Parent and
       manualLiftCenter and liftZoneInside(root.Position,-3)
  if stillInElevator then
   if method=="Auto" or method=="UI" then
    local button=findGameDropButton()
    if button then
     tried,description=pressDropUI(button)
    elseif method=="UI" then
     description="Нет кнопки Drop в интерфейсе"
    end
   end
   if not tried and method~="UI" then
    if item and item.Parent then
     if item.CanBeDropped then
      tried,description=sendDropKey(method=="Auto" and "Backspace" or method)
     else
      description="Tool не поддерживает обычный сброс"
     end
    elseif method~="Auto" and customCarryHint() then
     tried,description=sendDropKey(method)
    else
     description="Нет Tool или игрового Drop UI"
    end
   end
  else
   description="Вышла из лифта — сброс отменён"
  end
  task.wait(.35)
  if not active then return end
  local confirmed=item and ch and bag and
    item.Parent~=ch and item.Parent~=bag
  if confirmed then
   dropConfirmed=dropConfirmed+1
   dropState="Сброшено: "..item.Name
  elseif tried then
   dropState="Попытка: "..description.." (не подтверждено)"
  else
   dropState=description
  end
  dropBusy=false
 end)
end

row("Проверка дропа / инвентаря",function()
 local bag=player:FindFirstChildOfClass("Backpack")
 local ch=getChar()
 local total,recognized=0,0
 for _,folder in ipairs({bag,ch}) do
  if folder then
   for _,tool in ipairs(folder:GetChildren()) do
    if tool:IsA("Tool") then
     total=total+1
     if toolHasLootMarker(tool) then recognized=recognized+1 end
    end
   end
  end
 end
 local button=findGameDropButton()
 local marked=manualLiftCenter and "ДА" or "НЕТ"
 local onLift=manualLiftCenter and getRoot() and
   liftZoneInside(getRoot().Position,-3)
 setStatus("Лифт отмечен: "..marked..
   " | внутри: "..(onLift and "ДА" or "НЕТ")..
   "\nTools: "..total.." | лут: "..recognized..
   " | Drop UI: "..(button and button.Name or "нет")..
   "\nМетод: "..cfg.dropMethod.." | "..dropState,15)
end)
local originalLighting={
 ClockTime=Lighting.ClockTime,Brightness=Lighting.Brightness,
 FogEnd=Lighting.FogEnd,Ambient=Lighting.Ambient,
 OutdoorAmbient=Lighting.OutdoorAmbient,GlobalShadows=Lighting.GlobalShadows
}
local wasBright=false
local originalSpeed=setmetatable({},{__mode="k"})
local function updatePlayerEffects()
 local hum=getHum()
 if hum then
  if cfg.speed then
   if originalSpeed[hum]==nil then originalSpeed[hum]=hum.WalkSpeed end
   if hum.WalkSpeed~=cfg.speedValue then hum.WalkSpeed=cfg.speedValue end
  elseif originalSpeed[hum] then
   hum.WalkSpeed=originalSpeed[hum]
   originalSpeed[hum]=nil
  end
 end
 if cfg.fullbright then
  Lighting.ClockTime=14
  Lighting.Brightness=3
  Lighting.FogEnd=100000
  Lighting.Ambient=Color3.fromRGB(205,205,205)
  Lighting.OutdoorAmbient=Color3.fromRGB(205,205,205)
  Lighting.GlobalShadows=false
  wasBright=true
 elseif wasBright then
  for key,val in pairs(originalLighting) do
   pcall(function()Lighting[key]=val end)
  end
  wasBright=false
 end
end
stop=function()
 if not active then return end
 active=false
 clearVisuals()
 for hum,value in pairs(originalSpeed) do
  if hum and hum.Parent then pcall(function()hum.WalkSpeed=value end) end
 end
 if wasBright then
  for key,val in pairs(originalLighting) do
   pcall(function()Lighting[key]=val end)
  end
 end
 for _,c in ipairs(links) do pcall(function()c:Disconnect()end) end
 if gui then pcall(function()gui:Destroy()end) end
 if env.NOVA_SKINWALKER_STOP==stop then env.NOVA_SKINWALKER_STOP=nil end
end
env.NOVA_SKINWALKER_STOP=stop
task.spawn(function()
 local lastScan=-100
 local lastCollect=-100
 local lastDrop=-100
 local lastEffects=-100
 while active do
  local ok,err=pcall(function()
   local now=os.clock()
   if now-lastScan>3 then
    lastScan=now
    scan()
   end
   if now-lastCollect>1.3 then
    lastCollect=now
    autoCollect()
   end
   if now-lastDrop>1 then
    lastDrop=now
    tryElevatorDrop()
   end
   if now-lastEffects>.8 then
    lastEffects=now
    updatePlayerEffects()
   end
   if now>debugUntil then
    local nearest,nearestName=math.huge,""
    if cfg.nearby then
     local root=getRoot()
     if root then
      for _,entry in ipairs(npcCandidates) do
       if entry.model.Parent and entry.part.Parent then
        local d=(entry.part.Position-root.Position).Magnitude
        if d<nearest then nearest=d nearestName=entry.model.Name end
       end
      end
     end
    end
    local warn=nearest<=35 and ("РЯДОМ NPC: "..nearestName.." ("..math.floor(nearest).." st)") or
      "Угроза: конкретный скинволкер не подтверждён"
    local root=getRoot()
     local paused=(cfg.protectElevator or cfg.autoDrop) and root and
      liftZoneInside(root.Position,2)
     local state=cfg.autoDrop and ("Дроп: "..dropState) or
      (paused and "АВТОСБОР: ПАУЗА В ЛИФТЕ" or warn)
     statusLine.Text=string.format("NPC: %d | копии: %d | лут: %d\nСбор: %d | лифт: %d | дроп: %d/%d\n%s",
      counts.npcs,counts.copies,counts.loot,counts.picked,counts.elevator,
      dropConfirmed,dropAttempts,state)
   end
  end)
  if not ok then setStatus("NOVA ошибка: "..tostring(err):sub(1,140),6) end
  task.wait(.38)
 end
end)
print("[NOVA SKINWALKER] v0.7 TEST launched; PlaceId:",game.PlaceId)
