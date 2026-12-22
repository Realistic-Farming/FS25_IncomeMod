-- IM113-career_save_writes_state_test.lua - the settings and the payment timer are written
-- when the game saves, not only when it quits (issue 113).
--
-- Driven from production's own entry point: the REAL src/main.lua installs its hooks on the
-- engine functions (im113_engine_model.lua), the manager is built by the REAL
-- Mission00.load hook (IncomeManager.new with the real SettingsManager, Settings,
-- IncomeSystem and EmergencyLoan), and a game save is the engine's call, in the engine's
-- order: set the NEW savegame folder on the savegame object, then
-- FSCareerMissionInfo.saveToXMLFile(savegame). Nothing here calls im:save(), settings:save()
-- or any mod save function directly, and the engine model never calls Mission00.saveToXMLFile,
-- because the game has none.
--
-- Test-side substitutions, all engine: XMLFile and the file table (the folder holds exactly
-- what was written into it), the engine hook points, Utils.appendedFunction, and a HUD stub
-- that counts saveLayout calls.
--
--!load: tools/test/lua/im113_engine_model.lua, src/ReleaseGate.lua, src/settings/SettingsManager.lua, src/settings/Settings.lua, src/IncomeSystem.lua, src/EmergencyLoan.lua, src/EmergencyLoanDebtStorage.lua, src/IncomeManager.lua, src/main.lua

local E = Im113Engine

local mission = {
    missionInfo = { savegameDirectory = "savegame1" },
    getIsServer = function() return true end,
    getIsClient = function() return false end,
}
g_currentMission = mission
g_server = {}
g_client = nil

local SETTINGS = "FS25_IncomeMod.xml"
local STATE    = "FS25_IncomeMod_state.xml"
local DEBT     = "FS25_IncomeMod_emergencyDebt.xml"
local TAG      = SettingsManager.XMLTAG

-- GROUP A: the hooks main.lua installed
T.eq("IM113 A1 the game has no Mission00.saveToXMLFile and the mod defines none",
    Mission00.saveToXMLFile, nil)
T.ok("IM113 A2 the career save function is hooked", FSCareerMissionInfo.saveToXMLFile ~= nil)

-- GROUP B: a game save before the manager exists does not fail and writes nothing of ours
local okEarly, namesEarly = pcall(E.save, mission.missionInfo, "savegame1")
T.ok("IM113 B1 a save before the manager exists does not error", okEarly)
T.ok("IM113 B2 the folder holds only the engine's own file",
    okEarly and #namesEarly == 1 and namesEarly[1] == "careerSavegame.xml")

-- The manager is built by the real load hook, as the game does it.
Mission00.load(mission)
local im = g_IncomeManager
T.ok("IM113 B3 the real load hook built the manager", im ~= nil and im.settings ~= nil and im.incomeSystem ~= nil)

-- Live state that must reach the folder.
im.settings.payMode = Settings.PAY_MODE_DAILY
im.settings.incomeMultiplier = 3
im.incomeSystem.lastHour = 7
im.incomeSystem.lastDay = 3
im.incomeSystem.lastMonotonicDay = 12
im.emergencyLoan.debts = { [1] = { principal = 1000, accruedInterest = 5, drawCount = 1, revision = 1, active = true } }
local hudSaves = 0
im.incomeHUD = { saveLayout = function() hudSaves = hudSaves + 1 end, delete = function() end }

-- GROUP C: one game save, into a folder the engine hands over
local names1 = E.save(mission.missionInfo, "savegame2")
T.ok("IM113 C1 the settings file is in the new folder", E.has(names1, SETTINGS))
T.ok("IM113 C2 the payment timer file is in the new folder", E.has(names1, STATE))
T.ok("IM113 C3 the emergency debt file is still in the new folder", E.has(names1, DEBT))
local s1 = E.disk["savegame2/" .. SETTINGS] or {}
local st1 = E.disk["savegame2/" .. STATE] or {}
local d1 = E.disk["savegame2/" .. DEBT] or {}
T.eq("IM113 C4 the settings file holds the live pay mode", s1[TAG .. ".payMode"], Settings.PAY_MODE_DAILY)
T.eq("IM113 C5 the settings file holds the live multiplier", s1[TAG .. ".incomeMultiplier"], 3)
T.eq("IM113 C6 the timer file holds lastHour", st1["IncomeState.lastHour"], 7)
T.eq("IM113 C7 the timer file holds lastDay", st1["IncomeState.lastDay"], 3)
T.eq("IM113 C8 the timer file holds the monotonic day", st1["IncomeState.lastMonotonicDay"], 12)
T.eq("IM113 C9 the emergency debt reaches the same folder", d1["emergencyDebt.farm(0)#principal"], "1000.000000")
T.eq("IM113 C10 the HUD layout is saved once in the save", hudSaves, 1)

-- GROUP D: a second save goes to its own folder with the state as it is then
im.settings.payMode = Settings.PAY_MODE_HOURLY
im.incomeSystem.lastHour = 9
im.incomeSystem.lastDay = 4
local names2 = E.save(mission.missionInfo, "savegame3")
T.ok("IM113 D1 the second folder holds the settings and the timer",
    E.has(names2, SETTINGS) and E.has(names2, STATE))
T.eq("IM113 D2 the second folder holds the new timer",
    (E.disk["savegame3/" .. STATE] or {})["IncomeState.lastHour"], 9)
T.eq("IM113 D3 the second folder holds the new pay mode",
    (E.disk["savegame3/" .. SETTINGS] or {})[TAG .. ".payMode"], Settings.PAY_MODE_HOURLY)
T.eq("IM113 D4 the first folder keeps the state it was saved with",
    (E.disk["savegame2/" .. STATE] or {})["IncomeState.lastHour"], 7)

-- GROUP E: leaving the game writes nothing, so a quit after a play that was never saved
-- cannot put its timer next to an older save
im.incomeSystem.lastHour = 21
im.incomeSystem.lastDay = 9
E.resetWrites()
FSBaseMission.delete(mission)
T.eq("IM113 E1 the manager is gone after the quit", g_IncomeManager, nil)
local modWrites = 0
for _, p in ipairs(E.writes) do
    if p:find("FS25_IncomeMod", 1, true) then modWrites = modWrites + 1 end
end
T.eq("IM113 E2 the quit wrote no file of the mod", modWrites, 0)
T.eq("IM113 E3 the saved timer is still the one of the last save",
    (E.disk["savegame3/" .. STATE] or {})["IncomeState.lastHour"], 9)
T.eq("IM113 E4 the saved day is still the one of the last save",
    (E.disk["savegame3/" .. STATE] or {})["IncomeState.lastDay"], 4)

-- GROUP F: a save after the manager is gone does nothing and does not error
local ok, namesGone = pcall(E.save, mission.missionInfo, "savegame4")
T.ok("IM113 F1 a save without a manager does not error", ok)
T.ok("IM113 F2 and writes none of our files",
    ok and not E.has(namesGone, SETTINGS) and not E.has(namesGone, STATE) and not E.has(namesGone, DEBT))
