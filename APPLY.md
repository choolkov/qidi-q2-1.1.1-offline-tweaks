# Применение offline-твиков на QIDI Q2 1.1.1

Инструкция для другого пользователя. Подходит для ручного применения и для работы с AI-агентом.

Проверено на QIDI Q2 1.1.1 (Debian 11, aarch64). Патч клиента дисплея описан во внешнем репозитории: https://github.com/choolkov/qidi-q2-1.1.1-client-faststart

> Патч не является официальным обновлением QIDI. Перед изменениями сохраните оригиналы. Используйте на свой страх и риск.

## 0. Правила безопасности

- Подключайтесь как `mks@<printer-ip>`; пароль и ключи храните вне репозитория.
- `makerbase-client.service` — приложение дисплея: **не отключать и не маскировать**.
- `QIDILink-client.service` — клиент мобильного приложения: держать **masked**; `disabled` недостаточно, при ONLY LAN OFF дисплейное приложение снова включает юнит.
- `/root/.set_mac.sh` не трогать.
- Стоковые бэкапы (`*.bak`, `client.bak`) не перезаписывать.
- Не добавлять в репозиторий проприетарные бинарники QIDI, локальную копию внешнего репозитория, пароли, токены, ключи, логи и локальные заметки (`*-notes.md`, `progress.md`, `offline-check-plan.md`).
- Если версия прошивки отличается от 1.1.1 — остановиться: адреса патчей нужно пересчитывать.

## 1. Read-only baseline

До изменений снимите состояние:

```bash
ssh mks@<printer-ip>

systemctl is-active klipper moonraker klipper-mcu crowsnest ntp makerbase-client
systemctl is-enabled QIDILink-client.service
systemctl is-active QIDILink-client.service
systemctl is-enabled makerbase-mac.service
systemctl is-active makerbase-mac.service
systemctl --failed
pgrep -a frpc || true
sha256sum /home/mks/QD_Q2/bin/client

curl -s http://127.0.0.1:7125/server/info
curl -s http://127.0.0.1:7125/printer/info
```

Ожидаемое после применения: core-сервисы `active`, `systemctl --failed` пусто, QIDILink `masked/inactive`, `frpc` нет, `klippy_state=ready`, `failed_components=[]`, `warnings=[]`, `state=ready`.

## 2. Бэкапы

Создайте бэкапы с уникальным суффиксом времени, если их ещё нет:

```bash
TS=$(date +%Y%m%d-%H%M%S)
sudo cp -a /home/mks/QD_Q2/bin/client /home/mks/QD_Q2/bin/client.bak-$TS
sudo cp -a /home/mks/printer_data/config/moonraker.conf /home/mks/printer_data/config/moonraker.conf.bak-$TS
sudo cp -a /home/mks/moonraker/moonraker/components/announcements.py /home/mks/moonraker/moonraker/components/announcements.py.bak-$TS
sudo cp -a /root/mcu-id.sh /root/mcu-id.sh.bak-$TS
sudo cp -a /etc/init.d/rockchip.sh /etc/init.d/rockchip.sh.bak-$TS
sudo cp -a /etc/systemd/system/QIDILink-client.service /etc/systemd/system/QIDILink-client.service.bak-$TS
```

Пароль sudo вводится по запросу, в commands он не сохраняется.

## 3. Патчи из этого репозитория

Скопируйте репозиторий на рабочую машину и зайдите в `patches/`. Все patch-файлы рассчитаны на ПО 1.1.1; сначала запускайте `--dry-run`.

### 3.1 fake-hwclock (нет RTC)

```bash
sudo install -m 755 fake-hwclock.sh /usr/local/sbin/fake-hwclock
sudo cp fake-hwclock.service fake-hwclock.timer fake-hwclock-save.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now fake-hwclock.service fake-hwclock.timer
```

> `fake-hwclock` не синхронизирует время по сети: он только восстанавливает последнюю сохранённую метку при загрузке. В исходном окружении синхронизация шла от локального роутера через `ntpd`; у другого пользователя источник и адрес будут другими. Настройте любой доступный NTP-источник самостоятельно — это **не входит в состав этого репозитория**. Например, в `/etc/ntp.conf` укажите `server <ntp-server> iburst`, затем `sudo systemctl restart ntp`. Проверка: `timedatectl` и `ntpq -p`. Не добавляйте реальный адрес роутера в репозиторий.

Конфиг journald:

```bash
sudo cp journald-10-offline.conf /etc/systemd/journald.conf.d/10-offline.conf
sudo systemctl restart systemd-journald
```

`journalctl --disk-usage` может некоторое время показывать больше `200M`: лимит применяется при ротации/перезапуске.

### 3.2 Moonraker: announcements offline

```bash
sudo patch --dry-run -u /home/mks/moonraker/moonraker/components/announcements.py -i moonraker-announcements-offline.patch
sudo patch -u /home/mks/moonraker/moonraker/components/announcements.py -i moonraker-announcements-offline.patch
python3 -m py_compile /home/mks/moonraker/moonraker/components/announcements.py

sudo patch --dry-run -u /home/mks/printer_data/config/moonraker.conf -i moonraker.conf.diff
sudo patch -u /home/mks/printer_data/config/moonraker.conf -i moonraker.conf.diff

sudo patch --dry-run -u /home/mks/printer_data/config/moonraker.conf -i moonraker.conf.cors.diff
sudo patch -u /home/mks/printer_data/config/moonraker.conf -i moonraker.conf.cors.diff

sudo systemctl restart moonraker
```

В `moonraker.conf` ожидается `[announcements]` с `enable: False`, а `cors_domains` — только локальные записи и `http://<printer-ip>`.

### 3.3 Systemd-скрипты

```bash
sudo patch --dry-run -u /root/mcu-id.sh -i mcu-id.sh.patch
sudo patch -u /root/mcu-id.sh -i mcu-id.sh.patch

sudo patch --dry-run -u /etc/init.d/rockchip.sh -i rockchip.sh.patch
sudo patch -u /etc/init.d/rockchip.sh -i rockchip.sh.patch
```

Ожидается `fi` перед блоком очистки UI-логов, `exit 0` в конце `/root/mcu-id.sh` и `hwclock --systohc || true` в `/etc/init.d/rockchip.sh`.

### 3.4 QIDILink: маскировка

Не трогайте `makerbase-client.service`.

```bash
TS=$(date +%Y%m%d-%H%M%S)
if [ -e /etc/systemd/system/QIDILink-client.service ]; then
  sudo cp -a /etc/systemd/system/QIDILink-client.service /etc/systemd/system/QIDILink-client.service.bak-$TS
  sudo mv /etc/systemd/system/QIDILink-client.service /etc/systemd/system/QIDILink-client.service.disabled-$TS
fi
if [ -f /etc/systemd/system/QIDILink-client.service.d/10-offline.conf ]; then
  sudo mv /etc/systemd/system/QIDILink-client.service.d/10-offline.conf \
          /etc/systemd/system/QIDILink-client.service.d/10-offline.conf.disabled-$TS
fi
sudo systemctl daemon-reload
sudo systemctl mask QIDILink-client.service
```

Проверка:

```bash
systemctl is-enabled QIDILink-client.service   # masked
systemctl is-active QIDILink-client.service    # inactive
ls -l /etc/systemd/system/QIDILink-client.service  # -> /dev/null
pgrep -a frpc                                  # пусто
```

Drop-in `qidilink-client-offline.dropin.conf` в репозитории оставлен как историческая копия; на хосте он не нужен, если юнит замаскирован.

### 3.5 makerbase-mac: отключение проверки MAC на eth0

Не трогайте `/root/.set_mac.sh` и `makerbase-client.service`.

```bash
sudo sh makerbase-mac-disable.sh apply
```

Скрипт снимает baseline (состояние юнита и хэш скрипта), останавливает и отключает юнит **без маскировки**, затем проверяет результат. Ожидается `is-active=inactive`, `is-enabled=disabled`, процесса `.set_mac.sh` нет. Юнит смотрит только `eth0` и не влияет на Wi‑Fi, Klipper или печать; правки файлов на хосте нет, меняется только состояние systemd.

Режим `sudo sh makerbase-mac-disable.sh check` показывает состояние без изменений. Если юнит уже замаскирован, скрипт остановится с сообщением — сначала `sudo systemctl unmask makerbase-mac.service`.

## 4. Патч клиента дисплея

Клонируйте внешний репозиторий **вне** этого репозитория:

```bash
git clone https://github.com/choolkov/qidi-q2-1.1.1-client-faststart.git /tmp/qidi-client-faststart
cd /tmp/qidi-client-faststart

python3 tools/patch_client.py --path /home/mks/QD_Q2/bin/client --dry-run
python3 tools/patch_client.py --path /home/mks/QD_Q2/bin/client
sudo systemctl restart makerbase-client.service
```

Контрольные хэши:

| Состояние | SHA-256 |
| --- | --- |
| Сток | `fa63e0a735f7ccb794d8b4a67f1472111434c6389a5533ff80ec41481f315d03` |
| 4 патча | `cab53c0e1767d1db53b94260ae6be0e9f282ef412573b5a9001eacb00c9f676b` |

Четыре точки (виртуальный адрес → смещение в файле), байты `00008012c0035fd6`:

| Функция | Виртуальный адрес | Смещение в файле |
| --- | --- | --- |
| `get_online_update_info` | `0x6d7270` | `0x2d7270` |
| `updateDeviceWithSn` | `0x632224` | `0x232224` |
| поток `deviceCheckStatusWithSn` | `0x6331c0` | `0x2331c0` |
| загрузка `servers.json` | `0x681614` | `0x281614` |

## 5. Чеклист проверки

```bash
systemctl is-active klipper moonraker klipper-mcu crowsnest ntp fake-hwclock fake-hwclock.timer makerbase-client
systemctl is-enabled QIDILink-client.service
systemctl is-active QIDILink-client.service
systemctl is-enabled makerbase-mac.service
systemctl is-active makerbase-mac.service
systemctl --failed
pgrep -a frpc || true
sha256sum /home/mks/QD_Q2/bin/client

curl -s http://127.0.0.1:7125/server/info
curl -s http://127.0.0.1:7125/printer/info

cd /home/mks/printer_data/logs
for s in gaierror "Failed to update subscription" ERROR Traceback; do printf '%s: ' "$s"; grep -c "$s" moonraker.log || true; done
```

Ожидается:

- все core-сервисы `active`, `systemctl --failed` пусто;
- `QIDILink-client.service` = `masked/inactive`, `frpc` отсутствует;
- `makerbase-mac.service` = `disabled/inactive`, процесса `.set_mac.sh` нет, `makerbase-client.service` остаётся active;
- `/server/info`: `klippy_state=ready`, `failed_components=[]`, `warnings=[]`;
- `/printer/info`: `state=ready`;
- хэш клиента `cab53c0e…`;
- счётчики ошибок Moonraker = `0`.

## 6. Откат

- Клиент: `python3 tools/patch_client.py --path /home/mks/QD_Q2/bin/client --restore` из внешнего репозитория, затем `sudo systemctl restart makerbase-client.service`.
- QIDILink: `sudo systemctl unmask QIDILink-client.service`, восстановить unit из бэкапа, вернуть drop-in при необходимости, `sudo systemctl daemon-reload`.
- makerbase-mac: `sudo sh makerbase-mac-disable.sh restore` (эквивалентно `sudo systemctl enable --now makerbase-mac.service`).
- Остальные файлы: восстановить соответствующие `*.bak-<timestamp>`, затем перезапустить затронутые сервисы.
- Полные команды и бэкапы — в `patches/README.md`.

## 7. Работа с агентом

Можно передать агенту следующий промпт:

```text
Прочитай AGENTS.md и APPLY.md в этом репозитории. Сначала выполни только read-only проверки из раздела 1 и покажи результат. Ничего не меняй на принтере без моего явного подтверждения. После подтверждения применяй шаги 2–4 по порядку (включая 3.5), сохраняя бэкапы и не перезаписывая стоковые *.bak. Не трогай makerbase-client.service и /root/.set_mac.sh. Не добавляй в git пароли, ключи, бинарники QIDI, копию внешнего репозитория и локальные заметки. В конце выполни чеклист из раздела 5 и сообщи о любых расхождениях.
```

Агент обязан соблюдать `AGENTS.md`: принтер меняется только по явной просьбе, коммит/push — тоже только по явной просьбе.
