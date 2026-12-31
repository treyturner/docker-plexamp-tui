#!/usr/bin/env bash
set -euo pipefail
image=${1:?}
platform=${2:?}
config=/home/app/.config/plexamp-tui
opts=(--network none --platform "$platform" --tmpfs "$config")
usage=$(docker run --rm "${opts[@]}" "$image" plexamp-tui --help 2>&1)
grep -q 'Usage of plexamp-tui' <<< "$usage"

# Only loopback is available. The configured address differs from the default.
server=$(docker create -it "${opts[@]}" -e PUID=1234 -e PGID=2345 -e UMASK=027 \
  -e TERM=dumb --entrypoint sh "$image" -ec '
    cd /home/app/.config/plexamp-tui
    echo "{}" >plex_auth.json
    echo "{\"selected_player\":\"127.0.0.2\"}" >config.json
    cat >/tmp/player <<\EOF
#!/bin/sh
read -r method path rest
while read -r header && [ "${#header}" -gt 1 ]; do :; done
case "$path" in
  /player/playback/pause) touch /tmp/paused ;;
  /player/timeline/poll\?*) ;;
  *) exit 1 ;;
esac
printf "HTTP/1.0 200 OK\r\nContent-Type: application/xml\r\n\r\n"
echo "<MediaContainer><Timeline type=\"music\" state=\"playing\"><Track title=\"FixtureTrack\"/></Timeline></MediaContainer>"
EOF
    chmod +x /tmp/player
    nc -lk -s 127.0.0.2 -p 32500 -e /tmp/player &
    stty rows 40 cols 120
    exec docker-entrypoint.sh
  ')
trap 'docker rm -fv "$server" >/dev/null' EXIT
wait_for() {
  for _ in {1..60}; do
    if "$@"; then return; fi
    sleep 0.2
  done
  echo "Timed out waiting for $1" >&2
  exit 1
}
rendered() { docker logs "$server" 2>&1 | grep -F 'FixtureTrack' >/dev/null; }
paused() { docker exec "$server" test -f /tmp/paused; }

# Use a terminal from startup so the pause key reaches the real TUI.
# Ctrl-P Ctrl-Q detaches after the mock has observed the request.
{
  wait_for rendered
  printf p
  wait_for paused
  printf '\020\021'
} | timeout 30 script -qefc "docker start -ai $server" /dev/null >/dev/null
docker exec "$server" sh -ec '
  db=/home/app/.config/plexamp-tui/favorites.db
  [ "$(head -c 15 "$db")" = "SQLite format 3" ]
  [ "$(stat -c %u:%g "$db")" = 1234:2345 ]
'
echo 'Help, SQLite initialization, configured loopback timeline and pause passed'
