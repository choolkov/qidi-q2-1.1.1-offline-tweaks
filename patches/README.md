# patches/ — индекс файлов и их назначения

Совместимость: QIDI Q2 1.1.1 (Debian 11, aarch64).

Полная последовательность применения, бэкапы, проверка и откат: [APPLY.md](../APPLY.md).

Файлы в этом каталоге — текстовые патчи и конфигурации. Проприетарные бинарники QIDI и локальная копия внешнего репозитория сюда не добавляются. Перед правкой хоста создаются бэкапы по шаблону `*.bak-<timestamp>`; стоковые `*.bak` не перезаписываются.

## Системное время

| Файл | Установка | Результат |
| --- | --- | --- |
| `fake-hwclock.sh` | `/usr/local/sbin/fake-hwclock`, mode 0755 | `save`/`load` времени в `/etc/fake-hwclock.data` (UTC) |
| `fake-hwclock.service` | `/etc/systemd/system/fake-hwclock.service` | restore времени до старта сервисов; `enabled/active` |
| `fake-hwclock.timer` | `/etc/systemd/system/fake-hwclock.timer` | периодическое сохранение; `enabled/active` |
| `fake-hwclock-save.service` | `/etc/systemd/system/fake-hwclock-save.service` | цель таймера, без секции `[Install]` |

Целевое состояние: `fake-hwclock.service` и `fake-hwclock.timer` в `active`.

`fake-hwclock` сохраняет время между перезагрузками, но не заменяет NTP. Источник синхронизации (в исходном окружении — локальный роутер через `ntpd`) настраивается отдельно и не входит в репозиторий.

## Moonraker

| Файл | Назначение |
| --- | --- |
| `moonraker-announcements-offline.patch` | добавляет `enable` в `announcements.py`; при `False` таймер обновлений не стартует |
| `moonraker.conf.diff` | добавляет в `moonraker.conf` секцию `[announcements]` с `enable: False` |

Ожидаемый фрагмент `moonraker.conf`:

```ini
[announcements]
enable: False
```

## Системные конфигурации

| Файл | Куда применяется | Результат |
| --- | --- | --- |
| `moonraker.conf.cors.diff` | `/home/mks/printer_data/config/moonraker.conf` | только локальные CORS-домены: `localhost`, `127.0.0.1`, `<printer-ip>`, `*.lan`, `*.local` |
| `mcu-id.sh.patch` | `/root/mcu-id.sh` | добавлен `fi`, в конце `exit 0`; устранён failed unit `makerbase-byid.service` |
| `rockchip.sh.patch` | `/etc/init.d/rockchip.sh` | `hwclock --systohc \|\| true`; ожидается `/usr/local/first_boot_flag` |
| `journald-10-offline.conf` | `/etc/systemd/journald.conf.d/10-offline.conf` | `SystemMaxUse=200M`, `RuntimeMaxUse=32M`, `MaxRetentionSec=7day` |

## Сетевой клиент QIDILink

| Файл | Роль | Состояние на хосте |
| --- | --- | --- |
| `qidilink-client-offline.dropin.conf` | историческая копия drop-in (`ExecStart=/bin/true`, `Restart=no`) | на хосте не применяется: unit замаскирован |
| — | `/etc/systemd/system/QIDILink-client.service` | symlink → `/dev/null`, `masked/inactive` |

`QIDILink-client.service` — клиент мобильного приложения, не часть печатающего стека. `disabled` недостаточно: при ONLY LAN OFF приложение дисплея снова включает юнит. Маска блокирует запуск при любом положении ONLY LAN. `frpc` отсутствует. `makerbase-client.service` не маскируется и остаётся `active`.

Проверка: `systemctl is-enabled QIDILink-client.service` = `masked`, `systemctl is-active QIDILink-client.service` = `inactive`, `pgrep -a frpc` — пусто.

## Проверка MAC (makerbase-mac)

| Файл | Куда применяется | Результат |
| --- | --- | --- |
| `makerbase-mac-disable.sh` | выполняется на хосте от root | `makerbase-mac.service` = `inactive/disabled`; `/root/.set_mac.sh` не меняется |

Стоковый `/root/.set_mac.sh` запускается юнитом `makerbase-mac.service` и в цикле пишет в syslog `waiting for new ip then to check mac`, когда `eth0` без IPv4. Юнит не относится к печатающему стеку: он смотрит только `eth0`, поэтому на Wi‑Fi, Klipper и Moonraker не влияет. `makerbase-client.service` (дисплей) не трогается.

Скрипт поддерживает три режима: `apply` (по умолчанию — baseline, `stop` + `disable`, проверка), `check` (только read-only состояние) и `restore` (`enable --now`). Маска не ставится: юнит остаётся `disabled`, а не `masked`.

Проверка: `systemctl is-active makerbase-mac.service` = `inactive`, `systemctl is-enabled makerbase-mac.service` = `disabled`, процесса `.set_mac.sh` нет, `makerbase-client.service` active.

## Клиент дисплея

Источник: https://github.com/choolkov/qidi-q2-1.1.1-client-faststart

Выполняется патч `/home/mks/QD_Q2/bin/client` (процесс `makerbase-client.service`), не Moonraker/Klipper.

Четыре точки (виртуальный адрес → смещение в файле), байты `00008012c0035fd6`:

| Функция | Виртуальный адрес | Смещение в файле | Результат |
| --- | --- | --- | --- |
| `get_online_update_info` | `0x6d7270` | `0x2d7270` | проверка обновлений отключена |
| `updateDeviceWithSn` | `0x632224` | `0x232224` | отправка сведений об устройстве отключена |
| поток `deviceCheckStatusWithSn` | `0x6331c0` | `0x2331c0` | периодическая телеметрия отключена |
| загрузка `servers.json` | `0x681614` | `0x281614` | синхронный HTTP-запрос отключён |

Контрольные хэши:

| Состояние | SHA-256 |
| --- | --- |
| Сток | `fa63e0a735f7ccb794d8b4a67f1472111434c6389a5533ff80ec41481f315d03` |
| 4 патча | `cab53c0e1767d1db53b94260ae6be0e9f282ef412573b5a9001eacb00c9f676b` |

Локальные обращения к Moonraker `127.0.0.1:7125` сохраняются.

## Ссылки

- Обзор репозитория: [README.md](../README.md)
- Применение, бэкапы, проверка и откат: [APPLY.md](../APPLY.md)
- Локальные заметки (`progress.md`, `offline-check-plan.md`, `*-notes.md`) в git не добавляются.
