-- NOVA SKINWALKER v0.12.4 TEST (threat compass, camera and bring diagnostics)
-- DON'T TRUST YOUR FRIENDS [SKINWALKER] (KAJA Survivals)
-- Static build: game object names and server behavior require live testing.
-- Never treats an unverified NPC as a confirmed skinwalker.
local Players=game:GetService("Players")
local Lighting=game:GetService("Lighting")
local CollectionService=game:GetService("CollectionService")
local UIS=game:GetService("UserInputService")
local RunService=game:GetService("RunService")
local player=Players.LocalPlayer
if not player then return end
local env=(type(getgenv)=="function" and getgenv()) or _G
if type(env.NOVA_SKINWALKER_STOP)=="function" then
 pcall(env.NOVA_SKINWALKER_STOP)
end
-- Remove orphaned legacy panels (7.1/8.0 etc.) even if executor env changed.
local playerGui=player:WaitForChild("PlayerGui")
for _,legacy in ipairs(playerGui:GetChildren()) do
 if legacy:IsA("ScreenGui") and legacy.Name:sub(1,15)=="NOVA_SKINWALKER" then
  pcall(function() legacy:Destroy() end)
 end
end
local active=true
local NOVA_VERSION="v0.12.4 TEST"
env.NOVA_SKINWALKER_VERSION=NOVA_VERSION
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
local lootRadarTarget=nil
local lootRadarPriced=0
local lootRadarFloor=0
local lootRadarUncertain=0
local lootRadarUpdated=0
local liftZones={}
local manualLiftCenter=typeof(env.NOVA_SKINWALKER_LIFT_POSITION)=="Vector3" and env.NOVA_SKINWALKER_LIFT_POSITION or nil
local liftSkipped=0
local statusLine
local debugUntil=0
local cfg={
 monster=true,loot=true,topLoot=true,lootGuide=true,guideMode="price",elevator=true,players=false,nearby=true,labels=false,
 collect=false,protectElevator=true,fullbright=false,speed=false,speedValue=32,range=100,autoDoor=false,mascots=true,antiDonat=true,noCameraBob=true,noCameraShake=true,lootArrow=true,valuableOnly=false,bringMode="off"
}
-- Keep toggles when the menu refreshes within the same Roblox session.
local previousCfg=env.NOVA_SKINWALKER_CFG
if type(previousCfg)=="table" then
 for key,defaultValue in pairs(cfg) do
  local value=previousCfg[key]
  if type(value)==type(defaultValue) then cfg[key]=value end
 end
end
cfg.speedValue=32
cfg.bringMode="off"
env.NOVA_SKINWALKER_CFG=cfg
local counts={npcs=0,copies=0,monsters=0,loot=0,elevator=0,players=0,picked=0}
local colors={
 suspect=Color3.fromRGB(255,87,108),
 unknown=Color3.fromRGB(237,153,95),
 loot=Color3.fromRGB(89,220,255),
 top=Color3.fromRGB(235,75,255),
 unverified=Color3.fromRGB(175,160,169),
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
 monster={"skinwalker","skin walker","mimic","monster","creature","impostor","enemy","entity","mutant","stalker","dog","hound","canine","wolf","beast","пёс","пес","собак","монстр"},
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
local priceKeys={"SellValue","SellPrice","LootValue","ItemValue","Worth","Price",
 "CashValue","MoneyValue","Value","ScrapValue","SellAmount","ItemPrice","SellFor"}
local normalizedPriceKeys={}
for _,key in ipairs(priceKeys) do
 normalizedPriceKeys[key:lower():gsub("[^%w]","")]=true
end
local negativeItemNames={"elevator","lift","door","button","switch","lever","shop","store",
 "terminal","control","lamp","light","chair","wall","floor","ceiling","furniture",
 "desk","table","shelf","counter","window","cabinet","bed","bedframe",
 "лифт","двер","кнопк","рычаг","магазин","стол","полк","стен","потол"}
local function isStaticFurniture(name)
 if hasAny(name,{"collectable","collectible"}) then return false end
 return hasAny(name,negativeItemNames)
end
local function lootFlag(node)
 if not node then return false end
 for _,key in ipairs({"IsLoot","Loot","IsValuable","Valuable","Pickup",
                      "Collectible","IsItem","Sellable","CanPickup"}) do
  if node:GetAttribute(key)==true then return true end
 end
 return false
end
local function validPrice(v)
 if type(v)=="string" then
  v=v:gsub(",",""):gsub("%s",""):gsub("%$","")
  v=tonumber(v)
 end
 if type(v)=="number" and v==v and v>0 and v<1e12 then return v end
 return nil
end
local function priceValueFor(node,key)
 local v=validPrice(node:GetAttribute(key))
 if v then return v end
 local child=node:FindFirstChild(key)
 if child and child:IsA("ValueBase") then
  local ok,value=pcall(function()return child.Value end)
  if ok then return validPrice(value) end
 end
 return nil
end
local function directPrice(node)
 if not node then return nil end
 for _,key in ipairs(priceKeys) do
  local value=priceValueFor(node,key)
  if value then return value end
 end
 -- Support common casing conventions: sell_value, sellValue, Sell Price.
 for key,value in pairs(node:GetAttributes()) do
  if normalizedPriceKeys[tostring(key):lower():gsub("[^%w]","")] then
   local amount=validPrice(value)
   if amount then return amount end
  end
 end
 for _,child in ipairs(node:GetChildren()) do
  if child:IsA("ValueBase") and
     normalizedPriceKeys[child.Name:lower():gsub("[^%w]","")] then
   local ok,value=pcall(function()return child.Value end)
   if ok then
    local amount=validPrice(value)
    if amount then return amount end
   end
  end
 end
 for _,folderName in ipairs({"Stats","Data","Values","ItemData","Info"}) do
  local folder=node:FindFirstChild(folderName)
  if folder then
   for _,child in ipairs(folder:GetChildren()) do
    if child:IsA("ValueBase") and
       normalizedPriceKeys[child.Name:lower():gsub("[^%w]","")] then
     local ok,value=pcall(function()return child.Value end)
     if ok then
      local amount=validPrice(value)
      if amount then return amount end
     end
    end
   end
   for key,value in pairs(folder:GetAttributes()) do
    if normalizedPriceKeys[tostring(key):lower():gsub("[^%w]","")] then
     local amount=validPrice(value)
     if amount then return amount end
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
  -- Do not accidentally read the price from a shop, chest or room ancestor.
  if node~=item and isStaticFurniture(node.Name) then break end
  local price=directPrice(node)
  if price then return price end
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

local function scannerClickCandidate(detector)
 if not detector or not detector.Parent then return false,false end
 if isLootClick(detector) then return true,true end
 -- Unknown ClickDetectors on small item-shaped models are shown as *possible*
 -- loot, but NEVER auto-clicked by the pickup function.
 local node=detector.Parent
 local part=interactionPart(detector)
 if not part or not part:IsDescendantOf(workspace) then return false,false end
 if isStaticFurniture(node.Name) then return false,false end
 local ancestor=node
 local model=nil
 for i=1,5 do
  if not ancestor or ancestor==workspace then break end
  if ancestor:IsA("Model") then
   if ancestor:FindFirstChildOfClass("Humanoid") then return false,false end
   -- Item models can themselves be parented UNDER a table or shelf.
   -- Stop at the furniture boundary, but keep the smaller item model.
   if isStaticFurniture(ancestor.Name) then
    if not model then return false,false end
    break
   end
   if not model then model=ancestor end
  end
  ancestor=ancestor.Parent
 end
 if not model then return false,false end
 local ok,size=pcall(function()return model:GetExtentsSize()end)
 if not ok or not size or size.X>11 or size.Y>11 or size.Z>11 then
  return false,false
 end
 if part.Size.X>11 or part.Size.Y>11 or part.Size.Z>11 then
  return false,false
 end
 return true,false
end
local function lootAdornee(from,part,verified)
 if not from then return part end
 local node=from
 if node:IsA("ProximityPrompt") or node:IsA("ClickDetector") then
  node=node.Parent
 end
 if node and node:IsA("Attachment") then node=node.Parent end
 for i=1,3 do
  if not node or node==workspace then break end
  if node:IsA("Tool") then return part end
  if node:IsA("Model") and not node:FindFirstChildOfClass("Humanoid") and
     not isStaticFurniture(node.Name) then
   local ok,size=pcall(function()return node:GetExtentsSize()end)
   if ok and size and size.X<=13 and size.Y<=13 and size.Z<=13 then
    -- Choose a model around an actual item, not an entire room.
    return node
   end
  end
  node=node.Parent
 end
 return part
end
local function isWorldLoot(node)
 if not node or not node:IsDescendantOf(workspace) then return false end
 if isStaticFurniture(node.Name) then return false end
 local ancestor=node
 for i=1,5 do
  if not ancestor or ancestor==workspace then break end
  if ancestor:IsA("Model") and ancestor:FindFirstChildOfClass("Humanoid") then
   return false
  end
  ancestor=ancestor.Parent
 end
 return true
end
local function shortMoney(v)
 if not v then return "?" end
 if v>=1000000 then return string.format("%.1fm",v/1000000) end
 if v>=10000 then return string.format("%.1fk",v/1000) end
 if v%1==0 then return tostring(math.floor(v)) end
 return string.format("%.1f",v)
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
 Name="NOVA_SKINWALKER_V0124_TEST",ResetOnSpawn=false,IgnoreGuiInset=true,
 DisplayOrder=1250,ZIndexBehavior=Enum.ZIndexBehavior.Sibling
},player:WaitForChild("PlayerGui"))
-- One original, full-color RGBA atlas. UI images only, no game-state changes.
local art={uri=nil,loading=false,status="ожидание",widgets={},keys=setmetatable({},{__mode="k"}),nav={},
 rects={
 nova_idle={0,0,198,168},nova_alert={212,0,184,167},
 lir_idle={0,180,188,165},lir_happy={212,180,200,168},
 hero={420,0,359,232},panel={790,0,198,249},row={420,240,300,68},
 chip={735,310,158,56},nav={735,310,158,56},logo={0,360,190,128},
 nova_tag={210,360,129,54},lir_tag={350,360,125,54},
 stripe={490,390,148,36},paw={660,390,47,50},cheese={720,390,72,68},
 cat_icon={810,390,61,44},mouse_icon={880,390,61,42},
 threat={0,520,52,35},loot={65,520,52,35},collect={130,520,52,35},
 door={195,520,52,35},speed={260,520,52,35},light={325,520,52,35},
 home={420,520,37,29},settings={475,520,37,29},about={530,520,37,29}
 }}
function art.select(o,key)
 local r=art.rects[key]
 if not r or art.keys[o]==key then return end
 art.keys[o]=key
 o.ImageRectOffset=Vector2.new(r[1],r[2])
 o.ImageRectSize=Vector2.new(r[3],r[4])
end
function art.bind(o,key)
 art.widgets[#art.widgets+1]=o
 art.select(o,key)
 if art.uri then o.Image=art.uri end
 return o
end
function art.paint(parent,key,props)
 local p={Name="NOVA_art_"..key,BackgroundTransparency=1,BorderSizePixel=0,
  Active=false,Image="",Size=UDim2.fromScale(1,1),ZIndex=1,ScaleType=Enum.ScaleType.Fit}
 local surface=key=="panel" or key=="row" or key=="chip" or key=="nav" or key=="hero"
 -- Preserve the complete decorative border; only surface backgrounds stretch.
 if surface then p.ScaleType=Enum.ScaleType.Stretch end
 for k,v in pairs(props or {}) do p[k]=v end
 local image=art.bind(obj("ImageLabel",p,parent),key)
 if surface then corner(image,key=="panel" and 12 or 6) end
 return image
end
function art.textMirror(button,props)
 local p={BackgroundTransparency=1,Active=false,Size=UDim2.fromScale(1,1),ZIndex=3,
  Text=button.Text,TextColor3=button.TextColor3,Font=button.Font,TextSize=button.TextSize,
  TextXAlignment=button.TextXAlignment,TextYAlignment=button.TextYAlignment,
  TextWrapped=button.TextWrapped,TextTruncate=Enum.TextTruncate.AtEnd}
 for k,v in pairs(props or {}) do p[k]=v end
 local label=obj("TextLabel",p,button)
 button.TextTransparency=1
 con(button:GetPropertyChangedSignal("Text"):Connect(function() label.Text=button.Text end))
 con(button:GetPropertyChangedSignal("TextColor3"):Connect(function() label.TextColor3=button.TextColor3 end))
 return label
end
function art.load(force)
 if art.loading or (art.uri and not force) then return end
 art.loading=true art.status="загрузка PNG"
 task.spawn(function()
  local ok,result=pcall(function()
   local register=type(getcustomasset)=="function" and getcustomasset or (type(getsynasset)=="function" and getsynasset or nil)
   if not register or type(writefile)~="function" then error("нет API локальных изображений") end
   local file="nova_skin_0103_rgba.png"
   local function valid(bytes)
    return type(bytes)=="string" and #bytes==628717 and bytes:sub(1,8)==string.char(137,80,78,71,13,10,26,10)
   end
   local bytes
   if type(readfile)=="function" then
    local found,cached=pcall(readfile,file)
    if found and valid(cached) then bytes=cached end
   end
   if not bytes then
    bytes=game:HttpGet("https://raw.githubusercontent.com/Trotilov/nova-hub/main/assets/nova_skin_0103_rgba.png",true)
    if not valid(bytes) then error("PNG не получен или повреждён") end
    writefile(file,bytes)
   end
   local uri=register(file)
   if type(uri)~="string" or uri=="" then error("API не вернул изображение") end
   return uri
  end)
  if not active then return end
  art.loading=false
  if ok then
   art.uri=result art.status="PNG зарегистрирован"
   for _,image in ipairs(art.widgets) do
    if image.Parent then image.Image=result end
   end
  else
   art.status="ошибка: "..tostring(result):sub(1,100)
  end
 end)
end
local W,H=workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.X or 850,
 workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.Y or 500
local panelH=472
local panelW=326
local panelScale=math.min(1,math.max(.55,(H-24)/panelH),math.max(.55,(W-24)/panelW))
local panel=obj("Frame",{
 Name="Panel",BackgroundColor3=Color3.fromRGB(15,15,19),BorderSizePixel=0,
 Size=UDim2.fromOffset(panelW,panelH),
 Position=UDim2.new(0,12,.5,-panelH*panelScale/2),Active=true
},gui)
corner(panel,12)
obj("UIScale",{Scale=panelScale},panel)
art.paint(panel,"panel",{ImageTransparency=.08})
obj("UIStroke",{
 Color=Color3.fromRGB(248,52,102),Thickness=1.5,Transparency=.06
},panel)
local header=obj("Frame",{
 ZIndex=2,BackgroundTransparency=1,Size=UDim2.new(1,-13,0,36),
 Position=UDim2.fromOffset(8,3),Active=true
},panel)
art.paint(header,"logo",{Position=UDim2.fromOffset(0,0),Size=UDim2.fromOffset(40,31),ScaleType=Enum.ScaleType.Fit})
obj("TextLabel",{
 ZIndex=2,BackgroundTransparency=1,Size=UDim2.new(1,-132,0,21),Position=UDim2.fromOffset(43,0),
 Font=Enum.Font.GothamBold,Text="NOVA.exe",TextColor3=Color3.fromRGB(255,239,244),
 TextSize=18,TextXAlignment=Enum.TextXAlignment.Left
},header)
obj("TextLabel",{
 ZIndex=2,BackgroundTransparency=1,Size=UDim2.new(1,-132,0,12),Position=UDim2.fromOffset(43,20),
 Font=Enum.Font.Gotham,Text="SKINWALKER  /  v0.12.4",TextSize=9,
 TextColor3=Color3.fromRGB(218,139,163),TextXAlignment=Enum.TextXAlignment.Left
},header)
local openButton=obj("TextButton",{
 Name="NOVA_Compact",Visible=false,Size=UDim2.fromOffset(92,36),Position=UDim2.new(0,10,.5,-18),
 BackgroundColor3=Color3.fromRGB(36,16,29),BorderSizePixel=0,AutoButtonColor=false,
 Text="NOVA",TextColor3=Color3.fromRGB(255,230,240),Font=Enum.Font.GothamBold,TextSize=12
},gui)
corner(openButton,9)
art.paint(openButton,"chip",{ImageTransparency=.10})
art.paint(openButton,"logo",{Position=UDim2.fromOffset(5,5),Size=UDim2.fromOffset(27,25),ZIndex=2})
art.textMirror(openButton,{Position=UDim2.fromOffset(33,0),Size=UDim2.new(1,-37,1,0),TextSize=12,TextXAlignment=Enum.TextXAlignment.Left})
obj("UIStroke",{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=Color3.fromRGB(255,73,125),Thickness=1.4,Transparency=.12},openButton)
local stopped=false
local stop
local function headButton(text,offset,fn)
 local b=obj("TextButton",{
  Position=UDim2.new(1,offset,0,3),Size=UDim2.fromOffset(24,24),
  Text=text,TextSize=17,Font=Enum.Font.GothamBold,
  BackgroundColor3=Color3.fromRGB(36,16,29),
  TextColor3=Color3.new(1,1,1),BorderSizePixel=0
 },header)
 corner(b,7)
 art.paint(b,"chip")
 art.textMirror(b)
 obj("UIStroke",{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=Color3.fromRGB(209,53,96),Thickness=1,Transparency=.28},b)
 con(b.MouseButton1Click:Connect(fn))
end
headButton("-",-55,function() panel.Visible=false openButton.Visible=true end)
headButton("X",-28,function() if stop then stop() end end)
-- Refresh the script IN THE SAME GAME, without recopying a new URL to Android.
headButton("R",-82,function()
 if env.NOVA_SKINWALKER_REFRESHING then
  setStatus("NOVA уже проверяет обновление",5)
  return
 end
 env.NOVA_SKINWALKER_REFRESHING=true
 setStatus("Проверяю обновление NOVA...",10)
 task.spawn(function()
  local ok,err=pcall(function()
   local nonce=tostring(os.time()).."_"..tostring(math.random(100000,999999))
   local url="https://raw.githubusercontent.com/Trotilov/nova-hub/main/modules/skinwalker.lua?refresh="..nonce
   local src=game:HttpGet(url,true)
   if type(src)~="string" or not src:find("-- NOVA SKINWALKER",1,true) then
    error("GitHub вернул неожиданные данные")
   end
   local version=src:match('local NOVA_VERSION="([^"]+)"')
   if not version then error("Невозможно определить версию NOVA") end
   local function score(v)
    local major,minor,patch=v:match("v(%d+)%.(%d+)%.(%d+)")
    if not major then return 0 end
    return tonumber(major)*1000000+tonumber(minor)*1000+tonumber(patch)
   end
   if score(version)<score(NOVA_VERSION) then
    error("Кеш дал старую версию "..version..". Не запускаю.")
   end
   if version==NOVA_VERSION then
    setStatus("NOVA "..version.." — уже актуальна",8)
    return
   end
   local fn,compileErr=loadstring(src)
   if type(fn)~="function" then error("Ошибка загрузки: "..tostring(compileErr)) end
   -- The new module closes the old menu via NOVA_SKINWALKER_STOP.
   fn()
  end)
  env.NOVA_SKINWALKER_REFRESHING=false
  if not ok and active then setStatus("Обновление не удалось: "..tostring(err):sub(1,110),12) end
 end)
end)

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
-- NOVA compact main page with utilities and optional fine tuning.
local pages={}
local currentPage="home"
local pageNames={home="ГЛАВНАЯ",settings="УТИЛИТЫ",advanced="ТОНКАЯ НАСТРОЙКА",about="О НАС"}
local topLabel=obj("TextLabel",{
 Visible=false,ZIndex=2,BackgroundTransparency=1,Position=UDim2.fromOffset(10,42),
 Size=UDim2.new(1,-22,0,19),Text=pageNames.home,
 Font=Enum.Font.GothamBold,TextSize=11,TextColor3=Color3.fromRGB(242,106,135),
 TextXAlignment=Enum.TextXAlignment.Left
},panel)
local backButton=obj("TextButton",{
 Visible=false,ZIndex=2,BackgroundColor3=Color3.fromRGB(39,30,43),BorderSizePixel=0,
 Position=UDim2.fromOffset(9,36),Size=UDim2.fromOffset(77,23),
 Text="< НАЗАД",Font=Enum.Font.GothamBold,TextSize=11,
 TextColor3=Color3.fromRGB(255,235,240)
},panel)
corner(backButton,6)
art.paint(backButton,"nav")
art.textMirror(backButton)
local pageHost=obj("Frame",{
 ZIndex=2,BackgroundTransparency=1,ClipsDescendants=true,
 Position=UDim2.fromOffset(8,cfg.mascots and 184 or 66),Size=UDim2.new(1,-16,1,cfg.mascots and -222 or -104)
},panel)
local function makePage(name)
 local sc=obj("ScrollingFrame",{
  Name=name,Visible=false,BackgroundTransparency=1,BorderSizePixel=0,
  Size=UDim2.fromScale(1,1),
  CanvasSize=UDim2.fromOffset(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,
  ScrollingDirection=Enum.ScrollingDirection.Y,
  ScrollBarThickness=2,ScrollBarImageColor3=Color3.fromRGB(235,64,100)
 },pageHost)
 obj("UIListLayout",{
  SortOrder=Enum.SortOrder.LayoutOrder,
  Padding=UDim.new(0,3)
 },sc)
 obj("UIPadding",{
  PaddingTop=UDim.new(0,2),PaddingBottom=UDim.new(0,3),
  PaddingLeft=UDim.new(0,2),PaddingRight=UDim.new(0,5)
 },sc)
 pages[name]=sc
 return sc
end
local scroll=makePage("home")
makePage("settings")
makePage("advanced")
makePage("about")
local tabButtons={}
local toggleViews={}
local function redrawToggles()
 for _,views in pairs(toggleViews) do
  for _,draw in ipairs(views) do draw() end
 end
end
local function showPage(name)
 if not pages[name] then return end
 currentPage=name
 for key,sc in pairs(pages) do
  sc.Visible=(key==name)
 end
 topLabel.Text=pageNames[name] or name
 topLabel.Visible=name=="advanced"
 topLabel.Position=UDim2.fromOffset(94,37)
 backButton.Visible=name=="advanced"
 for key,b in pairs(tabButtons) do
  b.Visible=name~="advanced"
  b.BackgroundColor3=key==name and Color3.fromRGB(168,25,69) or Color3.fromRGB(35,18,29)
  b.TextColor3=key==name and Color3.fromRGB(255,250,252) or Color3.fromRGB(217,201,211)
  if art.nav[key] then art.nav[key].ImageTransparency=key==name and .45 or .04 end
 end
 pages[name].CanvasPosition=Vector2.new(0,0)
 redrawToggles()
end
con(backButton.MouseButton1Click:Connect(function()showPage("settings")end))
do
 local tabs={{"home","Главная"},{"settings","Настройки"},{"about","О нас"}}
 for i,entry in ipairs(tabs) do
  local key=entry[1]
  local b=obj("TextButton",{ZIndex=2,Position=UDim2.new((i-1)/3,8-(i-1)*5,0,36),
   Size=UDim2.new(1/3,-7,0,27),BackgroundColor3=Color3.fromRGB(35,25,34),
   BorderSizePixel=0,Text=entry[2],TextColor3=Color3.fromRGB(190,170,182),
   Font=Enum.Font.GothamBold,TextSize=10},panel)
  corner(b,6)
  art.nav[key]=art.paint(b,"nav")
  art.paint(b,key,{Position=UDim2.fromOffset(5,5),Size=UDim2.fromOffset(18,14),ZIndex=2,ScaleType=Enum.ScaleType.Fit})
  art.textMirror(b,{Position=UDim2.fromOffset(22,0),Size=UDim2.new(1,-25,1,0)})
  obj("UIStroke",{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=Color3.fromRGB(170,46,87),Thickness=1,Transparency=.8},b)
  tabButtons[key]=b
  con(b.MouseButton1Click:Connect(function()showPage(key)end))
 end
end
art.paint(panel,"row",{Position=UDim2.new(0,8,1,-34),Size=UDim2.new(1,-16,0,30)})
statusLine=obj("TextLabel",{
 ZIndex=2,BackgroundColor3=Color3.fromRGB(32,14,25),BackgroundTransparency=.65,BorderSizePixel=0,
 Size=UDim2.new(1,-16,0,30),Position=UDim2.new(0,8,1,-34),
 Text="NOVA: загружаю...",TextSize=10,
 TextColor3=Color3.fromRGB(230,216,231),
 Font=Enum.Font.GothamMedium,TextWrapped=true,
 TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center
},panel)
corner(statusLine,7)
obj("UIStroke",{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=Color3.fromRGB(212,47,94),Thickness=1,Transparency=.5},statusLine)
obj("UIPadding",{
 PaddingLeft=UDim.new(0,7),PaddingRight=UDim.new(0,7)
},statusLine)
local lootHud=obj("TextButton",{
 Name="LootScannerRadar",Size=UDim2.fromOffset(192,99),
 Position=UDim2.new(1,-201,0,122),
 BackgroundColor3=Color3.fromRGB(25,23,29),
 BackgroundTransparency=.16,BorderSizePixel=0,
 Text="",AutoButtonColor=false,Visible=false
},gui)
corner(lootHud,9)
obj("UIStroke",{
 Color=Color3.fromRGB(208,74,136),Thickness=1,Transparency=.22
},lootHud)
local lootHudTitle=obj("TextLabel",{
 BackgroundTransparency=1,Size=UDim2.new(1,-12,0,18),
 Position=UDim2.fromOffset(7,4),Text="СКАНЕР 3.0  •  ЦЕНА",
 TextColor3=Color3.fromRGB(255,155,192),
 Font=Enum.Font.GothamBold,TextSize=10,
 TextXAlignment=Enum.TextXAlignment.Left
},lootHud)
local lootHudMain=obj("TextLabel",{
 BackgroundTransparency=1,Size=UDim2.new(1,-12,0,22),
 Position=UDim2.fromOffset(7,23),
 Text="Поиск лута...",TextColor3=Color3.fromRGB(255,249,250),
 Font=Enum.Font.GothamBold,TextSize=13,
 TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd
},lootHud)
local lootHudInfo=obj("TextLabel",{
 BackgroundTransparency=1,Size=UDim2.new(1,-12,0,18),
 Position=UDim2.fromOffset(7,48),
 Text="Нажми: цена / ближайший",TextColor3=Color3.fromRGB(220,194,214),
 Font=Enum.Font.Gotham,TextSize=10,
 TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd
},lootHud)
-- Read-only advice. Never equip, drop, or pick up an item here.
local smartInventory={used=nil,capacity=nil,hudAt=-100,report="нет данных"}
smartInventory.advice=obj("TextLabel",{
 BackgroundTransparency=1,Size=UDim2.new(1,-12,0,29),
 Position=UDim2.fromOffset(7,66),Text="Рюкзак: ожидаю данные",
 TextColor3=Color3.fromRGB(180,161,182),Font=Enum.Font.GothamMedium,
 TextSize=10,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,
 TextYAlignment=Enum.TextYAlignment.Top,TextTruncate=Enum.TextTruncate.AtEnd
},lootHud)
function smartInventory.read()
 local items,seen={},{}
 local cheapest,total,priced=nil,0,0
 local backpack=player:FindFirstChildOfClass("Backpack")
 local char=getChar()
 local function inspect(container)
  if not container then return end
  for _,item in ipairs(container:GetChildren()) do
   if item:IsA("Tool") and not seen[item] then
    seen[item]=true
    local amount=directPrice(item)
    local handle=item:FindFirstChild("Handle")
    if not amount and handle then amount=directPrice(handle) end
    items[#items+1]={name=item.Name,price=amount}
    if amount then
     priced=priced+1 total=total+amount
     local protected=hasAny(item.Name:lower(),{"medkit","med kit","first aid","bandage","flashlight","lantern","radio","аптеч","бинт","фонар"})
     if not protected and (not cheapest or amount<cheapest.price) then cheapest={name=item.Name,price=amount} end
    end
   end
  end
 end
 inspect(backpack)
 inspect(char)
 local used,cap=smartInventory.used,smartInventory.capacity
 local hudFresh=os.clock()-smartInventory.hudAt<=3.5
 -- Require agreement with a fresh, explicit in-game occupied-slot count.
 local complete=backpack~=nil and char~=nil and hudFresh and used~=nil and cap~=nil
  and used==#items and priced==#items
 smartInventory.report="HUD: "..tostring(used or "?").."/"..tostring(cap or "?")
  .." | tools: "..#items.." | priced: "..priced.." | matched: "..tostring(complete)
 local names={}
 for _,item in ipairs(items) do
  if #names>=12 then break end
  names[#names+1]=item.name:sub(1,45).."="..shortMoney(item.price)
 end
 if #names>0 then smartInventory.report=smartInventory.report.." | "..table.concat(names,", ") end
 return {used=hudFresh and used or nil,capacity=hudFresh and cap or nil,
  cheapest=cheapest,total=total,complete=complete,count=#items,priced=priced,
  readable=backpack~=nil and char~=nil}
end
function smartInventory.update(target)
 local info=smartInventory.read()
 local label=smartInventory.advice
 label.TextColor3=Color3.fromRGB(208,191,211)
 if not info.readable then
  label.Text="Рюкзак: данные недоступны"
  return
 end
 local known=info.priced==info.count
 local bag="Вещей: "..info.count.." • "..(known and "$" or "от $")..shortMoney(info.total)
 local capacityKnown=info.used~=nil and info.capacity~=nil
 if capacityKnown and info.used<info.capacity then
  label.Text=bag.." • есть место"
  return
 end
 if not known or (capacityKnown and not info.complete) then
  label.Text=bag.."\nНе все цены подтверждены"
  return
 end
 if not info.cheapest then
  label.Text=bag
  return
 end
 if not target or not target.verified or not target.price or not target.part
    or not target.part.Parent or not isWorldLoot(target.part) then
  label.Text=bag
  return
 end
 local gain=target.price-info.cheapest.price
 if gain<=0 then
  label.Text=bag.." • менять невыгодно"
  return
 end
 label.TextColor3=Color3.fromRGB(137,237,182)
 if capacityKnown then
  label.Text="Замени "..info.cheapest.name.." ($"..shortMoney(info.cheapest.price)..") • +$"..shortMoney(gain)
 else
  label.Text="Если рюкзак полон: "..info.cheapest.name.."\nЗамена даст +$"..shortMoney(gain)
 end
end
con(lootHud.MouseButton1Click:Connect(function()
 cfg.guideMode=cfg.guideMode=="price" and "near" or "price"
 lootHudTitle.Text=cfg.guideMode=="price" and
  "СКАНЕР 3.0  •  ЦЕНА" or "СКАНЕР 3.0  •  РЯДОМ"
 -- Recompute the target on the next scan; don't guess where loot is.
 lootRadarTarget=nil
 setStatus("Сканер: "..(cfg.guideMode=="price" and
  "самый дорогой известный лут" or "ближайший лут"),4)
end))
local function radarDirection(position)
 local root=getRoot()
 local cam=workspace.CurrentCamera
 if not root or not cam then return "•",0 end
 local delta=Vector3.new(position.X-root.Position.X,0,
  position.Z-root.Position.Z)
 local distance=delta.Magnitude
 if distance<1 then return "•",distance end
 local dir=delta.Unit
 local front=Vector3.new(cam.CFrame.LookVector.X,0,cam.CFrame.LookVector.Z)
 local right=Vector3.new(cam.CFrame.RightVector.X,0,cam.CFrame.RightVector.Z)
 if front.Magnitude<.01 or right.Magnitude<.01 then
  return "•",distance
 end
 local angle=math.atan2(dir:Dot(right.Unit),dir:Dot(front.Unit))
 local arrows={"↑","↗","→","↘","↓","↙","←","↖"}
 local sector=(math.floor(angle/(math.pi/4)+.5)%8)+1
 return arrows[sector],distance
end
local function updateLootHud()
 lootHud.Visible=cfg.lootGuide
 if not cfg.lootGuide then return end
 lootHudTitle.Text=cfg.guideMode=="near" and
  "СКАНЕР 3.0  •  РЯДОМ" or "СКАНЕР 3.0  •  ЦЕНА"
 local target=lootRadarTarget
 if not target or not target.part or not target.part.Parent or
     not target.part:IsDescendantOf(workspace) then
  smartInventory.update(nil)
  lootHudMain.Text="Лут на этаже не найден"
  lootHudInfo.Text=lootRadarPriced>0 and
   ("С ценой: "..lootRadarPriced.." / "..lootRadarFloor) or
   "Цены недоступны • ищу предметы"
  return
 end
 smartInventory.update(target)
 local arrow,distance=radarDirection(target.part.Position)
 local name=tostring(target.name or "Предмет")
 if #name>17 then name=name:sub(1,16).."…" end
 lootHudMain.Text=arrow.." "..name.."  "..math.floor(distance+.5).."st"
 if target.price then
  lootHudInfo.Text="Цена: $"..shortMoney(target.price)..
   "  |  на этаже: "..lootRadarFloor
 elseif target.verified then
  lootHudInfo.Text="Цена неизвестна • предмет найден"
 else
  lootHudInfo.Text="Возможно лут • цена неизвестна"
 end
end
-- Large, non-interactive compass arrow. Independent of the small radar mode.
local lootArrow={target=nil,nextPick=0}
do
 local a=lootArrow
 a.holder=obj("Frame",{
  Name="NOVA_LootCompass",BackgroundTransparency=1,Active=false,Visible=false,
  AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,0,.5,-91),
  Size=UDim2.fromOffset(180,88),ZIndex=8
 },gui)
 a.pointer=obj("Frame",{
  Name="Direction",BackgroundTransparency=1,Active=false,
  AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,0,0,31),
  Size=UDim2.fromOffset(58,58),ZIndex=9
 },a.holder)
 local function segment(x,y,w,h,rotation)
  local f=obj("Frame",{
   BackgroundColor3=Color3.fromRGB(255,221,104),BorderSizePixel=0,
   AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromOffset(x,y),
   Size=UDim2.fromOffset(w,h),Rotation=rotation,ZIndex=10,Active=false
  },a.pointer)
  corner(f,3)
  obj("UIStroke",{Color=Color3.fromRGB(35,19,29),Thickness=2,Transparency=.08},f)
 end
 segment(29,34,8,35,0)
 segment(18,19,8,30,45)
 segment(40,19,8,30,-45)
 a.text=obj("TextLabel",{
  BackgroundTransparency=1,Size=UDim2.new(1,0,0,22),
  Position=UDim2.fromOffset(0,61),Text="",TextColor3=Color3.fromRGB(255,235,157),
  TextStrokeColor3=Color3.fromRGB(30,17,28),TextStrokeTransparency=.12,
  Font=Enum.Font.GothamBold,TextSize=15,ZIndex=10,Active=false
 },a.holder)
 local function available(entry,root)
  if not entry or not entry.verified or not entry.price or not entry.part or
     not entry.part.Parent or not isWorldLoot(entry.part) then return false end
  if entry.source and entry.source:IsA("ProximityPrompt") and
     (not entry.source.Parent or not entry.source.Enabled) then return false end
  local node=entry.part
  while node and node~=workspace do
   if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then return false end
   node=node.Parent
  end
  local pos=entry.part.Position
  return math.abs(pos.Y-root.Position.Y)<=12 and not liftZoneInside(pos,1)
 end
 function a.update()
  local root,cam,hum=getRoot(),workspace.CurrentCamera,getHum()
  if not active or not cfg.lootArrow or not cfg.topLoot or not root or not cam or
     not hum or hum.Health<=0 or os.clock()-lootRadarUpdated>7 then
   a.holder.Visible=false a.target=nil return
  end
  local now=os.clock()
  if now>=a.nextPick or not available(a.target,root) then
   a.nextPick=now+.25
   local best,bestDist=nil,math.huge
   for _,entry in ipairs(latestLootCandidates) do
    if available(entry,root) then
     local dist=(entry.part.Position-root.Position).Magnitude
     if not best or entry.price>best.price or (entry.price==best.price and dist<bestDist) then
      best,bestDist=entry,dist
     end
    end
   end
   a.target=best
  end
  local target=a.target
  if not target then a.holder.Visible=false return end
  local pos=target.part.Position
  local offset=pos-root.Position
  local delta=Vector3.new(offset.X,0,offset.Z)
  local right=Vector3.new(cam.CFrame.RightVector.X,0,cam.CFrame.RightVector.Z)
  if right.Magnitude<.01 then a.holder.Visible=false return end
  right=right.Unit
  local forward=Vector3.new(right.Z,0,-right.X)
  local close=delta.Magnitude<3
  a.holder.Visible=true
  a.pointer.Visible=not close
  if not close then
   a.pointer.Rotation=math.deg(math.atan2(delta:Dot(right),delta:Dot(forward)))
  end
  a.text.Text="$"..shortMoney(target.price).."  •  "..(close and "РЯДОМ" or (math.floor(offset.Magnitude+.5).." st"))
  if close and math.abs(offset.Y)>4 then a.text.Text=a.text.Text.." "..(offset.Y>0 and "↑" or "↓") end
 end
 local elapsed=0
 con(RunService.RenderStepped:Connect(function(dt)
  elapsed=elapsed+dt
  if elapsed<1/30 then return end
  elapsed=0
  local ok=pcall(a.update)
  if not ok then a.holder.Visible=false end
 end))
end
local order=0
local function row(label,click)
 order=order+1
 local b=obj("TextButton",{
  LayoutOrder=order,BackgroundColor3=Color3.fromRGB(28,18,27),
  BorderSizePixel=0,Size=UDim2.new(1,-2,0,30),
  Text="  "..label,TextSize=11,
  TextColor3=Color3.fromRGB(247,238,244),
  Font=Enum.Font.GothamMedium,TextXAlignment=Enum.TextXAlignment.Left
 },scroll)
 corner(b,7)
 art.paint(b,"row")
 art.textMirror(b)
 obj("UIStroke",{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=Color3.fromRGB(140,46,78),Thickness=1,Transparency=.82},b)
 con(b.MouseButton1Click:Connect(function()
  local ok,err=pcall(click)
  if not ok then setStatus("Ошибка: "..tostring(err):sub(1,150),8) end
 end))
 return b
end
local function section(txt)
 order=order+1
 return obj("TextLabel",{
  LayoutOrder=order,BackgroundTransparency=1,
  Size=UDim2.new(1,-4,0,19),Text="  "..txt,
  TextColor3=Color3.fromRGB(244,81,108),TextSize=10,
  Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Left
 },scroll)
end
local function toggle(label,key)
 local b
 local function draw()
  b.Text=(cfg[key] and "  ●  " or "  ○  ")..label
  b.TextColor3=cfg[key] and Color3.fromRGB(255,145,164)
   or Color3.fromRGB(247,238,244)
 end
 b=row("",function()
  cfg[key]=not cfg[key]
  for _,fn in ipairs(toggleViews[key] or {}) do fn() end
 end)
 toggleViews[key]=toggleViews[key] or {}
 table.insert(toggleViews[key],draw)
 draw()
 return b
end

-- One primary control per function; independent flags remain in advanced settings.
local function modeRow(label,states)
 local b,chip,chipArt,chipText
 local function current()
  for i,state in ipairs(states) do
   local match=true
   for key,value in pairs(state.flags) do
    if cfg[key]~=value then match=false break end
   end
   if match then return i end
  end
  return 0
 end
 local function draw()
  local state=states[current()]
  chip.Text=state and state.label or "Свой режим"
  chip.TextColor3=state and state.off and Color3.fromRGB(196,188,196)
   or state and state.warning and Color3.fromRGB(255,194,116)
   or Color3.fromRGB(255,248,251)
  chip.BackgroundColor3=state and state.off and Color3.fromRGB(48,38,47)
   or state and state.warning and Color3.fromRGB(91,48,37)
   or Color3.fromRGB(148,24,65)
  chipArt.ImageTransparency=state and state.off and .08 or state and state.warning and .55 or .45
 end
 b=row("",function()
  local index=current()
  local state=states[index%#states+1]
  for key,value in pairs(state.flags) do cfg[key]=value end
  redrawToggles()
 end)
 b.Text=""
 local iconKey=({["Детектор угроз"]="threat",["Сканер лута"]="loot",["Автосбор"]="collect",["Скорость"]="speed",["AutoDoor"]="door",["Fullbright"]="light"})[label]
 if iconKey then art.paint(b,iconKey,{Position=UDim2.fromOffset(7,5),Size=UDim2.fromOffset(27,18),ZIndex=2,ScaleType=Enum.ScaleType.Fit}) end
 obj("TextLabel",{ZIndex=3,BackgroundTransparency=1,Position=UDim2.fromOffset(38,0),
  Size=UDim2.new(1,-149,1,0),Text=label,Font=Enum.Font.GothamMedium,TextSize=11,
  TextColor3=Color3.fromRGB(240,235,240),TextXAlignment=Enum.TextXAlignment.Left,
  TextTruncate=Enum.TextTruncate.AtEnd},b)
 chip=obj("TextLabel",{ZIndex=3,BackgroundColor3=Color3.fromRGB(73,31,45),BorderSizePixel=0,
  Position=UDim2.new(1,-103,0,4),Size=UDim2.fromOffset(96,22),
  Font=Enum.Font.GothamBold,TextSize=10,Text=""},b)
 corner(chip,6)
 chipArt=art.paint(chip,"chip")
 chipText=art.textMirror(chip)
 obj("UIStroke",{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=Color3.fromRGB(235,59,107),Thickness=1,Transparency=.8},chip)
 toggleViews[label]=toggleViews[label] or {}
 table.insert(toggleViews[label],draw)
 draw()
 return b
end
scroll=pages.home
-- Original PNG mascots at native artwork resolution; no palette reduction.
local mascotUI={status="не загружены",ready=false,loading=false,alert=false,happy=false,
 uri=nil,assetLoading=false,assetStatus="ожидание",assetDeadline=0,
 novaTap=0,lirTap=0,novaUntil=0,lirUntil=0,lastTap=os.clock(),
 lastNovaTap=-100,burst=0,nextIdle=os.clock()+14,idleUntil=0,
 novaIdle=0,lirIdle=0,novaMood=0,lirMood=0}

do
 local m=mascotUI
 m.card=obj("Frame",{Name="Mascots",Visible=cfg.mascots,ZIndex=2,
  Position=UDim2.fromOffset(8,66),Size=UDim2.new(1,-16,0,114),
  BackgroundColor3=Color3.fromRGB(25,16,24),BorderSizePixel=0,ClipsDescendants=true},panel)
 corner(m.card,8)
 art.paint(m.card,"hero",{ImageTransparency=.05})
 obj("UIStroke",{Color=Color3.fromRGB(183,54,94),Thickness=1,Transparency=.78},m.card)
 art.paint(m.card,"paw",{Position=UDim2.fromOffset(12,56),Size=UDim2.fromOffset(17,18),ImageTransparency=.30})
 art.paint(m.card,"cheese",{Position=UDim2.new(1,-29,0,56),Size=UDim2.fromOffset(18,17)})
 local function makeMascot(name,index,color,key,tagKey)
  local holder=obj("Frame",{ZIndex=2,Size=UDim2.new(.5,-3,1,0),Position=UDim2.new(index*.5,2,0,0),
   BackgroundTransparency=1},m.card)
  local pic=obj("ImageButton",{Name=name,BackgroundTransparency=1,AutoButtonColor=false,
   ZIndex=2,Size=UDim2.fromOffset(92,92),AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.5,0,0,0),
   Image="",ScaleType=Enum.ScaleType.Stretch},holder)
  art.select(pic,key)
  local tag=obj("TextLabel",{BackgroundColor3=Color3.fromRGB(48,17,32),BackgroundTransparency=.3,BorderSizePixel=0,
   AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.5,0,0,90),Size=UDim2.fromOffset(63,23),ZIndex=3,
   Text=name,Font=Enum.Font.GothamMedium,TextSize=10,TextColor3=color},holder)
  corner(tag,5)
  local tagArt=art.paint(tag,tagKey,{ZIndex=2,ScaleType=Enum.ScaleType.Fit})
  local fallback=obj("TextLabel",{BackgroundTransparency=1,Size=UDim2.new(1,-8,0,60),
   Position=UDim2.fromOffset(4,3),Text="Загрузка спрайта",TextWrapped=true,ZIndex=3,
   Font=Enum.Font.Gotham,TextSize=10,TextColor3=Color3.fromRGB(180,153,167)},holder)
  fallback.Active=false
  return pic,tag,fallback,tagArt
 end
 m.nova,m.novaTag,m.novaFallback,m.novaTagArt=makeMascot("Нова",0,Color3.fromRGB(255,232,241),"nova_idle","nova_tag")
 m.lir,m.lirTag,m.lirFallback,m.lirTagArt=makeMascot("Лир",1,Color3.fromRGB(245,219,192),"lir_idle","lir_tag")
 -- New atlas: 6 columns x 2 rows, 168 px square cells, aligned baselines.
 -- Nova: idle, happy, curious, annoyed, love, alarm.
 -- Lir: idle, cheese, curious, sleep, excited, shy.
 function m.loadAsset(force)
  if m.assetLoading or (m.uri and not force) then return end
  m.assetLoading=true m.assetStatus="загрузка эмоций"
  task.spawn(function()
   local ok,result=pcall(function()
    local register=type(getcustomasset)=="function" and getcustomasset or (type(getsynasset)=="function" and getsynasset or nil)
    if not register or type(writefile)~="function" then error("нет API изображений") end
    local file="nova_mascots_0106.png"
    local function valid(bytes)
     return type(bytes)=="string" and #bytes==647774 and bytes:sub(1,8)==string.char(137,80,78,71,13,10,26,10)
    end
    local bytes
    if type(readfile)=="function" and not force then
     local found,cached=pcall(readfile,file)
     if found and valid(cached) then bytes=cached end
    end
    if not bytes then
     bytes=game:HttpGet("https://raw.githubusercontent.com/Trotilov/nova-hub/main/assets/nova_mascots_0106.png",true)
     if not valid(bytes) then error("PNG не получен или повреждён") end
     writefile(file,bytes)
    end
    local uri=register(file)
    if type(uri)~="string" or uri=="" then error("API не вернул изображение") end
    return uri
   end)
   if not active then return end
   m.assetLoading=false
   if ok then
    m.uri=result m.assetStatus="12 эмоций" m.assetDeadline=os.clock()+12
   else
    m.assetStatus="старые спрайты: "..tostring(result):sub(1,80)
   end
   m.draw()
  end)
 end
 local function setExpression(pic,row,col,oldKey)
  if m.uri then
   if pic.Image~=m.uri then pic.Image=m.uri end
   local offset=Vector2.new(col*168,row*168)
   if pic.ImageRectOffset~=offset then pic.ImageRectOffset=offset end
   pic.ImageRectSize=Vector2.new(168,168)
   pic.Size=UDim2.fromOffset(92,92)
   art.keys[pic]=nil
  else
   if art.uri and pic.Image~=art.uri then pic.Image=art.uri end
   art.select(pic,oldKey)
   local rect=art.rects[oldKey]
   pic.Size=UDim2.fromOffset(88*rect[3]/rect[4],88)
  end
 end
 function m.draw()
  m.card.Visible=cfg.mascots
  pageHost.Position=UDim2.fromOffset(8,cfg.mascots and 184 or 66)
  pageHost.Size=UDim2.new(1,-16,1,cfg.mascots and -222 or -104)
  m.loading=art.loading or m.assetLoading
  m.ready=m.uri~=nil or art.uri~=nil
  m.status=m.assetStatus
  if not cfg.mascots then return end
  local now=os.clock()
  if m.uri and m.assetDeadline>0 and now>m.assetDeadline then
   if not m.nova.IsLoaded or not m.lir.IsLoaded then
    m.uri=nil m.assetStatus="старые спрайты: не загрузились эмоции"
   end
   m.assetDeadline=0
  end
  if now>=m.nextIdle then
   m.nextIdle=now+math.random(14,26) m.idleUntil=now+3.5
   m.novaIdle=math.random(0,2)
   m.lirIdle=math.random(0,2)==2 and 4 or 2
  end
  local novaCol=now<m.novaUntil and m.novaMood or (m.happy and 4 or (now<m.idleUntil and m.novaIdle or 0))
  local lirCol=now<m.lirUntil and m.lirMood or (m.happy and 4 or (now-m.lastTap>45 and 3 or (now<m.idleUntil and m.lirIdle or 0)))
  if m.alert then novaCol=5 end
  setExpression(m.nova,0,novaCol,novaCol==5 and "nova_alert" or "nova_idle")
  setExpression(m.lir,1,lirCol,(lirCol==1 or lirCol==4) and "lir_happy" or "lir_idle")
  m.novaTag.Text=m.alert and "NPC рядом" or "Нова"
  m.lirTag.Text=m.happy and "Лир / ура!" or "Лир"
  m.ready=m.uri~=nil or art.uri~=nil
  m.status=m.assetStatus
  local novaLoaded=m.ready and m.nova.IsLoaded
  local lirLoaded=m.ready and m.lir.IsLoaded
  local novaTagLoaded=novaLoaded and m.novaTagArt.IsLoaded and not m.alert
  local lirTagLoaded=lirLoaded and m.lirTagArt.IsLoaded and not m.happy
  m.novaTagArt.Visible=novaTagLoaded
  m.lirTagArt.Visible=lirTagLoaded
  m.novaTag.TextTransparency=novaTagLoaded and 1 or 0
  m.lirTag.TextTransparency=lirTagLoaded and 1 or 0
  m.novaFallback.Visible=not novaLoaded
  m.lirFallback.Visible=not lirLoaded
  m.novaFallback.Text=m.loading and "Загрузка спрайта..." or "Спрайт недоступен"
  m.lirFallback.Text=m.novaFallback.Text
  if novaLoaded and lirLoaded and m.uri then m.status="12 эмоций загружены" end
 end
 function m.load(force)
  art.load(force)
  m.loadAsset(force)
  m.draw()
 end
 con(m.nova.MouseButton1Click:Connect(function()
  local now=os.clock()
  m.burst=now-m.lastNovaTap<.7 and m.burst+1 or 1
  m.lastNovaTap=now m.lastTap=now
  m.novaTap=m.novaTap+1 m.novaUntil=now+3
  local moods={1,4,1,2}
  m.novaMood=m.burst>=4 and 3 or moods[(m.novaTap-1)%#moods+1]
  local lines={[1]="Мрр... ещё, крыска!",[4]="Любимая крыска!",[2]="М? Что такое?",[3]="Я щекотки боюсь, зараза!"}
  setStatus(lines[m.novaMood],4)
  m.draw()
 end))
 con(m.lir.MouseButton1Click:Connect(function()
  local now=os.clock()
  m.lastTap=now m.lirTap=m.lirTap+1 m.lirUntil=now+3
  local moods={1,4,5,1,2}
  m.lirMood=moods[(m.lirTap-1)%#moods+1]
  local lines={[1]="Сыр получен!",[4]="Крыска в восторге!",[5]="Лир: ой...",[2]="Лир: где сыр?"}
  setStatus(lines[m.lirMood],4)
  m.draw()
 end))
 m.load()
end
-- Read only. No inventory slot assumptions, no guessed quota.
local hudHints={}
local hudCard=obj("Frame",{LayoutOrder=-10,Size=UDim2.new(1,-2,0,42),
 BackgroundColor3=Color3.fromRGB(32,16,27),BorderSizePixel=0},scroll)
corner(hudCard,7)
art.paint(hudCard,"row")
obj("UIStroke",{Color=Color3.fromRGB(174,49,89),Thickness=1,Transparency=.6},hudCard)
local function hudLabel(x,y,w,txt)
 return obj("TextLabel",{ZIndex=2,BackgroundTransparency=1,Position=UDim2.new(x,8,y,0),
  Size=UDim2.new(w,-16,0,20),Text=txt,Font=Enum.Font.GothamMedium,TextSize=11,
  TextColor3=Color3.fromRGB(239,225,233),TextXAlignment=Enum.TextXAlignment.Left,
  TextTruncate=Enum.TextTruncate.AtEnd},hudCard)
end
local floorLabel=hudLabel(0,0,.24,"ЭТАЖ: —")
local bagLabel=hudLabel(.24,0,.34,"РЮКЗАК: —")
local quotaLabel=hudLabel(.58,0,.42,"КВОТА: —")
floorLabel.TextSize=10 bagLabel.TextSize=10 quotaLabel.TextSize=10
local track=obj("Frame",{ZIndex=2,BackgroundColor3=Color3.fromRGB(57,42,49),BorderSizePixel=0,
 Position=UDim2.fromOffset(8,22),Size=UDim2.new(1,-16,0,4),ClipsDescendants=true},hudCard)
corner(track,3)
local fill=obj("Frame",{BackgroundColor3=Color3.fromRGB(236,70,100),BorderSizePixel=0,
 Size=UDim2.fromScale(0,1)},track)
corner(fill,3)
local note=hudLabel(0,.61,1,"Ожидаю данные HUD")
note.Size=UDim2.new(1,-16,0,15)
note.TextSize=9
local function readGameHud()
 local data,conflict={},{}
 local function put(k,v)
  if conflict[k] then return end
  if data[k] and data[k]~=v then data[k]=nil conflict[k]=true else data[k]=v end
 end
 local hints={}
 for _,it in ipairs(playerGui:GetDescendants()) do
  if (it:IsA("TextLabel") or it:IsA("TextButton")) and not it:IsDescendantOf(gui) then
   local node,visible=it,true
   while node and node~=playerGui do
    if (node:IsA("GuiObject") and not node.Visible) or (node:IsA("ScreenGui") and not node.Enabled) then visible=false break end
    node=node.Parent
   end
   if visible then
    local t=it.Text:upper():gsub("<[^>]+>","")
    local path=it:GetFullName()
    if #t<=120 then
     local f=t:match("^%s*FLOOR%s*[:#%-]?%s*(%d+)%s*$")
     if f then put("floor",tonumber(f)) end
     local a,b=t:match("%$%s*([%d,]+)%s*/%s*%$%s*([%d,]+)")
     if a and b then
      a=tonumber((a:gsub(",",""))) b=tonumber((b:gsub(",","")))
      if a and b and b>0 then put("quota",a.."/"..b) end
     end
     local used,cap=t:match("BACKPACK%s*:?%s*(%d+)%s*/%s*(%d+)")
     if not used then used,cap=t:match("INVENTORY%s*:?%s*(%d+)%s*/%s*(%d+)") end
     if not used and hasAny(path:lower(),{"inventory","backpack","hotbar"}) then
      used,cap=t:match("^%s*(%d+)%s*/%s*(%d+)%s*$")
     end
     if used and tonumber(cap)>0 and tonumber(cap)<=100 and tonumber(used)<=tonumber(cap) then put("bag",used.."/"..cap) end
     if #hints<20 and (hasAny(t:lower(),{"floor","quota","backpack","inventory","get up the stairs","drop","hands are full"}) or
       hasAny(path:lower(),{"inventory","hotbar","backpack","quota","floorcounter"})) then
      hints[#hints+1]=path:sub(-105).." = "..t:sub(1,90)
     end
    end
   end
  end
 end
 smartInventory.used=nil smartInventory.capacity=nil
 if data.bag then
  local used,capacity=data.bag:match("^(%d+)/(%d+)$")
  smartInventory.used=tonumber(used) smartInventory.capacity=tonumber(capacity)
 end
 smartInventory.hudAt=os.clock()
 hudHints=hints
 floorLabel.Text="ЭТАЖ: "..tostring(data.floor or "—")
 bagLabel.Text="РЮКЗАК: "..(data.bag or "—")
 if data.quota then
  local q,goal=data.quota:match("^(%d+)/(%d+)$")
  q=tonumber(q) goal=tonumber(goal)
  if q and goal and goal>0 then
   quotaLabel.Text="КВОТА: $"..q.." / $"..goal
   fill.Size=UDim2.fromScale(math.clamp(q/goal,0,1),1)
   note.Text=q>=goal and "Квота выполнена" or ("Осталось $"..(goal-q))
   mascotUI.happy=q>=goal
   return
  end
 end
 mascotUI.happy=false
 quotaLabel.Text="КВОТА: —"
 fill.Size=UDim2.fromScale(0,1)
 note.Text="Квота не определена"
end
modeRow("Детектор угроз",{
 {label="Выкл",off=true,flags={monster=false,nearby=false}},
 {label="ESP",flags={monster=true,nearby=false}},
 {label="ESP + сигнал",flags={monster=true,nearby=true}},
 {label="Сигнал",flags={monster=false,nearby=true}}
})
modeRow("Сканер лута",{
 {label="Выкл",off=true,flags={loot=false,topLoot=false,lootGuide=false}},
 {label="Обычный",flags={loot=true,topLoot=false,lootGuide=false}},
 {label="Продвинутый",flags={loot=true,topLoot=true,lootGuide=true}}
})
modeRow("Автосбор",{
 {label="Выкл",off=true,flags={collect=false}},
 {label="Безопасный",flags={collect=true,protectElevator=true}},
 {label="Полный",warning=true,flags={collect=true,protectElevator=false}}
})
modeRow("Скорость",{
 {label="Выкл",off=true,flags={speed=false}},
 {label="MAX (32)",flags={speed=true,speedValue=32}}
})
modeRow("AutoBring",{
 {label="Выкл",off=true,flags={bringMode="off"}},
 {label="К игроку",warning=true,flags={bringMode="player"}},
 {label="В лифт",warning=true,flags={bringMode="lift"}}
})
modeRow("AutoDoor",{
 {label="Выкл",off=true,flags={autoDoor=false}},
 {label="Тест",warning=true,flags={autoDoor=true}}
})
modeRow("Fullbright",{
 {label="Выкл",off=true,flags={fullbright=false}},
 {label="Вкл",flags={fullbright=true}}
})
-- Settings are always accessible via the top tabs; no duplicate home row.

scroll=pages.settings
-- Local visual filter, strictly reversible. No purchase APIs or game remotes.
local antiDonat={saved=setmetatable({},{__mode="k"}),report="ожидание"}
do
 local a=antiDonat
 local function norm(value)
  return tostring(value or ""):lower():gsub("<[^>]+>",""):gsub("[^%w]","")
 end
 local function adKey(value)
  local n=norm(value)
  if n=="shop" or n=="shopbutton" or n=="openshop" or n=="shopicon" then return "shop" end
  if n=="jumpscareeveryone" or n=="jumpscareeveryonebutton" or n=="jumpscareall" or n=="jumpscareallbutton" or n=="jumpscareeveryonelabel" or n=="jumpscarealllabel" then return "jumpscare" end
 end
 local function hide(it,prop,value,scope)
  if not it or not it.Parent then return end
  pcall(function()
   local props=a.saved[it]
   if not props then props={} a.saved[it]=props end
   if props[prop]==nil then props[prop]={value=it[prop]} end
   props[prop].hidden=value
   if scope then props[prop].scope=scope end
   if it[prop]~=value then it[prop]=value end
  end)
 end
 function a.restore()
  for it,props in pairs(a.saved) do
   if it.Parent then
    for prop,old in pairs(props) do pcall(function()it[prop]=old.value end) end
   end
  end
  table.clear(a.saved)
  a.report="выкл"
 end
 local function buttonFor(it)
  local node=it
  while node and node~=playerGui do
   if node:IsA("LayerCollector") then break end
   if node:IsA("GuiButton") then return node end
   node=node.Parent
  end
 end
 function a.ui()
  if not cfg.antiDonat then a.restore() return end
  local found={}
  for _,it in ipairs(playerGui:GetDescendants()) do
   if it:IsA("GuiObject") and not it:IsDescendantOf(gui) then
    local isText=it:IsA("TextLabel") or it:IsA("TextButton")
    local key=adKey(it.Name) or (isText and adKey(it.Text))
    if key then
     local button=buttonFor(it)
     if button then found[button]=key end
     if isText then found[it]=key
     elseif it:IsA("Frame") or it:IsA("ImageLabel") then
      local size=it.AbsoluteSize
      local cam=workspace.CurrentCamera
      if cam and size.X>0 and size.Y>0 and size.X<cam.ViewportSize.X*.48 and size.Y<cam.ViewportSize.Y*.48 then
       found[it]=key
      end
     end
    end
   end
  end
  local n=0
  for it in pairs(found) do hide(it,"Visible",false) n=n+1 end
  a.uiCount=n
 end
 local function displayName(value)
  local n=norm(value)
  for _,pair in ipairs({{"flamethrower","flame"},{"revolver","revolver"}}) do
   local name,key=pair[1],pair[2]
   for _,extra in ipairs({"","display","stand","product","model","showcase","shop","preview","offer","donate","donat","robux"}) do
    if n==name..extra or n==extra..name then return key end
   end
  end
 end
 local function purchaseKey(value)
  local n=norm(value)
  for _,pair in ipairs({{"flamethrower","flame"},{"revolver","revolver"}}) do
   for _,verb in ipairs({"buy","purchase"}) do
    if n:find(verb..pair[1],1,true)==1 or n:find(pair[1]..verb,1,true)==1 then return pair[2] end
   end
  end
 end
 local function insideLift(node)
  local part=partOf(node)
  return hasLiftAncestor(node) or (part and liftZoneInside(part.Position,0))
 end
 -- Only local presentation and normal interaction affordances are changed.
 function a.enforce()
  if not cfg.antiDonat then
   if next(a.saved) then a.restore() end
   return
  end
  for it,props in pairs(a.saved) do
   if it.Parent then
    for prop,old in pairs(props) do
     local value=old.hidden
     if old.scope and (not old.scope:IsDescendantOf(workspace) or not it:IsDescendantOf(old.scope)) then
      pcall(function()it[prop]=old.value end)
      props[prop]=nil
     elseif value~=nil then pcall(function() if it[prop]~=value then it[prop]=value end end) end
    end
   end
  end
 end
 function a.world(nodes)
  if not cfg.antiDonat then return end
  local n,models,promptCount=0,{},0
  local hints,anchors,named={},{},{}
  local function hint(it,tag)
   if #hints<12 then hints[#hints+1]=tag.." "..it:GetFullName():sub(-135) end
  end
  local function safe(node)
   if not node or not node:IsDescendantOf(workspace) then return false end
   local parent=node
   while parent and parent~=workspace do
    if parent:IsA("Tool") or (parent:IsA("Model") and parent:FindFirstChildOfClass("Humanoid")) then return false end
    parent=parent.Parent
   end
   if node:IsA("BasePart") then return node.Size.Magnitude<=16 end
   if not node:IsA("Model") then return false end
   local _,size=node:GetBoundingBox()
   if size.Magnitude>18 then return false end
   for _,it in ipairs(node:GetDescendants()) do
    if it:IsA("Tool") or it:IsA("Humanoid") then return false end
   end
   return true
  end
  local function findDisplay(node,key)
   if not node then return end
   local original=node
   local part=partOf(node)
   if part and part:IsDescendantOf(workspace) then anchors[#anchors+1]={key=key,pos=part.Position,node=original} end
   for i=1,7 do
    if not node or node==workspace or node:IsA("Tool") then break end
    if (node:IsA("Model") or node:IsA("BasePart")) and displayName(node.Name)==key and safe(node) then
     models[node]=true
     return
    end
    node=node.Parent
   end
   hint(original,"anchor")
  end
  local function sign(it)
   local title,cta=nil,nil
   for _,label in ipairs(it:GetDescendants()) do
    if label:IsA("TextLabel") or label:IsA("TextButton") then
     title=displayName(label.Text) or title
     local t=norm(label.Text)
     if t=="burnthemonster" then cta="flame" end
     if t=="stunthemonster" then cta="revolver" end
    end
   end
   local node=it.Adornee or it.Parent
   local key=cta or title
   if key and (cta or (node and insideLift(node))) then
    hide(it,"Enabled",false) n=n+1 hint(it,"sign")
    findDisplay(node,key)
   end
  end
  for _,it in ipairs(nodes) do
   if it:IsA("ProximityPrompt") then
    local action,object=it.ActionText,it.ObjectText
    local key=purchaseKey(action) or purchaseKey(object) or purchaseKey(action.." "..object)
    if not key and norm(action)=="buy" then key=displayName(object) end
    if key then
     hide(it,"Enabled",false) promptCount=promptCount+1 hint(it,"buy ["..action.." / "..object.."]")
     findDisplay(it.Parent,key)
    end
   elseif it:IsA("BillboardGui") or it:IsA("SurfaceGui") then
    sign(it)
   elseif it:IsA("Model") or it:IsA("BasePart") then
    local key=displayName(it.Name)
    if key then named[#named+1]={node=it,key=key} end
   end
  end
  for _,it in ipairs(playerGui:GetDescendants()) do
   if not it:IsDescendantOf(gui) then
    if it:IsA("BillboardGui") or it:IsA("SurfaceGui") then sign(it)
    elseif it:IsA("TextLabel") or it:IsA("TextButton") then
     if purchaseKey(it.Text) then
      hide(it,"Visible",false)
      local button=buttonFor(it)
      if button then hide(button,"Visible",false) end
     end
    end
   end
  end
  -- A separate display mesh can be a sibling of the sign. Accept only an
  -- explicitly named, compact object near a matching, confirmed advert.
  for _,entry in ipairs(named) do
   local node=entry.node
   if not models[node] and safe(node) then
    local part=partOf(node)
    if part then
     for _,anchor in ipairs(anchors) do
      if anchor.key==entry.key and (part.Position-anchor.pos).Magnitude<=7 and
        (insideLift(node) or node.Parent==anchor.node.Parent or anchor.node:IsDescendantOf(node)) then
       models[node]=true
       break
      end
     end
    end
   end
  end
  local m=0
  -- Confirmed live paths from the v0.11.5 diagnostic report.
  -- Rack may be a Folder or Model; no guesses about mesh names or anchoring.
  local map=workspace:FindFirstChild("Map")
  local lift=map and map:FindFirstChild("Lift")
  local rackParts,rackPrompts=0,0
  local racks={}
  if lift then
   for _,name in ipairs({"FlameRack","RevolverRack"}) do
    local rack=lift:FindFirstChild(name)
    if rack then
     racks[rack]=true
     local list=rack:GetDescendants()
     list[#list+1]=rack
     for _,it in ipairs(list) do
      if it:IsA("BasePart") then hide(it,"LocalTransparencyModifier",1,rack) rackParts=rackParts+1
      elseif it:IsA("Decal") or it:IsA("Texture") then hide(it,"Transparency",1,rack)
      elseif it:IsA("BillboardGui") or it:IsA("SurfaceGui") or it:IsA("ParticleEmitter") or it:IsA("Beam") or it:IsA("Trail") then hide(it,"Enabled",false,rack)
      elseif it:IsA("ProximityPrompt") then
       hide(it,"Enabled",false,rack)
       hide(it,"MaxActivationDistance",0,rack)
       rackPrompts=rackPrompts+1
      elseif it:IsA("ClickDetector") then hide(it,"MaxActivationDistance",0,rack)
      end
     end
     m=m+1 hint(rack,"confirmed rack")
    end
   end
  end
  for model in pairs(models) do
   local covered=false
   for rack in pairs(racks) do
    if model==rack or model:IsDescendantOf(rack) then covered=true break end
   end
   if not covered and safe(model) then
    local descendants=model:GetDescendants()
    descendants[#descendants+1]=model
    for _,it in ipairs(descendants) do
     if it:IsA("BasePart") then hide(it,"LocalTransparencyModifier",1)
     elseif it:IsA("Decal") or it:IsA("Texture") then hide(it,"Transparency",1)
     elseif it:IsA("BillboardGui") or it:IsA("SurfaceGui") then hide(it,"Enabled",false)
     elseif it:IsA("ParticleEmitter") or it:IsA("Beam") or it:IsA("Trail") then hide(it,"Enabled",false)
     elseif it:IsA("ProximityPrompt") then hide(it,"Enabled",false)
     elseif it:IsA("ClickDetector") then hide(it,"MaxActivationDistance",0)
     end
    end
    m=m+1 hint(model,"model")
   end
  end
  a.worldCount=n a.modelCount=m
  a.report="UI "..tostring(a.uiCount or 0).." | signs "..n.." | models "..m.." | buy prompts "..promptCount
   .." | rack parts "..rackParts.." | rack prompts "..rackPrompts
   ..(#hints>0 and ("\n"..table.concat(hints,"\n")) or "")
 end
end
toggle("AntiDonat / скрыть рекламу","antiDonat")
toggle("Стрелка к дорогому луту","lootArrow")
-- Experimental walking-bob filter, local camera only.
local cameraBob={offsetFrames=0,lateFrames=0,shakeFrames=0,status="ожидание"}
do
 local b=cameraBob
 local prefix="NOVA_SKINWALKER_NOCAMBOB_"
 local priority=Enum.RenderPriority.Camera.Value
 local function restoreOffset()
  local hum,offset=b.hum,b.offset
  b.hum=nil b.offset=nil
  if hum and hum.Parent and offset and hum.CameraOffset==Vector3.zero then
   hum.CameraOffset=offset
  end
 end
 local function standardCamera()
  if not active then return end
  local cam,hum=workspace.CurrentCamera,getHum()
  if not cam or not hum or hum.Health<=0 or cam.CameraType~=Enum.CameraType.Custom
     or cam.CameraSubject~=hum or hum.Sit then return end
  return cam,hum
 end
 local function firstPerson(cam)
  return player.CameraMode==Enum.CameraMode.LockFirstPerson or
   (cam.CFrame.Position-cam.Focus.Position).Magnitude<=1.5
 end
 local function eligible()
  if not cfg.noCameraBob then return end
  local cam,hum=standardCamera()
  if not cam or hum.FloorMaterial==Enum.Material.Air or hum.MoveDirection.Magnitude<.05 then return end
  if hum:GetState()~=Enum.HumanoidStateType.Running or not firstPerson(cam) then return end
  return cam,hum
 end
 function b.stop()
  for _,suffix in ipairs({"before","base","late"}) do
   pcall(function()RunService:UnbindFromRenderStep(prefix..suffix)end)
  end
  pcall(restoreOffset)
  b.base=nil b.cam=nil b.focus=nil
 end
 function b.start()
  b.stop()
  local ok,err=pcall(function()
   RunService:BindToRenderStep(prefix.."before",priority-1,function()
    restoreOffset()
    b.base=nil b.cam=nil b.focus=nil
    local cam,hum=eligible()
    if not cam and cfg.noCameraShake then
     cam,hum=standardCamera()
     if cam and not firstPerson(cam) then cam=nil end
    end
    if not cam then return end
    local offset=hum.CameraOffset
    local cap=cfg.noCameraShake and 3 or .45
    if offset.Magnitude>.001 and offset.Magnitude<=cap then
     b.hum=hum b.offset=offset
     hum.CameraOffset=Vector3.zero
     b.offsetFrames=b.offsetFrames+1
    end
   end)
   RunService:BindToRenderStep(prefix.."base",priority+1,function()
    restoreOffset()
    local cam=eligible()
    if not cam and cfg.noCameraShake then
     local current=standardCamera()
     if current and firstPerson(current) then cam=current end
    end
    if cam then b.cam=cam b.base=cam.CFrame b.focus=cam.Focus end
   end)
   RunService:BindToRenderStep(prefix.."late",Enum.RenderPriority.Last.Value+1,function()
    local cam=standardCamera()
    if not cam or cam~=b.cam or not b.base or not b.focus then return end
    -- Camera subject/type must still be normal. Do not override scripted cutscenes.
    local focusShift=(cam.Focus.Position-b.focus.Position).Magnitude
    if focusShift>(cfg.noCameraShake and 3 or .05) then return end
    local delta=b.base:ToObjectSpace(cam.CFrame)
    local _,angle=delta:ToAxisAngle()
    local distance=delta.Position.Magnitude
    angle=math.abs(angle)
    if distance<=.001 and angle<=.001 and focusShift<=.001 then return end
    if eligible() and distance<=.45 and angle<=math.rad(4) then
     cam.CFrame=b.base
     b.lateFrames=b.lateFrames+1
    elseif cfg.noCameraShake and distance<=5 and angle<=math.rad(45) then
     -- Stronger late-render effects, including pursuit shake while standing or running.
     -- Standard camera rotation is already included in the base sample.
     cam.CFrame=b.base
     cam.Focus=b.focus
     b.shakeFrames=b.shakeFrames+1
    end
   end)
  end)
  if ok then b.status="готов" else b.stop() b.status="ошибка: "..tostring(err):sub(1,90) end
 end
end
toggle("No Camera Bob / без качания","noCameraBob")
toggle("No Shake / без тряски","noCameraShake")
local mascotToggle
local function drawMascotToggle()
 mascotToggle.Text="  Маскоты: "..(cfg.mascots and "Вкл" or "Выкл")
end
mascotToggle=row("Маскоты",function()
 cfg.mascots=not cfg.mascots
 mascotUI.draw()
 if cfg.mascots then mascotUI.load() end
 drawMascotToggle()
end)
drawMascotToggle()
row("Проверить изображения",function()
 setStatus("Спрайты: "..mascotUI.status,9)
 if not mascotUI.uri or not mascotUI.ready or not mascotUI.nova.IsLoaded then mascotUI.load(true) end
end)
local manualLiftButton
manualLiftButton=row(manualLiftCenter and "Сбросить метку лифта" or "Отметить лифт здесь",function()
 if manualLiftCenter then
  manualLiftCenter=nil
  env.NOVA_SKINWALKER_LIFT_POSITION=nil
  manualLiftButton.Text="  Отметить лифт здесь"
  setStatus("Ручная зона лифта очищена",5)
 else
  local root=getRoot()
  if not root then setStatus("Персонаж не найден",5) return end
  manualLiftCenter=root.Position
  env.NOVA_SKINWALKER_LIFT_POSITION=manualLiftCenter
  manualLiftButton.Text="  Сбросить метку лифта"
  setStatus("Лифт отмечен: защита подбора в радиусе 16 studs",7)
 end
end)

-- All three old diagnostic actions are consolidated into a single report.
local reportBox
local doorAttempts=0
local doorInfo={pending=nil,resets=0,reopened=0}
function doorInfo.closeAction(p)
 if not p or not p.Parent or not p.Enabled or not doorInfo.model(p) then return false end
 local action=p.ActionText:lower():gsub("<[^>]+>",""):match("^%s*(.-)%s*$")
 local object=p.ObjectText:lower():gsub("<[^>]+>",""):match("^%s*(.-)%s*$")
 return (action=="close" and object=="door") or action=="close door"
end
function doorInfo.blockingLeaf(p,root,hum)
 local model=doorInfo.model(p)
 if not model or not doorInfo.approach(p,root,hum) then return false end
 local leaf=model:FindFirstChild("Leaf")
 if not leaf or not (leaf:IsA("Model") or leaf:IsA("BasePart")) then return false end
 local movement=Vector3.new(hum.MoveDirection.X,0,hum.MoveDirection.Z)
 if movement.Magnitude<.15 then return false end
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Include
 params.FilterDescendantsInstances={leaf}
 params.RespectCanCollide=true
 -- Only reset a door whose physical leaf actually blocks the walking path.
 -- A fully open door alongside the path should not pass this test.
 local hit=workspace:Raycast(root.Position,movement.Unit*3.5,params)
 if not hit or not hit.Instance:IsA("BasePart") or not hit.Instance.CanCollide then return false end
 local normal=Vector3.new(hit.Normal.X,0,hit.Normal.Z)
 return normal.Magnitude>.5 and math.abs(normal.Unit:Dot(movement.Unit))>.5
end
function doorInfo.model(p)
 local node=p and p.Parent
 while node and node~=workspace do
  if node.Parent and node.Parent.Name:lower()=="doors" and node:IsA("Model") then return node end
  node=node.Parent
 end
end
function doorInfo.approach(p,root,hum)
 local model=doorInfo.model(p)
 if not model then return false end
 local point
 -- Prefer the fixed frame rather than the rotating leaf or handle.
 for _,name in ipairs({"Frame","DoorFrame","Doorway","Hinge","Pivot"}) do
  local it=model:FindFirstChild(name)
  local part=it and partOf(it)
  if part and part:IsA("BasePart") then point=part.Position break end
  if it and it:IsA("Attachment") then point=it.WorldPosition break end
 end
 if not point then point=model:GetPivot().Position end
 local delta=Vector3.new(point.X-root.Position.X,0,point.Z-root.Position.Z)
 if math.abs(point.Y-root.Position.Y)>7 or delta.Magnitude>7 then return false end
 return delta.Magnitude<.8 or hum.MoveDirection:Dot(delta.Unit)>.55
end
local function exactDoorOpen(p)
 if not p or not p.Parent or not p.Enabled then return false end
 local action=p.ActionText:lower():gsub("<[^>]+>",""):match("^%s*(.-)%s*$")
 local object=p.ObjectText:lower():gsub("<[^>]+>",""):match("^%s*(.-)%s*$")
 if (action=="open" and object=="door") or action=="open door" then return true end
 -- Only explicit opening commands on recognized door models, never Close or a generic toggle.
 if not doorInfo.model(p) then return false end
 return action=="open" or action=="open fully" or action=="open door fully"
  or action=="open fully door" or action=="fully open" or action=="fully open door"
end
row("Диагностика",function()
 readGameHud()
 smartInventory.read()
 local models,ps,keys={},0,{}
 local seen={}
 for _,it in ipairs(workspace:GetDescendants()) do
  if it:IsA("Model") and it:FindFirstChildOfClass("Humanoid") and
     not Players:GetPlayerFromCharacter(it) then
   if #models<5 then models[#models+1]=it.Name end
  elseif it:IsA("ProximityPrompt") then
   ps=ps+1
   local nm=it.ActionText~="" and it.ActionText or it.Name
   if not seen[nm] and #keys<5 then
    seen[nm]=true
    keys[#keys+1]=nm
   end
  end
 end
 local total,withPrice,clicks,lootClicks=#latestLootCandidates,0,0,0
 local named={}
 for _,entry in ipairs(latestLootCandidates) do
  if entry.price then withPrice=withPrice+1 end
  if #named<8 then
   named[#named+1]=(entry.verified and "OK:" or "?:")..
    tostring(entry.name or "object"):sub(1,30)..
    (entry.price and ("="..shortMoney(entry.price)) or "=?")
  end
 end
 for c in pairs(clickDetectors) do
  if c.Parent then
   clicks=clicks+1
   if isLootClick(c) then lootClicks=lootClicks+1 end
  end
 end
 local doorRows={}
 local doorCount=0
 do
  local nearby,root={},getRoot()
  for p in pairs(prompts) do
   if p.Parent and (doorInfo.model(p) or hasAny(promptInfo(p),{"door","двер"})) then
    doorCount=doorCount+1
    nearby[#nearby+1]={prompt=p,dist=interactionDistance(p,root)}
   end
  end
  table.sort(nearby,function(a,b)return a.dist<b.dist end)
  for i=1,math.min(8,#nearby) do
   local entry=nearby[i]
   local p=entry.prompt
   doorRows[#doorRows+1]=p:GetFullName():sub(-100).." | "..p.ActionText.." / "..p.ObjectText
    .." | enabled="..tostring(p.Enabled).." | distance="..string.format("%.1f",entry.dist)
    .." | open="..tostring(exactDoorOpen(p))
  end
 end
 local best=lastBestLoot
 local report="NOVA "..NOVA_VERSION..
  "\nNo Camera Bob: "..cameraBob.status.." | offset: "..cameraBob.offsetFrames.." | late: "..cameraBob.lateFrames.." | shake: "..cameraBob.shakeFrames..
  "\nAutoBring: "..(lootArrow.bringReport or "ожидание")..
  "\nAntiDonat: "..antiDonat.report..
  "\nPlaceId: "..tostring(game.PlaceId)..
  "\nNPC: "..(#models>0 and table.concat(models,", ") or "none")..
  "\nPrompts: "..ps.." | Click: "..clicks..
  "\nActions: "..table.concat(keys,", ")..
  "\nNPC marked: "..counts.npcs.." | copies: "..counts.copies.." | loot: "..counts.loot.." | pickup attempts: "..counts.picked..
  "\nLift zones: "..#liftZones..
  "\nCandidates: "..total.." | priced: "..withPrice..
  "\nFloor: "..lootRadarFloor.." | priced: "..lootRadarPriced..
  " | suspected: "..lootRadarUncertain..
  "\nLoot clicks: "..lootClicks..
  " | ClickAPI: "..tostring(type(fireclickdetector)=="function")..
  "\nTop: "..(best and (best.name.." / "..tostring(best.price)) or "no known prices")..
  "\n"..table.concat(named,"\n")..
  "\nDoor prompts: "..doorCount.." | attempts: "..doorAttempts..
  " | reset: "..doorInfo.resets.." | reopen: "..doorInfo.reopened..
  "\n"..table.concat(doorRows,"\n")..
  "\nSmart Inventory: "..smartInventory.report..
  "\nMascots: "..mascotUI.status..
  "\nHUD candidates (visible):\n"..table.concat(hudHints,"\n")
 local copied=false
 if type(setclipboard)=="function" then copied=pcall(setclipboard,report) end
 reportBox.Text=report
 reportBox.Visible=true
 setStatus("Диагностика готова • цены "..lootRadarPriced.."/"..lootRadarFloor..
  "\nОтчёт: "..(copied and "скопирован" or "ниже в настройках"),12)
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
rangeButton=row("Радиус: "..cfg.range.." studs",function()
 local values={70,100,150}
 local index=1
 for i,v in ipairs(values) do if v==cfg.range then index=i break end end
 cfg.range=values[index%#values+1]
 rangeButton.Text="  Радиус: "..cfg.range.." studs"
end)
toggle("ESP лифта / выхода","elevator")
toggle("ESP настоящих игроков","players")
toggle("Подписи объектов","labels")
row("Тонкая настройка режимов  >",function()showPage("advanced")end)
order=order+1
reportBox=obj("TextBox",{
 LayoutOrder=order,Visible=false,Size=UDim2.new(1,-2,0,440),
 BackgroundColor3=Color3.fromRGB(25,21,32),BorderSizePixel=0,
 Text="",TextEditable=false,ClearTextOnFocus=false,MultiLine=true,
 Font=Enum.Font.Code,TextSize=10,TextWrapped=true,
 TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,
 TextColor3=Color3.fromRGB(230,216,231)
},scroll)
corner(reportBox,7)

scroll=pages.advanced
section("ДЕТЕКТОР УГРОЗ")
toggle("ESP монстров","monster")
toggle("Стрелка угрозы (60 studs)","nearby")
section("СКАНЕР")
toggle("ESP лута","loot")
toggle("Только ценный лут ($80+)","valuableOnly")
toggle("Самый дорогой предмет","topLoot")
toggle("Мини-радар","lootGuide")
section("АВТОСБОР")
toggle("Автоподбор","collect")
toggle("Защита лифта","protectElevator")
scroll=pages.about
section("NOVA.exe / SKINWALKER")
do
 local about=obj("TextLabel",{LayoutOrder=order+1,Size=UDim2.new(1,-2,0,108),
  Text="Нова — ушастая программистка.\nЛир — крыска-испытательница.\nКод, сыр и немножко хаоса.\n\n"..NOVA_VERSION,
  BackgroundColor3=Color3.fromRGB(36,23,31),BorderSizePixel=0,TextWrapped=true,
  Font=Enum.Font.Gotham,TextSize=12,TextColor3=Color3.fromRGB(243,201,218)},scroll)
 corner(about,8)
 art.paint(about,"paw",{Size=UDim2.fromOffset(18,18),Position=UDim2.fromOffset(8,8),ImageTransparency=.35})
end
scroll=pages.home
showPage("home")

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
function lootArrow.priceColor(price)
 if not price then return colors.unverified end
 if price>=200 then return Color3.fromRGB(255,106,223) end
 if price>=100 then return Color3.fromRGB(183,125,255) end
 if price>=40 then return Color3.fromRGB(107,244,167) end
 if price>=20 then return colors.loot end
 return Color3.fromRGB(231,235,247)
end
function lootArrow.priceMarker(part,entry,color,top)
 local height=math.abs(part.CFrame.RightVector.Y)*part.Size.X*.5
  +math.abs(part.CFrame.UpVector.Y)*part.Size.Y*.5
  +math.abs(part.CFrame.LookVector.Y)*part.Size.Z*.5
 local target=entry.target
 if target and target:IsA("Model") then
  local ok,cf,size=pcall(function()return target:GetBoundingBox()end)
  if ok then
   local topY=cf.Position.Y+math.abs(cf.RightVector.Y)*size.X*.5
    +math.abs(cf.UpVector.Y)*size.Y*.5+math.abs(cf.LookVector.Y)*size.Z*.5
   height=math.max(height,topY-part.Position.Y)
  end
 end
 local b=obj("BillboardGui",{
  Name="NOVA_LootPrice",Adornee=part,AlwaysOnTop=true,LightInfluence=0,
  MaxDistance=top and math.max(500,entry.dist+30) or cfg.range+12,
  Size=UDim2.fromOffset(top and 66 or 52,top and 22 or 17),
  StudsOffsetWorldSpace=Vector3.new(0,math.max(1.8,height+1.05),0),
  ZIndexBehavior=Enum.ZIndexBehavior.Sibling,Active=false
 },gui)
 visuals[#visuals+1]=b
 local bg=obj("Frame",{
  Size=UDim2.fromScale(1,1),BorderSizePixel=0,
  BackgroundColor3=Color3.fromRGB(19,15,27),BackgroundTransparency=.35
 },b)
 corner(bg,5)
 obj("UIStroke",{Color=color,Thickness=top and 1.3 or 1,Transparency=.16},bg)
 obj("TextLabel",{
  BackgroundTransparency=1,Size=UDim2.new(1,-6,1,0),Position=UDim2.fromOffset(3,0),
  Text=(top and "★ " or "")..(entry.price and ("$"..shortMoney(entry.price)) or "?"),
  Font=Enum.Font.GothamBold,TextSize=top and 13 or 11,
  TextColor3=color,TextStrokeColor3=Color3.fromRGB(12,9,18),TextStrokeTransparency=.35,
  TextTruncate=Enum.TextTruncate.AtEnd
 },bg)
end
local function mark(target,part,label,color,kind,entry)
 -- Keep the original highlight budget; extra loot uses pixel-sized price markers.
 if not part or not part.Parent then return false end
 kind=kind or "npc"
 local isLoot=kind=="loot" or kind=="top"
 local canHighlight=(highlightsByKind[kind] or 0)<(highlightLimits[kind] or 4)
 if not canHighlight and not (isLoot and entry) then return false end
 local pos=part.Position
 for _,prior in ipairs(visualPositions) do
  if prior.kind==kind and (prior.pos-pos).Magnitude<(kind=="loot" and 1.2 or 3.5) then return false end
 end
 if canHighlight then
 local h=obj("Highlight",{
  Adornee=target,FillColor=color,
  OutlineColor=kind=="top" and Color3.fromRGB(255,255,255) or color,
  FillTransparency=kind=="top" and .18 or (isLoot and .48 or .83),
  OutlineTransparency=isLoot and 0 or .12,
  DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
 },workspace)
 visuals[#visuals+1]=h
 highlightsShown=highlightsShown+1
 highlightsByKind[kind]=(highlightsByKind[kind] or 0)+1
 end
 visualPositions[#visualPositions+1]={pos=pos,kind=kind}
 if isLoot and entry then lootArrow.priceMarker(part,entry,color,kind=="top") end
 if not isLoot and cfg.labels and labelsShown<4 then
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
-- Persistent, non-interactive proximity HUD, independent of the menu and debug messages.
local threatHud={distance=math.huge,name="",target=nil}
do
 local h=threatHud
 h.frame=obj("Frame",{
  Name="NOVA_ThreatCompass",Visible=false,Active=false,BackgroundTransparency=1,
  AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,0,.5,87),
  Size=UDim2.fromOffset(150,72),ZIndex=8
 },gui)
 h.pointer=obj("Frame",{BackgroundTransparency=1,Active=false,AnchorPoint=Vector2.new(.5,.5),
  Position=UDim2.new(.5,0,0,24),Size=UDim2.fromOffset(48,48),ZIndex=9},h.frame)
 h.segments={}
 for _,v in ipairs({{24,29,6,28,0},{15,15,6,24,45},{33,15,6,24,-45}}) do
  local f=obj("Frame",{BackgroundColor3=colors.suspect,BorderSizePixel=0,Active=false,
   AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromOffset(v[1],v[2]),
   Size=UDim2.fromOffset(v[3],v[4]),Rotation=v[5],ZIndex=10},h.pointer)
  corner(f,2)
  obj("UIStroke",{Color=Color3.fromRGB(28,12,20),Thickness=2,Transparency=.08},f)
  h.segments[#h.segments+1]=f
 end
 h.main=obj("TextLabel",{BackgroundTransparency=1,Position=UDim2.fromOffset(0,49),
  Size=UDim2.new(1,0,0,20),Font=Enum.Font.GothamBold,TextSize=13,
  Text="",TextColor3=colors.suspect,TextStrokeColor3=Color3.fromRGB(24,12,20),
  TextStrokeTransparency=.12,ZIndex=10,Active=false},h.frame)
 function h.draw()
  local root,cam=getRoot(),workspace.CurrentCamera
  local entry=h.entry
  if not h.frame.Visible or not root or not cam or not entry or not entry.part.Parent then return end
  local offset=entry.part.Position-root.Position
  local right=Vector3.new(cam.CFrame.RightVector.X,0,cam.CFrame.RightVector.Z)
  if right.Magnitude<.01 then return end
  right=right.Unit
  local forward=Vector3.new(right.Z,0,-right.X)
  local delta=Vector3.new(offset.X,0,offset.Z)
  h.pointer.Rotation=math.deg(math.atan2(delta:Dot(right),delta:Dot(forward)))
  h.pointer.Visible=delta.Magnitude>1.5
  local col=(entry.danger or entry.match) and colors.suspect or colors.unknown
  for _,f in ipairs(h.segments) do f.BackgroundColor3=col end
  h.main.TextColor3=col
  h.main.Text=((entry.danger or entry.match) and "УГРОЗА" or "NPC?").."  •  "..math.floor(offset.Magnitude+.5).." st"
 end
 function h.update()
  local root,hum=getRoot(),getHum()
  local best,dist,score=nil,math.huge,math.huge
  if cfg.nearby and root and hum and hum.Health>0 then
   for _,entry in ipairs(npcCandidates) do
    if entry.model:IsDescendantOf(workspace) and entry.part:IsDescendantOf(entry.model)
        and not Players:GetPlayerFromCharacter(entry.model) then
     local npcHum=entry.model:FindFirstChildOfClass("Humanoid")
     if not npcHum or npcHum.Health>0 then
      local delta=entry.part.Position-root.Position
      local d=delta.Magnitude
      if math.abs(delta.Y)<=12 and d<=(h.frame.Visible and 65 or 60) then
       local rank=d+((entry.danger or entry.match) and 0 or 20)
       if rank<score then best,dist,score=entry,d,rank end
      end
     end
    end
   end
  end
  h.entry=best h.distance=dist h.name=best and best.model.Name or ""
  h.target=best and best.model or nil
  h.frame.Visible=best~=nil
  h.draw()
 end
 local last=0
 con(RunService.RenderStepped:Connect(function()
  local now=os.clock()
  if now-last>=.033 then last=now h.draw() end
 end))
end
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
 -- Pickable objects can use prompts, click detectors, tags or Tool metadata.
 -- Uncertain click objects are visual hints only, NEVER autoclicked.
 scanLiftZones(models)
 antiDonat.world(models)
 local pickupCandidates={}
 local seenTargets={}
 local function offer(source,part,name,priceNode,position,verified)
  if not part or not part.Parent or not isWorldLoot(priceNode or part) then return end
  local target=lootAdornee(source,part,verified)
  if not target then target=part end
  local pos=position or part.Position
  local price=itemPrice(priceNode or target) or itemPrice(target) or itemPrice(part)
  local entry=seenTargets[target]
  if entry then
   if price and (not entry.price or price>entry.price) then entry.price=price end
   if verified then
    if not entry.verified then entry.source=source end
    entry.verified=true
   end
   if (pos-me).Magnitude<entry.dist then
    entry.part=part
    entry.pos=pos
    entry.dist=(pos-me).Magnitude
    entry.name=name or entry.name
   end
   return
  end
  if #pickupCandidates>=240 then return end
  entry={
   target=target,part=part,name=name,source=source,
   pos=pos,dist=(pos-me).Magnitude,
   price=price,verified=verified and true or false
  }
  seenTargets[target]=entry
  pickupCandidates[#pickupCandidates+1]=entry
 end
 if cfg.loot or cfg.topLoot or cfg.lootGuide or cfg.bringMode~="off" then
  for p in pairs(prompts) do
   if p.Parent and isLootPrompt(p) then
    local part=interactionPart(p)
    local pos=interactionPos(p)
    if part and pos then
     offer(p,part,p.ObjectText~="" and p.ObjectText or part.Name,
      p.Parent,pos,true)
    end
   end
  end
  for detector in pairs(clickDetectors) do
   if detector.Parent then
    local possible,verified=scannerClickCandidate(detector)
    if possible then
     local part=interactionPart(detector)
     local pos=interactionPos(detector)
     if part and pos then
      local name=part.Name
      if part.Parent and part.Parent:IsA("Model") and
         not isStaticFurniture(part.Parent.Name) then
       name=part.Parent.Name
      end
      offer(detector,part,name,detector.Parent,pos,verified)
     end
    end
   end
  end
  for _,thing in ipairs(models) do
   if thing:IsA("Tool") and thing:IsDescendantOf(workspace) then
    local part=partOf(thing)
    local owner=thing:FindFirstAncestorOfClass("Model")
    if part and (not owner or not owner:FindFirstChildOfClass("Humanoid")) then
     offer(thing,part,thing.Name,thing,part.Position,true)
    end
   elseif (thing:IsA("BasePart") or thing:IsA("Model")) and
      lootFlag(thing) and isWorldLoot(thing) then
    local part=partOf(thing)
    if part then offer(thing,part,thing.Name,thing,part.Position,true) end
   end
  end
  -- Optional Roblox CollectionService tags, if the game uses them.
  for _,tag in ipairs({"Loot","Valuable","Collectible","Pickup","DroppedItem"}) do
   for _,thing in ipairs(CollectionService:GetTagged(tag)) do
    if isWorldLoot(thing) then
     local part=partOf(thing)
     if part then offer(thing,part,thing.Name,thing,part.Position,true) end
    end
   end
  end
 end
 table.clear(latestLootCandidates)
 for _,entry in ipairs(pickupCandidates) do
  latestLootCandidates[#latestLootCandidates+1]=entry
 end
 lastBestLoot=nil
 lootRadarTarget=nil
 lootRadarPriced=0
 lootRadarFloor=0
 lootRadarUncertain=0
 local nearestVerified=nil
 local nearestPossible=nil
 for _,entry in ipairs(pickupCandidates) do
  -- Approximate same floor: within 12 studs vertically of the player.
  if math.abs(entry.pos.Y-me.Y)<=12 and
     not liftZoneInside(entry.pos,1) then
   lootRadarFloor=lootRadarFloor+1
   if entry.price then
    lootRadarPriced=lootRadarPriced+1
    if not lastBestLoot or entry.price>lastBestLoot.price or
       (entry.price==lastBestLoot.price and entry.dist<lastBestLoot.dist) then
     lastBestLoot=entry
    end
   end
   if entry.verified then
    if not nearestVerified or entry.dist<nearestVerified.dist then
     nearestVerified=entry
    end
   else
    lootRadarUncertain=lootRadarUncertain+1
    if not nearestPossible or entry.dist<nearestPossible.dist then
     nearestPossible=entry
    end
   end
  end
 end
 if cfg.guideMode=="near" then
  lootRadarTarget=nearestVerified or nearestPossible
 else
  -- Never call an unknown-price object "the most expensive".
  lootRadarTarget=lastBestLoot or nearestVerified or nearestPossible
 end
 lootRadarUpdated=os.clock()
 if cfg.topLoot and lastBestLoot then
  mark(lastBestLoot.target,lastBestLoot.part,
   "ТОП: "..lastBestLoot.name.." ("..shortMoney(lastBestLoot.price)..")",
   colors.top,"top",lastBestLoot)
 end
 if cfg.loot then
  table.sort(pickupCandidates,function(a,b)
   if a.verified~=b.verified then return a.verified end
   -- Keep nearby loot visible while giving expensive targets priority.
   local av,bv=(a.price or 0)>=80,(b.price or 0)>=80
   if av~=bv then return av end
   if av and a.price~=b.price then return a.price>b.price end
   if a.dist~=b.dist then return a.dist<b.dist end
   return tostring(a.name)<tostring(b.name)
  end)
  for _,entry in ipairs(pickupCandidates) do
   if counts.loot>=24 then break end
   if entry.dist<=maxRange and (entry~=lastBestLoot or not cfg.topLoot)
      and (not cfg.valuableOnly or (entry.price and entry.price>=80)) then
    local name=(entry.verified and "ЛУТ: " or "ВОЗМОЖНО: ")..entry.name
    local label=name..(entry.price and
     (" ("..shortMoney(entry.price)..")") or "")
    local color=entry.verified and lootArrow.priceColor(entry.price) or colors.unverified
    if mark(entry.target,entry.part,label,color,"loot",entry) then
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
 if cfg.monster or cfg.nearby then
  local suspects={}
  for _,thing in ipairs(models) do
   if thing:IsA("Model") and thing~=getChar() and
       not Players:GetPlayerFromCharacter(thing) then
    local hum=thing:FindFirstChildOfClass("Humanoid")
    local danger=hasAny(thing.Name,words.monster)
    local rig=thing:FindFirstChildOfClass("AnimationController")
    local namedRoot=thing:FindFirstChild("HumanoidRootPart") or thing.PrimaryPart
    if (hum and hum.Health>0) or (not hum and (danger or (rig and namedRoot))) then
     local part=namedRoot or partOf(thing)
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
  -- Proximity detection must not depend on highlight allocation or its cap.
  for _,entry in ipairs(suspects) do
   npcCandidates[#npcCandidates+1]=entry
  end
  for _,entry in ipairs(suspects) do
   if not cfg.monster or counts.npcs>=highlightLimits.npc then break end
   local thing=entry.model
   local part=entry.part
   local matching,dangerous=entry.match,entry.danger
   local col=(matching or dangerous) and colors.suspect or colors.unknown
   local label=matching and "ВОЗМОЖНЫЙ ДВОЙНИК: "..thing.Name or
     dangerous and "ПОДОЗРИТЕЛЬНАЯ МОДЕЛЬ: "..thing.Name or
     "NPC (НЕ ПРОВЕРЕН): "..thing.Name
   if mark(thing,part,label,col,"npc") then
    counts.npcs=counts.npcs+1
    if matching then counts.copies=counts.copies+1 end
    if dangerous then counts.monsters=counts.monsters+1 end
   end
  end
 end

end
-- Explicit opening actions only; never close a door or simulate keyboard/touch.
local doorTimes=setmetatable({},{__mode="k"})
local function autoDoor()
 if not cfg.autoDoor or type(fireproximityprompt)~="function" then doorInfo.pending=nil return end
 local root=getRoot()
 local hum=getHum()
 if not root or not hum or hum.Health<=0 then doorInfo.pending=nil return end
 local now=os.clock()
 local pending=doorInfo.pending
 if pending then
  -- Wait for the actual server-driven Open prompt. Never blindly double tap.
  if now>pending.deadline or not pending.model:IsDescendantOf(workspace) then
   doorInfo.pending=nil
  else
   local candidate=pending.prompt
   if not exactDoorOpen(candidate) then
    candidate=nil
    for p in pairs(prompts) do
     if exactDoorOpen(p) and doorInfo.model(p)==pending.model then candidate=p break end
    end
   end
   if candidate and now-pending.started>=.35 and
      interactionDistance(candidate,root)<=math.min(candidate.MaxActivationDistance,7) then
    doorInfo.pending=nil
    doorTimes[candidate]=now
    doorTimes[pending.prompt]=now
    doorTimes[pending.model]=now
    if pcall(fireproximityprompt,candidate) then
     doorAttempts=doorAttempts+1
     doorInfo.reopened=doorInfo.reopened+1
    end
   end
   return
  end
 end
 if hum.MoveDirection.Magnitude<.15 then return end
 local best,bestDist,bestReset=nil,math.huge,false
 for p in pairs(prompts) do
  if p.Parent and p.Enabled and now-(doorTimes[p] or -100)>3 then
   local opening=exactDoorOpen(p)
   local closing=not opening and doorInfo.closeAction(p)
   local model=(opening or closing) and doorInfo.model(p)
   if (opening or closing) and (not model or now-(doorTimes[model] or -100)>3) then
    local pos=interactionPos(p)
    if pos then
     local delta=Vector3.new(pos.X-root.Position.X,0,pos.Z-root.Position.Z)
     local dist=interactionDistance(p,root)
     local towardHandle=delta.Magnitude<.5 or hum.MoveDirection:Dot(delta.Unit)>.55
     local normal=opening and dist<=math.min(p.MaxActivationDistance,6) and towardHandle
     local throughFrame=opening and not normal and dist<=math.min(p.MaxActivationDistance,7) and doorInfo.approach(p,root,hum)
     local reset=closing and dist<=math.min(p.MaxActivationDistance,7) and doorInfo.blockingLeaf(p,root,hum)
     if dist<bestDist and (normal or throughFrame or reset) then
      best,bestDist,bestReset=p,dist,reset
     end
    end
   end
  end
 end
 if not best then return end
 local model=doorInfo.model(best)
 if bestReset then
  if not model or not doorInfo.closeAction(best) or not doorInfo.blockingLeaf(best,root,hum) then return end
  doorTimes[best]=now doorTimes[model]=now
  if pcall(fireproximityprompt,best) then
   doorAttempts=doorAttempts+1
   doorInfo.resets=doorInfo.resets+1
   doorInfo.pending={prompt=best,model=model,started=now,deadline=now+3}
  end
 elseif exactDoorOpen(best) then
  doorTimes[best]=now
  if model then doorTimes[model]=now end
  if pcall(fireproximityprompt,best) then doorAttempts=doorAttempts+1 end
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
 if cfg.protectElevator and liftZoneInside(root.Position,2) then
  liftSkipped=liftSkipped+1
  return -- safe when standing in an identified elevator zone
 end
 local activated=0
 if hasPromptAPI then
  for p in pairs(prompts) do
   if activated>=4 then break end
   if p.Parent and p.Enabled and isLootPrompt(p) and
      now-(promptTimes[p] or -100)>3 and
      (not cfg.protectElevator or not hasLiftAncestor(p.Parent)) then
    local pos=interactionPos(p)
    if pos then
     local range=math.min(p.MaxActivationDistance or 10,13)
     if range>0 and interactionDistance(p,root)<=range+.75 and
        (not cfg.protectElevator or not liftZoneInside(pos,1)) then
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
      (not cfg.protectElevator or not hasLiftAncestor(click.Parent)) then
    local pos=interactionPos(click)
    if pos then
     local range=math.min(click.MaxActivationDistance or 10,13)
     if range>0 and interactionDistance(click,root)<=range+.75 and
        (not cfg.protectElevator or not liftZoneInside(pos,1)) then
      clickTimes[click]=now
      local ok=pcall(fireclickdetector,click)
      if ok then counts.picked=counts.picked+1 activated=activated+1 end
     end
    end
   end
  end
 end
end
local originalLighting={
 ClockTime=Lighting.ClockTime,Brightness=Lighting.Brightness,
 FogEnd=Lighting.FogEnd,Ambient=Lighting.Ambient,
 OutdoorAmbient=Lighting.OutdoorAmbient,GlobalShadows=Lighting.GlobalShadows
}
local wasBright=false
local originalSpeed=setmetatable({},{__mode="k"})
-- Single-item local physics trial. No ownership changes, remotes or forced pickups.
local bring={mode="off",nextTry=0,pending=nil,attempted=setmetatable({},{__mode="k"})}
do
 local t=bring
 local function movable(entry,root)
  if not entry.verified or not entry.price or not entry.part or not entry.part.Parent
     or not isWorldLoot(entry.part) then return nil,"не проверен" end
  if entry.source and entry.source:IsA("ProximityPrompt") and not isLootPrompt(entry.source) then return end
  local part=entry.part.AssemblyRootPart
  if not part or not isWorldLoot(part) then return nil,"нет физической детали" end
  if part.Anchored then return nil,"закреплён" end
  local tool=entry.part:FindFirstAncestorOfClass("Tool")
  local scope=tool or entry.target
  if not scope or not scope:IsDescendantOf(workspace) then return end
  if part~=scope and not part:IsDescendantOf(scope) then return nil,"связь вне модели" end
  if hasLiftAncestor(part) or liftZoneInside(part.Position,1) then return end
  if math.abs(part.Position.Y-root.Position.Y)>12 or (part.Position-root.Position).Magnitude>cfg.range then return end
  for _,linked in ipairs(part:GetConnectedParts(true)) do
   if linked.Anchored or (linked~=scope and not linked:IsDescendantOf(scope)) then return nil,"связь с картой" end
  end
  return part
 end
 local function destination(mode,root,char)
  local params=RaycastParams.new()
  params.RespectCanCollide=true
  local pos
  if mode=="player" then
   local look=root.CFrame.LookVector
   local flat=Vector3.new(look.X,0,look.Z)
   if flat.Magnitude<.1 then flat=Vector3.new(0,0,-1) end
   pos=root.Position+flat.Unit*3
   params.FilterType=Enum.RaycastFilterType.Exclude
   params.FilterDescendantsInstances={char}
  else
   local map=workspace:FindFirstChild("Map")
   local lift=map and map:FindFirstChild("Lift")
   if not lift then return end
   if manualLiftCenter and liftZoneInside(manualLiftCenter,0) then pos=manualLiftCenter
   elseif lift:IsA("Model") then pos=lift:GetPivot().Position
   elseif lift:IsA("BasePart") then pos=lift.Position
   else
    local floor=lift:FindFirstChild("Floor") or lift:FindFirstChild("ElevatorFloor")
    if floor and floor:IsA("BasePart") then pos=floor.Position end
   end
   if not pos or math.abs(pos.Y-root.Position.Y)>20 then return end
   params.FilterType=Enum.RaycastFilterType.Include
   params.FilterDescendantsInstances={lift}
  end
  local hit=workspace:Raycast(Vector3.new(pos.X,root.Position.Y+1,pos.Z),Vector3.new(0,-12,0),params)
  if not hit or hit.Normal.Y<.75 then return end
  if mode=="lift" and not liftZoneInside(hit.Position,0) then return end
  return hit.Position
 end
 local function report(message)
  lootArrow.bringReport=message
  if t.lastReport~=message then
   t.lastReport=message setStatus("AutoBring: "..message,8)
  end
 end
 function t.update()
  local mode=cfg.bringMode
  local now=os.clock()
  if mode~=t.mode then
   t.mode=mode t.nextTry=now t.pending=nil t.lastReport=nil
   table.clear(t.attempted)
  end
  if mode=="off" then return end
  if t.pending then
   local p=t.pending
   if now-p.at<2 then return end
   t.pending=nil t.nextTry=now+3
   if p.part.Parent and isWorldLoot(p.part) and (p.part.Position-p.goal).Magnitude<=5 then
    report("рядом: "..p.name.." (квота не проверена)")
   else
    report("не подтверждено: "..p.name.." (исчез или вернулся)")
   end
   return
  end
  if now<t.nextTry or now-lootRadarUpdated>5 then return end
  t.nextTry=now+3
  local root,char,hum=getRoot(),getChar(),getHum()
  if not root or not char or not hum or hum.Health<=0 then return end
  local goal=destination(mode,root,char)
  if not goal then report("нет безопасной точки назначения") return end
  local best,bestPart=nil,nil
  local rejected={}
  for _,entry in ipairs(latestLootCandidates) do
   local part,reason=movable(entry,root)
   if part then
    if not t.attempted[part] and (part.Position-goal).Magnitude>5 and
       (not best or entry.price>best.price) then best,bestPart=entry,part end
   elseif reason then rejected[reason]=(rejected[reason] or 0)+1 end
  end
  if not bestPart then
   local reasons={}
   for reason,n in pairs(rejected) do reasons[#reasons+1]=reason..":"..n end
   table.sort(reasons)
   report("нет нового подвижного лута"..(#reasons>0 and (" | "..table.concat(reasons,", ")) or ""))
   return
  end
  t.attempted[bestPart]=true
  goal=goal+Vector3.new(0,math.max(1.5,bestPart.Size.Magnitude*.5+.4),0)
  local ok=pcall(function()bestPart.CFrame=CFrame.new(goal)*bestPart.CFrame.Rotation end)
  if not ok then report("перемещение недоступно: "..tostring(best.name)) return end
  t.pending={part=bestPart,goal=goal,at=now,name=tostring(best.name)}
  report("тест: "..tostring(best.name))
 end
end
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
 cameraBob.stop()
 antiDonat.restore()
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
cameraBob.start()
task.spawn(function()
 local lastScan=-100
 local lastCollect=-100
 local lastEffects=-100
 local lastRadar=-100
 local lastHud=-100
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
   autoDoor()
   bring.update()
   antiDonat.enforce()
   if now-lastHud>1.5 then
    lastHud=now
    antiDonat.ui()
    readGameHud()
    mascotUI.draw()
   end
   if now-lastEffects>.8 then
    lastEffects=now
    updatePlayerEffects()
   end
   if now-lastRadar>.32 then
    lastRadar=now
    updateLootHud()
   end
   threatHud.update()
   local nearest,nearestName=threatHud.distance,threatHud.name
   mascotUI.alert=threatHud.frame.Visible
   mascotUI.draw()
   if now>debugUntil then
    local warn=threatHud.frame.Visible and ("РЯДОМ NPC: "..nearestName.." ("..math.floor(nearest).." st)") or
      "Угрозы в зоне детектора не найдены"
    local root=getRoot()
     local paused=cfg.collect and cfg.protectElevator and root and liftZoneInside(root.Position,2)
     statusLine.Text=string.format("NOVA ACTIVE  |  NPC %d  |  ЛУТ %d  |  СБОР %d\n%s",
      counts.npcs,counts.loot,counts.picked,
      paused and "Автосбор: пауза в лифте" or (threatHud.frame.Visible and warn or "Наблюдение активно"))
   end
  end)
  if not ok then setStatus("NOVA ошибка: "..tostring(err):sub(1,140),6) end
  task.wait(.38)
 end
end)
print("[NOVA SKINWALKER] v0.12.4 TEST launched; PlaceId:",game.PlaceId)
