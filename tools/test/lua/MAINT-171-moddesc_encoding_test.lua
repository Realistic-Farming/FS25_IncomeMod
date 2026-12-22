-- MAINT-171-moddesc_encoding_test.lua - MAINTENANCE row 171: modDesc.xml's inline
-- translations read as the words they are.
--
-- The older strings (610 values in 97 keys across 11 codes, the mod's title and description
-- among them, and 15 comment lines) had been multiply encoded: UTF-8 misread as cp1252 and
-- saved, then misread as cp850 and saved again, so a German player read "T├â┬ñglich" for
-- "Täglich" and ru/uk text was unreadable. The repair restored each value through the
-- reverse chain, only where re-encoding the result reproduced the stored bytes, replaced the
-- em dashes the restore brought back, and rewrote the comments in ASCII.
--
-- The restore also made the mod manager's titles readable, which showed that nine of them
-- (de, fr, pl, es, it, cz, br, uk, ru) had carried another mod's name, "Realistic Harvest",
-- since v2.0.0.0 (e4758b8). Each now carries its own language's "Income Mod", the same words
-- the mod's own help title uses (im_help_cat_overview).
--
-- This bar reads the SHIPPED file, which is what the game reads: nothing in it can pass
-- while a garbled string, a dash, a lost key or a moved R17 string remains.
--
--!text: modDesc.xml

local xml = T.text["modDesc.xml"]
T.ok("modDesc.xml is readable by the bench", type(xml) == "string" and #xml > 100000)
local lf = xml:gsub("\r", "")

--- Lines of the file that match a byte pattern, as "line: text" (first three).
local function hits(pattern)
    local found, n, lineNo = {}, 0, 0
    for line in (lf .. "\n"):gmatch("(.-)\n") do
        lineNo = lineNo + 1
        if line:find(pattern) then
            n = n + 1
            if #found < 3 then found[#found + 1] = lineNo .. ": " .. line:gsub("^%s+", ""):sub(1, 60) end
        end
    end
    return n, table.concat(found, " | ")
end

-- U+2500 to U+257F (box drawing) is E2 94 xx and E2 95 xx in UTF-8.
local nBox, whereBox = hits("\226[\148\149]")
T.eq("no box-drawing character anywhere (the cp850 layer)", nBox .. " " .. whereBox, "0 ")
-- A leftover cp1252 layer: a UTF-8 lead byte read as cp1252 (U+00C2 or U+00C3 for Latin
-- text, U+00D0 or U+00D1 for Cyrillic) followed by a Latin-1 continuation character
-- (C2 80 to C2 BF) or a cp1252 punctuation or letter (E2 80 xx, C5 xx, C6 92, CB xx, E2 84 A2).
local nMoji = 0
local mojiWhere = ""
for _, follow in ipairs({ "\194[\128-\191]", "\226\128", "\197", "\198\146", "\203", "\226\132\162" }) do
    local n, w = hits("\195[\130\131\144\145]" .. follow)
    nMoji = nMoji + n
    if w ~= "" then mojiWhere = w end
end
T.eq("no leftover double-encoded pair (the cp1252 layer)", nMoji .. " " .. mojiWhere, "0 ")
local nEm, whereEm = hits("\226\128\148")
T.eq("no em dash anywhere", nEm .. " " .. whereEm, "0 ")
local nEn, whereEn = hits("\226\128\147")
T.eq("no en dash anywhere", nEn .. " " .. whereEn, "0 ")

local function value(key, code)
    local block = lf:match('<text name="' .. key .. '">(.-)</text>')
    return block and block:match("<" .. code .. "><!%[CDATA%[(.-)%]%]></" .. code .. ">") or nil
end
T.eq("German im_paymode_2 reads Täglich (the Esc pay-mode option)", value("im_paymode_2", "de"), "Täglich")
T.eq("Russian im_paymode_2 reads clean Cyrillic", value("im_paymode_2", "ru"), "Ежедневно")
T.eq("Ukrainian im_paymode_2 reads clean Cyrillic", value("im_paymode_2", "uk"), "Щоденно")
-- The mod manager's title is this mod's own name in every language: the words its own help
-- title uses before the colon ("Einkommens-Mod: Übersicht" -> "Einkommens-Mod").
local title = lf:match("<title>(.-)</title>") or ""
local overview = lf:match('<text name="im_help_cat_overview">(.-)</text>') or ""
local wrong = {}
for _, code in ipairs({ "de", "fr", "pl", "es", "it", "cz", "br", "uk", "ru" }) do
    local got = title:match("<" .. code .. "><!%[CDATA%[(.-)%]%]></" .. code .. ">")
    local help = overview:match("<" .. code .. "><!%[CDATA%[(.-)%]%]></" .. code .. ">")
    local want = help and help:match("^(.-)%s*:") or nil
    if got == nil or want == nil or got ~= want then wrong[#wrong + 1] = code .. "=" .. tostring(got) end
end
T.eq("the nine translated mod titles are Income Mod's own name, as its help title says", table.concat(wrong, " "), "")
T.eq("the German and Ukrainian titles read as expected", (title:match("<de><!%[CDATA%[(.-)%]%]></de>") or "") .. " | "
    .. (title:match("<uk><!%[CDATA%[(.-)%]%]></uk>") or ""), "Einkommens-Mod | Мод доходу")
T.eq("English and Danish keep their titles", (title:match("<en><!%[CDATA%[(.-)%]%]></en>") or "") .. " | "
    .. (title:match("<da><!%[CDATA%[(.-)%]%]></da>") or ""), "Income Mod | Indkomst Mod")
T.ok("no title carries another mod's name", not title:find("Realist", 1, true) and not title:find("Реалі", 1, true)
    and not title:find("Реали", 1, true), title)

-- The repair changed values, never keys or codes. Each of the keys the file carried before
-- the repair (200, from 6e007c2) must still be there with the same number of language
-- entries. The pin is per key and not a file total, so a key added later (the keyboard keys
-- of 071d083 took the file to 203 keys and 3790 entries) does not fail this bar, while a
-- lost key or a lost language entry still does.
local PRE_REPAIR = [[
    im_section=11, im_enabled_short=11, im_enabled_long=11, im_debug_short=11, im_debug_long=11,
    im_paymode_short=11, im_paymode_long=11, im_paymode_1=11, im_paymode_2=11,
    im_difficulty_short=11, im_difficulty_long=11, im_diff_1=11, im_diff_2=11, im_diff_3=11,
    im_notifications_short=11, im_notifications_long=11, im_customamount_short=11,
    im_customamount_long=11, im_multiplier_short=11, im_multiplier_long=11, im_mult_1=11,
    im_mult_2=11, im_mult_3=11, im_mult_4=11, im_seasonal_short=11, im_seasonal_long=11,
    im_show_hud_short=11, im_show_hud_long=11, input_IM_TOGGLE_HUD=11, input_IM_INCOME_REPORT=11,
    im_report_title=11, im_report_status_label=11, im_report_mode_label=11,
    im_report_difficulty_label=11, im_report_amount_label=11, im_report_multiplier_label=11,
    im_report_seasonal_label=11, im_report_total_label=11, im_report_avg_label=11,
    im_report_next_label=11, im_report_col_day=11, im_report_col_time=11, im_report_col_type=11,
    im_report_col_amount=11, im_report_col_seasonal=11, im_report_no_history=11,
    im_report_enabled=11, im_report_disabled=11, im_reset=11, im_help_cat_overview=11,
    im_help_cat_settings=11, im_help_cat_tips=11, im_help_cat_info=11, im_help_p1_title=11,
    im_help_p2_title=11, im_help_s1_title=11, im_help_s2_title=11, im_help_s3_title=11,
    im_help_t1_title=11, im_help_t2_title=11, im_help_i1_title=11, im_help_p1_what_title=11,
    im_help_p1_what_text=11, im_help_p1_mp_title=11, im_help_p1_mp_text=11,
    im_help_p2_modes_title=11, im_help_p2_modes_text=11, im_help_p2_persist_title=11,
    im_help_p2_persist_text=11, im_help_s1_enable_title=11, im_help_s1_enable_text=11,
    im_help_s1_mode_title=11, im_help_s1_mode_text=11, im_help_s1_diff_title=11,
    im_help_s1_diff_text=11, im_help_s2_mult_title=11, im_help_s2_mult_text=11,
    im_help_s2_seasonal_title=11, im_help_s2_seasonal_text=11, im_help_s2_custom_title=11,
    im_help_s2_custom_text=11, im_help_s3_hud_title=11, im_help_s3_hud_text=11,
    im_help_s3_notify_title=11, im_help_s3_notify_text=11, im_help_s3_reset_title=11,
    im_help_s3_reset_text=11, im_help_t1_hud_title=11, im_help_t1_hud_text=11,
    im_help_t1_report_title=11, im_help_t1_report_text=11, im_help_t2_season_title=11,
    im_help_t2_season_text=11, im_help_t2_calc_title=11, im_help_t2_calc_text=11,
    im_help_i1_about_title=11, im_help_i1_about_text=11, im_help_i1_cmd_title=11,
    im_help_i1_cmd_text=11, rf_pda_side_info_income=26, im_rf_pda_module_title=26,
    im_rf_pda_waiting=26, im_rf_pda_on=26, im_rf_pda_off=26, im_rf_pda_lbl_enabled=26,
    im_rf_pda_lbl_mode=26, im_rf_pda_lbl_amount=26, im_rf_pda_waiting_init=26,
    im_rf_pda_lbl_next=26, im_rf_pda_lbl_recent=26, im_rf_pda_no_history=26, im_rf_pda_cap_note=26,
    im_rf_pda_blurb=26, im_rf_pda_col_day=26, im_rf_pda_col_time=26, im_rf_pda_col_type=26,
    im_rf_pda_col_amount=26, im_rf_pda_showing_of=26, im_rf_pda_lbl_difficulty=26,
    im_rf_pda_lbl_multiplier=26, im_rf_pda_lbl_seasonal=26, input_IM_HUD_EDIT=1, im_loan_none=26,
    im_loan_offer_available=26, im_loan_borrow=26, im_loan_payoff=26, im_loan_principal=26,
    im_loan_interest=26, im_loan_outstanding=26, im_loan_repay_amount=26, im_loan_amount_prompt=26,
    im_loan_amount_invalid=26, im_loan_confirm_title=26, im_loan_confirm_text=26,
    im_loan_confirm_clamped=26, im_loan_payoff_confirm_title=26, im_loan_payoff_confirm_text=26,
    im_loan_repaid=26, im_loan_repay_failed=26, im_loan_insufficient_cash=26,
    im_loan_not_manager=26, im_loan_no_debt=26, im_loan_stale_quote=26, im_loan_fc_income=26,
    im_loan_fc_net=26, im_loan_fc_bills=26, im_loan_fc_estimates=26, im_loan_fc_minimum=26,
    im_loan_fc_shortage=26, im_loan_fc_status=26, im_loan_fc_ok=26, im_loan_fc_partial=26,
    im_loan_fc_unavailable=26, im_loan_fc_horizon=26, im_loan_fc_days=26, im_loan_fc_missing=26,
    im_loan_fc_basis=26, im_loan_fc_basis_half=26, im_loan_fc_basis_fallback=26,
    im_loan_miss_invalid_clock=26, im_loan_miss_no_balance=26, im_loan_miss_payroll_absent=26,
    im_loan_miss_payroll_unavailable=26, im_loan_miss_payroll_partial=26,
    im_loan_miss_tax_absent=26, im_loan_miss_tax_unavailable=26, im_loan_miss_tax_partial=26,
    im_loan_miss_no_operating_history=26, im_loan_miss_sleep_skips_regular_payments=26,
    im_loan_miss_income_disabled=26, im6_title=26, im6_waiting=26, im6_line_hourly=26,
    im6_line_daily=26, im6_line_amount=26, im6_line_amount_default=26, im6_line_legacy=26,
    im6_line_next=26, im6_line_month=26, im6_line_month_unavailable=26, im6_line_disabled=26,
    im6_line_every_farm=26, im6_mode_question=26, im6_reset_list=26, im6_reset_after=26,
    im6_reset_question=26, im6_refused_not_admin=26, im6_refused_stale=26, im6_refused=26,
    im6_waiting_short=26, im6_season_adjust=26, im6_hud_every_farm=26, im6_amount_short=26,
    im6_amount_long=26, im6_amount_value_default=26, im6_amount_prompt=26, im6_amount_question=26,
    im6_refused_not_whole=26, im6_refused_out_of_range=26, im6_legacy_permanent=26,
]]
local nPinned, bad = 0, {}
for name, count in PRE_REPAIR:gmatch("([%w_]+)=(%d+)") do
    nPinned = nPinned + 1
    local block = lf:match('<text name="' .. name .. '">(.-)</text>')
    local got = 0
    if block then for _ in block:gmatch("<%a%a><!%[CDATA%[") do got = got + 1 end end
    if not block or got ~= tonumber(count) then
        bad[#bad + 1] = name .. "=" .. (block and got or "missing") .. " want " .. count
    end
end
T.eq("the pre-repair pin lists 200 keys", nPinned, 200)
T.eq("every pre-repair key is present with its language entries", table.concat(bad, ", "), "")
local keys = 0
for _ in lf:gmatch('<text name="') do keys = keys + 1 end
T.ok("the file has at least the pre-repair keys", keys >= 200, keys)

-- R17's strings (#88 and #90) were already correct and must be byte-identical: the same
-- checksum over every im6_* block, in file order, as the file before the repair.
local blocks, count = {}, 0
for block in lf:gmatch('<text name="im6_[^"]+">.-</text>') do
    blocks[#blocks + 1] = block
    count = count + 1
end
local h = 0.0
local joined = table.concat(blocks)
for i = 1, #joined do h = (h * 31 + joined:byte(i)) % 2147483647 end
T.eq("the 30 R17 im6 keys are all present", count, 30)
-- One deliberate change since: im6_reset_list lost its last clause (the experimental systems default)
-- when the release gate was removed. The checksum below is the pre-repair one with that single block
-- replaced; every other im6 block is byte-identical to the file before the repair (was 1895299354).
T.eq("and byte-identical to the file before the repair, but for the reset list", h, 1677636798)
