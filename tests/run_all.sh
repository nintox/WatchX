#!/bin/bash
# All tests. Needs Python 3 with lupa: PY=/path/to/python bash tests/run_all.sh (default: python3)
cd "$(dirname "$0")"
PY="${PY:-python3}"
fail=0
"$PY" - <<'PYEOF' || fail=1
import lupa.lua51 as L
lua = L.LuaRuntime()
comp = lua.eval("function(s, n) local f, e = loadstring(s, n) return f ~= nil, e end")
toc = [l.strip() for l in open("../WatchX.toc", encoding="utf-8") if l.strip().endswith(".lua") and not l.startswith("#")]
for f in ["../" + n.replace("\\", "/") for n in toc]:
    ok, err = comp(open(f, encoding="utf-8").read(), f)
    print(("compile ok   " if ok else "COMPILE FAIL ") + f + ("" if ok else ": " + str(err)))
    if not ok: raise SystemExit(1)
PYEOF
for t in smoke_test combat_test warnings_test eating_test names_news_test announce_test multikill_test xpfood_test names_gate_test sounds_test camp_test food_test share_test xprate_test rebuff_test export_test ownbounty_test size_test settings_test rebuffgroups_test combattext_test minibar_test scrolls_test potions_test potionalert_test layout_test blizzxp_test combo_test swing_test cooldowns_test range_test shield_test lowhp_test kosshare_test procs_test ports_test standings_test paybounty_test where_test cards_test playercard_test me_test lists_test snap_test wizard_test movers_test dispels_test news_test menu_test theme_test castbar_test center_test cdpulse_test about_test startover_test waxwho_test seenmap_test planner_test titlebuttons_test friendspick_test platebuffs_test resources_test ranks_test guildmap_test sell_test selllog_test darkgame_test darklist_test gamewindows_test attacked_test whoonline_test selltown_test barfont_test sellsound_test liminal_test sapped_test enemycards_test settingssearch_test flow_test druidmana_test enemycds_test profiles_test restock_test procart_test gamesync_test procsuggest_test gear_test mapbuttons_test settingsclicks_test bags_test questzones_test mobrange_test darksets_test bagsets_test notice_test gearunlock_test darkquest_test liminalmap_test trinketready_test rangecolors_test platelayout_test settingsresume_test cpu_test journal_test goodlist_test errorat_test whispers_test corners_test bigbuffs_test taint_test perf_test gui_test helplines_test bgclass_test procartlock_test friendsbn_test gearstats_test questuntrack_test nearbyalign_test rez_test bg_test bgledger_test bgwin_test listalpha_test queue_test lockbar_test bgplates_test bgenemies_test bgav_test unlockgroups_test bgflags_test queuesync_test queuewait_test rezfoe_test combatstate_test autoaccept_test racials_test planbarfade_test quickreply_test gearglue_test abicons_test honorbar_test perfbg_test perfcore_test dicalls_test bgshare_test questtracker_test healerbuffs_test bghidden_test bgonbar_test bgwarn_test rebuffbg_test plateboxbg_test targetbuffs_test rebuffgame_test rebuffreload_test bghealspec_test bgscore_test targetmark_test lazysettings_test questlist_test questauto_test buffmissing_test nearglow_test mapreveal_test phonekinds_test seals_test legacy_test farmbar_test perfgraph_test; do
    out="$("$PY" "$t.py" 2>&1)"
    if [ $? -eq 0 ]; then echo "pass  $(printf '%s' "$out" | tail -n 1)"; else echo "FAIL  $t"; printf '%s\n' "$out" | grep -v "^ok\|^PASS" | tail -n 15; fail=1; fi
done
for f in ../bridge/watchx_bridge.sh "../bridge/Install (Mac).command"; do bash -n "$f" || fail=1; done
out="$(bash cloudsync_test.sh 2>&1)"
if [ $? -eq 0 ]; then echo "pass  $(printf '%s' "$out" | tail -n 1)"; else echo "FAIL  cloudsync_test"; printf '%s\n' "$out" | grep -v "^ok"; fail=1; fi
[ $fail = 0 ] && echo "bash -n ok – all passed"
exit $fail
