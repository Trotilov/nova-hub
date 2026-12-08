-- NOVA SKINWALKER / PERMANENT LOADER 1.0
-- Keep this address unchanged. Update modules/skinwalker.lua, not this loader.
local env=(type(getgenv)=="function" and getgenv()) or _G
if env.NOVA_SKINWALKER_LOADING then
 warn("[NOVA] Already loading")
 return
end
env.NOVA_SKINWALKER_LOADING=true
local ok,err=pcall(function()
 local url="https://raw.githubusercontent.com/Trotilov/nova-hub/main/modules/skinwalker.lua"
 local nonce=tostring(os.time()).."_"..tostring(math.random(100000,999999))
 local src=game:HttpGet(url.."?nova_cache_bust="..nonce,true)
 if type(src)~="string" or not src:find("-- NOVA SKINWALKER",1,true) then
  error("Invalid download (cached content or blocked connection)")
 end
 local fn,compileError=loadstring(src)
 if type(fn)~="function" then error("Compile error: "..tostring(compileError)) end
 fn()
end)
env.NOVA_SKINWALKER_LOADING=false
if not ok then
 warn("[NOVA] Loader failed: "..tostring(err))
 error("[NOVA] Loader failed: "..tostring(err),0)
end
