-- IM111-farm_deleted_drops_loan_test.lua - a deleted farm takes its emergency loan with it
-- (issue 111): the game frees the farm id and gives the lowest free id to the next new
-- farm, which used to inherit the debt and lose a share of every payout to it.
--
-- Driven from production's own entry points: the REAL src/main.lua hooks build the manager
-- (Mission00.load) and finish the load (Mission00.loadMission00Finished -> onMissionLoaded ->
-- loadEmergencyDebt, which reads the debt file the REAL career save wrote); a farm is deleted
-- the engine's way (FarmManager:destroyFarm: out of the farm list first, then FARM_DELETED is
-- published through the message center). Nothing calls onFarmDeleted, dropMissingFarms or a
-- subscribe function directly, and nothing pre-populates a debt the code under test is
-- supposed to drop: the loans are granted by the real EmergencyLoan:grant.
--
-- Test-side substitutions, all engine or timer: the message center, the farm manager and the
-- Time Guard stand-in (im111_world.lua), the XML files (im113_engine_model.lua), the income
-- timer (the loan reads only its settings) and the SettingsHub bridge.
--
--!load: tools/test/lua/im113_engine_model.lua, tools/test/lua/im111_world.lua, src/ReleaseGate.lua, src/settings/SettingsManager.lua, src/settings/Settings.lua, src/EmergencyLoan.lua, src/EmergencyLoanDebtStorage.lua, src/IncomeManager.lua, src/main.lua

local E = Im113Engine
local PREFIX = EmergencyLoan.ACCRUAL_ID_PREFIX

IncomeSystem = { new = function(settings)
    return { settings = settings, lastHour = 0, lastDay = 0, lastMonotonicDay = 0,
             initialize = function() end, loadState = function() end }
end }
IncomeSettingsHubBridge = { register = function() end }

local moved = {}
local mission = {
    missionInfo = { savegameDirectory = "savegame1" },
    environment = { currentYear = 1, currentPeriod = 3, currentMonotonicDay = 1 },
    getIsServer = function() return true end,
    getIsClient = function() return false end,
    addMoney = function(_, amount, farmId) moved[#moved + 1] = { farmId = farmId, amount = amount } end,
}
g_currentMission = mission
g_server = {}
g_client = nil
MoneyType = MoneyType or { OTHER = 1 }

local fm, tg, loan

--- One session start, the way the game does it: the load hook, then the finished hook.
local function startSession(farmIds, withFarmManager)
    g_messageCenter.subscribers = {}
    tg = Im111World.newTimeGuard()
    g_timeGuard = tg
    fm = Im111World.newFarmManager(farmIds)
    g_farmManager = withFarmManager == false and nil or fm
    Mission00.load(mission)
    Mission00.loadMission00Finished(mission)
    loan = g_IncomeManager.emergencyLoan
    return g_IncomeManager
end

local function subscribers()
    return #(g_messageCenter.subscribers[MessageType.FARM_DELETED] or {})
end

-- ── SESSION 1: three farms, two with a loan ──────────────────────────────────
local im = startSession({ 1, 2, 3 })
T.eq("IM111 A0 the manager subscribed to FARM_DELETED once", subscribers(), 1)
T.eq("IM111 A1 farm 3 borrows", select(1, loan:grant(3, 5000)), true)
T.eq("IM111 A2 farm 1 borrows", select(1, loan:grant(1, 2000)), true)
T.eq("IM111 A3 farm 3 owes its loan", loan:getOutstanding(3), 5000)

-- ── GROUP B: a message for a farm that is still in the game is not a deletion ─
g_messageCenter:publish(MessageType.FARM_DELETED, 1)
T.eq("IM111 B1 the debt of a farm still in the game stays", loan:getOutstanding(1), 2000)
T.ok("IM111 B2 and stays active", loan.debts[1] ~= nil and loan.debts[1].active == true)

-- ── GROUP C: farm 3 is deleted the engine's way ──────────────────────────────
fm:destroyFarm(3)
T.eq("IM111 C1 the deleted farm's record is gone", loan.debts[3], nil)
T.eq("IM111 C2 it owes nothing", loan:getOutstanding(3), 0)
T.ok("IM111 C3 its interest accrual is dropped", tg:wasUnregistered(PREFIX .. "3"))
T.eq("IM111 C4 farm 1's loan is untouched", loan:getOutstanding(1), 2000)
T.ok("IM111 C5 farm 1's accrual is kept", not tg:wasUnregistered(PREFIX .. "1"))

-- ── GROUP D: the next new farm takes the freed id and starts clean ───────────
local newFarm = fm:createFarm()
T.eq("IM111 D1 the new farm takes the id of the deleted one", newFarm.farmId, 3)
moved = {}
T.eq("IM111 D2 a payout of the new farm repays nothing", loan:applyRepayment(3, 1000), 0)
T.eq("IM111 D3 and no money is taken from it", #moved, 0)
local deductedFarm1 = loan:applyRepayment(1, 1000)
T.ok("IM111 D4 control: a payout of farm 1 still repays its loan", deductedFarm1 > 0)
T.eq("IM111 D5 the new farm's first loan is a first draw", select(1, loan:grant(3, 4000)), true)
T.eq("IM111 D6 with a draw count of 1", loan.debts[3].drawCount, 1)
T.eq("IM111 D7 and a revision of 1", loan.debts[3].revision, 1)

-- ── GROUP E: a message for a farm that never had a loan changes nothing ──────
local okMsg = pcall(g_messageCenter.publish, g_messageCenter, MessageType.FARM_DELETED, 7)
T.ok("IM111 E1 a message for a farm with no loan does not error", okMsg)
T.eq("IM111 E2 and no loan is dropped", loan:getOutstanding(3), 4000)

-- ── GROUP F: leaving the game unsubscribes ───────────────────────────────────
-- Save first, as a game does, so the next session has the debts of farms 1 and 3 on disk.
E.save(mission.missionInfo, "savegame2")
T.ok("IM111 F0 the career save wrote the debt file", E.disk["savegame2/FS25_IncomeMod_emergencyDebt.xml"] ~= nil)
FSBaseMission.delete(mission)
T.eq("IM111 F1 the manager is gone", g_IncomeManager, nil)
T.eq("IM111 F2 and it no longer listens", subscribers(), 0)

-- ── GROUP G: farm 3 is deleted while the mod is absent ───────────────────────
fm:destroyFarm(3)
startSession({ 1, 2 })
T.ok("IM111 G1 farm 1's loan is restored from the file", loan.debts[1] ~= nil and loan:getOutstanding(1) > 0)
T.eq("IM111 G2 the loan of the farm that is not in the game is dropped", loan.debts[3], nil)
T.ok("IM111 G3 its accrual is not registered", not (function()
    for _, id in ipairs(tg.registered) do if id == PREFIX .. "3" then return true end end
    return false
end)())
T.ok("IM111 G4 farm 1's accrual is registered again", (function()
    for _, id in ipairs(tg.registered) do if id == PREFIX .. "1" then return true end end
    return false
end)())

T.ok("IM111 G5 and it is told to drop any accrual it holds for that farm", tg:wasUnregistered(PREFIX .. "3"))

-- ── GROUP H: a debt is never dropped on a guess ──────────────────────────────
E.save(mission.missionInfo, "savegame3")
FSBaseMission.delete(mission)
startSession({}, true)
T.ok("IM111 H1 an empty farm list drops nothing", loan.debts[1] ~= nil and loan:getOutstanding(1) > 0)
FSBaseMission.delete(mission)
local okH2 = pcall(startSession, { 1, 2 }, false)
T.ok("IM111 H2 a session without a farm manager starts", okH2)
T.ok("IM111 H3 and drops nothing", okH2 and loan.debts[1] ~= nil and loan:getOutstanding(1) > 0)
