# The steps of zoom's in-game run, for amml's runner (docs/ingame.md in amml). A held Grave key zooms in, a focus loss
# resets the zoom, a second held key zooms again and its release ends the zoom.

# the zoom key: Grave (VK 0xC0), the zoom default
zoom_key=192
# the number of `zoom ended` lines before the second zoom; empty when the second zoom did not run
ended_before_second=""

ingame_play() {
  wait_line modmanager "manager enabled" 180 || true
  wait_line zoom "zoom linked" 180 || true
  wait_line loader 'top screen name .*hud_screen' 120 || return 0
  sleep 5
  alive || return 0
  echo "--- zoom"
  shot normal
  local try n
  for try in 1 2 3; do
    alive || break
    post_key "$zoom_key" down
    wait_line zoom "zoom started" 5 && break
  done
  wait_line zoom "zoom full" 5 || true
  shot zoomed
  # more shots of the held zoom: a frame that got the game field of view shows as a wider view than zoomed.png
  for n in 2 3 4; do
    sleep 0.3
    shot "zoomed-$n"
  done
  # mouse moves for the scaled look line
  post_mouse_move
  echo "--- focus loss"
  post_focus loss
  wait_line zoom 'zoom reset .*focus_lost' 15 || true
  post_key "$zoom_key" up
  sleep 2
  echo "--- second zoom"
  ended_before_second=$(count_lines zoom "zoom ended")
  post_key "$zoom_key" down
  wait_line zoom "zoom started" 15 1 || true
  post_key "$zoom_key" up
  wait_line zoom "zoom ended" 10 "$ended_before_second" || true
}

ingame_check() {
  check zoom "zoom linked" "zoom linked"
  check zoom "zoom started" "two zoom started" 2
  local full base result ended_after name
  full=$(run_lines zoom | grep -m 1 -E "zoom full" || true)
  # the zoom log writes the numbers into the message: `zoom full base=70.00 steady=70.00 result=17.50`
  base=$(printf '%s' "$full" | sed -n 's/.* base=\([-0-9.]*\).*/\1/p')
  result=$(printf '%s' "$full" | sed -n 's/.* result=\([-0-9.]*\).*/\1/p')
  if [ -n "$base" ] && [ -n "$result" ] && awk -v b="$base" -v r="$result" 'BEGIN { exit !(r * 2 < b) }'; then
    ok "zoom full base=$base result=$result (result * 2 < base)"
  else
    fail "zoom full with result * 2 < base" "line: '${full:-none}'"
  fi
  check zoom 'zoom reset .*focus_lost' "zoom reset reason=focus_lost"
  # the first zoom already ends after the focus-loss reset, so the release of the second zoom must add a line
  ended_after=$(count_lines zoom "zoom ended")
  if [ -n "$ended_before_second" ] && [ "$ended_after" -gt "$ended_before_second" ]; then
    ok "zoom ended after the second release ($ended_before_second before it, $ended_after after)"
  else
    fail "second zoom ended" "${ended_before_second:-no second zoom} before it, $ended_after after"
  fi
  check loader 'event offered .*"camera\.fov"' "event offered camera.fov"
  check loader 'event offered .*"world\.dimension_changing"' "event offered world.dimension_changing"
  check loader "camera fov thread" "camera fov thread"
  info "camera fov thread" "$(run_lines loader | grep -m 1 -o -E "camera fov thread.*" || echo none)"
  info "look speed (checked by hand)" "$(run_lines zoom | grep -m 1 -o -E "zoom look scaled.*" || echo "no zoom look scaled line")"
  info "look speed at full zoom (checked by hand)" "$(run_lines zoom | grep -m 1 -o -E "zoom look full.*" || echo "no zoom look full line")"
  info "dimension change (checked by hand)" "$(count_lines zoom 'zoom reset .*dimension') zoom reset reason=dimension, $(count_lines loader "dimension change thread") dimension change thread"
  for name in normal zoomed zoomed-2 zoomed-3 zoomed-4; do
    [ -f "$out_dir/$name.png" ] && info "screenshot" "$out_dir/$name.png"
  done
  return 0
}
