-- NOVA HUB /// FORSAKEN v0.8.1
-- Blob pairing/session integration adapted from Forsaken Plus v2.06 by Naiko Scripts.
-- Original credit: Forsaken Plus Made by Naiko Scripts.
-- This adaptation is open source; retain the original credits in copies.
-- Private-session Guest1337 AutoBlock adapted from Forsaken Plus v2.06 by Naiko Scripts.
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
local cfg={light=false,fog=false,filter=false,fov=false,shadows=false,postfx=false,blur=false,lowTextures=false,hideRagdolls=false,hideInjury=false,hideDeath=false,characterObjects=false,autoPickup=false,autoStopSprint=false,guestBlock=false,menuX=.5,menuY=.5,players=false,hp=false,medkits=false,gears=false,gifts=false,generators=false,genIcons=true,genHideDone=true,genFake=true,genPalette=1,genAutoBlob=false,killerColor="FF4150",survivorColor="50E687",medkitColor="F5F5F5",gearColor="FFBE3C",giftColor="C064FF",noliTurn=false,noliStrength=140,brightness=25,saturation=25,angle=90}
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
cfg.noliStrength=math.clamp(cfg.noliStrength,100,200)
local function validHex(v)
 return type(v)=="string" and #v==6 and v:match("^%x%x%x%x%x%x$")~=nil
end
for _,k in ipairs({"killerColor","survivorColor","medkitColor","gearColor","giftColor"}) do
 if not validHex(cfg[k]) then cfg[k]=defaults[k] end
end
local function espColor(k)
 local v=cfg[k]
 return Color3.fromRGB(tonumber(v:sub(1,2),16),tonumber(v:sub(3,4),16),tonumber(v:sub(5,6),16))
end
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
-- Visual/performance settings are client-only, reversible and opt-in.
local graphics={}
do
 local jobs={}
 local function drop(g,o)
  local b=own[g]
  local props=b and b[o]
  if props then
   for k,v in pairs(props) do pcall(function() o[k]=v end) end
   b[o]=nil
  end
 end
 local function disconnect(job)
  job.epoch=job.epoch+1
  for _,c in ipairs(job.links) do c:Disconnect() end
  table.clear(job.links)
  job.root=nil
  restore(job.key)
 end
 local function active(job,epoch)
  return alive and gui.Parent and job.epoch==epoch and job.root~=nil
 end
 local function track(job,root)
  if job.root==root then return end
  disconnect(job)
  if not root then return end
  job.root=root
  local epoch=job.epoch
  own[job.key]=setmetatable({},{__mode="k"})
  local pending={}
  local seen=setmetatable({},{__mode="k"})
  local cursor=1
  local worker=false
  local function enqueue(o)
   if not active(job,epoch) then return end
   if seen[o] then return end
   seen[o]=true; pending[#pending+1]=o
   if worker then return end
   worker=true
   task.defer(function()
    while active(job,epoch) and cursor<=#pending do
     local start=os.clock()
     local count=0
     repeat
      local item=pending[cursor]; cursor=cursor+1
      if item and (item==root or item:IsDescendantOf(root)) then
       local ok,e=pcall(job.apply,item,job.key)
       if not ok and not job.warned then job.warned=true; log(job.key..": "..tostring(e)) end
       for _,child in ipairs(item:GetChildren()) do if not seen[child] then seen[child]=true; pending[#pending+1]=child end end
      end
      count=count+1
     until cursor>#pending or count>=64 or os.clock()-start>=.002
     if cursor<=#pending then R.Heartbeat:Wait() end
    end
    table.clear(pending)
    cursor=1
    worker=false
   end)
  end
  job.links[1]=root.DescendantAdded:Connect(enqueue)
  job.links[2]=root.DescendantRemoving:Connect(function(o) seen[o]=nil; drop(job.key,o) end)
  enqueue(root)
 end
 jobs.textures={key="lowTextures",epoch=0,links={},apply=function(o,g)
  -- Keep decals, meshes, generator indicators and player textures intact.
  if o:IsA("Texture") then
   local n=string.lower(o.Name)
   if not n:find("progress",1,true) and not n:find("indicator",1,true) then
    set(g,o,"Transparency",1)
   end
  end
 end}
 jobs.ragdolls={key="hideRagdolls",epoch=0,links={},apply=function(o,g)
  -- Only known corpse containers. Never destroy models or change collision.
  if not o:IsA("BasePart") then return end
  local a=o
  while a and a~=W do
   if a:IsA("Model") and P:GetPlayerFromCharacter(a) then return end
   a=a.Parent
  end
  set(g,o,"LocalTransparencyModifier",1)
 end}
 local function corpseFolder()
  for _,name in ipairs({"Ragdolls","Corpses","DeadBodies"}) do
   local f=W:FindFirstChild(name)
   if f and f:IsA("Folder") then return f end
  end
  local map=W:FindFirstChild("Map") or W:FindFirstChild("GameMap")
  if map then
   for _,name in ipairs({"Ragdolls","Corpses","DeadBodies"}) do
    local f=map:FindFirstChild(name)
    if f and f:IsA("Folder") then return f end
   end
  end
  return nil
 end
 local function applyEffect(o)
  if o==fx then return end
  if cfg.hideInjury and o.Name=="HealthDesaturation" and o:IsA("PostEffect") then set("hideInjury",o,"Enabled",false); return end
  if cfg.blur and o:IsA("BlurEffect") then
   set("blur",o,"Enabled",false)
  elseif cfg.postfx and (o:IsA("BloomEffect") or o:IsA("DepthOfFieldEffect") or o:IsA("SunRaysEffect")) then
   set("postfx",o,"Enabled",false)
  end
 end
 -- Exact effect names from Forsaken Plus v2.06 (Naiko Scripts).
 -- Only hide visual layers; never destroy game UI or change health.
 local uiWatches={}
 local function watchUI(o,group,prop)
  if uiWatches[o] then return end
  local function apply()
   if alive and cfg[group] and o:IsDescendantOf(pg) and o[prop]~=false then
    set(group,o,prop,false)
   end
  end
  set(group,o,prop,false)
  uiWatches[o]={group=group,connection=o:GetPropertyChangedSignal(prop):Connect(apply)}
 end
 local function unwatchUI(o)
  local entry=uiWatches[o]
  if not entry then return end
  entry.connection:Disconnect(); uiWatches[o]=nil; drop(entry.group,o)
 end
 local function examineUI(o)
  if cfg.hideDeath and o.Parent==pg and o.Name=="DeathUI" and o:IsA("ScreenGui") then
   watchUI(o,"hideDeath","Enabled")
  elseif cfg.hideInjury and (o.Name=="redFlash" or o.Name=="injuredVignette") and o:IsA("GuiObject") then
   local temp=pg:FindFirstChild("TemporaryUI")
   if temp and o:IsDescendantOf(temp) then watchUI(o,"hideInjury","Visible") end
  end
 end
 local function syncUI()
  for o,entry in pairs(uiWatches) do
   if not cfg[entry.group] or not o:IsDescendantOf(pg) then unwatchUI(o) end
  end
  if not cfg.hideInjury then restore("hideInjury") end
  if not cfg.hideDeath then restore("hideDeath") end
  if cfg.hideDeath then local d=pg:FindFirstChild("DeathUI"); if d then examineUI(d) end end
  if cfg.hideInjury then
   local temp=pg:FindFirstChild("TemporaryUI")
   if temp then
    for _,name in ipairs({"redFlash","injuredVignette"}) do local o=temp:FindFirstChild(name,true); if o then examineUI(o) end end
   end
  end
 end
 on(pg.DescendantAdded,function(o) if alive then pcall(examineUI,o) end end)
 on(pg.DescendantRemoving,function(o) if uiWatches[o] then unwatchUI(o) end end)
 local cameraLink
 local currentCamera
 function graphics.sync()
  if not alive then return end
  if not cfg.blur then restore("blur") end
  if not cfg.postfx then restore("postfx") end
  syncUI()
  if cfg.blur or cfg.postfx or cfg.hideInjury then
   for _,o in ipairs(L:GetChildren()) do applyEffect(o) end
   if W.CurrentCamera then
    for _,o in ipairs(W.CurrentCamera:GetChildren()) do applyEffect(o) end
   end
  end
  if currentCamera~=W.CurrentCamera then
   if cameraLink then cameraLink:Disconnect(); cameraLink=nil end
   currentCamera=W.CurrentCamera
   if currentCamera then cameraLink=currentCamera.ChildAdded:Connect(function(o)
    if alive and gui.Parent then pcall(applyEffect,o) end
   end) end
  end
  local map=cfg.lowTextures and (W:FindFirstChild("Map") or W:FindFirstChild("GameMap")) or nil
  track(jobs.textures,map)
  track(jobs.ragdolls,cfg.hideRagdolls and corpseFolder() or nil)
 end
 function graphics.status()
  local t=jobs.textures.root and "карта найдена" or "карта не найдена / выключено"
  local r=jobs.ragdolls.root and "папка найдена" or "папка не найдена / выключено"
  return "Текстуры: "..t.." | Трупы: "..r
 end
 function graphics.close()
  if cameraLink then cameraLink:Disconnect(); cameraLink=nil end
  for _,job in pairs(jobs) do disconnect(job) end
  for o in pairs(uiWatches) do unwatchUI(o) end
  restore("hideInjury"); restore("hideDeath")
  restore("blur"); restore("postfx")
 end
 on(L.ChildAdded,function(o) if alive and gui.Parent then pcall(applyEffect,o) end end)
 on(L.ChildRemoved,function(o) drop("blur",o); drop("postfx",o); drop("hideInjury",o) end)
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
local objectColors={vinemodel=Color3.fromRGB(176,110,255),groundbulbmodel=Color3.fromRGB(176,110,255),subspacetripmine=Color3.fromRGB(255,135,65),pizzadeliveryrig=Color3.fromRGB(255,160,80),taphtripwire=Color3.fromRGB(125,230,150),buildermandispenser=Color3.fromRGB(125,230,150),buildermansentry=Color3.fromRGB(255,75,95)}
local function norm(v)
 return string.lower(tostring(v)):gsub("[^%w]","")
end
local noli={}
do
 local config,original,loading
 local state="Выключено"
 local keys={"VoidRushInitialTurnDuration","VoidRushInitialTurnMult"}
 local function identity(c)
  if not c or role(c)~="killer" then return false end
  if norm(c.Name)=="noli" then return true end
  for _,k in ipairs({"ActorName","CharacterName","KillerName","Character","Killer","Actor","CharacterId","KillerId"}) do
   local v=c:GetAttribute(k)
   if type(v)=="string" and norm(v)=="noli" then return true end
   local child=c:FindFirstChild(k)
   if child and child:IsA("StringValue") and norm(child.Value)=="noli" then return true end
  end
  return false
 end
 function noli.detected() return identity(me.Character) end
 local function restoreConfig()
  if config and original then
   for _,k in ipairs(keys) do pcall(function() config[k]=original[k] end) end
  end
  config=nil; original=nil
 end
 local function module()
  local storage=game:GetService("ReplicatedStorage")
  local a=storage:FindFirstChild("Assets")
  local k=a and a:FindFirstChild("Killers")
  local n=k and k:FindFirstChild("Noli")
  local m=n and n:FindFirstChild("Config")
  return m and m:IsA("ModuleScript") and m or nil
 end
 local failedCharacter
 function noli.sync()
  if not alive or not cfg.noliTurn then
   restoreConfig(); failedCharacter=nil; state="Выключено"; return
  end
  if not noli.detected() then
   restoreConfig(); failedCharacter=nil; state="Ожидание подтверждённого Ноли"; return
  end
  if failedCharacter==me.Character then return end
  if not config then
   if loading then return end
   local m=module()
   if not m then state="Config не найден"; return end
   local character=me.Character
   loading=true; state="Чтение Config"
   task.spawn(function()
    local ok,result=pcall(require,m)
    loading=false
    if not alive or not cfg.noliTurn or me.Character~=character or not noli.detected() then return end
    if not ok or type(result)~="table" then
     state="Config недоступен"; failedCharacter=character; return
    end
    local saved={}
    for _,k in ipairs(keys) do
     local v=result[k]
     if type(v)~="number" or v<0 or v~=v or v==math.huge then
      state="Параметры изменились"; failedCharacter=character; return
     end
     saved[k]=v
    end
    config=result; original=saved
    noli.sync()
   end)
   return
  end
  local factor=cfg.noliStrength/100
  local ok,err=pcall(function()
   for _,k in ipairs(keys) do
    local target=original[k]*factor
    if config[k]~=target then config[k]=target end
   end
  end)
  if not ok then
   restoreConfig(); failedCharacter=me.Character; state="Config защищён или недоступен"; log("Noli: "..tostring(err))
  else
   state="Параметры ×"..string.format("%.2f",factor).." (эффект не подтверждён)"
  end
 end
 function noli.status() return state end
 function noli.close() restoreConfig() end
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
local progressParts=setmetatable({},{__mode="kv"})
local function progressPart(o)
 local p=progressParts[o]
 if p and p:IsDescendantOf(o) then return p end
 p=o:FindFirstChild("Progress",true)
 if p and p:IsA("BasePart") then progressParts[o]=p; return p end
 return nil
end
local function genInfo(o)
 local fake=genValue(o,{"IsFake","Fake","IsHallucination"})
 local name=norm(o.Name)
 if name:find("fakegenerator",1,true) or name:find("hallucinationgenerator",1,true) then fake=true end
 if type(fake)~="boolean" then fake=nil end
 local done=genValue(o,{"Completed","IsCompleted","Finished","IsFinished","Repaired","IsRepaired"})
 if type(done)~="boolean" then
  done=nil
  local current=genValue(o,{"CompletedPuzzles","PuzzlesCompleted","TasksCompleted","CompletedTasks"})
  local total=genValue(o,{"TotalPuzzles","RequiredPuzzles","TotalTasks","RequiredTasks"})
  if type(current)=="number" and type(total)=="number" and total>0 then done=current>=total end
 end
 -- Visual fallback: only a strongly green, explicitly named Progress part.
 if done==nil then
  local p=progressPart(o)
  if p then
   local c=p.Color
   if c.G>=.7 and c.G-c.R>=.24 and c.G-c.B>=.24 then done=true end
  end
 end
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
  local txt=icon..(done==true and "  ГОТОВ" or fake==true and "  ФЕЙК" or "")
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
 if itemNames[n] or objectColors[n] then itemCache[o]=n
 elseif generatorModel(o,cachedMap) then itemCache[o]="@generator" end
end
local function syncItemCache()
 local map=(cfg.medkits or cfg.gears or cfg.gifts or cfg.generators or cfg.characterObjects) and (W:FindFirstChild("Map") or W:FindFirstChild("GameMap")) or nil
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
local lastGenReport=""
local function publishGenReport(report)
 lastGenReport=report
 print("[NOVA GEN] "..report)
 if type(setclipboard)=="function" then pcall(setclipboard,report) end
 return "Отчёт готов; доступен в меню и консоли"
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
 return publishGenReport(table.concat(lines,"\n"))
end
-- Capture only visible puzzle-related UI, on explicit request.
local blobBusy=false
local function blobVisible(o)
 local a=o
 while a and a~=pg do
  if a:IsA("GuiObject") and not a.Visible then return false end
  if a:IsA("LayerCollector") and not a.Enabled then return false end
  a=a.Parent
 end
 return a==pg
end
local function readBlob()
 local puzzle=pg:FindFirstChild("PuzzleUI")
 if not puzzle or not blobVisible(puzzle) then return nil,"Открой Blob Numberlink" end
 local blobs=puzzle:FindFirstChild("Blobs",true)
 if not blobs or not blobVisible(blobs) then return nil,"Открыта другая головоломка" end
 local groups={}
 for _,frame in ipairs(blobs:GetChildren()) do
  local b=frame:FindFirstChild("Button")
  local n=frame:FindFirstChild("Number") or (b and b:FindFirstChild("Number"))
  if b and b:IsA("GuiButton") and n and (n:IsA("TextLabel") or n:IsA("TextButton")) and blobVisible(b) then
   local id=tonumber(n.Text)
   if id and id%1==0 and id>=1 and id<=15 then
    groups[id]=groups[id] or {}
    table.insert(groups[id],{button=b,number=n})
   end
  end
 end
 local ids={}
 for id,pair in pairs(groups) do
  if #pair~=2 then return nil,"Неполная пара: "..id end
  ids[#ids+1]=id
 end
 if #ids==0 then return nil,"Номера не найдены" end
 table.sort(ids)
 return {puzzle=puzzle,blobs=blobs,groups=groups,ids=ids}
end
local function blobAttempt()
 local data,why=readBlob()
 if not data then return why end
 local input=game:GetService("VirtualInputManager")
 local inset=Vector2.zero
 if data.puzzle:IsA("ScreenGui") and not data.puzzle.IgnoreGuiInset then
  inset=game:GetService("GuiService"):GetGuiInset()
 end
 -- Manual sample: IgnoreGuiInset=true, 16 move events in 0.32 s.
 local function center(o) return o.AbsolutePosition+o.AbsoluteSize/2+inset end
 local function current(pair,id)
  if not alive or not gui.Parent or not blobVisible(data.blobs) then return false end
  for _,entry in ipairs(pair) do
   if not entry.button:IsDescendantOf(data.blobs) or not blobVisible(entry.button) or tonumber(entry.number.Text)~=id then return false end
  end
  return true
 end
 local function lineState()
  local lines=data.blobs.Parent and data.blobs.Parent:FindFirstChild("Lines")
  if not lines then return nil end
  local parts={}
  for _,o in ipairs(lines:GetDescendants()) do
   if o:IsA("GuiObject") and blobVisible(o) then
    parts[#parts+1]=o.ClassName..":"..o.Name..":"..tostring(o.AbsolutePosition)..":"..tostring(o.AbsoluteSize)..":"..tostring(o.Rotation)
   end
  end
  table.sort(parts)
  return table.concat(parts,";")
 end
 local down=false
 local pos=Vector2.zero
 local touchId=1
 local function event(state,p)
  input:SendTouchEvent(touchId,state,p.X,p.Y)
 end
 local function release()
  if down then
   local ok,e=pcall(event,Enum.UserInputState.End.Value,pos)
   down=false
   if not ok then error(e) end
  end
 end
 local sent,changed=0,0
 local counts={start=0,move=0,finish=0}
 local note=""
 local links={}
 -- Observe whether the client actually receives the emitted touch events.
 links[1]=U.TouchStarted:Connect(function() counts.start=counts.start+1 end)
 links[2]=U.TouchMoved:Connect(function() counts.move=counts.move+1 end)
 links[3]=U.TouchEnded:Connect(function() counts.finish=counts.finish+1 end)
 local ok,err=pcall(function()
  for _,id in ipairs(data.ids) do
   local pair=data.groups[id]
   if not current(pair,id) then note="Поле изменилось или закрыто"; break end
   local before=lineState()
   local a,b=center(pair[1].button),center(pair[2].button)
   if pair[1].button.AbsoluteSize.X<1 or pair[2].button.AbsoluteSize.X<1 then note="Точки скрыты"; break end
   local mid=false
   local baseStart,baseMove,baseEnd=counts.start,counts.move,counts.finish
   local function observe()
    local v=lineState()
    if before~=nil and v~=nil and v~=before then mid=true end
   end
   pos=a
   down=true
   event(Enum.UserInputState.Begin.Value,a)
   local began=os.clock()
   for i=1,16 do
    -- Advance no faster than the observed manual swipe, with distinct frames.
    repeat R.Heartbeat:Wait() until os.clock()-began>=i*.02 or not alive
    if not current(pair,id) then release(); note="Поле изменилось во время жеста"; return end
    pos=a:Lerp(b,i/16)
    event(Enum.UserInputState.Change.Value,pos)
    observe()
   end
   R.Heartbeat:Wait()
   observe()
   release()
   sent=sent+1
   task.wait(.25)
   if not current(pair,id) then note="Поле изменилось после жеста; проверь прогресс"; break end
   local after=lineState()
   if before~=nil and after~=nil and before~=after then
    changed=changed+1
   else
    if counts.start==baseStart and counts.move==baseMove and counts.finish==baseEnd then
     note="Клиент не зарегистрировал события Touch"
    elseif mid then
     note="Линия менялась при касании, но результат не сохранился"
    else
     note="События Touch есть, но линия не изменилась"
    end
    note=note.." (пара "..id..")"
    break
   end
   touchId=touchId+1
  end
 end)
 if down then pcall(release) end
 for _,c in ipairs(links) do c:Disconnect() end
 local msg="Blob v2: жестов "..sent.."/"..#data.ids..", изменений линий "..changed
 msg=msg.."\nTouch begin/move/end: "..counts.start.."/"..counts.move.."/"..counts.finish
 if not ok then msg=msg.."\nОшибка: "..tostring(err)
 elseif note~="" then msg=msg.."\n"..note end
 return msg
end
-- Connect/Blob adapter, based on Forsaken Plus v2.06 (Naiko Scripts).
-- No virtual input, getgc scan, input disconnection, or retry flood.
local autoBlob={}
do
 local controller,originalRegister,originalUnregister,registerHook,unregisterHook
 local sessions={}
 local generation=0
 local installing=false
 local status="Выключено"
 local function stop()
  generation=generation+1
  table.clear(sessions)
  if controller then
   pcall(function()
    if controller.RegisterProperties==registerHook then controller.RegisterProperties=originalRegister end
    if controller.UnregisterProperties==unregisterHook then controller.UnregisterProperties=originalUnregister end
   end)
  end
  controller=nil; originalRegister=nil; originalUnregister=nil
  registerHook=nil; unregisterHook=nil
 end
 local function setStatus(t)
  status=t
  log("Generator: "..t)
 end
 local function build(blobs)
  local groups={}
  local total=0
  for blob,color in pairs(blobs) do
   if type(blob)~="number" or blob%1~=0 or type(color)~="number" then return nil end
   groups[color]=groups[color] or {}
   table.insert(groups[color],blob)
   total=total+1
   if total>120 then return nil end
  end
  local solution={}
  for _,group in pairs(groups) do
   if #group%2~=0 then return nil end
   table.sort(group)
   for i=1,#group,2 do
    solution[#solution+1]={group[i],group[i+1]}
   end
  end
  table.sort(solution,function(a,b) return a[1]<b[1] end)
  return #solution>0 and solution or nil
 end
 -- Additional minigames adapted from Forsaken Plus v2.06, Naiko Scripts.
 local function flowPaths(size,pairsList,valid)
  if type(size)~="number" or size%1~=0 or size<2 or size>10 or type(pairsList)~="table" or #pairsList<1 or #pairsList>size*size/2 then return nil end
  local count=size*size
  local dots,adj={},{}
  for i,p in ipairs(pairsList) do
   if type(p)~="table" then return nil end
   local a,b=p[1],p[2]
   if type(a)~="number" or type(b)~="number" or a%1~=0 or b%1~=0 or a<1 or b<1 or a>count or b>count or a==b or dots[a] or dots[b] then return nil end
   dots[a]=i; dots[b]=i
  end
  for i=1,count do
   local n={}
   if i>size then n[#n+1]=i-size end
   if i<=count-size then n[#n+1]=i+size end
   if (i-1)%size>0 then n[#n+1]=i-1 end
   if i%size~=0 then n[#n+1]=i+1 end
   adj[i]=n
  end
  local rng=Random.new()
  local function shuffle(a)
   for i=#a,2,-1 do local j=rng:NextInteger(1,i); a[i],a[j]=a[j],a[i] end
  end
  local function bfs(a,b,index,used)
   local queue={a}; local parent={[a]=0}; local head=1
   while head<=#queue do
    local u=queue[head]; head=head+1
    if u==b then
     local path={}
     while u~=0 do table.insert(path,1,u); u=parent[u] end
     return path
    end
    local neighbors=table.clone(adj[u]); shuffle(neighbors)
    for _,v in ipairs(neighbors) do
     if parent[v]==nil and not used[v] and (not dots[v] or dots[v]==index) then parent[v]=u; queue[#queue+1]=v end
    end
   end
  end
  for attempt=1,200 do
   if not valid() then return nil end
   local used,paths,order={},{},{}
   for i=1,#pairsList do order[i]=i end
   if attempt>1 then shuffle(order) end
   local ok=true
   for _,i in ipairs(order) do
    local p=pairsList[i]; local path=bfs(p[1],p[2],i,used)
    if not path then ok=false; break end
    paths[i]=path; for _,v in ipairs(path) do used[v]=true end
   end
   if ok then return paths end
   if attempt%8==0 then R.Heartbeat:Wait() end
  end
  -- Two-ended constrained search, adapted from Forsaken Plus BuildFlowSolution
  -- (Naiko Scripts). Yield periodically and abandon a closed session.
  local function solveChains(randomize)
   local owner=table.clone(dots)
   local done,chains={},{}
   for i,p in ipairs(pairsList) do chains[i]={{p[1]},{p[2]}} end
   local nodes=0
   local deadline=os.clock()+1.6
   local aborted=false
   local answer
   local function tip(i,side)
    local chain=chains[i][side]; return chain[#chain]
   end
   local function moves(i,side)
    local result={}; local target=tip(i,3-side)
    for _,cell in ipairs(adj[tip(i,side)]) do
     if cell==target then result[#result+1]={cell,true}
     elseif not owner[cell] then result[#result+1]={cell,false} end
    end
    return result
   end
   local function reachable(i)
    local start,target=tip(i,1),tip(i,2)
    local seen={[start]=true}; local q={start}; local head=1
    while head<=#q do
     local u=q[head]; head=head+1
     for _,v in ipairs(adj[u]) do
      if not seen[v] and (not owner[v] or v==target) then
       if v==target then return true end
       seen[v]=true; q[#q+1]=v
      end
     end
    end
    return false
   end
   local function search()
    nodes=nodes+1
    if nodes>250000 then aborted=true; return false end
    if nodes%64==1 then
     if os.clock()>deadline or not valid() then aborted=true; return false end
     if nodes%256==1 then R.Heartbeat:Wait(); if not valid() then aborted=true; return false end end
    end
    local bestIndex,bestSide,bestMoves
    local remaining=0
    for i=1,#pairsList do
     if not done[i] then
      remaining=remaining+1
      if not reachable(i) then return false end
      for side=1,2 do
       local list=moves(i,side)
       if #list==0 then return false end
       if not bestMoves or #list<#bestMoves then bestIndex,bestSide,bestMoves=i,side,list end
      end
     end
    end
    if remaining==0 then
     answer={}
     for i,chain in ipairs(chains) do
      local path=table.clone(chain[1])
      for j=#chain[2],1,-1 do path[#path+1]=chain[2][j] end
      answer[i]=path
     end
     return true
    end
    if randomize then shuffle(bestMoves) end
    local i,side=bestIndex,bestSide
    for _,move in ipairs(bestMoves) do
     local cell,complete=move[1],move[2]
     if complete then
      done[i]=true
      local found=search()
      done[i]=nil
      if found then return true end
     else
      local chain=chains[i][side]
      owner[cell]=i; chain[#chain+1]=cell
      local found=search()
      chain[#chain]=nil; owner[cell]=nil
      if found then return true end
     end
     if aborted then return false end
    end
    return false
   end
   search()
   return answer
  end
  return solveChains(false) or (valid() and solveChains(true) or nil)
 end
 local function otherSession(c,index,id,properties,name)
  local key=tostring(index)..":"..tostring(id)
  if sessions[key] and sessions[key].properties==properties then return end
  local token={properties=properties}; sessions[key]=token
  local epoch=generation; local character=me.Character
  local function valid()
   return alive and cfg.genAutoBlob and controller==c and generation==epoch and sessions[key]==token and me.Character==character
  end
  task.spawn(function()
   local ok,err=pcall(function()
    local function getSession()
     local m=c:GetMinigame(name); return m and m:FromSessionId(id)
    end
    local session,input,renderer
    local deadline=os.clock()+4
    repeat
     if not valid() then return end
     session=getSession()
     input=session and session.__input
     renderer=session and session.__renderer
     if session and (input or (name=="GearClientMinigame" and renderer)) then break end
     task.wait(.05)
    until os.clock()>deadline
    if not session then setStatus("Сессия недоступна"); return end
    local function active()
     return valid() and getSession()==session and (not input or not input.Ended)
    end
    if name=="FlowClientMinigame" then
     setStatus("Dot: поиск маршрутов")
     local size,pairsList,board
     local readyUntil=os.clock()+3
     repeat
      if not valid() then return end
      session=getSession()
      input=session and session.__input
      board=input and input.Board
      size=properties:Get("GridSize")
      pairsList=properties:Get("Pairs")
      if board and not input.Ended and type(size)=="number" and board.Size==size and type(pairsList)=="table" and #pairsList>0 and type(board.Paths)=="table" then break end
      task.wait(.05)
     until os.clock()>readyUntil
     if not board or input.Ended or board.Size~=size or type(pairsList)~="table" or #pairsList==0 or type(board.Paths)~="table" then setStatus("Dot: доска не готова"); return end
     local paths=flowPaths(size,pairsList,function() return valid() and getSession()~=nil end)
     if not paths or not active() then if valid() then setStatus("Dot: решение не найдено; можно вручную") end; return end
     -- Validate every path before changing the board.
     local occupied={}
     for i,p in ipairs(pairsList) do
      local route=paths[i]
      if type(route)~="table" or #route<2 or route[1]~=p[1] or route[#route]~=p[2] then setStatus("Dot: неверные концы пути"); return end
      local previous
      for _,cell in ipairs(route) do
       if type(cell)~="number" or cell%1~=0 or cell<1 or cell>size*size or occupied[cell] then setStatus("Dot: пересечение путей"); return end
       if previous then
        local d=math.abs(math.floor((cell-1)/size)-math.floor((previous-1)/size))+math.abs((cell-1)%size-(previous-1)%size)
        if d~=1 then setStatus("Dot: разрыв пути"); return end
       end
       occupied[cell]=true; previous=cell
      end
     end
     -- Clear old partial paths before rendering the newly validated solution.
     for i=1,#paths do board.Paths[i]={} end
     if type(board.__rebuild)=="function" then board:__rebuild() end
     local cells=0; for _,p in ipairs(paths) do cells=cells+#p end
     local delay=4/math.max(cells,1)
     for i,path in ipairs(paths) do
      if not active() then return end
      board.Paths[i]={}
      for _,cell in ipairs(path) do
       if not active() then return end
       table.insert(board.Paths[i],cell)
       if type(board.__rebuild)=="function" then board:__rebuild() end
       local render=input.Renderer
       if render and type(render.Render)=="function" then render:Render() end
       task.wait(delay)
      end
     end
     task.wait(.2)
     if not active() then return end
     local latest=getSession()
     local latestInput=latest and latest.__input
     local latestBoard=latestInput and latestInput.Board
     if latest~=session or not latestInput or latestInput.Ended then return end
     local result
     if latestBoard and type(latestBoard.IsSolved)=="function" and latestBoard:IsSolved() and type(latestBoard.Export)=="function" then result=latestBoard:Export() end
     -- Forsaken Plus also accepts the calculated paths when the visual board has no export.
     result=type(result)=="table" and result or paths
     if active() then c:FireServer(index,id,"Submit",result); setStatus("Dot: решение отправлено") end
    elseif name=="LockClientMinigame" then
     setStatus("Замок: ожидание сектора")
     local config=properties:Get("Config")
     if type(config)~="table" or type(config.Hits)~="number" or config.Hits<1 or config.Hits>100 then setStatus("Замок: неизвестная конфигурация"); return end
     local m=game:GetService("ReplicatedStorage"):FindFirstChild("LockBoard",true)
     if not m or not m:IsA("ModuleScript") then setStatus("Замок: LockBoard не найден"); return end
     local mod=require(m)
     if not active() or type(mod)~="table" or type(mod.new)~="function" then return end
     local board=mod.new(config)
     local callbacks=input and input.Callbacks
     local onPress=callbacks and callbacks.OnPress
     if type(onPress)~="function" then setStatus("Замок: обработчик нажатия недоступен"); return end
     local endTime=os.clock()+90
     local attempts=0; local maxAttempts=math.max(config.Hits*8,16)
     local pressedTarget,pressedCount
     while active() and os.clock()<endTime and attempts<maxAttempts do
      local state=properties:Get("State")
      if type(state)=="table" and type(state.Presses)=="number" then
       board:Apply(state)
       if board:IsBroken() then return end
       local target=state.Target
       local onTarget=board:IsOnTarget(board:AngleAt(W:GetServerTimeNow()))
       if not onTarget then
        pressedTarget=nil; pressedCount=nil
       elseif pressedTarget~=target or pressedCount~=state.Presses then
        pressedTarget=target; pressedCount=state.Presses
        attempts=attempts+1
        onPress()
        setStatus("Замок: нажатие "..tostring(pressedCount+1).."/"..config.Hits)
        local before=pressedCount
        local waitUntil=os.clock()+1.5
        repeat
         task.wait()
         if not active() then return end
         local latest=properties:Get("State")
         if type(latest)=="table" and latest.Presses~=before then break end
        until os.clock()>waitUntil
        -- A missed press does not end the entire session.
        -- Retry only when the sector leaves and re-enters the target.
       end
      end
      R.Heartbeat:Wait()
     end
     if active() then setStatus("Замок: достигнут лимит ожидания; продолжи вручную") end
    elseif name=="GearClientMinigame" then
     setStatus("Шестерёнки: проверка инвентаря")
     local m=game:GetService("ReplicatedStorage"):FindFirstChild("GearsClientHandler",true)
     if not m or not m:IsA("ModuleScript") then setStatus("Шестерёнки: инвентарь неизвестен"); return end
     local handler=require(m)
     if not active() or type(handler)~="table" or type(handler.Get)~="function" then return end
     local count=handler:Get()
     if type(count)~="number" or count<1 then setStatus("Нужна шестерёнка"); return end
     if not renderer or type(renderer.SetProgress)~="function" then setStatus("Шестерёнки: интерфейс недоступен"); return end
     local untilTime=os.clock()+2
     while active() and os.clock()<untilTime do
      if renderer.__flying and not renderer.__flight then break end
      task.wait(.05)
     end
     if not active() then return end
     local turns=tonumber(properties:Get("Turns"))
     if not turns or turns<1 or turns>100 then setStatus("Шестерёнки: неизвестное число оборотов"); return end
     local degrees=turns*360
     local duration=math.clamp(degrees/1080,1.2,3)
     local start=os.clock(); local previous=0
     repeat
      R.Heartbeat:Wait()
      if not active() then return end
      local p=math.clamp((os.clock()-start)/duration,0,1)
      renderer:SetProgress(p,(p-previous)*degrees); previous=p
     until previous>=1
     if active() then
      if type(renderer.Spin)=="function" then renderer:Spin() end
      c:FireServer(index,id,"Screwed"); setStatus("Шестерёнка: завершение отправлено")
     end
    end
   end)
   if not ok and valid() then setStatus("Ошибка "..name..": "..tostring(err)) end
  end)
 end
 local function startSession(c,index,id,properties)
  if not alive or not cfg.genAutoBlob or controller~=c or type(properties)~="table" or type(properties.Get)~="function" then return end
  local fixer=properties:Get("FixerUserId")
  if fixer~=me.UserId then return end
  if type(c.GetMinigameIndex)=="function" then
   for _,name in ipairs({"FlowClientMinigame","LockClientMinigame","GearClientMinigame"}) do
    if c:GetMinigameIndex(name)==index then otherSession(c,index,id,properties,name); return end
   end
  end
  local pairsData=properties:Get("Pairs")
  local configData=properties:Get("Config")
  if type(configData)=="table" and type(configData.Seed)=="number" then otherSession(c,index,id,properties,"LockClientMinigame"); return end
  if type(pairsData)=="table" and #pairsData>0 then otherSession(c,index,id,properties,"FlowClientMinigame"); return end
  local expected=type(c.GetMinigameIndex)=="function" and c:GetMinigameIndex("ConnectClientMinigame")
  if type(expected)=="number" and expected~=index then return end
  local blobs=properties:Get("Blobs")
  if type(blobs)~="table" then return end
  local solution=build(blobs)
  if not solution then setStatus("Не удалось прочитать пары"); return end
  local key=tostring(index)..":"..tostring(id)
  if sessions[key] then return end
  local token={}; sessions[key]=token
  local epoch=generation
  local character=me.Character
  local function valid()
   return alive and cfg.genAutoBlob and controller==c and generation==epoch and sessions[key]==token and me.Character==character
  end
  task.spawn(function()
   local ok,err=pcall(function()
    setStatus("Blob: найдено пар "..#solution)
    local started=os.clock()
    local function getSession()
     local module=c:GetMinigame("ConnectClientMinigame")
     return module and module:FromSessionId(id)
    end
    local session,input,board
    local untilTime=os.clock()+3
    repeat
     if not valid() then return end
     session=getSession()
     input=session and session.__input
     board=input and input.Board
     if board and type(board.Connect)=="function" and not input.Ended then break end
     task.wait(.05)
    until os.clock()>=untilTime
    if not board or type(board.Connect)~="function" or input.Ended then setStatus("Доска недоступна"); return end
    for i,pair in ipairs(solution) do
     task.wait(4/#solution)
     if not valid() then return end
     local active=getSession()
     if active~=session or input.Ended then return end
     if type(board.GetLink)~="function" or not board:GetLink(pair[1]) then
      board:Connect(pair[1],pair[2])
     end
     local renderer=input.Renderer
     if renderer and type(renderer.Render)=="function" then renderer:Render() end
     setStatus("Blob: "..i.."/"..#solution)
    end
    if not valid() or getSession()~=session or input.Ended then return end
    if type(board.IsSolved)~="function" or not board:IsSolved() then setStatus("Доска не подтвердила решение"); return end
    local result=type(board.Export)=="function" and board:Export() or solution
    if type(result)~="table" then setStatus("Экспорт решения недоступен"); return end
    if not valid() then return end
    c:FireServer(index,id,"Submit",result)
    task.wait(.6)
    if valid() then setStatus("Решение отправлено; жду закрытия сессии") end
   end)
   if not ok and valid() then setStatus("Ошибка: "..tostring(err)) end
   -- Keep token until the game's unregister to prevent duplicate submissions.
  end)
 end
 function autoBlob.sync()
  if not alive or not cfg.genAutoBlob then
   if controller or installing then stop() end
   status="Выключено"; return
  end
  if controller or installing then return end
  installing=true
  local epoch=generation
  status="Подключение к MinigameController…"
  task.spawn(function()
   local ok,err=pcall(function()
    local module=game:GetService("ReplicatedStorage"):FindFirstChild("MinigameController",true)
    if not module or not module:IsA("ModuleScript") then error("MinigameController не найден") end
    local c=require(module)
    if not alive or not cfg.genAutoBlob or generation~=epoch then return end
    if type(c)~="table" or type(c.RegisterProperties)~="function" or type(c.UnregisterProperties)~="function" or type(c.GetMinigame)~="function" or type(c.FireServer)~="function" then error("Интерфейс контроллера изменился") end
    local origR,origU=c.RegisterProperties,c.UnregisterProperties
    local hookR,hookU
    hookR=function(self,index,id,properties,...)
     local result=table.pack(origR(self,index,id,properties,...))
     if self==c then
      local epoch=generation
      task.spawn(function()
       local ok,e=pcall(function()
        if type(properties)~="table" or type(properties.Get)~="function" then return end
        local untilTime=os.clock()+3
        repeat
         if not alive or not cfg.genAutoBlob or generation~=epoch or controller~=c then return end
         local fixer=properties:Get("FixerUserId")
         if fixer==me.UserId then
          local recognized=false
          if type(c.GetMinigameIndex)=="function" then
           for _,name in ipairs({"FlowClientMinigame","ConnectClientMinigame","LockClientMinigame","GearClientMinigame"}) do
            if c:GetMinigameIndex(name)==index then recognized=true; break end
           end
          end
          if recognized or type(properties:Get("Blobs"))=="table" or type(properties:Get("Pairs"))=="table" or type(properties:Get("Config"))=="table" then
           startSession(c,index,id,properties); return
          end
         elseif fixer~=nil and fixer~=0 then return end
         task.wait(.05)
        until os.clock()>untilTime
       end)
       if not ok and alive and cfg.genAutoBlob then setStatus("Сессия: "..tostring(e)) end
      end)
     end
     return table.unpack(result,1,result.n)
    end
    hookU=function(self,index,id,...)
     local key=tostring(index)..":"..tostring(id)
     if self==c and sessions[key] then
      sessions[key]=nil
      if alive and cfg.genAutoBlob then setStatus("Сессия закрыта; открой следующую") end
     end
     return origU(self,index,id,...)
    end
    controller=c; originalRegister=origR; originalUnregister=origU
    registerHook=hookR; unregisterHook=hookU
    c.RegisterProperties=hookR
    c.UnregisterProperties=hookU
    setStatus("Готово — открой головоломку")
   end)
   installing=false
   if not ok and alive and cfg.genAutoBlob and generation==epoch then
    stop()
    setStatus("Не подключено: "..tostring(err))
   end
  end)
 end
 function autoBlob.status() return status end
 function autoBlob.close() stop() end
end
local manualCapture=false
-- Read-only observation of one voluntary touch on the visible Blob puzzle.
-- No simulated input or changes to the puzzle.
local function captureManualBlob()
 if manualCapture then return "Запись уже активна" end
 local data,why=readBlob()
 if not data then return why end
 manualCapture=true
 local connections={}
 local startPoint,endPoint,tracked,started
 local samples=0
 local done=false
 local inset=Vector2.zero
 local ok,offset=pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
 if ok then inset=offset end
 local function near(p,shift)
  local best,desc=math.huge,"нет"
  for _,id in ipairs(data.ids) do
   for i,entry in ipairs(data.groups[id]) do
    if entry.button.Parent then
     local c=entry.button.AbsolutePosition+entry.button.AbsoluteSize/2+shift
     local d=(p-c).Magnitude
     if d<best then best=d; desc=tostring(id)..":"..i end
    end
   end
  end
  return desc.." dist="..string.format("%.1f",best),best
 end
 local function finish(reason)
  if done then return end
  done=true; manualCapture=false
  for _,c in ipairs(connections) do c:Disconnect() end
  if not alive or not gui.Parent then return end
  local lines={"Blob Manual: "..reason,"GuiInset="..tostring(inset),"Touch moves="..samples,"PuzzleUI.IgnoreGuiInset="..tostring(data.puzzle:IsA("ScreenGui") and data.puzzle.IgnoreGuiInset)}
  for _,item in ipairs({{"Start",startPoint},{"End",endPoint}}) do
   if item[2] then
    local raw=near(item[2],Vector2.zero)
    local shifted=near(item[2],inset)
    lines[#lines+1]=item[1].." "..tostring(item[2]).." | raw "..raw.." | inset "..shifted
   end
  end
  if started then lines[#lines+1]="Duration="..string.format("%.2f",os.clock()-started) end
  publishGenReport(table.concat(lines,"\n"))
 end
 connections[#connections+1]=U.TouchStarted:Connect(function(i)
  if tracked or not alive or not blobVisible(data.blobs) then return end
  local p=Vector2.new(i.Position.X,i.Position.Y)
  local _,d1=near(p,Vector2.zero)
  local _,d2=near(p,inset)
  if math.min(d1,d2)>28 then return end
  tracked=i; startPoint=p; started=os.clock()
 end)
 connections[#connections+1]=U.TouchMoved:Connect(function(i)
  if i==tracked then samples=samples+1 end
 end)
 connections[#connections+1]=U.TouchEnded:Connect(function(i)
  if i==tracked then endPoint=Vector2.new(i.Position.X,i.Position.Y); finish("жест завершён") end
 end)
 task.delay(18,function() finish(tracked and "тайм-аут жеста" or "нет касания точки") end)
 return "Соедини одну пару вручную (18 сек.)"
end
local function inspectPuzzle()
 local lines={}
 local roots={}
 local function visible(o)
  local a=o
  while a and a~=pg do
   if a:IsA("GuiObject") and not a.Visible then return false end
   if a:IsA("LayerCollector") and not a.Enabled then return false end
   a=a.Parent
  end
  return a==pg
 end
 local function puzzleName(o)
  local n=norm(o.Name)
  return n:find("generator",1,true) or n:find("puzzle",1,true) or n:find("minigame",1,true) or n:find("numberlink",1,true)
 end
 for _,layer in ipairs(pg:GetChildren()) do
  if layer~=gui and layer:IsA("ScreenGui") and layer.Enabled then
   local stack={layer}; local count=0
   while #stack>0 and count<4000 do
    local o=table.remove(stack); count=count+1
    if visible(o) then
     if puzzleName(o) then roots[#roots+1]=o
     else for _,child in ipairs(o:GetChildren()) do stack[#stack+1]=child end end
    end
   end
  end
 end
 if #roots==0 then
  return publishGenReport("Открытый интерфейс головоломки по названию не найден. Нужен скриншот самой головоломки.")
 end
 for _,root in ipairs(roots) do
  lines[#lines+1]="UI: "..root:GetFullName()
  local stack={root}; local count=0
  while #stack>0 and #lines<100 and count<1200 do
   local o=table.remove(stack); count=count+1
   if visible(o) then
    if o:IsA("GuiObject") then
     local p,z=o.AbsolutePosition,o.AbsoluteSize
     local t=o.ClassName.." "..o.Name.." pos="..math.floor(p.X)..","..math.floor(p.Y).." size="..math.floor(z.X)..","..math.floor(z.Y)
     if o:IsA("TextLabel") or o:IsA("TextButton") then t=t.." text="..string.sub(o.Text,1,60) end
     lines[#lines+1]=t
    end
    for _,child in ipairs(o:GetChildren()) do stack[#stack+1]=child end
   end
  end
  if #lines>=100 then break end
 end
 return publishGenReport(table.concat(lines,"\n"))
end
-- Pure Numberlink solver. Input is 7 rows of 7 integer tokens; 0 = empty.
-- No in-game input or remote calls. Non-crossing paths; unused cells are allowed.
local function solveDots(text)
 local board,ends={},{}
 local rowCount=0
 for line in text:gmatch("[^\r\n]+") do
  local row={}
  for token in line:gmatch("%S+") do
   local n=tonumber(token)
   if not n or n%1~=0 or n<0 or n>15 then return nil,"Допустимы числа 0–15" end
   row[#row+1]=n
  end
  if #row~=7 then return nil,"В каждой строке должно быть 7 чисел" end
  rowCount=rowCount+1
  for _,n in ipairs(row) do
   board[#board+1]=n
   if n>0 then ends[n]=ends[n] or {}; ends[n][#ends[n]+1]=#board end
  end
 end
 if rowCount~=7 then return nil,"Нужно ровно 7 строк" end
 local pairsList={}
 for n,e in pairs(ends) do
  if #e~=2 then return nil,"Число "..n.." должно встречаться дважды" end
  pairsList[#pairsList+1]={id=n,a=e[1],b=e[2]}
 end
 if #pairsList==0 then return nil,"Нет пар для соединения" end
 local function dist(a,b)
  return math.abs(math.floor((a-1)/7)-math.floor((b-1)/7))+math.abs((a-1)%7-(b-1)%7)
 end
 table.sort(pairsList,function(a,b) local da,db=dist(a.a,a.b),dist(b.a,b.b); if da==db then return a.id<b.id end; return da<db end)
 local adjacent={}
 for i=1,49 do
  local a={}
  if (i-1)%7>0 then a[#a+1]=i-1 end
  if (i-1)%7<6 then a[#a+1]=i+1 end
  if i>7 then a[#a+1]=i-7 end
  if i<=42 then a[#a+1]=i+7 end
  adjacent[i]=a
 end
 local routes={}
 local nodes=0
 local start=os.clock()
 local limit=false
 local function reachable(a,b)
  local q={a}; local seen={[a]=true}; local head=1
  while head<=#q do
   local u=q[head]; head=head+1
   if u==b then return true end
   for _,v in ipairs(adjacent[u]) do
    if not seen[v] and (board[v]==0 or v==b) then seen[v]=true; q[#q+1]=v end
   end
  end
  return false
 end
 local searchPair
 searchPair=function(index)
  if index>#pairsList then return true end
  if limit then return false end
  for i=index,#pairsList do
   local p=pairsList[i]; if not reachable(p.a,p.b) then return false end
  end
  local p=pairsList[index]
  local route={p.a}
  local function walk(u)
   nodes=nodes+1
   if nodes>30000 or os.clock()-start>0.25 then limit=true; return false end
   if u==p.b then
    routes[p.id]=table.clone(route)
    if searchPair(index+1) then return true end
    routes[p.id]=nil
    return false
   end
   if not reachable(u,p.b) then return false end
   local nexts={}
   for _,v in ipairs(adjacent[u]) do if board[v]==0 or v==p.b then nexts[#nexts+1]=v end end
   table.sort(nexts,function(a,b) return dist(a,p.b)<dist(b,p.b) end)
   for _,v in ipairs(nexts) do
    local empty=board[v]==0
    if empty then board[v]=p.id end
    route[#route+1]=v
    if walk(v) then return true end
    route[#route]=nil
    if empty then board[v]=0 end
    if limit then return false end
   end
   return false
  end
  return walk(p.a)
 end
 if not searchPair(1) then return nil,limit and "Лимит поиска; решение не установлено" or "Решение не найдено" end
 return board,routes
end
local function dotsReport(input)
 local board,info=solveDots(input)
 if not board then return info end
 local out={}
 for r=0,6 do
  local row={}
  for c=1,7 do row[c]=tostring(board[r*7+c]) end
  out[#out+1]=table.concat(row," ")
 end
 for id,route in pairs(info) do
  local points={}
  for _,i in ipairs(route) do points[#points+1]=math.floor((i-1)/7)+1 .. "," .. ((i-1)%7+1) end
  out[#out+1]=tostring(id)..": "..table.concat(points," > ")
 end
 publishGenReport(table.concat(out,"\n"))
 return "Решение рассчитано; см. отчёт"
end
-- Parse the complete numbered 7x7 grid from the previously observed UI shape.
local function readDots()
 local puzzle=pg:FindFirstChild("PuzzleUI")
 if not puzzle or not blobVisible(puzzle) then return nil,"Открой головоломку с точками" end
 local grid=puzzle:FindFirstChild("Grid",true)
 if not grid or not blobVisible(grid) then return nil,"Grid не найден" end
 local cells={}
 for _,cell in ipairs(grid:GetChildren()) do
  local i=tonumber(cell.Name)
  if cell:IsA("Frame") and i and i%1==0 and i>=1 and i<=49 and cell:FindFirstChild("Button") then
   local circle=cell:FindFirstChild("Circle")
   local n=circle and circle:FindFirstChild("Number")
   local v=n and tonumber(n.Text) or 0
   if not v or v<0 or v>15 or v%1~=0 then return nil,"Неизвестный номер клетки "..i end
   cells[i]=v
  end
 end
 local rows={}
 for r=0,6 do
  local row={}
  for c=1,7 do
   local v=cells[r*7+c]
   if v==nil then return nil,"Это не поле 7×7 или оно ещё не загрузилось" end
   row[c]=tostring(v)
  end
  rows[#rows+1]=table.concat(row," ")
 end
 return table.concat(rows,"\n")
end
local function readAndSolveDots()
 local board,why=readDots()
 if not board then return publishGenReport("Dot: "..why) end
 local result=dotsReport(board)
 if result~="Решение рассчитано; см. отчёт" then return publishGenReport("Dot: "..result.."\n"..board) end
 return result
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
       local color=espColor(r=="killer" and "killerColor" or "survivorColor")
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
    elseif cfg.characterObjects and inRound and objectColors[n] then col=objectColors[n]
    elseif cfg.medkits and itemNames[n]=="medkits" then col=espColor("medkitColor")
    elseif cfg.gears and itemNames[n]=="gears" then col=espColor("gearColor")
    elseif cfg.gifts and itemNames[n]=="gifts" and collectibleGift(o,n) then col=espColor("giftColor") end
    if col then mark(o,col,nil); keep[o]=true end
   end
  end
 end
 for o in pairs(marks) do if not keep[o] or not o.Parent then clearMark(o) end end
end
-- Utility adapter: names and module paths checked against Forsaken Plus v2.06.
-- Normal nearby prompt interaction; no remote calls or movement changes.
local util={}
do
 local promptService=game:GetService("ProximityPromptService")
 local shown=setmetatable({},{__mode="k"})
 local last=setmetatable({},{__mode="k"})
 local holding
 local sprint,loading,failed
 local sprintConn
 local sprintStatus="Выключено"
 local pickupStatus="Выключено"
 local killers={noli="Noli",slasher="Slasher",johndoe="John Doe",["1x1x1x1"]="1x1x1x1",c00lkidd="c00lkidd",coolkid="c00lkidd",guest666="Guest 666",nosferatu="Nosferatu",azure="Azure"}
 local survivors={noob="Noob",shedletsky="Shedletsky",elliot="Elliot",builderman="Builderman",chance="Chance",taph="Taph",dusekkar="Dusekkar",guest1337="Guest 1337",["007n7"]="007n7",twotime="Two Time",veeronica="Veeronica",janedoe="Jane Doe",helperbot="Helperbot"}
 function util.identity()
  local c=me.Character; local r=c and role(c)
  if not r then return "Вне раунда" end
  local names=r=="killer" and killers or survivors
  for _,k in ipairs({"ActorName","CharacterName","KillerName","SurvivorName","Character","Killer","Survivor","Actor","CharacterId"}) do
   local v=c:GetAttribute(k)
   if type(v)=="string" and names[norm(v)] then return names[norm(v)] end
   local child=c:FindFirstChild(k)
   if child and child:IsA("StringValue") and names[norm(child.Value)] then return names[norm(child.Value)] end
  end
  local n=norm(c.Name)
  return names[n] or names[n:gsub("rig$","")] or (r=="killer" and "Убийца" or "Выживший")
 end
 local function visible(o)
  while o and o~=pg do
   if o:IsA("GuiObject") and not o.Visible then return false end
   if o:IsA("LayerCollector") and not o.Enabled then return false end
   o=o.Parent
  end
  return o==pg
 end
 function util.timer()
  -- Never substitute a hidden timer in an ordinary public round.
  local ok,private=pcall(function() return game.PrivateServerId~="" end)
  if ok and private then
   local obj=game:GetService("ReplicatedStorage"):FindFirstChild("RoundTimer")
   local seconds=obj and obj:GetAttribute("TimeLeft")
   if type(seconds)=="number" and seconds>=0 and seconds<86400 then
    seconds=math.floor(seconds)
    return string.format("%d:%02d",math.floor(seconds/60),seconds%60)
   end
  end
  local root=pg:FindFirstChild("RoundTimer")
  if root then
   for _,o in ipairs(root:GetDescendants()) do
    if o.Name=="Time" and o:IsA("TextLabel") and visible(o) and o.Text~="" then return o.Text end
   end
  end
  return "—"
 end
 local function release()
  local p=holding
  holding=nil
  if p then pcall(function() p:InputHoldEnd() end) end
 end
 local function pickupTarget(prompt)
  local c=me.Character
  if not c or role(c)~="survivor" or not prompt.Enabled then return end
  local root=c:FindFirstChild("HumanoidRootPart")
  local human=c:FindFirstChildOfClass("Humanoid")
  if not root or not human or human.Health<=0 then return end
  local map=W:FindFirstChild("Map") or W:FindFirstChild("GameMap")
  local ingame=map and (map:FindFirstChild("Ingame") or map)
  if not ingame or not prompt:IsDescendantOf(ingame) then return end
  local a=prompt.Parent; local target
  while a and a~=ingame do
   if a:IsA("Tool") and a.Name~="Flag" then
    local bp=me:FindFirstChildOfClass("Backpack")
    if a:GetAttribute("JustDropped") or c:FindFirstChild(a.Name) or (bp and bp:FindFirstChild(a.Name)) then return end
    if a.Parent and a.Parent:IsA("Model") and a.Parent:FindFirstChildOfClass("Humanoid") then return end
    target=a; break
   elseif a:IsA("Model") and norm(a.Name)=="gear" then
    local gears=me:GetAttribute("Gears")
    if type(gears)~="number" or gears>=5 then return end
    target=a; break
   end
   a=a.Parent
  end
  if not target then return end
  local p=prompt.Parent
  local position
  if p:IsA("Attachment") then position=p.WorldPosition
  elseif p:IsA("BasePart") then position=p.Position
  else local part=target:FindFirstChildWhichIsA("BasePart",true); position=part and part.Position end
  if not position or (root.Position-position).Magnitude>math.min(4.5,prompt.MaxActivationDistance) then return end
  return target
 end
 on(promptService.PromptShown,function(p) shown[p]=true end)
 on(promptService.PromptHidden,function(p) shown[p]=nil; if holding==p then release() end end)
 function util.pickup()
  if not cfg.autoPickup then release(); pickupStatus="Выключено"; return end
  if holding then return end
  pickupStatus="Ожидание предмета рядом"
  for p in pairs(shown) do
   if p.Parent and (not last[p] or os.clock()-last[p]>=3) then
    local target=pickupTarget(p)
    if target then
     last[p]=os.clock(); holding=p
     local ok=pcall(function() p:InputHoldBegin() end)
     if not ok then release(); pickupStatus="Ввод недоступен"; return end
     pickupStatus="Подбор: "..target.Name
     task.delay(math.max(.06,p.HoldDuration+.05),function() if holding==p then release() end end)
     return
    end
   end
  end
 end
 local function stopSprintWatch()
  if sprintConn then sprintConn:Disconnect(); sprintConn=nil end
  sprint=nil
 end
 function util.sync()
  if not alive or not cfg.autoPickup then release() end
  if not alive or not cfg.autoStopSprint then
   stopSprintWatch(); failed=nil; sprintStatus="Выключено"; return
  end
  if sprint or loading or failed==me.Character then return end
  local storage=game:GetService("ReplicatedStorage")
  local systems=storage:FindFirstChild("Systems")
  local char=systems and systems:FindFirstChild("Character")
  local gameFolder=char and char:FindFirstChild("Game")
  local mod=gameFolder and gameFolder:FindFirstChild("Sprinting")
  if not mod or not mod:IsA("ModuleScript") then sprintStatus="Модуль спринта не найден"; failed=me.Character; return end
  loading=true; sprintStatus="Подключение…"
  task.spawn(function()
   local ok,result=pcall(require,mod)
   loading=false
   if not alive or not cfg.autoStopSprint then return end
   if not ok or type(result)~="table" or not result.StaminaChanged or type(result.Toggle)~="function" then
    sprintStatus="Спринт недоступен в этом клиенте"; failed=me.Character; return
   end
   local latch=false
   local success,connection=pcall(function()
    return result.StaminaChanged:Connect(function()
     if not alive or not cfg.autoStopSprint or not me.Character or not role(me.Character) then latch=false; return end
     local amount=rawget(result,"Stamina")
     if type(amount)~="number" then return end
     if amount>1 then latch=false end
     if amount<=1 and rawget(result,"IsSprinting")==true and not latch then
      latch=true
      local done=pcall(function() result:Toggle() end)
      sprintStatus=done and "Спринт остановлен" or "Не удалось остановить спринт"
     end
    end)
   end)
   if success and connection then sprint=result; sprintConn=connection; sprintStatus="Готово: порог 1"
   else sprintStatus="Событие спринта недоступно"; failed=me.Character end
  end)
 end
 function util.status() return pickupStatus,sprintStatus end
 function util.close() release(); stopSprintWatch() end
 on(me.CharacterAdded,function()
  failed=nil
  stopSprintWatch()
  if alive then task.defer(util.sync) end
 end)
 task.spawn(function()
  while alive and gui.Parent do
   task.wait(.2)
   if alive and gui.Parent and cfg.autoPickup then pcall(util.pickup) end
  end
 end)
end
-- Guest1337 block: private-session test adapter.
-- Based on Forsaken Plus v2.06 by Naiko Scripts (original credits above).
local guestBlock={}
do
 local attack={slash=true,enragedslash=true,stab=true,attack=true,punch=true,swing=true,golemslash=true,chomp=true,slashground=true}
 local soundIds,animIds={},{}
 local watched={}
 local pending={}
 local epoch=0
 local lastBlock=0
 local loaded,loading=false,false
 local status="Выключено"
 local function private()
  return W:GetAttribute("ServerType")=="VIP"
 end
 local function button()
  local ui=pg:FindFirstChild("MainUI")
  local container=ui and ui:FindFirstChild("AbilityContainer")
  local b=container and container:FindFirstChild("Block")
  return b and b:IsA("GuiButton") and b.Visible and b.Active and b or nil
 end
 local function current()
  if not alive or not cfg.guestBlock or not private() then return end
  local c=me.Character
  local b=button()
  if not c or role(c)~="survivor" or not b then return end
  local q=c:FindFirstChild("QueryHitbox")
  local h=c:FindFirstChildOfClass("Humanoid")
  if q and q:IsA("BasePart") and h and h.Health>0 then return c,b,q end
 end
 local function id(v)
  return type(v)=="string" and v:match("%d+") or nil
 end
 local function index(dest,values)
  if type(values)~="table" then return end
  for k,v in pairs(values) do
   local key=type(k)=="string" and norm(k) or ""
   if type(v)=="table" then
    for sub,val in pairs(v) do
     local subKey=type(sub)=="string" and norm(sub) or key
     local n=id(val)
     if n and (attack[subKey] or attack[key]) then dest[n]=attack[subKey] and subKey or key end
    end
   else
    local n=id(v)
    if n and attack[key] then dest[n]=key end
   end
  end
 end
 local function loadIds()
  if loaded or loading then return end
  loading=true; status="Чтение атак"
  task.spawn(function()
   local assets=game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
   local killers=assets and assets:FindFirstChild("Killers")
   local skins=assets and assets:FindFirstChild("Skins")
   local count=0
   local function scan(root)
    if not root then return end
    for _,m in ipairs(root:GetDescendants()) do
     if not alive then return end
     if m:IsA("ModuleScript") and m.Name=="Config" and not m.Parent:IsA("Model") then
      local ok,data=pcall(require,m)
      if ok and type(data)=="table" then index(soundIds,data.Sounds); index(animIds,data.Animations) end
      count=count+1
      if count%4==0 then task.wait() end
     end
    end
   end
   scan(killers); scan(skins)
   loaded=true; loading=false
   if next(soundIds)==nil and next(animIds)==nil then status="Таблицы атак недоступны" else status="Атаки загружены" end
  end)
 end
 local function activate(b)
  if type(firesignal)=="function" then
   local ok=pcall(function()
    firesignal(b.MouseButton1Down)
    firesignal(b.MouseButton1Click)
   end)
   return ok
  end
  -- No direct network fallback: use normal UI input only.
  return false
 end
 local function check(k,kind)
  local c,b,q=current()
  if not c or pending[k] or role(k)~="killer" or os.clock()-lastBlock<.65 then return end
  local hit=k:FindFirstChild("QueryHitbox")
  if not hit or not hit:IsA("BasePart") or (hit.Position-q.Position).Magnitude>23 then return end
  local token={}; pending[k]=token
  local runEpoch=epoch
  task.spawn(function()
   local ok,err=pcall(function()
    local params=OverlapParams.new()
    params.FilterType=Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances={q}
    params.MaxParts=1
    local size=kind=="golemslash" and Vector3.new(6,2,7) or Vector3.new(5.2,6,5.65)
    local offset=kind=="golemslash" and -5.5 or -3.5
    for i=1,12 do
     local character,btnNow,query=current()
     if runEpoch~=epoch or character~=c or query~=q or not hit.Parent or role(k)~="killer" or os.clock()-lastBlock<.65 then return end
     if #W:GetPartBoundsInBox(hit.CFrame*CFrame.new(0,0,offset),size*2.2,params)>0 then
      lastBlock=os.clock()
      status=activate(btnNow) and "Блок: "..kind or "UI-ввод недоступен"
      return
     end
     task.wait(.02)
    end
   end)
   if pending[k]==token then pending[k]=nil end
   if not ok and alive then status="Ошибка блока"; log("Guest1337: "..tostring(err)) end
  end)
 end
 local function disconnect(k)
  local entry=watched[k]
  if not entry then return end
  for _,c in ipairs(entry.links) do c:Disconnect() end
  watched[k]=nil; pending[k]=nil
 end
 local function watch(k)
  if not k:IsA("Model") or role(k)~="killer" then return end
  local h=k:FindFirstChildOfClass("Humanoid")
  local animator=h and h:FindFirstChildOfClass("Animator")
  local root=k:FindFirstChild("HumanoidRootPart")
  local entry=watched[k]
  if entry and entry.root==root and entry.animator==animator then return end
  disconnect(k)
  entry={links={},root=root,animator=animator}; watched[k]=entry
  if animator then
   table.insert(entry.links,animator.AnimationPlayed:Connect(function(track)
    local animation=track.Animation
    local kind=animation and animIds[id(animation.AnimationId)]
    if kind then check(k,kind) end
   end))
  end
  if root then
   table.insert(entry.links,root.ChildAdded:Connect(function(child)
    if not child:IsA("Sound") then return end
    local kind=soundIds[id(child.SoundId)]
    if kind then check(k,kind) end
   end))
  end
 end
 function guestBlock.sync()
  if not alive or not cfg.guestBlock or not private() then
   if next(watched) then epoch=epoch+1; for k in pairs(watched) do disconnect(k) end end
   status=cfg.guestBlock and "Только VIP-сервер" or "Выключено"
   return
  end
  if type(firesignal)~="function" then status="UI-ввод недоступен"; return end
  loadIds()
  local folder=W:FindFirstChild("Players")
  folder=folder and folder:FindFirstChild("Killers")
  if not folder then return end
  for k in pairs(watched) do if k.Parent~=folder then disconnect(k) end end
  for _,k in ipairs(folder:GetChildren()) do watch(k) end
 end
 function guestBlock.status() return status end
 function guestBlock.close()
  epoch=epoch+1
  for k in pairs(watched) do disconnect(k) end
 end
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
 local w,h=gui.AbsoluteSize.X,gui.AbsoluteSize.Y
 if w<1 or h<1 then w,h=v.X,v.Y end
 local mx,my=math.min(.5,380*sc.Scale/math.max(w,1)),math.min(.5,180*sc.Scale/math.max(h,1))
 base.Position=UDim2.fromScale(math.clamp(cfg.menuX,mx,1-mx),math.clamp(cfg.menuY,my,1-my))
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
label(head,"v0.8.1",593,12,70,28,14,C.red,true)
local who=label(head,"Роль: —",275,12,300,28,13,C.muted)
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
 {"Guest 1337: автоблок","Только VIP; звук и анимация атаки","Survivors","guestBlock"},
 {"Ноли: поворот Void Rush","Эксперимент; только распознанный Ноли","Killers","noliTurn","noliStrength",100,200},
 {"Размытие и слепота","Включая BlindnessBlur","Visuals","blur"},
 {"Скрыть эффекты ранения","Красная вспышка и обесцвечивание","Visuals","hideInjury"},
 {"Скрыть экран смерти","Только визуальный DeathUI","Visuals","hideDeath"},
 {"Упростить постобработку","Свечение, глубина резкости, лучи","Visuals","postfx"},
 {"Упростить текстуры карты","Скрыть повторяющиеся Texture","Visuals","lowTextures"},
 {"Скрыть трупы","Экспериментально; только модели трупов","Visuals","hideRagdolls"},
 {"Подсветка игроков","Только убийцы и выжившие","ESP","players"},
 {"Цифры здоровья","Только выжившие издалека","ESP","hp"},
 {"Аптечки","Экспериментальное распознавание","ESP","medkits"},
 {"Шестерёнки","Экспериментальное распознавание","ESP","gears"},
 {"Подарки","Только в раунде; тестовый фильтр","ESP","gifts"},
 {"Автоподбор","Предметы и шестерёнки рядом","Utility","autoPickup"},
 {"Остановить спринт при 1","Эксперимент; без изменения выносливости","Utility","autoStopSprint"},
 {"Объекты персонажей","Ловушки, постройки и NPC","ESP","characterObjects"},
 {"Генераторы","Экспериментальное распознавание","Generators","generators"},
 {"Автогенераторы","Blob / Dot / замки / шестерёнки","Generators","genAutoBlob"},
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
local selectedEspColor="killerColor"
local showColors=false
local showDiagnostics=false
local activeSlider=nil
local function change(k)
 cfg[k]=not cfg[k]; safe(visual); safe(graphics.sync); safe(noli.sync); safe(autoBlob.sync); safe(util.sync); safe(guestBlock.sync); safe(updateMarks); save(); render()
end
for i,n in ipairs({"Dashboard","ESP","Visuals","Generators","Killers","Survivors","Utility","Settings"}) do
 tabs[n]=btn(side,names[n],9,44+(i-1)*31,136,28,function() tab=n; search.Text=""; scroll.CanvasPosition=Vector2.zero; render() end)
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
   fill.Size=UDim2.fromScale((cfg[sk]-lo)/(hi-lo),1); value.Text=tostring(cfg[sk])..(sk=="angle" and "°" or "%"); if sk=="noliStrength" then safe(noli.sync) else safe(visual) end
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
  if (q~="" and string.find(lower(d[1].." "..d[2]),q,1,true)) or (q=="" and (d[3]==tab)) then count=count+1; add(d,count) end
 end
 if tab=="Dashboard" and q=="" then
  local sections={{"ESP","Контуры игроков и предметов"},{"Visuals","Освещение, фильтры и производительность"},{"Generators","Автогенераторы и подсветка"},{"Killers","Индивидуальные модули"},{"Survivors","Guest 1337 и другие выжившие"},{"Utility","Подбор, спринт и информация раунда"},{"Settings","Сохранения и служебные инструменты"}}
  for i,item in ipairs(sections) do
   local name,desc=item[1],item[2]
   local panel=btn(scroll,names[name],0,0,270,78,function()
    tab=name; scroll.CanvasPosition=Vector2.zero; render()
   end)
   panel.LayoutOrder=i; panel.Text=""; panel.BackgroundColor3=C.panel; border(panel)
   local enabled,total=0,0
   for _,d in ipairs(defs) do
    if d[3]==name then total=total+1; if cfg[d[4]] then enabled=enabled+1 end end
   end
   local titleLabel=label(panel,names[name],12,7,230,27,17,C.white,true)
   titleLabel.Size=UDim2.new(1,-24,0,27)
   local description=label(panel,desc,12,34,230,18,11,C.muted)
   description.Size=UDim2.new(1,-24,0,18)
   if total>0 then label(panel,"Включено: "..enabled.." / "..total,12,53,230,18,11,enabled>0 and C.red or C.muted) end
  end
 elseif tab=="ESP" and q=="" then
  local expand=btn(scroll,showColors and "Цвета подсветки  −" or "Цвета подсветки  +",0,0,565,36,function()
   showColors=not showColors; render()
  end); expand.LayoutOrder=99
  if showColors then
  label(scroll,"Выбери категорию",0,0,565,26,13,C.muted,true).LayoutOrder=100
  local categories={{"Убийцы","killerColor"},{"Выжившие","survivorColor"},{"Аптечки","medkitColor"},{"Шестерёнки","gearColor"},{"Подарки","giftColor"}}
  for i,item in ipairs(categories) do
   local name,k=item[1],item[2]
   local row=new("Frame",scroll,{Size=UDim2.new(1,0,0,40),LayoutOrder=100+i,BackgroundColor3=C.panel,BorderSizePixel=0}); corner(row)
   label(row,name,10,5,220,30,13,C.white)
   local select=btn(row,selectedEspColor==k and "Выбран" or "Изменить",0,5,118,30,function()
    selectedEspColor=k; render()
   end)
   select.Position=UDim2.new(1,-128,0,5)
   local preview=new("Frame",row,{Position=UDim2.new(1,-162,0,8),Size=UDim2.fromOffset(24,24),BackgroundColor3=espColor(k),BorderSizePixel=0}); corner(preview)
  end
  local k=selectedEspColor
  local chosen="Убийцы"
  for _,item in ipairs(categories) do if item[2]==k then chosen=item[1] end end
  local heading=label(scroll,"Палитра: "..chosen,0,0,565,25,13,C.white,true); heading.LayoutOrder=106
  local colors={"FF334F","FF7043","FFAB40","FFDC44","D4F64D","76EE62","21D99B","22D9DE","36B8FF","557BFF",
   "A36BFF","D66BFF","FF55B9","FFA4D1","FFB2B2","FFD3A1","FFF5B0","D5FFAD","B5FFE2","B9F5FF",
   "B6CEFF","D6C0FF","FFFFFF","D3D6DF","9FA5B0","757D8D","4D596B","7C2748","335C40","363B88"}
  local palette=new("Frame",scroll,{Size=UDim2.new(1,0,0,138),LayoutOrder=107,BackgroundTransparency=1})
  new("UIGridLayout",palette,{CellSize=UDim2.new(.1,-5,0,42),CellPadding=UDim2.new(0,5,0,5),FillDirectionMaxCells=10,SortOrder=Enum.SortOrder.LayoutOrder})
  for i,v in ipairs(colors) do
   local c=Color3.fromRGB(tonumber(v:sub(1,2),16),tonumber(v:sub(3,4),16),tonumber(v:sub(5,6),16))
   local swatch=btn(palette,cfg[k]==v and "✓" or "",0,0,42,42,function()
    cfg[k]=v; save(); safe(updateMarks); render()
   end)
   swatch.LayoutOrder=i; swatch.BackgroundColor3=c
   swatch.TextColor3=c.R+c.G+c.B>1.65 and Color3.new(0,0,0) or Color3.new(1,1,1)
   if cfg[k]==v then border(swatch,swatch.TextColor3) end
  end
  local custom=new("Frame",scroll,{Size=UDim2.new(1,0,0,42),LayoutOrder=108,BackgroundColor3=C.panel,BorderSizePixel=0}); corner(custom)
  label(custom,"Свой цвет (необязательно)",10,5,260,30,13,C.muted)
  local field=new("TextBox",custom,{Position=UDim2.new(1,-125,0,6),Size=UDim2.fromOffset(115,30),BackgroundColor3=C.row,Text="#"..cfg[k],TextColor3=C.white,TextSize=14,Font=Enum.Font.Code,ClearTextOnFocus=false}); corner(field)
  field.FocusLost:Connect(function()
   local v=field.Text:gsub("%s",""):gsub("^#",""):upper()
   if validHex(v) and cfg[k]~=v then cfg[k]=v; save(); safe(updateMarks); render() else field.Text="#"..cfg[k] end
  end)
  local reset=btn(scroll,"Вернуть стандартные цвета",0,0,565,32,function()
   for _,key in ipairs({"killerColor","survivorColor","medkitColor","gearColor","giftColor"}) do cfg[key]=defaults[key] end
   save(); safe(updateMarks); render()
  end); reset.LayoutOrder=109
  end
 elseif tab=="Survivors" and q=="" then
  local info=label(scroll,"",0,0,565,28,12,C.muted); info.LayoutOrder=100
  task.spawn(function() while alive and info.Parent do info.Text="Автоблок: "..guestBlock.status(); task.wait(.5) end end)
 elseif tab=="Utility" and q=="" then
  local info=label(scroll,"",0,0,565,28,13,C.white,true); info.LayoutOrder=100
  local p=label(scroll,"",0,0,565,28,12,C.muted); p.LayoutOrder=101
  local st=label(scroll,"",0,0,565,28,12,C.muted); st.LayoutOrder=102
  task.spawn(function()
   while alive and info.Parent do
    local a,b=util.status()
    info.Text=util.identity().."   |   Таймер: "..util.timer()
    p.Text="Подбор: "..(cfg.autoPickup and a or "Выключено")
    st.Text="Спринт: "..b
    task.wait(.5)
   end
  end)
 elseif tab=="Killers" and q=="" then
  local status=label(scroll,noli.status(),0,0,565,28,12,C.muted); status.LayoutOrder=100
  task.spawn(function()
   while alive and status.Parent do status.Text=noli.status(); task.wait(.5) end
  end)
 elseif tab=="Visuals" and q=="" then
  local status=label(scroll,graphics.status(),0,0,565,26,12,C.muted); status.LayoutOrder=100
 elseif tab=="Generators" and q=="" then
  local pal=btn(scroll,({"Цвет: золото / розовый","Цвет: голубой / оранжевый","Цвет: лайм / фиолетовый"})[cfg.genPalette],0,0,565,36,function()
   cfg.genPalette=cfg.genPalette%3+1; save(); safe(updateMarks); render()
  end); pal.LayoutOrder=100
  local autoStatus=label(scroll,autoBlob.status(),0,0,565,28,12,C.muted); autoStatus.LayoutOrder=99
  task.spawn(function()
   while alive and autoStatus.Parent do autoStatus.Text=autoBlob.status(); task.wait(.25) end
  end)
 elseif tab=="Settings" and q=="" then
  local b=btn(scroll,"Сбросить настройки и вернуть графику",0,0,565,36,function()
   for k,v in pairs(defaults) do cfg[k]=v end; safe(visual); safe(graphics.sync); safe(noli.sync); safe(autoBlob.sync); safe(util.sync); safe(guestBlock.sync); safe(updateMarks); fit(); save(); render()
  end); b.LayoutOrder=100
  label(scroll,type(writefile)=="function" and "Настройки сохраняются на устройстве" or "Настройки действуют только до выхода",0,0,565,24,12,C.muted).LayoutOrder=101
  local expand=btn(scroll,showDiagnostics and "Диагностика разработчика  −" or "Диагностика разработчика  +",0,0,565,36,function()
   showDiagnostics=not showDiagnostics; render()
  end); expand.LayoutOrder=102
  if showDiagnostics then
  local countGen=0
  for _,n in pairs(itemCache) do if n=="@generator" then countGen=countGen+1 end end
  label(scroll,"Кандидатов в кэше: "..countGen.."  |  ? — тип или статус неизвестен",0,0,565,24,12,C.muted).LayoutOrder=141
  local status,reportBox
  local function showResult(ok,result)
   if status and status.Parent then status.Text=ok and result or "Ошибка: "..tostring(result) end
   if reportBox and reportBox.Parent then reportBox.Text=lastGenReport end
  end
  local inspect=btn(scroll,"Диагностика ближайшего генератора",0,0,565,36,function()
   showResult(pcall(inspectGenerator))
  end); inspect.LayoutOrder=142
  status=label(scroll,"Подойди к генератору и нажми кнопку",0,0,565,24,12,C.muted); status.LayoutOrder=143
  local puzzle=btn(scroll,"Снимок головоломки через 5 секунд",0,0,565,36,function()
   status.Text="Открой головоломку за 5 секунд"
   base.Visible=false
   task.delay(5,function()
    if alive and gui.Parent then showResult(pcall(inspectPuzzle)) end
   end)
  end); puzzle.LayoutOrder=144
  reportBox=new("TextBox",scroll,{Size=UDim2.new(1,0,0,170),LayoutOrder=145,MultiLine=true,ClearTextOnFocus=false,TextEditable=false,Text=lastGenReport,PlaceholderText="Здесь появится отчёт",TextWrapped=true,TextSize=11,TextColor3=C.white,BackgroundColor3=C.panel,Font=Enum.Font.Code,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top}); corner(reportBox)
  task.spawn(function()
   while alive and reportBox.Parent do
    if reportBox.Text~=lastGenReport then reportBox.Text=lastGenReport end
    task.wait(.5)
   end
  end)
  local autoRead=btn(scroll,"Dot: считать поле и решить (через 5 сек.)",0,0,565,36,function()
   status.Text="Открой поле с точками за 5 секунд"
   base.Visible=false
   task.delay(5,function()
    if alive and gui.Parent and not base.Visible then showResult(pcall(readAndSolveDots)) end
   end)
  end); autoRead.LayoutOrder=148
  local copy=btn(scroll,"Копировать последний отчёт",0,0,565,32,function()
   if type(setclipboard)=="function" then local ok=pcall(setclipboard,lastGenReport); status.Text=ok and "Отчёт скопирован" or "Не удалось скопировать" else status.Text="Буфер недоступен; отчёт также в консоли" end
  end); copy.LayoutOrder=149
  local hint=label(scroll,"Тест решателя точек: 7×7, 0 = пустая клетка",0,0,565,26,12,C.muted); hint.LayoutOrder=150
  local input=new("TextBox",scroll,{Size=UDim2.new(1,0,0,124),LayoutOrder=151,MultiLine=true,ClearTextOnFocus=false,Text="1 0 0 0 0 0 1\n2 0 0 0 0 0 2\n0 0 0 0 0 0 0\n0 0 0 0 0 0 0\n0 0 0 0 0 0 0\n0 0 0 0 0 0 0\n0 0 0 0 0 0 0",TextSize=12,TextColor3=C.white,BackgroundColor3=C.panel,Font=Enum.Font.Code,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top}); corner(input)
  local solve=btn(scroll,"Рассчитать маршрут точек (тест)",0,0,565,36,function()
   showResult(pcall(dotsReport,input.Text))
  end); solve.LayoutOrder=152
   for i,e in ipairs(errors) do label(scroll,e,0,0,565,21,11,C.muted).LayoutOrder=180+i end
  end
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
local function drag(frame,handle,finished)
 local start,orig,touch,active
 on(handle.InputBegan,function(i)
  if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then start=i.Position; orig=frame.Position; touch=i.UserInputType==Enum.UserInputType.Touch and i or nil; active=true end
 end)
 on(U.InputChanged,function(i)
  if active and (i==touch or (not touch and i.UserInputType==Enum.UserInputType.MouseMovement)) then
   local d=i.Position-start
   local w,h=math.max(gui.AbsoluteSize.X,1),math.max(gui.AbsoluteSize.Y,1)
   local mx,my=math.min(.5,380*sc.Scale/w),math.min(.5,180*sc.Scale/h)
   local x=orig.X.Scale+(orig.X.Offset+d.X)/w
   local y=orig.Y.Scale+(orig.Y.Offset+d.Y)/h
   frame.Position=UDim2.fromScale(math.clamp(x,mx,1-mx),math.clamp(y,my,1-my))
  end
 end)
 on(U.InputEnded,function(i) if active and (i==touch or (not touch and i.UserInputType==Enum.UserInputType.MouseButton1)) then active=false; if finished then finished() end end end)
end
drag(base,head,function() cfg.menuX=base.Position.X.Scale; cfg.menuY=base.Position.Y.Scale; save() end)
cleanup=function()
 if not alive then return end
 alive=false; save()
 graphics.close()
 util.close()
 guestBlock.close()
 noli.close()
 autoBlob.close()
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
render()
safe(startCameraBinding)
safe(visual)
safe(graphics.sync)
safe(noli.sync)
safe(autoBlob.sync)
safe(util.sync)
safe(guestBlock.sync)
task.defer(function() if alive and gui.Parent then safe(updateMarks) end end)
task.spawn(function()
 while alive and gui.Parent do
  task.wait(1)
  if not alive or not gui.Parent then break end
  safe(updateMarks)
  if cfg.blur or cfg.postfx or cfg.lowTextures or cfg.hideRagdolls or cfg.hideInjury or cfg.hideDeath then safe(graphics.sync) end
  safe(noli.sync)
  safe(guestBlock.sync)
  safe(function() who.Text=util.identity().."  |  "..util.timer() end)
 end
end)
log("Клиент запущен. Игровые модули ещё не проверены.")
