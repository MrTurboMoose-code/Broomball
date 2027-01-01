#!/bin/bash
# Runs every test part side by side. Usage: tests/run.sh     JOBS=6 tests/run.sh = fewer at once, when the PC is busy with something else
# SPARE=1 JOBS=4 tests/run.sh = when the PC is short of memory: the online groups (19 copies of the game) go one after the other
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
O=$(mktemp -d); pids=(); names=(); T0=$SECONDS
# The online pairs go first, since they need each other. The rest wait for a free place, so nobody runs out of time.
slot() { while [ "$(jobs -rp | wc -l)" -ge "${JOBS:-10}" ]; do sleep 0.2; done; }
spare() { while [ -n "$SPARE" ] && [ "$(jobs -rp | wc -l)" -gt 0 ]; do sleep 0.2; done; }
# online plays like solo: switching on the same team, replays, pausing, line changes
lk() { timeout 75 "$G" --headless --path . -s tests/like_solo.gd -- --no-settings --no-helper --port=$1 to=127.0.0.1:$1 --lag=100 --loss=3 "${@:3}" $2 > "$O/lk$1$2" 2>&1 & pids+=($!); names+=("lk$1$2"); }
for m in host join; do lk 24821 $m side=together part=a; lk 24822 $m part=b; lk 24823 $m part=c --best; done; spare
# online: two copies play each other over a bad connection, and one leaves
on() { timeout 70 "$G" --headless --path . -s tests/play.gd -- --no-settings --no-helper --port=$1 to=127.0.0.1:$1 "${@:3}" $2 > "$O/on$1$2" 2>&1 & pids+=($!); names+=("on$1$2"); }
for m in host join; do on 24801 $m --lag=100 --loss=3 secs=15; on 24802 $m leave=join kind=women; on 24803 $m league=mixed secs=12; done; spare
# five people in one game: one pauses, one leaves, and they play again
for n in 0 1 2 3 4; do timeout 100 "$G" --headless --path . -s tests/crowd.gd -- --no-settings --no-helper --port=24855 to=127.0.0.1:24855 --lag=60 --loss=2 busy people=5 n=$n > "$O/crowd$n" 2>&1 & pids+=($!); names+=("crowd$n"); done; spare
sn() { timeout 75 "$G" --headless --path . -s tests/scenes_net.gd -- --no-settings --scenes --no-helper --port=24841 to=127.0.0.1:24841 --lag=80 --loss=2 $1 > "$O/sn$1" 2>&1 & pids+=($!); names+=("sn$1"); }
for m in host join; do sn $m; done; spare
# the longest ones start early
for k in a b; do slot; timeout 110 "$G" --headless --path . -s tests/test_extra.gd -- part=$k > "$O/extra_$k" 2>&1 & pids+=($!); names+=("extra_$k"); done
for k in a b c0 c1 c2; do slot; timeout 170 "$G" --headless --path . -s tests/test_season.gd -- part=$k > "$O/season_$k" 2>&1 & pids+=($!); names+=("test_season $k"); done
slot; timeout 170 "$G" --headless --path . -s tests/sprint_out.gd > "$O/sprint_out" 2>&1 & pids+=($!); names+=("sprint_out")
for t in ref "replays part=a" "replays part=b"; do set -- $t; slot; timeout 130 "$G" --headless --fixed-fps 60 --path . -s tests/$1.gd -- --no-settings $2 > "$O/$1$2" 2>&1 & pids+=($!); names+=("$t"); done
parts=("running dribbling shooting" "receiving rules moving_shots" "goalie_odds" "fuzz" "boards air_balls jumps dives" "big_swings" "knees scoops" "goalie_moves people solid behind_net boards_hits roof")
for i in "${!parts[@]}"; do slot; timeout 75 "$G" --headless --path . -s tests/test_sim.gd -- ${parts[$i]} > "$O/$i" 2>&1 & pids+=($!); names+=("$i"); done
for m in pad keys game; do slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/capture.gd -- --no-settings $m > "$O/in_$m" 2>&1 & pids+=($!); names+=("in_$m"); done
slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/moves.gd -- --no-settings contact > "$O/moves" 2>&1 & pids+=($!); names+=("moves")
slot; timeout 75 "$G" --headless --path . -s tests/test_rules.gd > "$O/match" 2>&1 & pids+=($!); names+=("match")
mkdir "$O/throwaway"; slot; LOCALAPPDATA="$(cygpath -w "$O/throwaway")" timeout 75 "$G" --headless --path . -s tests/saving.gd > "$O/saving" 2>&1 & pids+=($!); names+=("saving")
slot; LOCALAPPDATA="$(cygpath -w "$O/throwaway")" timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/own_logo.gd -- --no-settings > "$O/own_logo" 2>&1 & pids+=($!); names+=("own_logo")
slot; timeout 75 "$G" --headless --path . -s tests/creator.gd -- --no-settings > "$O/creator" 2>&1 & pids+=($!); names+=("creator")
slot; timeout 110 "$G" --headless --fixed-fps 60 --path . -s tests/arms.gd -- --no-settings seconds=60 > "$O/arms" 2>&1 & pids+=($!); names+=("arms")
slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/broom.gd -- --no-settings seconds=25 seed=1 > "$O/broom" 2>&1 & pids+=($!); names+=("broom")
slot; timeout 75 "$G" --headless --path . -s tests/defence.gd > "$O/defence" 2>&1 & pids+=($!); names+=("defence")
slot; LOCALAPPDATA="$(cygpath -w "$O/throwaway")" timeout 75 "$G" --headless --path . -s tests/photo.gd -- --no-settings > "$O/photo" 2>&1 & pids+=($!); names+=("photo")
for t in normal classic mini chaos moon beach; do slot; timeout 100 "$G" --headless --path . -s tests/silly.gd -- $t 90 2 > "$O/silly_$t" 2>&1 & pids+=($!); names+=("silly_$t"); done
for t in classic mini chaos moon beach; do slot; timeout 120 "$G" --headless --fixed-fps 60 --path . -s tests/silly_play.gd -- --no-settings $t > "$O/silly_play_$t" 2>&1 & pids+=($!); names+=("silly_play_$t"); done
for t in silly_shots hit_others long_names; do slot; timeout 75 "$G" --headless --path . -s tests/$t.gd -- --no-settings > "$O/$t" 2>&1 & pids+=($!); names+=("$t"); done
slot; timeout 75 "$G" --headless --path . -s tests/up.gd -- --no-settings > "$O/up" 2>&1 & pids+=($!); names+=("up")
slot; timeout 75 "$G" --headless --path . -s tests/falls.gd > "$O/falls" 2>&1 & pids+=($!); names+=("falls")
for t in hats slam keeper saves season_pics cloth party pause hurt climb; do slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/$t.gd -- --no-settings > "$O/$t" 2>&1 & pids+=($!); names+=("$t"); done
k=0; for t in "door.gd" "door.gd --scenes who=1" "jitter.gd ball every=200 seed=2 mood=hard" "jitter.gd seed=4"; do k=$((k+1)); set -- $t; slot; timeout 100 "$G" --headless --fixed-fps 60 --path . -s tests/$1 -- --no-settings "${@:2}" > "$O/still_$k" 2>&1 & pids+=($!); names+=("$t"); done
for t in "" --phone "--phone --button"; do slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/draw_keys.gd -- --no-settings $t > "$O/draw_keys$t" 2>&1 & pids+=($!); names+=("draw_keys$t"); done
k=0; for t in "how=mash mouse" "how=mash skill=easy" "how=timed mouse" "how=timed skill=easy" "how=timed skill=hard" "how=none mouse" "how=early" "how=late" "how=shoot"; do k=$((k+1)); slot; timeout 75 "$G" --headless --path . -s tests/draw.gd -- $t > "$O/draw_$k" 2>&1 & pids+=($!); names+=("draw $t"); done
for w in page against together four1 four2 four3 keys; do slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/couch.gd -- --no-settings $w > "$O/couch_$w" 2>&1 & pids+=($!); names+=("couch_$w"); done
slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/mash.gd -- --no-settings couch 4000 23 > "$O/mash23" 2>&1 & pids+=($!); names+=("mash23")
for t in pass_speed; do slot; timeout 75 "$G" --headless --path . -s tests/$t.gd > "$O/$t" 2>&1 & pids+=($!); names+=("$t"); done
slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/holds.gd > "$O/holds" 2>&1 & pids+=($!); names+=("holds")
for k in 21 22; do slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/mash.gd -- --no-settings 4000 $k > "$O/mash$k" 2>&1 & pids+=($!); names+=("mash$k"); done
slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/touch.gd -- --no-settings seconds=30 > "$O/touch" 2>&1 & pids+=($!); names+=("touch")
slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/touch.gd -- --no-settings seconds=30 tight > "$O/touch2" 2>&1 & pids+=($!); names+=("touch2")
slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/pause.gd -- --no-settings --phone > "$O/pause_phone" 2>&1 & pids+=($!); names+=("pause_phone")
for t in phone phone_aim; do slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/$t.gd -- --no-settings --phone > "$O/$t" 2>&1 & pids+=($!); names+=("$t"); done
for k in a b; do slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/easy.gd -- --no-settings --phone part=$k > "$O/easy_$k" 2>&1 & pids+=($!); names+=("easy_$k"); done
nb() { timeout 75 "$G" --headless --path . -s tests/nearby.gd -- --no-settings --no-helper --near=$1 --port=$2 $3 > "$O/near_$3" 2>&1 & pids+=($!); names+=("near_$3"); }
slot; nb 24931 24930 host; nb 24931 24930 join; slot; nb 0 24932 tidy; slot; nb 0 24933 full
slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/fits.gd -- --no-settings --no-helper --port=24934 > "$O/fits" 2>&1 & pids+=($!); names+=("fits")
slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/fits.gd -- --no-settings --no-helper --port=24935 --phone > "$O/fits_phone" 2>&1 & pids+=($!); names+=("fits_phone")
slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/scenes.gd -- --no-settings --scenes > "$O/scenes" 2>&1 & pids+=($!); names+=("scenes")
slot; timeout 75 "$G" --headless --path . -s tests/own_sounds.gd > "$O/ownsounds" 2>&1 & pids+=($!); names+=("ownsounds")
slot; timeout 75 "$G" --headless --path . -s tests/nets.gd > "$O/nets" 2>&1 & pids+=($!); names+=("nets")
for k in "0" "1 conceded" "2"; do slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/goal_show.gd -- --no-settings set=$k > "$O/goal_${k// /_}" 2>&1 & pids+=($!); names+=("goal_$k"); done
for k in 0 1 2; do slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/save_show.gd -- --no-settings set=$k > "$O/save_$k" 2>&1 & pids+=($!); names+=("save_$k"); done
slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/draw_won.gd -- --no-settings > "$O/draw_won" 2>&1 & pids+=($!); names+=("draw_won")
slot; timeout 75 "$G" --headless --path . -s tests/weave.gd > "$O/weave" 2>&1 & pids+=($!); names+=("weave")
for t in "games=2 seed=300" "games=1 seed=401 against" "games=1 seed=402 against"; do slot; timeout 100 "$G" --headless --path . -s tests/draw_two.gd -- fouls $t > "$O/draw_two_${t// /_}" 2>&1 & pids+=($!); names+=("draw_two $t"); done
slot; timeout 75 "$G" --headless --path . -s tests/heads.gd > "$O/heads" 2>&1 & pids+=($!); names+=("heads")
slot; timeout 75 "$G" --headless --path . -s tests/slide.gd > "$O/slide" 2>&1 & pids+=($!); names+=("slide")
slot; timeout 75 "$G" --headless --path . -s tests/mates_rules.gd > "$O/mates_rules" 2>&1 & pids+=($!); names+=("mates_rules")
for k in a b; do slot; timeout 110 "$G" --headless --fixed-fps 60 --path . -s tests/calls.gd -- --no-settings --scenes part=$k > "$O/calls_$k" 2>&1 & pids+=($!); names+=("calls_$k"); done
slot; timeout 60 "$G" --headless --path . -s tests/phone_auto.gd -- --no-settings --phone > "$O/phone_auto" 2>&1 & pids+=($!); names+=("phone_auto")
slot; timeout 60 "$G" --headless --fixed-fps 60 --path . -s tests/ultra.gd -- --no-settings > "$O/ultra" 2>&1 & pids+=($!); names+=("ultra")
for k in 1 2; do slot; timeout 110 "$G" --headless --fixed-fps 60 --path . -s tests/leaks.gd -- shots=300 seed=$k > "$O/leaks_$k" 2>&1 & pids+=($!); names+=("leaks_$k"); done
slot; timeout 110 "$G" --headless --path . -s tests/smooth.gd -- --no-settings set=0 fps=60 > "$O/smooth" 2>&1 & pids+=($!); names+=("smooth")
slot; timeout 75 "$G" --headless --path . -s tests/breaks.gd > "$O/breaks" 2>&1 & pids+=($!); names+=("breaks")
slot; timeout 75 "$G" --headless --path . -s tests/rim.gd > "$O/rim" 2>&1 & pids+=($!); names+=("rim")
for k in soft near lurking far; do slot; timeout 200 "$G" --headless --path . -s tests/smart.gd -- part=$k > "$O/smart_$k" 2>&1 & pids+=($!); names+=("smart_$k"); done
mkdir "$O/angles_throwaway"; slot; LOCALAPPDATA="$(cygpath -w "$O/angles_throwaway")" timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/angles.gd -- --no-settings --best > "$O/angles" 2>&1 & pids+=($!); names+=("angles")
slot; LOCALAPPDATA="$(cygpath -w "$O/throwaway")" timeout 100 "$G" --headless --fixed-fps 60 --path . -s tests/best.gd -- --no-settings --best > "$O/best" 2>&1 & pids+=($!); names+=("best")
for k in 1 2 3; do slot; timeout 100 "$G" --headless --path . -s tests/net_push.gd -- seed=$k secs=200 > "$O/net_push$k" 2>&1 & pids+=($!); names+=("net_push$k"); done
slot; timeout 100 "$G" --headless --path . -s tests/net_push.gd -- seed=4 secs=200 loose > "$O/net_push_loose" 2>&1 & pids+=($!); names+=("net_push loose")
slot; timeout 100 "$G" --headless --fixed-fps 60 --path . -s tests/mash.gd -- --no-settings --best 4000 24 > "$O/mash24" 2>&1 & pids+=($!); names+=("mash24 best")
for k in 0 1 2 3 4; do slot; timeout 100 "$G" --headless --path . -s tests/people.gd -- set=$k > "$O/people$k" 2>&1 & pids+=($!); names+=("people$k"); done
slot; timeout 75 "$G" --headless --path . -s tests/onside.gd > "$O/onside" 2>&1 & pids+=($!); names+=("onside")
slot; timeout 75 "$G" --headless --path . -s tests/running.gd > "$O/running" 2>&1 & pids+=($!); names+=("running")
for t in "" --phone; do slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/fight_keys.gd -- --no-settings $t > "$O/fight_keys$t" 2>&1 & pids+=($!); names+=("fight_keys$t"); done
slot; timeout 90 "$G" --headless --fixed-fps 60 --path . -s tests/rinks.gd -- --no-settings > "$O/rinks" 2>&1 & pids+=($!); names+=("rinks")
slot; timeout 150 "$G" --headless --path . -s tests/slips.gd > "$O/slips" 2>&1 & pids+=($!); names+=("slips")
for k in a b c; do slot; timeout 130 "$G" --headless --path . -s tests/net_front.gd -- part=$k > "$O/net_front_$k" 2>&1 & pids+=($!); names+=("net_front_$k"); done
for k in a b c; do slot; timeout 100 "$G" --headless --path . -s tests/holding.gd -- part=$k > "$O/holding_$k" 2>&1 & pids+=($!); names+=("holding_$k"); done
for k in 0 1 2 3; do slot; timeout 280 "$G" --headless --path . -s tests/own_end.gd -- n=40 part=$k > "$O/own_end_$k" 2>&1 & pids+=($!); names+=("own_end_$k"); done
for k in medium hard; do slot; timeout 130 "$G" --headless --path . -s tests/standoff.gd -- foe=$k > "$O/standoff_$k" 2>&1 & pids+=($!); names+=("standoff_$k"); done
for t in "only=rules" "only=games seed=1" "only=games seed=3" "only=games seed=5"; do slot; timeout 110 "$G" --headless --path . -s tests/box_all.gd -- --no-settings $t > "$O/box_all_${t// /_}" 2>&1 & pids+=($!); names+=("box_all $t"); done
for t in 0 1; do slot; timeout 120 "$G" --headless --fixed-fps 60 --path . -s tests/box_five.gd -- --no-settings team=$t > "$O/box_five_$t" 2>&1 & pids+=($!); names+=("box_five $t"); done
for t in legs_through flip_over; do slot; timeout 75 "$G" --headless --path . -s tests/$t.gd -- --no-settings > "$O/$t" 2>&1 & pids+=($!); names+=("$t"); done
slot; timeout 75 "$G" --headless --path . -s tests/box_out.gd > "$O/box_out" 2>&1 & pids+=($!); names+=("box_out")
for t in "box_moods.gd"; do slot; timeout 100 "$G" --headless --fixed-fps 60 --path . -s tests/$t -- --no-settings --scenes > "$O/$t" 2>&1 & pids+=($!); names+=("$t"); done
for t in sitting deep_view leagues; do slot; timeout 100 "$G" --headless --fixed-fps 60 --path . -s tests/$t.gd -- --no-settings > "$O/$t" 2>&1 & pids+=($!); names+=("$t"); done
for k in moves began mash; do slot; timeout 75 "$G" --headless --path . -s tests/fight.gd -- --no-settings part=$k > "$O/fight_$k" 2>&1 & pids+=($!); names+=("fight_$k"); done
for k in "half=1 ko=0" "half=2 ko=1" "half=1 ko=2 boards" "half=2 ko=3 boards"; do slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/fight_film.gd -- --no-settings $k > "$O/fight_film_${k// /_}" 2>&1 & pids+=($!); names+=("fight_film $k"); done
for k in ways stumbles; do slot; timeout 75 "$G" --headless --path . -s tests/tumbles.gd -- $k > "$O/tumbles_$k" 2>&1 & pids+=($!); names+=("tumbles_$k"); done
for k in dive draw; do slot; timeout 75 "$G" --headless --path . -s tests/tackle.gd -- part=$k > "$O/tackle_$k" 2>&1 & pids+=($!); names+=("tackle_$k"); done
for k in way=0 way=1; do slot; timeout 90 "$G" --headless --fixed-fps 60 --path . -s tests/lab.gd -- --no-settings $k > "$O/lab_$k" 2>&1 & pids+=($!); names+=("lab_$k"); done
for k in 1 2 3 4; do slot; timeout 115 "$G" --headless --fixed-fps 60 --path . -s tests/polish.gd -- --no-settings seconds=50 show=4 seed=$k > "$O/polish_$k" 2>&1 & pids+=($!); names+=("polish_$k"); done
slot; timeout 75 "$G" --headless --path . -s tests/reach.gd > "$O/reach" 2>&1 & pids+=($!); names+=("reach")
for k in loose shots out size; do slot; timeout 100 "$G" --headless --path . -s tests/goalie_moves.gd -- part=$k > "$O/goalie_moves_$k" 2>&1 & pids+=($!); names+=("goalie_moves_$k"); done
for k in 0 1 2 3; do slot; timeout 110 "$G" --headless --fixed-fps 60 --path . -s tests/box_two.gd -- --no-settings order=$k > "$O/box_two_$k" 2>&1 & pids+=($!); names+=("box_two_$k"); done
slot; timeout 60 "$G" --headless --path . -s tests/grip.gd > "$O/grip" 2>&1 & pids+=($!); names+=("grip")
slot; timeout 110 "$G" --headless --path . -s tests/pack_moves.gd > "$O/pack_moves" 2>&1 & pids+=($!); names+=("pack_moves")
slot; timeout 60 "$G" --headless --path . -s tests/backhand.gd > "$O/backhand" 2>&1 & pids+=($!); names+=("backhand")
slot; timeout 60 "$G" --headless --path . -s tests/jump.gd > "$O/jump" 2>&1 & pids+=($!); names+=("jump")
slot; timeout 60 "$G" --headless --path . -s tests/backhand_play.gd > "$O/backhand_play" 2>&1 & pids+=($!); names+=("backhand_play")
for t in "" --phone; do slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/backhand_run.gd -- --no-settings $t > "$O/backhand_run$t" 2>&1 & pids+=($!); names+=("backhand_run$t"); done
for k in "level=easy part=hand" "level=medium part=hand" "level=hard part=hand" "level=medium part=far" "level=easy part=far"; do slot; timeout 170 "$G" --headless --path . -s tests/odds.gd -- $k n=60 check > "$O/odds_${k// /_}" 2>&1 & pids+=($!); names+=("odds $k"); done
for k in easy medium hard; do slot; timeout 110 "$G" --headless --path . -s tests/odds.gd -- level=$k part=cross n=8 check > "$O/cross_$k" 2>&1 & pids+=($!); names+=("cross_$k"); done
slot; timeout 60 "$G" --headless --path . -s tests/drill.gd > "$O/drill" 2>&1 & pids+=($!); names+=("drill")
slot; timeout 60 "$G" --headless --path . -s tests/line_grab.gd > "$O/line_grab" 2>&1 & pids+=($!); names+=("line_grab")
for t in "intro --intro" menu_music more_below "more_below --phone"; do set -- $t; slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/$1.gd -- --no-settings $2 > "$O/$1$2" 2>&1 & pids+=($!); names+=("$t"); done
slot; timeout 60 "$G" --headless --path . -s tests/legs.gd > "$O/legs" 2>&1 & pids+=($!); names+=("legs")
for k in offside icing penalty; do slot; timeout 110 "$G" --headless --fixed-fps 60 --path . -s tests/arm_text.gd -- --no-settings part=$k > "$O/arm_$k" 2>&1 & pids+=($!); names+=("arm_text $k"); done
for t in seen_show; do slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/$t.gd -- --no-settings > "$O/$t" 2>&1 & pids+=($!); names+=("$t"); done
for k in ice0 ice1 ice2 off0 off1 off2 pen0 pen1 count; do slot; timeout 110 "$G" --headless --fixed-fps 60 --path . -s tests/late_calls.gd -- --no-settings part=$k > "$O/late_$k" 2>&1 & pids+=($!); names+=("late_calls $k"); done
slot; timeout 75 "$G" --headless --path . -s tests/hurt_where.gd > "$O/hurt_where" 2>&1 & pids+=($!); names+=("hurt_where")
for k in "how=all seed=1" "how=big seed=2" "how=off seed=4 minutes=1" "how=all seed=4 league=women" "how=every"; do slot; timeout 130 "$G" --headless --path . -s tests/announcer.gd -- --no-settings $k > "$O/announcer_${k// /_}" 2>&1 & pids+=($!); names+=("announcer $k"); done
for k in "quality=high fps=120 hits=12 seed=2" "quality=low fps=60 hits=12 seed=3"; do set -- $k; slot; timeout 170 "$G" --headless --fixed-fps ${2#fps=} --path . -s tests/boards_shake.gd -- --no-settings $k > "$O/boards_shake_$1" 2>&1 & pids+=($!); names+=("boards_shake $k"); done
slot; timeout 110 "$G" --headless --fixed-fps 60 --path . -s tests/watching.gd -- --no-settings --scenes > "$O/watching" 2>&1 & pids+=($!); names+=("watching")
slot; timeout 170 "$G" --headless --fixed-fps 60 --path . -s tests/net_poke.gd -- --no-settings > "$O/net_poke" 2>&1 & pids+=($!); names+=("net_poke")
for t in goalie_turns ball_colour on_net own_keys limp limp_twitch walk_arm rebound to_goalie over_boards delay "menu_hits"; do slot; timeout 75 "$G" --headless --path . -s tests/$t.gd -- --no-settings > "$O/$t" 2>&1 & pids+=($!); names+=("$t"); done
for a in centre theirs own; do for k in 0.2 0.4; do slot; timeout 100 "$G" --headless --path . -s tests/draw_way.gd -- at=$a after=$k n=32 > "$O/draw_way_$a$k" 2>&1 & pids+=($!); names+=("draw_way $a $k"); done; done
for k in "at=centre" "at=theirs" "at=own" "at=centre after=0"; do slot; timeout 90 "$G" --headless --fixed-fps 60 --path . -s tests/draw_tap.gd -- --no-settings $k > "$O/draw_tap_${k// /_}" 2>&1 & pids+=($!); names+=("draw_tap $k"); done
slot; timeout 75 "$G" --headless --path . -s tests/taken_over.gd > "$O/taken_over" 2>&1 & pids+=($!); names+=("taken_over")
slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/leave.gd -- --no-settings > "$O/leave" 2>&1 & pids+=($!); names+=("leave")
for k in ahead stays broom theirs; do slot; timeout 75 "$G" --headless --fixed-fps 60 --path . -s tests/off_arm.gd -- --no-settings part=$k > "$O/off_arm_$k" 2>&1 & pids+=($!); names+=("off_arm $k"); done
slot; timeout 75 "$G" --headless --path . -s tests/hit_press.gd > "$O/hit_press" 2>&1 & pids+=($!); names+=("hit_press")
slot; timeout 75 "$G" --headless --path . -s tests/full_shots.gd -- who=steady check > "$O/full_shots" 2>&1 & pids+=($!); names+=("full_shots")
# last, when it is quieter: it checks how many presses come in on time
while [ "$(jobs -rp | wc -l)" -gt 3 ]; do sleep 0.3; done
for n in 0 1; do timeout 100 "$G" --headless --path . -s tests/crowd.gd -- --no-settings --no-helper --port=24852 to=127.0.0.1:24852 --lag=60 --loss=2 busy people=2 n=$n > "$O/two$n" 2>&1 & pids+=($!); names+=("two$n"); done
bad=0; for i in "${!pids[@]}"; do wait "${pids[$i]}"; c=$?; [ $c = 0 ] || { bad=1; lost+="FAILED PART: ${names[$i]} (exit $c, 124 = ran out of time)"$'\n'; }; done
cat "$O"/* 2>/dev/null | grep -v -E "^Godot Engine|^$|leaked at exit|at: |still in use"; grep -q -E "SCRIPT ERROR|Parse Error" "$O"/* 2>/dev/null && bad=1
echo "$((SECONDS-T0)) seconds"; echo -n "$lost"; (cd "$O"; grep -E "^FAIL|SCRIPT ERROR|Parse Error" * | cut -c1-300 | head -40)   # what went wrong comes last
rm -r "$O"; [ $bad = 0 ] && echo "== EVERYTHING PASSED" || echo "== SOMETHING FAILED"; exit $bad
