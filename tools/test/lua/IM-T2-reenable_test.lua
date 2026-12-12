--!text: gui/IncomeReportDialog.xml
--!load: tools/test/lua/f282_environment_model.lua, src/ReleaseGate.lua, src/settings/SettingsManager.lua, src/settings/Settings.lua, src/IncomeSystem.lua, src/EmergencyLoan.lua, src/EmergencyLoanEvent.lua, src/IncomeSchedule.lua, tools/test/lua/im6_world.lua, src/settings/SettingsHubBridge.lua, src/settings/SettingsGUI.lua, src/settings/SettingsUI.lua, src/IncomeManager.lua, src/ui/IncomeHUD.lua, src/ui/IncomeReportDialog.lua, src/gui/ImRfPdaGuest.lua
-- IM-T2-reenable_test.lua - audit row IM-T2: turning income on again pays no catch-up.
--
-- Switching income off left the hour and day markers where they were, and the first poll
-- after switching it on counted every hour (up to 24) or day (up to 7) since. The mod's own
-- rule for a schedule change is "the switch pays nothing and nothing is caught up"; this
-- applies it to the enable switch.
--
-- Entry points are the real ones, on the world of im6_world.lua (the REAL IncomeManager.new
-- and onMissionLoaded; the engine clock of f282_environment_model.lua) and the payout is
-- entered the way production enters it, IncomeManager:update. The four writers of
-- settings.enabled: the console commands (IncomeDisable / IncomeEnable registered by the
-- real SettingsGUI), the Esc option (the real SettingsUI:inject, then the callback it
-- installed), SettingsHub (the onChange the real IncomeSettingsHubBridge.register
-- registered) and a direct write of the field (FarmTablet's ENABLE / DISABLE buttons).
--
-- Groups:
--   A  hourly: off, 5 hours pass, on: the first poll pays nothing, the next hour pays once
--      to each farm, three ordinary hours after pay three times (four doors)
--   B  daily: off for 3 days, on: nothing at the first poll, the next midnight pays one day
--   C  a long stretch off: the old clamp (24 hours, 7 days) is not paid either
--   D  save and load: the markers saved while off, loaded in a later world, then on
--   E  edges: never disabled pays as before; two off and on cycles; enabled while the clock
--      has not moved; disabled for less than an hour; the first poll's marker is the new clock

local W = IM6
local HOURLY, DAILY = Settings.PAY_MODE_HOURLY, Settings.PAY_MODE_DAILY
local HOUR = F282Env.HOUR

local function frame(ms)
    W.asHost()
    if ms then F282Env.tick(W.host.env, ms) end
    W.host.mgr:update(16)
end
local function hours(n) for _ = 1, n do frame(HOUR) end end
-- A day of hourly frames: one jump of 24 hours lands in the same game minute and is throttled.
local function days(n) for _ = 1, n * 24 do frame(HOUR) end end

local function paidSince(mark)
    local n, total = 0, 0
    for i = mark + 1, #W.paid do n = n + 1; total = total + W.paid[i].amount end
    return n .. ":" .. total
end

-- The four doors. Each takes the live host and sets income on or off the way a player does.
local DOORS = {
    console = function(on)
        W.asHost()
        W.host.console[on and "IncomeEnable" or "IncomeDisable"]()
    end,
    esc = function(on)
        W.asHost()
        W.options["im_enabled"].callback(on)
    end,
    hub = function(on)
        W.asHost()
        W.hubModules["IncomeMod"].onChange("enabled", on, 1)
    end,
    field = function(on)
        W.asHost()
        W.host.mgr.settings.enabled = on
    end,
}
local ORDER = { "console", "esc", "hub", "field" }

local function world(mode)
    local h = W.newHost({ payMode = mode })
    W.asHost()
    W.injectOn(h)
    W.asHost()
    return h
end

-- What one ordinary interval pays, from a world that is never switched off.
local function oneInterval(mode)
    world(mode)
    local mark = #W.paid
    if mode == HOURLY then hours(1) else days(1) end
    return paidSince(mark)
end
local ONE_HOUR = oneInterval(HOURLY)
local ONE_DAY = oneInterval(DAILY)
T.ok("A0 [control] an interval pays something to each farm", ONE_HOUR:match("^2:") ~= nil and ONE_HOUR ~= "2:0", ONE_HOUR)
T.ok("A0 [control] a day pays something to each farm", ONE_DAY:match("^2:") ~= nil and ONE_DAY ~= "2:0", ONE_DAY)

for _, door in ipairs(ORDER) do
    -- A: hourly
    world(HOURLY)
    hours(2)                              -- ordinary running first, markers are live
    DOORS[door](false)
    local mark = #W.paid
    hours(5)
    T.eq("A1 [" .. door .. "] nothing is paid while off", paidSince(mark), "0:0")
    DOORS[door](true)
    frame()                               -- the first poll after turning on
    T.eq("A2 [" .. door .. "] the first poll after on pays no catch-up for the 5 hours off", paidSince(mark), "0:0")
    hours(1)
    T.eq("A3 [" .. door .. "] the next hour pays one interval to each farm", paidSince(mark), ONE_HOUR)
    mark = #W.paid
    hours(3)
    local n3 = tonumber(paidSince(mark):match("^(%d+):"))
    T.eq("A4 [" .. door .. "] three ordinary hours later pay three times (the rebase is once)", n3, 6)

    -- B: daily
    world(DAILY)
    days(1)
    DOORS[door](false)
    mark = #W.paid
    days(3)
    T.eq("B1 [" .. door .. "] nothing is paid while off for 3 days", paidSince(mark), "0:0")
    DOORS[door](true)
    frame()
    T.eq("B2 [" .. door .. "] the first poll after on pays no catch-up for the 3 days off", paidSince(mark), "0:0")
    days(1)
    T.eq("B3 [" .. door .. "] the next midnight pays one day", paidSince(mark), ONE_DAY)
end

-- C: a long stretch off; development clamps to 24 hours and to 7 days, a fortune either way
world(HOURLY)
hours(1)
DOORS.console(false)
local mark = #W.paid
hours(30)
DOORS.console(true)
frame()
hours(1)
T.eq("C1 [hourly] 30 hours off, then on: one interval, not the clamp of 24", paidSince(mark), ONE_HOUR)
world(DAILY)
days(1)
DOORS.console(false)
mark = #W.paid
days(10)
DOORS.console(true)
frame()
days(1)
T.eq("C2 [daily] 10 days off, then on: one day, not the clamp of 7", paidSince(mark), ONE_DAY)

-- D: save and load. The markers go to disk while income is off; a later world loads them.
local h = world(HOURLY)
hours(1)
DOORS.console(false)
hours(5)
local state = h.mgr.incomeSystem:saveState()
local oldDay, oldMono = state.lastDay, state.lastMonotonicDay
local h2 = W.newHost({ payMode = HOURLY, enabled = false })
W.asHost()
F282Env.setEnvironmentTime(h2.env, oldMono + 2, oldDay + 2, 14 * 3600000 + 1, 3)
h2.mgr.incomeSystem:loadState(state)
mark = #W.paid
frame()                               -- polls while still off
T.eq("D1 [load] still off after the load: nothing paid", paidSince(mark), "0:0")
DOORS.console(true)
frame()
T.eq("D2 [load] on after the load: the stale markers pay no catch-up", paidSince(mark), "0:0")
hours(1)
T.eq("D3 [load] the next hour pays one interval", paidSince(mark), ONE_HOUR)

-- E: edges
world(HOURLY)
mark = #W.paid
hours(3)
T.eq("E1 never switched off: three hours pay three times, as before", paidSince(mark):match("^%d+"), "6")

world(HOURLY)
hours(1)
for cycle = 1, 2 do
    DOORS.console(false)
    hours(3)
    DOORS.console(true)
    frame()
end
mark = #W.paid
hours(1)
T.eq("E2 two off and on cycles: the next hour pays one interval", paidSince(mark), ONE_HOUR)

world(HOURLY)
hours(1)
DOORS.console(false)
DOORS.console(true)
mark = #W.paid
frame()
hours(1)
T.eq("E3 off and on with no poll between: one interval at the next hour, nothing lost", paidSince(mark), ONE_HOUR)

world(HOURLY)
hours(1)
DOORS.console(false)
frame()
DOORS.console(true)
mark = #W.paid
frame()
T.eq("E4 off for a poll and on again with the clock still: nothing paid", paidSince(mark), "0:0")
hours(1)
T.eq("E5 and the next hour pays once", paidSince(mark), ONE_HOUR)

-- the first poll after on moves every marker to the clock
local h5 = world(HOURLY)
hours(1)
DOORS.console(false)
hours(4)
DOORS.console(true)
frame()
local sys = h5.mgr.incomeSystem
T.eq("E6 hour marker is the clock", sys.lastHour, h5.env.currentHour)
T.eq("E7 day marker is the clock", sys.lastDay, h5.env.currentDay)
T.eq("E8 monotonic marker is the clock", sys.lastMonotonicDay, h5.env.currentMonotonicDay)
T.eq("E9 the flag is cleared", sys._wasDisabled, false)

-- a world that loads with income off and is never switched on stays quiet
world(HOURLY)
DOORS.console(false)
mark = #W.paid
hours(30)
T.eq("E10 off for 30 hours: nothing paid", paidSince(mark), "0:0")

-- an IncomeSystem that was never initialized pays nothing (its markers are -1, not a clock)
do
    local h6 = world(HOURLY)
    W.asHost()
    local fresh = IncomeSystem.new(h6.mgr.settings)
    mark = #W.paid
    F282Env.tick(h6.env, HOUR)
    fresh:update(16)
    T.eq("E11 a system never initialized pays nothing while on", paidSince(mark), "0:0")
    h6.mgr.settings.enabled = false
    fresh:update(16)
    h6.mgr.settings.enabled = true
    F282Env.tick(h6.env, HOUR)
    fresh:update(16)
    T.eq("E12 and nothing after an off and on either", paidSince(mark), "0:0")
end
