#!/usr/bin/env bash
# Runs every test in 11 groups, each under the 170 s limit of one run; the groups take turns on tools/gd's engine slot. Prints a summary and exits non-zero on any failure.
# Each run writes to its own log folder, so two runs at once do not clobber each other. "tools/test_all.sh 2 5" runs only those groups.
cd "$(dirname "$0")/.."
O="$(mktemp -d "${TMPDIR:-/tmp}/pp-tests.XXXXXX")"
t() { local x; for x in "$@"; do printf 'tests/test_%s.gd ' "$x"; done; }
GROUPS_=(
	"$(t core data devices_gas devices_control physiology handbook menus world_threads audio fx city stores sets)"
	"$(t assembly assembly_play caves explore_devices pocket shading water_surface rt progression)"
	"$(t build player sub boat4 player_play ui world life env devices_a devices_b pois seeds decor probes boot)"
	"$(t gear perf_hot perf_leaks perf_save audio_game balance forecast)"
	# the e2e chain shares a save slot: first_hour writes it, the other two load it, so they run in order in one group, as two runs ("|")
	"$(t e2e_first_hour)|$(t e2e_first_room e2e_one_atm)"
	# a whole trip: Sink, dome, wreck, bench, Haldane; it has a slot of its own
	"$(t e2e_explore)|$(t boat_build)"
	"$(t story story_end salvage encounters)"
	"$(t explorable wayside)|$(t power_day)"
	# a new player's first hour against the clock; PP_SEED and PP_BOT=careless play it otherwise
	"$(t play_hour)"
	# all twelve machines by hand, and a save from round 3
	"$(t machines old_save)"
	# torn saves, saving in the middle of everything, ten loads, leaving and coming back; any logged error fails it
	"$(t rough)"
)
# a test nobody listed is a mistake: the e2e kit is the only one that is a library
for f in tests/test_*.gd; do case "${GROUPS_[*]} tests/test_e2e_kit.gd " in *"$f "*) ;; *) echo "NOT IN A GROUP: $f"; exit 1;; esac; done
i=0
for g in "${GROUPS_[@]}"; do
	i=$((i+1))
	[ $# -gt 0 ] && case " $* " in *" $i "*) ;; *) continue;; esac
	( IFS='|' read -ra runs <<< "$g"
	for r in "${runs[@]}"; do GD_TIMEOUT=${GD_TIMEOUT:-170} GD_LINES=400 tools/gd test $r >> "$O/g$i.log" 2>&1; echo "exit $?" >> "$O/g$i.log"; done ) &
	sleep 0.3
done
wait
bad=0
for f in "$O"/g*.log; do
	echo "## $(basename "$f")"
	grep -E "^==|FAIL|RESULT|SCRIPT ERROR|Parse Error|ERROR:|exit |signal 11|crashed" "$f" | grep -v -E "ObjectDB|resources still in use|at: cleanup|at: clear|RID allocations|leaked at exit|PagedAllocator" | head -"${SHOW:-30}"
	[ "$(grep -c "^exit " "$f")" = "$(grep -c "RESULT passed=[0-9]* failed=0" "$f")" ] || bad=1
done
echo "logs: $O"
exit $bad
