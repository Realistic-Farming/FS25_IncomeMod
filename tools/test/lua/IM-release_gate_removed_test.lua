-- IM-release_gate_removed_test.lua - the release gate and its Experimental Systems switch are gone.
--
-- The gate held back two systems: the emergency loan's cost elaboration (the compounding interest
-- Time Guard drives) and the typed Esc amount control with the schedule explanation. Both are now
-- ordinary, always-on parts of the mod. This bar goes through the real loan settle, the real
-- settings load and save (an older save that still holds the switch is read and ignored, and
-- the next save leaves it out), and the settings object itself.
--
-- The typed amount control, the schedule explanation on the HUD, the report and the PDA page, the
-- console Reset text, the SettingsHub rows and the removed console command are pinned by
-- IM6-A-host_authority_test.lua, IM6-B-readers_test.lua and IM6-contract_test.lua.
--!load: tools/test/lua/im113_engine_model.lua, src/settings/SettingsManager.lua, src/settings/Settings.lua, src/EmergencyLoan.lua

-- ── the loan's interest does not depend on any switch ────────────────────────
local function newLoan()
    local loan = EmergencyLoan.new()
    loan.settings = setmetatable({ difficulty = Settings.DIFFICULTY_NORMAL }, {
        __index = function() return Settings.DIFFICULTY_NORMAL end,
    })
    loan.debts[1] = { principal = 100000, accruedInterest = 0, drawCount = 1, active = true }
    return loan
end

g_server = {}
g_timeGuard = {}

-- A manager that still carries the old switch, off: the interest used to stay locked behind it.
g_IncomeManager = { settings = { experimentalSystems = false,
    allowsExperimentalSystems = function(self) return self.experimentalSystems end } }
local a = newLoan()
a:onInterestSettle(1, { boundariesCrossed = 1 })
T.near("G1 with Time Guard the interest settles whatever an old switch says (8% of 100000)", a.debts[1].accruedInterest, 8000, 1)

-- No manager at all (an unreadable opt-in used to mean no interest).
g_IncomeManager = nil
local b = newLoan()
b:onInterestSettle(1, { boundariesCrossed = 1 })
T.near("G2 and with no settings object at all", b.debts[1].accruedInterest, 8000, 1)

T.ok("G3 the cost is ready with Time Guard", b:isCostReady() == true)
T.eq("G4 and there is no cost reason", tostring(b:costLockReason()), "nil")

-- Without Time Guard nothing accrues (never fail-open) and the reason is Time Guard.
g_timeGuard = nil
local c = newLoan()
c:onInterestSettle(1, { boundariesCrossed = 12 })
T.eq("G5 no Time Guard: twelve months add no interest", c.debts[1].accruedInterest, 0)
T.eq("G6 no Time Guard: not ready, and the reason names Time Guard", tostring(c:isCostReady()) .. " " .. tostring(c:costLockReason()), "false NO_TIME_GUARD")
g_server = nil

-- ── the settings object has no switch ────────────────────────────────────────
T.eq("S1 Settings has no allowsExperimentalSystems", tostring(Settings.allowsExperimentalSystems), "nil")
T.eq("S2 the default config has no experimentalSystems", tostring(SettingsManager.defaultConfig.experimentalSystems), "nil")

-- ── an older save that still holds the switch ────────────────────────────────
local TAG  = SettingsManager.XMLTAG
local DIR  = "save1"
local PATH = DIR .. "/" .. SettingsManager.MOD_NAME .. ".xml"
g_currentMission = { missionInfo = { savegameDirectory = DIR } }
Im113Engine.disk[PATH] = {
    [TAG .. ".difficulty"] = 3, [TAG .. ".enabled"] = true, [TAG .. ".debugMode"] = false,
    [TAG .. ".payMode"] = 2, [TAG .. ".showNotifications"] = true, [TAG .. ".customAmount"] = 5000,
    [TAG .. ".seasonalEffects"] = true, [TAG .. ".incomeMultiplier"] = 2, [TAG .. ".showHUD"] = true,
    [TAG .. ".experimentalSystems"] = true,
}
local sm = SettingsManager.new()
local s = {}
local ok, err = pcall(sm.loadSettings, sm, s)
T.ok("O1 an older save that still holds the switch loads without an error", ok, err)
T.eq("O2 the stored switch is read and ignored: no field is set", tostring(s.experimentalSystems), "nil")
T.eq("O3 every other setting loads as saved", s.difficulty .. " " .. s.payMode .. " " .. s.customAmount .. " " .. s.incomeMultiplier, "3 2 5000 2")
sm:saveSettings(s)
local written = Im113Engine.disk[PATH]
T.eq("O4 the next save leaves the switch out", tostring(written[TAG .. ".experimentalSystems"]), "nil")
T.eq("O5 and still writes the other settings", tostring(written[TAG .. ".customAmount"]) .. " " .. tostring(written[TAG .. ".showHUD"]), "5000 true")

-- no file: defaults carry no field either
Im113Engine.disk[PATH] = nil
local d = {}
sm:loadSettings(d)
T.eq("O6 with no file the defaults carry no experimental systems field", tostring(d.experimentalSystems), "nil")
T.eq("O7 and the other defaults apply", tostring(d.enabled) .. " " .. d.difficulty, "true " .. SettingsManager.defaultConfig.difficulty)

g_currentMission = nil
