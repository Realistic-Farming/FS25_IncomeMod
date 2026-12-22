# IM-113 mutation battery: the settings and the payment timer are written in the career save
# (src/main.lua: the FSCareerMissionInfo.saveToXMLFile hook) and not on the way out
# (src/IncomeManager.lua: delete). Rows live in tools/test/lua/IM113-career_save_writes_state_test.lua.
#
# TARGETED: the lines this PR changes. Targeted runs only: the mutant runs SELECTED, the one bench
# that drives the real main.lua. This repo's runner has no selection, so the script writes a filtered
# copy of run-tests.mjs beside it for the run and deletes it after. Run ONE mutant per call, in the
# foreground, and check free memory by hand right before each (1 GB or more).
#
# The edit is proved to LAND (exact occurrence count) and the restore is proved by a hash. KILLED*
# means killed only by a Lua error: a weak kill, a failure.
#
# NOT RUN, and why: comments.
#
# Usage (from the repo root):
#        py tools/test/mutate_im113.py <id>        one mutant (prefix match must be unique)
#        py tools/test/mutate_im113.py --check     every anchor matches its count; runs nothing
#        py tools/test/mutate_im113.py --baseline  the selected tests, unmutated
#        py tools/test/mutate_im113.py --list
import hashlib, os, re, subprocess, sys

try:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
except Exception:
    pass

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
def p(rel): return os.path.join(ROOT, rel)

MAIN = "src/main.lua"
MGR = "src/IncomeManager.lua"

SELECTED = [
    "IM113-career_save_writes_state_test.lua",
]
FILTER_FROM = 'const testFiles = readdirSync(LUA_DIR).filter((f) => f.endsWith("_test.lua")).sort();'
FILTER_TO = ('const testFiles = readdirSync(LUA_DIR).filter((f) => f.endsWith("_test.lua") && '
             'process.env.MUTATE_SELECTED.split(",").includes(f)).sort();')

HOOK_BODY = ("        im:save()\n"
             "        if im.incomeHUD then im.incomeHUD:saveLayout() end\n"
             "        im:saveEmergencyDebt(missionInfo)\n"
             "    end\n"
             "end)\n")

MUTATIONS = [
 ("M01-dead-hook", MAIN,
  [(HOOK_BODY,
    "        im:saveEmergencyDebt(missionInfo)\n    end\nend)\n"
    "Mission00.saveToXMLFile = Utils.appendedFunction(Mission00.saveToXMLFile, function(mission, xmlFilename)\n"
    "    if im then im:save() end\nend)\n", 1)],
  "the settings and the timer are saved by a hook on a function the game does not have (the old code)"),
 ("M02-no-settings-save", MAIN,
  [("        im:save()\n        if im.incomeHUD", "        if im.incomeHUD", 1)],
  "the career save no longer writes the settings and the timer"),
 ("M03-no-hud-layout", MAIN,
  [("        if im.incomeHUD then im.incomeHUD:saveLayout() end\n        im:saveEmergencyDebt", "        im:saveEmergencyDebt", 1)],
  "the career save no longer saves the HUD layout"),
 ("M04-no-debt-save", MAIN,
  [("        im:saveEmergencyDebt(missionInfo)\n    end\nend)\n", "    end\nend)\n", 1)],
  "the career save no longer writes the emergency debt"),
 ("M05-save-once", MAIN,
  [("        im:save()\n        if im.incomeHUD", "        if not im._careerSaved then im._careerSaved = true im:save() end\n        if im.incomeHUD", 1)],
  "only the first save of a session writes the settings and the timer"),
 ("M06-no-manager-guard", MAIN,
  [("function(missionInfo)\n    if im then\n        im:save()", "function(missionInfo)\n    if true then\n        im:save()", 1)],
  "the career save hook runs without the guard for a missing manager"),
 ("M07-quit-write-back", MGR,
  [("    Logging.info(\"Income Mod: Shut down cleanly\")\n", "    self:save()\n    Logging.info(\"Income Mod: Shut down cleanly\")\n", 1)],
  "the manager writes the settings and the timer on the way out again (the old code)"),
 ("M08-quit-write-in-unload", MAIN,
  [("    if im ~= nil then\n        im:delete()", "    if im ~= nil then\n        im:save()\n        im:delete()", 1)],
  "the mission unload writes the settings and the timer before it deletes the manager"),
 ("M09-timer-not-saved", MGR,
  [("    if self.incomeSystem and self.settingsManager then\n        self.settingsManager:saveTimerState(", "    if false and self.incomeSystem and self.settingsManager then\n        self.settingsManager:saveTimerState(", 1)],
  "the manager's save skips the payment timer"),
 ("M10-settings-not-saved", MGR,
  [("    if self.settings then\n        self.settings:save()", "    if false and self.settings then\n        self.settings:save()", 1)],
  "the manager's save skips the settings"),
]


def sha(b): return hashlib.sha256(b).hexdigest()


def read(rel):
    with open(p(rel), "rb") as f: return f.read()


def anchors(rel, edits):
    data = read(rel)
    crlf = b"\r\n" in data
    out = []
    for old, new, want in edits:
        o = old.encode("utf-8")
        n = new.encode("utf-8")
        if crlf:
            o = o.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
            n = n.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
        out.append((o, n, want, data.count(o)))
    return data, out


def run_suite():
    here = os.path.join(ROOT, "tools", "test")
    runner = open(os.path.join(here, "run-tests.mjs"), encoding="utf-8").read()
    if runner.count(FILTER_FROM) != 1:
        raise SystemExit("run-tests.mjs changed: the selection anchor is not found once")
    sel = os.path.join(here, "_mutate_selected_runner.mjs")
    with open(sel, "w", encoding="utf-8", newline="\n") as f:
        f.write(runner.replace(FILTER_FROM, FILTER_TO))
    try:
        env = dict(os.environ, MUTATE_SELECTED=",".join(SELECTED))
        r = subprocess.run(["node", "_mutate_selected_runner.mjs"], cwd=here, env=env,
                           capture_output=True, text=True, encoding="utf-8", errors="replace")
    finally:
        os.remove(sel)
    out = r.stdout + r.stderr
    strip = lambda l: (re.sub(r"\x1b\[[0-9;]*m", "", l).strip().encode("ascii", "replace").decode("ascii"))
    lines = [strip(l) for l in out.splitlines()]
    fails = [l for l in lines if l.startswith("FAIL ") or "Lua error" in l or "crashed" in l]
    return r.returncode, fails, out


def main(argv):
    if not argv or argv[0] == "--list":
        for mid, rel, _, why in MUTATIONS: print(f"{mid:30s} {rel}  {why}")
        return 0
    if argv[0] == "--check":
        bad = 0
        for mid, rel, edits, _ in MUTATIONS:
            _, found = anchors(rel, edits)
            for i, (_, _, want, got) in enumerate(found):
                if got != want:
                    bad += 1
                    print(f"ANCHOR {mid} edit {i + 1}: want {want}, found {got}")
        print(f"{len(MUTATIONS)} mutants, {bad} bad anchor(s)")
        return 1 if bad else 0
    if argv[0] == "--baseline":
        rc, fails, out = run_suite()
        tail = [l for l in out.strip().splitlines() if l.strip()]
        print(re.sub(r"\x1b\[[0-9;]*m", "", tail[-1]) if tail else "(no output)")
        return rc
    picked = [m for m in MUTATIONS if m[0].startswith(argv[0])]
    if len(picked) != 1:
        print(f"'{argv[0]}' matches {len(picked)} mutants; name exactly one")
        return 2
    mid, rel, edits, why = picked[0]
    data, found = anchors(rel, edits)
    for i, (_, _, want, got) in enumerate(found):
        if got != want:
            print(f"{mid}: ANCHOR edit {i + 1} want {want}, found {got}; nothing changed")
            return 2
    before = sha(data)
    mutated = data
    for o, n, _, _ in found: mutated = mutated.replace(o, n)
    if mutated == data:
        print(f"{mid}: the edit changed nothing; not run")
        return 2
    try:
        with open(p(rel), "wb") as f: f.write(mutated)
        rc, fails, _ = run_suite()
    finally:
        with open(p(rel), "wb") as f: f.write(data)
    after = sha(read(rel))
    if after != before:
        print(f"{mid}: RESTORE FAILED ({before[:12]} -> {after[:12]})")
        return 3
    assertion = [f for f in fails if "Lua error" not in f and "crashed" not in f and not f.startswith("FAIL -")]
    verdict = "SURVIVED" if rc == 0 else ("KILLED" if assertion else "KILLED*")
    print(f"{mid}: {verdict}  ({why}); restored {before[:12]}")
    shown = assertion + [f for f in fails if f not in assertion]
    for f in shown[:6]: print("    " + f[:200])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
