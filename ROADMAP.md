# Roadmap: FS25_IncomeMod

> Ecosystem role: **Markets and Economy** · Part of the Realistic Farming connected suite
> Status: FILLED from the ecosystem audit/baseline.
> Forward-looking only. Shipped history lives in CHANGELOG.md and the releases.

## How to use this file
- Populate the milestones below from the audit baseline once it lands.
- Each item should be small enough to map to a `TODO.md` entry.
- Keep it honest: near-term is committed, mid-term is intended, long-term is aspirational.

## Current baseline
- Version at baseline: v2.1.6.0
- Audit reference: ecosystem-dev-tracking Point 1-5 (FS25_IncomeMod, 2026-06-30)
- Baseline date: 2026-06-30

## Near-term (next release cycle)

- [x] Esc framework table freeze (Income guest, #49, 2026-08-15): the shared 4-bay column grid is restated on every show so the guest does not inherit the previous module's geometry in the shared Esc door. Merged; 2.1.7.34.
- [x] Release gate (2026-08-04): wired per Arissani's 2026-08-03 lock set. C3 is CONDITIONAL - the loan itself stays available, only its cost elaboration (the re-draw escalation, the Time Guard compounding, the Economy-dial pricing) locks until the experimentalSystems opt-in is on. `ReleaseGate.lua` + `incomeRelease` status command + `IncomeSetExperimental`. 44 assertions green.
- [x] Emergency Loan (C3): the never-stuck recovery hatch. Forecast-crossing-zero trigger (alone), server-authoritative grant, Time Guard compounding monthly interest, auto-deduct repayment, one compounding debt line. C1 holds (difficulty scales cost, never availability). 27 assertions. PR to main pending. The base-game loan confirm was answered from the decompile (`Farm:getLoan()`, `loanMax`, 4% rate).
- [x] SettingsHub: 10 settings registered (selfPersisted). ESC injection (SettingsUI.lua + UIHelper.lua, InGameMenuSettingsFrame hooks) retained as the standalone fallback; full removal is a later cleanup.
- [x] StateLedger: `IncomeMod_Settings` + `IncomeMod_State` bridge live (delegate-when-present); own XML kept as the safety copy.
- [x] 2026-07-26 bug sweep: IM-001 (setPayMode timer reset), IM-002 (mouseEvent isAux param), IM-003 (version strings) fixed and merged to main.

## Mid-term (this season)
- [ ] NetworkSync channel `IncomeMod_Sync` for settings broadcast and client-side payment notifications. Not built yet.
- [x] MasterHUD `IncomeMod_HUD` registered (delegate-when-present; own hook stays as fallback).
- [ ] Expose the five companion read functions for FarmTablet IncomeApp.

## Long-term / aspirational
- [ ] Richer income models (subsidy tiers, contract-linked bonuses) without becoming a markets system.

## Cross-mod / ecosystem dependencies
- [~] Bedrock 3/4 done (StateLedger + MasterHUD + SettingsHub); NetworkSync remaining.
- [ ] FarmTablet IncomeApp (blocks on: the five read functions being exposed).

## Deferred / parked
- Activity-gated pay (a wage rather than a baseline income): parked; wages are WorkerCosts/ProStaff territory.

## 2026-10-04 (Fred): the shared RF Esc door at the suite's STOCK page set (Wizard, #95)

- [x] The four shared Esc door files (`xml/gui/RfPdaMenuPage.xml`, `src/gui/RfPdaMenuPage.lua`, `src/gui/RfEscModules.lua`, `xml/gui/rfEscProfiles.xml`) are at the set every door mod carries, byte-same in all ten (Wizard's STOCK page chain build, #95, merged at 1751e5d4): wider sheet cells, the explanation band at up to four lines, the ids and callbacks StockGuard's STOCK page uses (inert without StockGuard), the hidden ids and profiles of DairyCore's herd-advisory panel, ProStaff in the closed-module list, and Soil Fertilizer's AUTO target card kept.
- The door's in-game check is TESTING row 414. Docs by Fred's catch-up, on Tyson's word of 2026-10-04.

## 2026-10-05 (Fred): the Esc side panel's info box clear of the selected tab (Wizard, #97)

- [x] The shared Esc door file `xml/gui/RfPdaMenuPage.xml`, byte-same in all ten door mods (Wizard, #97, merged at b31d20c3): the side info boxes (`rfSideInfoShell`, `wcSideInfoShell`, `mdSideInfoShell`, `csSideInfoShell`) take an explicit position and size, 16 px further right and 16 px narrower (384 to 368 px), so the dark box starts clear of the selected tab's lime edge and its right edge stays where it was. The side text bodies narrow by the same 16 px, to 352 px (the main side text, from 368) and 348 px (the Worker Costs and Market Dynamics side help, from 364), so the text starts 16 px further right and each line ends where it did.
- The change's in-game check is TESTING row 451. Docs by Fred's catch-up, on Tyson's word of 2026-10-05.

## 2026-10-08 (Fred): the SettingsHub bridge saves on the server only (MAINTENANCE row 253)

- [x] The bridge's `applyChange` ended in `s:save()` on every peer, so a client reached through its own SettingsHub would write its own unsynced settings file (a joined client's savegame directory is set). It now applies the value on every peer and saves only on the server. SettingsHub #24 already calls a selfPersisted module's onChange on the server only; this keeps the bridge safe on its own. Design origin none.
- The in-game check is TESTING row 513.

## 2026-10-14 (Fred (via Desk)): keyboard defaults (Wizard, #99)

- [x] Income Report is bound to Right Shift + R (it was unbound). Three rf_live_key_* strings are added with no reader in this mod, and one load-order comment line is removed from `src/main.lua`. (Wizard's #99, merged at e95423fd on 2026-10-13, one PR of his keyboard-defaults wave.)
- The in-game check is TESTING row 535. Docs by Fred's catch-up (R-51), on Tyson's word of 2026-10-14.

## 2026-12-10: the loan band says when no interest is charged for a missing Time Guard (proposal #106)

- [x] With the experimental opt-in on and no Time Guard, the loan band showed "0.0%/mo" and no reason. It now adds "(no new interest is charged: Time Guard is not installed)", in all 26 languages (`im_loan_cost_no_timeguard`). The lock reason now checks the opt-in first, so the note appears only when installing Time Guard would start the interest. No money changes.
- [x] The loan interest is per game month and compounds the same over a game year at 1, 3, 15 and 28 days per month (1.08^12, 151.8% a year on Normal); pinned by bar rows. The audit's "ignores days per month" does not hold for the interest; repayment capacity does vary with it (table on #106), which belongs to the economy baseline.
- [x] Tests: `im_a2_clock_contract_test.lua`, 23 rows; 15 pass on `development` (they pin the clock) and the file stops at the first missing function. Battery `tools/test/mutate_im_a2_clock.py`, 17 of 17.
- [~] Not proved: in game. The suite has 2 failing rows before and after this change (`MAINT-171` key counts, 203 vs 200 on `development`; 204 with the new key).

## 2026-12-12: turning income on again pays no catch-up (audit IM-T2)

- [x] Income switched off and on again no longer pays the hours or days it was off. Before, the hour and day markers stood still while income was off, so the first poll after it came back counted every hour (up to 24) or day (up to 7) since and paid them at once. Now the first poll after income is on again moves every marker to the clock and pays nothing for the switch; the next hour or day pays one interval. This holds for every writer of the setting: the console commands, the Esc option, SettingsHub and a direct write by another mod. Design origin none.
- [x] Tests: new bar `IM-T2-reenable_test.lua` (47 rows; 17 fail on `development`), battery `tools/test/mutate_imt2_reenable.py` (12 of 12 killed).
- [x] In game: hourly, development pays 5 hours at the switch, the branch pays none (see the PR). [~] Not proved: other doors, daily, multiplayer.

## 2026-12-22: the settings and the payment timer are written when the game saves (issue #113)

- [x] `src/main.lua` hooked `Mission00.saveToXMLFile`, which the game does not have, so the hook never ran and `FS25_IncomeMod.xml` and `FS25_IncomeMod_state.xml` were written only when the game quit and on a settings change. The game writes each save into a folder of its own that holds only the files written during that save, so a save dropped both files, and a crash or a forced quit after a save lost the settings and the timer. Now the career save hook (`FSCareerMissionInfo.saveToXMLFile`, which the game calls with the new folder already set) writes the settings, the payment timer, the HUD layout and the emergency debt. `IncomeManager:delete` no longer writes on the way out, so a play that was never saved cannot put its timer next to an older save. Design origin none.
- [x] Tests: new bar `IM113-career_save_writes_state_test.lua` (25 rows, driven from the real `main.lua`; 16 fail on `development`), engine model `im113_engine_model.lua`, battery `tools/test/mutate_im113.py` (10 of 10 killed).
- [~] Not proved in game: a save, then a reload, with both files in the new folder (see the TESTING row). Multiplayer and a dedicated server not run.
- [ ] Known gap: a settings change between two saves is still written at once, into the folder of the last save; the next save writes it again into the new folder.

## 2026-12-22: a deleted farm takes its emergency loan with it (issue #111)

- [x] The loan was kept by farm id and nothing reacted to a farm being deleted. The game frees the id and gives the lowest free id to the next new farm, so that farm inherited the debt, the interest and the draw history, and lost a share of every payout to a loan it never took; the deleted farm's own debt was never repaid. Now `EmergencyLoan:onFarmDeleted` drops the record and its interest accrual when the game announces `FARM_DELETED` (the manager subscribes on the server when the mission has loaded and unsubscribes when it ends; a message for a farm that is still in the game changes nothing). On load, `EmergencyLoan:dropMissingFarms` drops the loan of a farm that is not in the game any more (a farm deleted while the mod was absent, or before this change), and only when the farm list is there to ask. Design origin none.
- [x] Tests: new bar `IM111-farm_deleted_drops_loan_test.lua` (31 rows, driven from the real `main.lua` hooks, the real career save and the engine's own delete order; 12 fail on `development`), world model `im111_world.lua`, battery `tools/test/mutate_im111.py` (11 of 11 killed).
- [~] Not proved in game: deleting a farm on a dedicated server and creating the next one (see the TESTING row).
- [ ] Not changed: a farm merged into another by the multiplayer to single player conversion keeps its existing handling (`remapMergedFarms`), which runs before the load drop.

## 2026-12-22: the release gate is removed, the systems it held back are always on

- [x] The Experimental Systems switch is gone, as in Soil Fertilizer (#1163) and NPC Favor (#163): the setting, its Esc and SettingsHub row, the `IncomeSetExperimental` console command, the `incomeRelease` status command and `ReleaseGate.lua`. A save that still holds `<experimentalSystems>` is read and ignored, and the next save leaves it out.
- [x] The two systems it held back now run for everyone: the emergency loan's cost elaboration (the compounding interest; it still needs Time Guard, and without Time Guard nothing accrues and the report band says so) and the typed Esc amount control with the schedule explanation on the HUD, the report and the Esc door page.
- [x] The console Reset list and the Reset confirm text (26 languages) no longer list the removed default.
- [x] Tests: `IM-release_gate_removed_test.lua` (15 rows; development fails 10 of them), battery `tools/test/mutate_im_gate_removed.py`, 13 of 13. The benches and batteries that stubbed the gate now state the Time Guard rule alone (IM6-A, IM6-B, IM6-contract, IM-A2, the loan benches, MAINT-171's checksum for the reset text).
- [~] Not proved: in game.
