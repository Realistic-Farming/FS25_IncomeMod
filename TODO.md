# TODO: FS25_IncomeMod

> Ecosystem role: **Markets and Economy** · Part of the Realistic Farming connected suite
> Status: FILLED from the ecosystem audit/baseline, kept current.
> Convention: `[ ]` open · `[~]` in progress · `[x]` done · `[!]` blocked. Newest at the top of each section.

## From the ecosystem audit (Arissani)
- [ ] Remove the ESC-menu settings injection: `InGameMenuSettingsFrame.onFrameOpen` and `.updateButtons` hooks, plus SettingsUI.lua + UIHelper.lua. SettingsHub owns settings now.
- [ ] Decide whether the console reset command should also push `SETTINGS_CHANGED` via NetworkSync.

## Bugs
- [x] 2026-07-26 bug sweep: IncomeMod bugs fixed and merged to main. IM-001 (`setPayMode()` resets both mode timers to prevent catch-up exploit), IM-002 (added missing `isAux` parameter to `mouseEvent` signature), IM-003 (version strings consolidated to match modDesc.xml). All closed.

## Features / enhancements

- [x] Esc framework table freeze (Income guest, #49): shared grid restated per show; 2.1.7.34.
- [~] In-game: Income table keeps its columns after visiting another Esc guest in the same session.
- [x] Release gate (2026-08-04): `ReleaseGate.lua` with the `c3_loan_elaboration` row (Arissani 2026-08-03, C3 CONDITIONAL per the never-stuck invariant). `experimentalSystems` setting (default false, orthogonal to difficulty) through SettingsManager load/save, the Settings predicate, the `IncomeSetExperimental` console command and the SettingsHub mirror. `incomeRelease` status command. `onInterestSettle` no-ops fail-open when locked, so the loan stays an interest-free bridge and the escape is never removed. 17 assertions in release_gate_test.lua.
- [x] Emergency Loan (C3): the never-stuck recovery hatch. `EmergencyLoan.lua` owns the per-farm debt ledger; server-authoritative grant sized to the forecast shortfall + runway; Time Guard month-cadence compounding interest (debt*(1+rate)^N, LATE priority, farm-scoped id, escalation per re-draw); auto-deduct repayment (25% share) at the income payout; forecast-crossing-zero trigger alone (no other gate). C1 holds: difficulty scales the cost, never the availability. StateLedger sidecar (`IncomeEmergencyLoanBridge`), merge-never-replace. Economy dial (spine) not built; neutral default rates used. 27 assertions in emergency_loan_c3_test.lua. The base-game loan confirm was answered from the decompile: `Farm:getLoan()`, `Farm.loanMax`, 4% `LOAN_INTEREST_RATE`.
- [ ] Companion read API: isActive, getCurrentPaymentAmount, getPayMode, getSeasonalMultiplier, getPaymentHistory (for FarmTablet IncomeApp).

## Cross-mod integration
- [x] StateLedger: `IncomeMod_Settings` + `IncomeMod_State` bridge live (delegate-when-present; own XML kept as the safety copy).
- [ ] NetworkSync: `IncomeMod_Sync` channel (settings broadcast + payment notification display). Not built yet.
- [x] MasterHUD: `IncomeMod_HUD` registered (delegate-when-present).
- [x] SettingsHub: 10 settings registered (selfPersisted). ESC injection retained as the standalone fallback.

## Docs / localization
- [ ] Keep all 26 languages in step for any new setting.
- [ ] Update README/version on each release.

## Blocked / waiting on
- [~] Bedrock 3/4 done (StateLedger + MasterHUD + SettingsHub, delegate-when-present); NetworkSync remaining.

## 2026-10-04 (Fred): the shared RF Esc door (Wizard, #95)

- [x] The four shared door files at the suite's STOCK page set, byte-same in all ten door mods; StockGuard's STOCK page chrome inert without StockGuard; the herd-advisory panel hidden.
- [~] In game (owed): TESTING row 414.

## 2026-10-05 (Fred): the Esc side panel's info box (Wizard, #97)

- [x] The side info boxes start clear of the selected tab; text bodies 352 and 348 px wide, so line length and the right edge are unchanged; byte-same in all ten door mods.
- [~] In game (owed): TESTING row 451.

## 2026-10-08 (Fred): SettingsHub bridge server guard (MAINTENANCE row 253)

- [x] `src/settings/SettingsHubBridge.lua` `applyChange`: save behind `g_server ~= nil`. Bar `IM6-A-host_authority_test.lua` group M; battery `tools/test/mutate_maint253.py`, 1 of 1.
- [~] In game (owed): TESTING row 513.

## 2026-10-14 (Fred (via Desk)): keyboard defaults (Wizard, #99)

- [x] `modDesc.xml`: IM_INCOME_REPORT on Right Shift + R; `src/main.lua`: one comment line removed.
- [~] In game (owed): TESTING row 535.

## 2026-12-10: the loan band says when no interest is charged for a missing Time Guard (proposal #106)

- [x] `src/EmergencyLoan.lua`: `isReleasedByGate`, `costLockReason` checks the opt-in first. `src/ui/IncomeReportDialog.lua`: `costNoteText`, appended to the debt line. `modDesc.xml`: one key, 26 languages.
- [~] Owed: in-game check; decisions on #106 (sleep, the rate on the offer line, loan level and repayment for the economy baseline).
- [ ] Known gaps: `MAINT-171` counts are stale on `development` (203 keys, test wants 200).

## 2026-12-12: turning income on again pays no catch-up (audit IM-T2)

- [x] `src/IncomeSystem.lua` `update`: while income is off it records `_wasDisabled`; the first poll with income on rebases every marker through `rebaseForScheduleChange` (new optional reason text for the log line) and clears the flag. Bar `IM-T2-reenable_test.lua`; battery `tools/test/mutate_imt2_reenable.py`, 12 of 12.
- [x] In game (hourly, field door): 6 of 6 on the branch, 2 of 6 on development. [~] Owed: daily, multiplayer.
- [ ] Known gap: a change of `enabled` made and undone between two polls leaves the markers as they were; polls run every frame, so nothing is lost there.

## 2026-12-22: the settings and the payment timer are written when the game saves (issue #113)

- [x] `src/main.lua`: the settings, the payment timer, the HUD layout and the emergency debt are written in the `FSCareerMissionInfo.saveToXMLFile` hook (the old `Mission00.saveToXMLFile` hook never ran). `IncomeManager:delete` writes nothing. Bar `IM113-career_save_writes_state_test.lua`; battery `tools/test/mutate_im113.py`, 10 of 10.
- [~] Owed: in-game check (save, reload, both files in the new folder), multiplayer and a dedicated server.
- [ ] Known gap: issue #112 (the debt is forgiven when the mod is absent for one save) is a separate decision and not part of this.

## 2026-12-22: a deleted farm takes its emergency loan with it (issue #111)

- [x] `EmergencyLoan:onFarmDeleted` (on `FARM_DELETED`, subscribed by `IncomeManager`) and `EmergencyLoan:dropMissingFarms` (at load, only with a farm list to ask) drop the loan and the interest accrual of a farm that is gone, so the next farm with that id starts clean. Bar `IM111-farm_deleted_drops_loan_test.lua`; battery `tools/test/mutate_im111.py`, 11 of 11.
- [~] Owed: in-game check on a dedicated server (delete a farm that has a loan, create a new one, see its payout untouched).

## 2026-12-22: the release gate is removed

- [x] Removed: `src/ReleaseGate.lua`; `experimentalSystems` from `Settings`, `SettingsManager` (default, load, save), `SettingsHubBridge` and the Reset defaults; `IncomeSetExperimental` and `incomeRelease`; `IncomeSchedule.GATE` and `explanationReleased`; the lock in `EmergencyLoan` (`isReleasedByGate`, `COST_LOCK_SYSTEM`, the `COST_LOCKED` reason). The HUD, report, PDA page and Esc page show the schedule explanation and the typed amount row unconditionally.
- [x] `modDesc.xml`: `im6_reset_list` loses its last clause in the 26 languages; `SettingsUI` and the console Reset list match.
- [x] Bar `IM-release_gate_removed_test.lua`; battery `tools/test/mutate_im_gate_removed.py`; the benches and batteries that named the gate are updated.
- [~] In game (owed): TESTING row.
