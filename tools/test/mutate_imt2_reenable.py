# IncomeMod IM-T2 mutation battery: turning income on again pays no catch-up.
# The bar is IM-T2-reenable_test.lua. A mutant is KILLED when that file reports a failure
# or a Lua error. Failures elsewhere in the suite (MAINT-171 on a base without its fix)
# are ignored: only this bar counts. Every anchor must match exactly once.
# RUN IT ALONE: a battery edits src/IncomeSystem.lua in place and restores it.
# Usage: python3 tools/test/mutate_imt2_reenable.py [id-prefix ...]
import os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SYS = os.path.join(ROOT, "src", "IncomeSystem.lua")

FLAG_SET = "        self._wasDisabled = true\n        return\n"
BLOCK = """        self._wasDisabled = false
        local env = g_currentMission.environment
        self:rebaseForScheduleChange(env, "Income enabled again")
"""
MUTATIONS = [
 ("M01-rebase-removed", [(BLOCK, "        self._wasDisabled = false\n", 1)]),
 ("M02-flag-never-set", [(FLAG_SET, "        return\n", 1)]),
 ("M03-flag-never-cleared", [("        self._wasDisabled = false\n        local env", "        local env", 1)]),
 ("M04-rebase-every-enabled-poll", [("    if self._wasDisabled then\n", "    if true then\n", 1)]),
 ("M05-flag-inverted", [("    if self._wasDisabled then\n", "    if not self._wasDisabled then\n", 1)]),
 ("M08-hour-marker-not-rebased", [("    self.lastHour         = env.currentHour\n    self.lastDay          = env.currentDay\n    self.lastMonotonicDay = env.currentMonotonicDay or -1\nend", "    self.lastDay          = env.currentDay\n    self.lastMonotonicDay = env.currentMonotonicDay or -1\nend", 1)]),
 ("M09-day-marker-not-rebased", [("    self.lastHour         = env.currentHour\n    self.lastDay          = env.currentDay\n    self.lastMonotonicDay = env.currentMonotonicDay or -1\nend", "    self.lastHour         = env.currentHour\n    self.lastMonotonicDay = env.currentMonotonicDay or -1\nend", 1)]),
 ("M10-monotonic-marker-not-rebased", [("    self.lastHour         = env.currentHour\n    self.lastDay          = env.currentDay\n    self.lastMonotonicDay = env.currentMonotonicDay or -1\nend", "    self.lastHour         = env.currentHour\n    self.lastDay          = env.currentDay\nend", 1)]),
 ("M11-flag-set-only-when-enabled", [("    if not self.settings.enabled then\n        self._wasDisabled = true", "    if self.settings.enabled then\n        self._wasDisabled = true", 1)]),
 ("M12-flag-set-only-in-hourly-mode", [(FLAG_SET, "        self._wasDisabled = self.settings.payMode == Settings.PAY_MODE_HOURLY\n        return\n", 1)]),
 ("M13-isInitialized-guard-removed", [("    if not self.isInitialized then\n        return\n    end\n\n    -- IM-T2", "    -- IM-T2", 1)]),
 ("M14-flag-set-only-while-enabled", [("    if not self.settings.enabled then\n        self._wasDisabled = true\n        return\n    end\n", "    if not self.settings.enabled then\n        return\n    end\n    self._wasDisabled = true\n", 1)]),
]

def run():
    r = subprocess.run(["node", "tools/test/run-tests.mjs"], cwd=ROOT, capture_output=True, text=True)
    out = r.stdout + r.stderr
    lines = [l for l in out.splitlines() if "IM-T2-reenable_test.lua" in l]
    return out, lines

out, lines = run()
if not lines or not lines[0].lstrip().startswith("✓"):
    print("BASELINE: IM-T2 bar is not green:", lines); sys.exit(2)
print("baseline green:", lines[0].strip())
only = sys.argv[1:]
killed, survived, bad = [], [], []
orig = open(SYS, "rb").read()
for mid, edits in MUTATIONS:
    if only and not any(mid.startswith(o) for o in only): continue
    m = orig
    ok = True
    for old, new, want in edits:
        n = m.count(old.encode())
        if n != want:
            print("  !! %s: anchor matched %dx, expected %d" % (mid, n, want)); bad.append(mid); ok = False; break
        m = m.replace(old.encode(), new.encode(), want)
    if not ok: continue
    open(SYS, "wb").write(m)
    try:
        out, lines = run()
    finally:
        open(SYS, "wb").write(orig)
    dead = (not lines) or (not lines[0].lstrip().startswith("\u2713"))
    (killed if dead else survived).append(mid)
    print("  %s %s  %s" % ("KILLED  " if dead else "SURVIVED", mid, (lines[0].strip() if lines else "no line")))
assert open(SYS, "rb").read() == orig
print("killed %d survived %d bad anchors %d" % (len(killed), len(survived), len(bad)))
sys.exit(1 if survived or bad else 0)
