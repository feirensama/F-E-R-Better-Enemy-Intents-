-- Derive the installed build from the manifest of this Steam library only.
-- Values from the ACF are treated as data and never evaluated as Lua.
local M = {}

local function get(text, field)
    return text:match('"'..field..'"%s*"([^"\r\n]+)"')
end

function M.parse(text, app, folder)
    if type(text)~="string" or #text>1024*1024 or type(folder)~="string" then return end
    local id=get(text,"appid")
    local build=get(text,"buildid")
    local dir=get(text,"installdir")
    if id~=app or not dir or dir:lower()~=folder:lower() then return end
    if not build or not build:match("^[1-9]%d*$") or #build>15 then return end
    return {app=id,build=build}
end

function M.detect(modDir, app)
    if type(modDir)~="string" or type(app)~="string" or not app:match("^[1-9]%d*$") or #app>12 then return end
    local path=modDir:gsub("\\","/"):gsub("/%./","/")
    local a,b=path:lower():find("/steamapps/common/",1,true)
    if not a or not path:match("^[A-Za-z]:/") then return end
    local folder,rest=path:sub(b+1):match("^([^/]+)(/.*)$")
    if not rest or rest:lower()~="/record/binaries/win64/ue4ss/mods/ferintent/" then return end
    local manifest=path:sub(1,a).."steamapps/appmanifest_"..app..".acf"
    local f=io.open(manifest,"rb")
    if not f then return end
    local text=f:read(1024*1024+1)
    f:close()
    return M.parse(text,app,folder)
end

function M.matches(profile, current)
    return type(current)=="table" and type(current.app)=="string" and type(current.build)=="string"
        and profile.app==current.app and profile.build==current.build
end
return M
