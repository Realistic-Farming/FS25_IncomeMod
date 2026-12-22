-- im113_engine_model.lua - the engine surface the real src/main.lua and the manager touch
-- in a save, for IM113-career_save_writes_state_test.lua.
--
-- What it models (read from the decompiled game scripts):
--   * Mission00 has load and loadMission00Finished and NO saveToXMLFile, so a mod hook on
--     it is never called.
--   * A game save goes SavegameController:onSaveStartComplete: the engine is handed a NEW
--     folder, calls savegame:setSavegameDirectory(newFolder), then savegame:saveToXMLFile()
--     (FSCareerMissionInfo:saveToXMLFile, which takes no argument but the object). The
--     folder holds only the files written while that call runs.
--   * XMLFile.create / save / load, fileExists, as the mod uses them, backed by a table
--     keyed by full path: Im113Engine.disk[path] = { key = value }.
--
-- Nothing here is a mod file. main.lua's source() calls are no-ops (the harness has already
-- loaded the files it declares).

Im113Engine = { disk = {}, writes = {}, saveCalls = 0 }

getfenv = getfenv or function() return _G end

Utils = Utils or {}
Utils.appendedFunction = function(old, new)
    if old == nil then return new end
    return function(...) old(...); return new(...) end
end
Utils.prependedFunction = function(old, new)
    if old == nil then return new end
    return function(...) new(...); return old(...) end
end

source = function() end
addModEventListener = function() end
g_currentModDirectory = "./"
g_currentModName = "FS25_IncomeMod"
g_modsDirectory = "mods/"

-- The game functions the mod hooks. FSCareerMissionInfo.saveToXMLFile is the engine's own:
-- here it writes only careerSavegame.xml into the folder it was given.
Mission00 = { load = function() end, loadMission00Finished = function() end }
FSBaseMission = {
    onConnectionClosed = function() end,
    onStartMission = function() end,
    delete = function() end,
    update = function() end,
    draw = function() end,
}
FSCareerMissionInfo = {
    saveToXMLFile = function(self)
        local x = XMLFile.create("career", self.savegameDirectory .. "/careerSavegame.xml", "careerSavegame")
        x:save()
        x:delete()
    end,
}

-- Console command registration is the one part of the settings GUI a server build runs.
SettingsGUI = { new = function() return { registerConsoleCommands = function() end } end }

-- ── XML and files ────────────────────────────────────────────────────────────
local XmlMt = {}
XmlMt.__index = XmlMt
local function setter(self, key, value) self.values[key] = value end
XmlMt.setInt, XmlMt.setBool, XmlMt.setString, XmlMt.setFloat = setter, setter, setter, setter
function XmlMt:save()
    local copy = {}
    for k, v in pairs(self.values) do copy[k] = v end
    Im113Engine.disk[self.path] = copy
    Im113Engine.writes[#Im113Engine.writes + 1] = self.path
end
function XmlMt:delete() end
local function getter(default) return function(self, key, d) local v = self.values[key]; if v == nil then return d end return v end end
XmlMt.getInt, XmlMt.getBool, XmlMt.getString, XmlMt.getFloat = getter(), getter(), getter(), getter()
function XmlMt:hasProperty(key) return self.values[key] ~= nil end
-- XMLFile:iterate(base, fn(index, key)): base(0), base(1), ... while a key under it exists.
function XmlMt:iterate(base, fn)
    local i = 0
    while true do
        local key = string.format("%s(%d)", base, i)
        local found = false
        for k in pairs(self.values) do
            local nextChar = k:sub(#key + 1, #key + 1)
            if k:sub(1, #key) == key and (nextChar == "" or nextChar == "." or nextChar == "#") then
                found = true
                break
            end
        end
        if not found then break end
        fn(i, key)
        i = i + 1
    end
end

XMLFile = {}
function XMLFile.create(_name, path, _root)
    return setmetatable({ path = path, values = {} }, XmlMt)
end
function XMLFile.load(_name, path)
    local d = Im113Engine.disk[path]
    if d == nil then return nil end
    local copy = {}
    for k, v in pairs(d) do copy[k] = v end
    return setmetatable({ path = path, values = copy }, XmlMt)
end
function XMLFile.loadIfExists(name, path, _root) return XMLFile.load(name, path) end
function fileExists(path) return Im113Engine.disk[path] ~= nil end
function getUserProfileAppPath() return nil end
function createFolder() end

-- ── the engine's save, and the quit ──────────────────────────────────────────
--- One game save: a new folder, set on the savegame object, then the engine's call. Returns
--- the list of file names (relative to that folder) that exist in it afterwards.
function Im113Engine.save(missionInfo, newFolder)
    Im113Engine.saveCalls = Im113Engine.saveCalls + 1
    missionInfo.savegameDirectory = newFolder
    FSCareerMissionInfo.saveToXMLFile(missionInfo)
    local names = {}
    local prefix = newFolder .. "/"
    for path in pairs(Im113Engine.disk) do
        if path:sub(1, #prefix) == prefix then names[#names + 1] = path:sub(#prefix + 1) end
    end
    table.sort(names)
    return names
end

function Im113Engine.has(names, name)
    for _, n in ipairs(names) do if n == name then return true end end
    return false
end

function Im113Engine.resetWrites() Im113Engine.writes = {} end
