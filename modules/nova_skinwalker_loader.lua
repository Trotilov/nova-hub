-- NOVA SKINWALKER / PERMANENT LOADER 1.13
-- This URL stays the same. Reject versions older than the current release.
local env=(type(getgenv)=="function" and getgenv()) or _G
if env.NOVA_SKINWALKER_LOADING then
 warn("[NOVA] Already loading")
 return
end
local function notice(msg)
 warn("[NOVA] "..tostring(msg))
 pcall(function()
  game:GetService("StarterGui"):SetCore("SendNotification",{
   Title="NOVA Loader",Text=tostring(msg),Duration=7
  })
 end)
end
local function versionScore(v)
 local a,b,c=tostring(v or ""):match("v(%d+)%.(%d+)%.(%d+)")
 if not a then return 0 end
 return tonumber(a)*1000000+tonumber(b)*1000+tonumber(c)
end
local minVersion=versionScore("v0.11.1")
local pinnedCommit="bed9275de9e2a5eda7df765af73a11bc1957f8a2"
env.NOVA_SKINWALKER_LOADING=true
local ok,err=pcall(function()
 local prefix="https://raw.githubusercontent.com/Trotilov/nova-hub/"
 local urls={
  prefix.."main/modules/skinwalker.lua",
  prefix..pinnedCommit.."/modules/skinwalker.lua",
  "https://cdn.jsdelivr.net/gh/Trotilov/nova-hub@main/modules/skinwalker.lua"
 }
 local tried={}
 local fn,version,from
 for i,url in ipairs(urls) do
  local nonce=tostring(os.time()).."_"..tostring(math.random(100000,999999)).."_"..i
  local retrieved,src=pcall(function()
   return game:HttpGet(url.."?nova="..nonce,true)
  end)
  if not retrieved or type(src)~="string" then
   tried[#tried+1]="source "..i..": network error"
  else
   local candidate=src:match('local NOVA_VERSION="([^"]+)"')
   if versionScore(candidate)<minVersion then
    tried[#tried+1]="source "..i..": stale "..tostring(candidate or "unknown")
   else
    local compiled,reason=loadstring(src)
    if type(compiled)=="function" then
     fn,version,from=compiled,candidate,i
     break
    end
    tried[#tried+1]="source "..i..": syntax error "..tostring(reason)
   end
  end
 end
 if not fn then
  error("Не получила v0.11.1+: "..table.concat(tried," | "))
 end
 notice("Загружаю "..version.." (источник "..from..")")
 fn()
end)
env.NOVA_SKINWALKER_LOADING=false
if not ok then
 notice("Сбой обновления: "..tostring(err):sub(1,170))
 warn("[NOVA] Current main script not started")
end
