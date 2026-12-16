-- im_a2_clock_contract_test.lua - IM-A2 clock contract (suite theme 1).
--
-- Rows A pin what is already true: the loan rate is a per game month rate, and a game
-- month is 1/12 of a game year at any days per month, so a debt grows the same over a
-- game year at 1, 3, 15 and 28 days per month. Rows B are the change: without Time Guard
-- the loan charges nothing, and the report band now says so.
--
--!load: src/settings/SettingsManager.lua, src/settings/Settings.lua, src/ReleaseGate.lua, src/EmergencyLoan.lua, src/ui/IncomeReportDialog.lua

local NORMAL, HARD = Settings.DIFFICULTY_NORMAL, Settings.DIFFICULTY_HARD
local function newLoan(diff)
    local loan = EmergencyLoan.new()
    loan.settings = { difficulty = diff }
    loan.incomeSystem = { settings = { enabled = false, getPaymentAmount = function() return 0 end } }
    return loan
end
g_server = {}
g_timeGuard = {}
ReleaseGate.isReleased = function(_id, optIn) return optIn == true end
ReleaseGate.liveOptIn = function() return true end

-- A: twelve monthly settles at any days per month give one game year of interest.
for _, d in ipairs({ 1, 3, 15, 28 }) do
    g_currentMission = { environment = { daysPerPeriod = d } }
    local loan = newLoan(NORMAL)
    loan.debts[1] = { principal = 10000, accruedInterest = 0, drawCount = 1, active = true }
    for _ = 1, 12 do loan:onInterestSettle(1, { boundariesCrossed = 1 }) end
    T.near(string.format("IMA2 A%d one game year at %d days per month: 1.08^12", d, d),
        loan:getOutstanding(1), 10000 * 1.08 ^ 12, 1e-6)
end
do
    local batch = newLoan(NORMAL)
    batch.debts[1] = { principal = 10000, accruedInterest = 0, drawCount = 1, active = true }
    batch:onInterestSettle(1, { boundariesCrossed = 12 })
    T.near("IMA2 A4b twelve months crossed in one jump compound the same", batch:getOutstanding(1), 10000 * 1.08 ^ 12, 1e-6)
end
T.near("IMA2 A5 the annual equivalent of 8% a month is 151.8%", 1.08 ^ 12 - 1, 1.5181703, 1e-6)
T.near("IMA2 A6 the annual equivalent of 15% a month is 435.0%", 1.15 ^ 12 - 1, 4.3503, 1e-3)

-- A7: the loan registers on Time Guard's MONTH cadence as a calendar flow (the real clock switch).
do
    local spec, id
    g_timeGuard = { registerAccrual = function(_self, i, sp) id, spec = i, sp; return true end }
    local l = newLoan(NORMAL)
    T.ok("IMA2 A7 registration succeeds", l:registerInterestAccrual(3))
    T.eq("IMA2 A8 cadence is month", spec and spec.cadence, "month")
    T.eq("IMA2 A9 flow class is calendar", spec and spec.flowClass, "calendar")
    T.eq("IMA2 A10 the first month is skipped", spec and spec.firstPeriodPolicy, "skip")
    g_timeGuard = nil
end

-- B: without Time Guard nothing accrues (the mod's stated behaviour) and the band says so.
g_timeGuard = nil
g_currentMission = nil
local loan = newLoan(NORMAL)
loan.debts[1] = { principal = 10000, accruedInterest = 0, drawCount = 1, active = true }
loan:onInterestSettle(1, { boundariesCrossed = 12 })
T.eq("IMA2 B1 no Time Guard: twelve months add no interest", loan:getOutstanding(1), 10000)
T.eq("IMA2 B2 opted in, no Time Guard: the reason is NO_TIME_GUARD", loan:costLockReason(), "NO_TIME_GUARD")
ReleaseGate.liveOptIn = function() return false end
T.eq("IMA2 B2b opted out: the reason is the lock, not Time Guard (installing it would not start interest)", loan:costLockReason(), "COST_LOCKED")
ReleaseGate.liveOptIn = function() return true end
g_timeGuard = {}
T.eq("IMA2 B2c opted in with Time Guard: no reason", loan:costLockReason(), nil)
g_timeGuard = nil

local EN = { im_loan_cost_no_timeguard = "no new interest is charged: Time Guard is not installed",
    im_loan_outstanding = "Outstanding", im_loan_principal = "Principal", im_loan_interest = "Interest" }
g_i18n = { getText = function(_s, k) return EN[k] or k end, hasText = function(_s, k) return EN[k] ~= nil end }
T.eq("IMA2 B3 the note is shown for NO_TIME_GUARD",
    IncomeReportDialog.costNoteText({ costLockReason = "NO_TIME_GUARD" }),
    "   (no new interest is charged: Time Guard is not installed)")
T.eq("IMA2 B4 no note for the opt-in lock", IncomeReportDialog.costNoteText({ costLockReason = "COST_LOCKED" }), "")
T.eq("IMA2 B5 no note when cost is ready", IncomeReportDialog.costNoteText({ costLockReason = nil }), "")
T.eq("IMA2 B6 no note for a nil view", IncomeReportDialog.costNoteText(nil), "")
g_i18n = { getText = function(_s, k) return k end, hasText = function() return false end }
T.eq("IMA2 B7 a missing string shows no note, never the raw key", IncomeReportDialog.costNoteText({ costLockReason = "NO_TIME_GUARD" }), "")
g_i18n = { getText = function(_s, k) return k end }
T.eq("IMA2 B7b no hasText and an echoed key shows no note", IncomeReportDialog.costNoteText({ costLockReason = "NO_TIME_GUARD" }), "")
g_i18n = nil
T.eq("IMA2 B8 no i18n shows no note", IncomeReportDialog.costNoteText({ costLockReason = "NO_TIME_GUARD" }), "")

-- B9: the real band line carries the note beside the debt.
g_i18n = { getText = function(_s, k) return EN[k] or k end, hasText = function(_s, k) return EN[k] ~= nil end }
local status
local dlg = setmetatable({ loanStatusText = { setText = function(_, t) status = t end } }, { __index = IncomeReportDialog })
dlg.formatLoanMoney = function(_, v) return tostring(v) end
dlg.updateForecastLines = function() end
g_IncomeManager = { getEmergencyLoanView = function()
    return { outstanding = 10500, principal = 10000, accruedInterest = 500, effectiveMonthlyRate = 0,
        costLockReason = "NO_TIME_GUARD", canBorrow = false, canRepay = false } end }
dlg:updateLoanSection()
T.ok("IMA2 B9 the band line names the missing Time Guard", status ~= nil and status:find("Time Guard is not installed", 1, true) ~= nil, tostring(status))
g_IncomeManager, g_i18n, g_server = nil, nil, nil
