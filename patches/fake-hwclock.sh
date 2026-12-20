#!/bin/sh
# fake-hwclock: persist clock across reboots (no RTC)
FILE=/etc/fake-hwclock.data
case "$1" in
  save)
    date -u '+%Y-%m-%d %H:%M:%S' > "$FILE"
    ;;
  load)
    if [ -f "$FILE" ]; then
      SAVED=$(cat "$FILE" 2>/dev/null)
      if [ -n "$SAVED" ]; then
        SAVED_EPOCH=$(date -u -d "$SAVED" +%s 2>/dev/null || echo 0)
        NOW_EPOCH=$(date -u +%s)
        # only step forward if saved time is newer than current
        if [ "$SAVED_EPOCH" -gt "$NOW_EPOCH" ] 2>/dev/null; then
          date -u -s "$SAVED" >/dev/null 2>&1 || true
        fi
      fi
    fi
    ;;
  *)
    echo "Usage: $0 {save|load}" >&2
    exit 1
    ;;
esac
