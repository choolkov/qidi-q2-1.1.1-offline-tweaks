#!/bin/sh
# QIDI Q2 1.1.1: отключение makerbase-mac.service (стоковая проверка MAC).
#
# Юнит запускает /root/.set_mac.sh, который смотрит только eth0 и в цикле
# пишет в syslog "waiting for new ip then to check mac", когда у eth0 нет
# IPv4. На Wi-Fi, Klipper, Moonraker и печать он не влияет.
#
# ВАЖНО: сам /root/.set_mac.sh НЕ изменяется. Не путать с
# makerbase-client.service (приложение дисплея) — его отключать нельзя.
# Известный хэш стокового скрипта на 1.1.1:
#   4e770734a02c002c7d0da8f1bc196352bfdf966250c6b5f892f66f0d1c62ba90
#
# Использование: sudo sh makerbase-mac-disable.sh {apply|restore|check}
set -e

UNIT=makerbase-mac.service

state() {
    printf 'is-active:  %s\n' "$(systemctl is-active "$UNIT" 2>&1 || true)"
    printf 'is-enabled: %s\n' "$(systemctl is-enabled "$UNIT" 2>&1 || true)"
    ps -eo pid,cmd | grep -F '.set_mac.sh' | grep -v grep || printf 'process: none\n'
}

apply() {
    if [ "$(systemctl is-enabled "$UNIT" 2>/dev/null || true)" = "masked" ]; then
        printf '%s is masked; run "systemctl unmask %s" first\n' "$UNIT" "$UNIT" >&2
        exit 1
    fi

    echo "=== baseline ==="
    state
    sha256sum /root/.set_mac.sh

    echo "=== apply: stop + disable (no mask) ==="
    systemctl stop "$UNIT"
    systemctl disable "$UNIT"

    echo "=== verify ==="
    state
    enabled=$(systemctl is-enabled "$UNIT" 2>/dev/null || true)
    active=$(systemctl is-active "$UNIT" 2>/dev/null || true)
    [ "$enabled" = "disabled" ] || { printf 'unexpected is-enabled: %s\n' "$enabled" >&2; exit 1; }
    [ "$active" = "inactive" ] || { printf 'unexpected is-active: %s\n' "$active" >&2; exit 1; }
    echo "OK: $UNIT disabled, /root/.set_mac.sh unchanged"
}

restore() {
    echo "=== restore: enable --now ==="
    systemctl enable --now "$UNIT"
    state
}

case "${1:-apply}" in
    apply)   apply ;;
    restore) restore ;;
    check)   state ;;
    *)
        echo "Usage: $0 {apply|restore|check}" >&2
        exit 1
        ;;
esac
