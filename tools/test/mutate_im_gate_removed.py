#!/usr/bin/env python3
"""Mutation battery for the removed release gate. Each mutant puts one piece of the gate or its
Experimental Systems switch back (or breaks the always-on behaviour that replaced it), runs the
whole suite, and is KILLED when a named row fails. KILLED* means only a Lua error killed it
(a weak kill, counted as a failure). The file is restored byte for byte and the restore is
proved by sha256. Anchors are written with LF; in a CRLF file they match as CRLF and must
apply exactly once.

Rows live in IM-release_gate_removed_test.lua, IM6-A-host_authority_test.lua,
IM6-contract_test.lua and MAINT-171-moddesc_encoding_test.lua.

Run it alone, from the repo root:   py tools/test/mutate_im_gate_removed.py [name-prefix ...]
"""
import hashlib, pathlib, re, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
LOAN = "src/EmergencyLoan.lua"
SM = "src/settings/SettingsManager.lua"
ST = "src/settings/Settings.lua"
HB = "src/settings/SettingsHubBridge.lua"
GUI = "src/settings/SettingsGUI.lua"
SCH = "src/IncomeSchedule.lua"
MD = "modDesc.xml"

HUB_DEBUG = '        { id = "debugMode",         type = "bool", default = s.debugMode,         adminOnly = false, label = "Debug Mode" },\n'
CMD_INCOME = '    addConsoleCommand("income",                  "Show all income commands",                            "consoleCommandHelp",             self)\n'
RESET_DEBUG = '    { key = "debugMode",           value = false },\n'
SHOW_HUD_SAVE = '        xml:setBool(t .. ".showHUD",           settingsObject.showHUD)\n'

M = [
 (LOAN, "N01-cost-never-ready", "    return getTimeGuard() ~= nil\n", "    return false\n",
  "the interest never settles, with Time Guard or without"),
 (LOAN, "N02-cost-ignores-time-guard", "    return getTimeGuard() ~= nil\n", "    return true\n",
  "the interest settles with no Time Guard"),
 (LOAN, "N03-reason-always-time-guard", 'if getTimeGuard() == nil then return "NO_TIME_GUARD" end\n    return nil', 'return "NO_TIME_GUARD"',
  "the cost reason names Time Guard even when it is there"),
 (SM, "N04-load-reads-the-old-switch",
  "            -- A save made before the release gate was removed may still hold <experimentalSystems>:\n",
  '            settingsObject.experimentalSystems = xml:getBool(t .. ".experimentalSystems", false)\n'
  "            -- A save made before the release gate was removed may still hold <experimentalSystems>:\n",
  "an older save's switch is read back into the settings"),
 (SM, "N05-save-writes-a-switch", SHOW_HUD_SAVE, SHOW_HUD_SAVE + '        xml:setBool(t .. ".experimentalSystems", true)\n',
  "the next save still writes the switch"),
 (SM, "N06-default-config-has-the-field", "    showHUD           = true,\n}\n", "    showHUD           = true,\n    experimentalSystems = false,\n}\n",
  "the default config carries the switch"),
 (SM, "N07-no-file-defaults-set-the-field", "    settingsObject.showHUD           = d.showHUD\n",
  "    settingsObject.showHUD           = d.showHUD\n    settingsObject.experimentalSystems = false\n",
  "a fresh save gets the switch"),
 (ST, "N08-allows-experimental-back",
  "-- =========================================================\n-- Load / Save / Validate",
  "function Settings:allowsExperimentalSystems() return false end\n\n-- =========================================================\n-- Load / Save / Validate",
  "the settings predicate is back"),
 (ST, "N09-reset-sets-the-field", "    self.showHUD           = true\n\n    if saveImmediately then",
  "    self.showHUD           = true\n    self.experimentalSystems = false\n\n    if saveImmediately then",
  "a Reset writes the switch"),
 (HB, "N10-hub-row-back", HUB_DEBUG,
  HUB_DEBUG + '        { id = "experimentalSystems", type = "bool", default = false, adminOnly = true, label = "Experimental Systems" },\n',
  "the SettingsHub row is back"),
 (GUI, "N11-console-command-back", CMD_INCOME,
  '    addConsoleCommand("IncomeSetExperimental", "x", "consoleCommandHelp", self)\n' + CMD_INCOME,
  "IncomeSetExperimental is registered again"),
 (SCH, "N12-reset-default-back", RESET_DEBUG, RESET_DEBUG + '    { key = "experimentalSystems", value = false },\n',
  "the Reset preview and apply carry the switch again"),
 (MD, "N13-de-reset-text-keeps-the-clause", "HUD an, Debug aus.]]></de>", "HUD an, Debug aus, experimentelle Systeme aus.]]></de>",
  "one language still lists the removed default"),
]


def sha(b): return hashlib.sha256(b).hexdigest()


def run():
    r = subprocess.run(["node", "run-tests.mjs"], cwd=ROOT / "tools/test", capture_output=True, text=True,
                       encoding="utf-8", errors="replace")
    out = re.sub(r"\x1b\[[0-9;]*m", "", r.stdout + r.stderr)
    lines = [l.strip().encode("ascii", "replace").decode("ascii") for l in out.splitlines()]
    named = [l for l in lines if l.startswith("FAIL ") and not l.startswith("FAIL -")]
    crash = [l for l in lines if "Lua error while loading/running" in l]
    return r.returncode, named, crash


only = sys.argv[1:]
rc, named, crash = run()
if rc != 0:
    print("BASELINE IS NOT GREEN; fix that before trusting any mutation result.")
    for l in (named + crash)[:8]: print("   " + l)
    sys.exit(2)
print("baseline green")

killed = weak = survived = bad = 0
for f, name, a, b, why in M:
    if only and not any(name.startswith(o) for o in only): continue
    p = ROOT / f
    orig = p.read_bytes()
    crlf = b"\r\n" in orig
    enc = lambda s: (s.replace("\n", "\r\n") if crlf else s).encode("utf-8")
    ab, bb = enc(a), enc(b)
    n = orig.count(ab)
    if n != 1:
        print(f"  !! {name}: ANCHOR MISMATCH ({n}x), mutation NOT applied"); bad += 1; continue
    mutated = orig.replace(ab, bb)
    p.write_bytes(mutated)
    if p.read_bytes() != mutated or mutated == orig:
        p.write_bytes(orig); print(f"  !! {name}: EDIT DID NOT LAND"); bad += 1; continue
    try:
        rc, named, crash = run()
    finally:
        p.write_bytes(orig)
    if sha(p.read_bytes()) != sha(orig):
        print(f"  !! {name}: RESTORE FAILED, stopping"); sys.exit(3)
    if rc != 0 and named:
        killed += 1; tag = "KILLED  "
    elif rc != 0:
        weak += 1; tag = "KILLED* "
    else:
        survived += 1; tag = "SURVIVED"
    print(f"  {tag} {name}  [{f}]\n        ({why})")
    for l in named[:3]: print("        " + l[:170])
    for l in crash[:1]: print("        CRASH " + l[:170])

print(f"\n==== {killed} killed by a named row, {weak} only by a Lua error, {survived} survived, {bad} bad edit ====")
print("all files restored byte-identical (sha256 checked per mutant)")
sys.exit(0 if (survived == 0 and weak == 0 and bad == 0) else 1)
