#!/usr/bin/env bash
# Runs every test in 5 groups; the groups take turns on tools/gd's engine slot. Prints a summary and exits non-zero on any failure.
# Each run writes to its own log folder, so two runs at once do not clobber each other.
cd "$(dirname "$0")/.."
O="$(mktemp -d "${TMPDIR:-/tmp}/pp-tests.XXXXXX")"
G1="tests/test_core.gd tests/test_data.gd tests/test_devices_gas.gd tests/test_physiology.gd tests/test_handbook.gd"
G2="tests/test_devices_control.gd tests/test_story.gd tests/test_menus.gd tests/test_audio.gd tests/test_world_threads.gd"
G3="tests/test_build.gd tests/test_player.gd tests/test_sub.gd tests/test_fx.gd tests/test_player_play.gd"
G4="tests/test_ui.gd tests/test_world.gd tests/test_life.gd tests/test_env.gd tests/test_devices_a.gd tests/test_devices_b.gd tests/test_boot.gd"
# the e2e chain shares a save slot: first_hour writes it, the other two load it, so they run in order in one group
G5="tests/test_e2e_first_hour.gd tests/test_e2e_first_room.gd tests/test_e2e_one_atm.gd tests/test_story_end.gd"
i=0
for g in "$G1" "$G2" "$G3" "$G4" "$G5"; do
	i=$((i+1))
	( GD_TIMEOUT=${GD_TIMEOUT:-170} GD_LINES=400 tools/gd test $g > "$O/g$i.log" 2>&1; echo "exit $?" >> "$O/g$i.log" ) &
	sleep 0.3
done
wait
bad=0
for f in "$O"/g*.log; do
	echo "## $(basename "$f")"
	grep -E "^==|FAIL|RESULT|SCRIPT ERROR|Parse Error|ERROR:|exit |signal 11|crashed" "$f" | grep -v -E "ObjectDB|resources still in use|at: cleanup|at: clear|RID allocations|leaked at exit|PagedAllocator" | head -"${SHOW:-30}"
	grep -q "RESULT passed=[0-9]* failed=0" "$f" || bad=1
done
echo "logs: $O"
exit $bad
