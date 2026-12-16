#!/usr/bin/env python3
"""Mutation battery for the IM-A2 clock contract. Each mutant edits one file, runs the suite,
and is KILLED when im_a2_clock_contract_test.lua fails. Anchors must apply exactly once."""
import subprocess, sys, pathlib
ROOT = pathlib.Path(__file__).resolve().parents[2]
UI, LOAN = ROOT / "src/ui/IncomeReportDialog.lua", ROOT / "src/EmergencyLoan.lua"
M = [
 (UI, "note never shown", 'view.costLockReason ~= "NO_TIME_GUARD" then return "" end', 'true then return "" end'),
 (UI, "note for every reason", 'view.costLockReason ~= "NO_TIME_GUARD" then return "" end', 'view.costLockReason == nil then return "" end'),
 (UI, "note for the opt-in lock only", 'view.costLockReason ~= "NO_TIME_GUARD" then return "" end', 'view.costLockReason ~= "COST_LOCKED" then return "" end'),
 (UI, "wrong key", 'local key = "im_loan_cost_no_timeguard"', 'local key = "im_loan_none"'),
 (UI, "raw key shown", 'if text == nil or text == key then return "" end\n    return "   (" ..', 'return "   (" ..'),
 (UI, "no hasText guard", 'if g_i18n.hasText ~= nil and not g_i18n:hasText(key) then return "" end\n    local text = g_i18n:getText(key)\n    if text == nil or text == key then return "" end\n    return "   ("', 'local text = g_i18n:getText(key)\n    return "   ("'),
 (UI, "no nil i18n guard", 'if g_i18n == nil then return "" end\n    if g_i18n.hasText', 'if g_i18n.hasText'),
 (UI, "no table guard", 'if type(view) ~= "table" or view.costLockReason', 'if view.costLockReason'),
 (UI, "line drops the note", 'ratePct,\n            IncomeReportDialog.costNoteText(view)))', 'ratePct, ""))'),
 (UI, "note before the rate", '.1f%%/mo%s",', '.1f%%/mo",'),
 (LOAN, "interest per day of month", "local grown = outstanding * ((1.0 + rate) ^ n - 1.0)", "local grown = outstanding * ((1.0 + rate) ^ n - 1.0) * ((g_currentMission and g_currentMission.environment and g_currentMission.environment.daysPerPeriod) or 1)"),
 (LOAN, "accrues without Time Guard", "if getTimeGuard() == nil then return false end\n    return self:isReleasedByGate()", "return self:isReleasedByGate()"),
 (LOAN, "cadence day", 'cadence           = "month"', 'cadence           = "day"'),
 (LOAN, "flow class usage", 'flowClass         = "calendar"', 'flowClass         = "usage"'),
 (LOAN, "lock reason order swapped", 'if not self:isReleasedByGate() then return "COST_LOCKED" end\n    if getTimeGuard() == nil then return "NO_TIME_GUARD" end', 'if getTimeGuard() == nil then return "NO_TIME_GUARD" end\n    if not self:isReleasedByGate() then return "COST_LOCKED" end'),
 (LOAN, "reason lost", 'if getTimeGuard() == nil then return "NO_TIME_GUARD" end\n    return nil', 'if getTimeGuard() == nil then return "COST_LOCKED" end\n    return nil'),
 (LOAN, "simple not compound", "(1.0 + rate) ^ n - 1.0", "rate * n"),
]
def run():
    return subprocess.run(["node", "run-tests.mjs"], cwd=ROOT / "tools/test", capture_output=True, text=True).stdout
base = run().count("im_a2_clock_contract_test.lua (23 passed, 0 failed)") == 1
assert base, "the bar must pass unmutated"
killed = 0
for f, name, a, b in M:
    orig = f.read_text()
    n = orig.count(a)
    if n != 1: print(f"ANCHOR FAIL ({n}x): {name}"); sys.exit(2)
    try:
        f.write_text(orig.replace(a, b))
        ok = "im_a2_clock_contract_test.lua (23 passed, 0 failed)" not in run()
    finally:
        f.write_text(orig)
    print(("KILLED  " if ok else "SURVIVED"), name); killed += ok
print(f"{killed}/{len(M)} killed"); sys.exit(0 if killed == len(M) else 1)
