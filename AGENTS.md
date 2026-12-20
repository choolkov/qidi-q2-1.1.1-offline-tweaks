# AGENTS.md

## Purpose

Репозиторий содержит offline-патчи и конфигурации для QIDI Q2 1.1.1 (Debian 11, aarch64). Документация: `README.md`, `APPLY.md`, `patches/README.md`. `AGENTS.md` — правила для агентов.

## Access

- SSH: `mks@<printer-ip>`, авторизация по ключу или паролю.
- Root-логи читать только при необходимости; пароли, токены и ключи в репозиторий не добавлять.
- Принтер и его конфигурацию не менять без явной просьбы.

## Hard rules

- `makerbase-client.service` — приложение дисплея: не отключать и не маскировать.
- `QIDILink-client.service` — клиент мобильного приложения: держать `masked` (`/etc/systemd/system/QIDILink-client.service -> /dev/null`), чтобы он не запускался ни при ONLY LAN ON, ни при ONLY LAN OFF; `frpc` быть не должно. `disabled` недостаточно: приложение дисплея снова включает юнит. Mask снимать и сервис включать только по явной просьбе.
- `/root/.set_mac.sh` не трогать.
- Патч клиента дисплея хранится внешне: https://github.com/choolkov/qidi-q2-1.1.1-client-faststart. Не добавлять в этот репозиторий проприетарные бинарники QIDI или локальную копию того репозитория.
- Стоковые бэкапы (`*.bak`, `client.bak`) не перезаписывать.

## Verification

- После изменений проверять `systemctl --failed`, `systemctl is-active klipper moonraker klipper-mcu crowsnest ntp`, `/server/info`, `/printer/info` и свежие логи.
- Состояние `makerbase-client.service` должно быть `active`; процессов `frpc` быть не должно.
- Для Moonraker ожидается `failed_components=[]`, `warnings=[]`, `klippy_state ready`; в логе не должно быть новых `gaierror` или `Failed to update subscription`.
- Автоматических тестов в репозитории нет; проверка — read-only осмотр конфигов, сервисов и контрольных хэшей, где это применимо.

## Workflow

- Перед применением читать `APPLY.md`; сначала read-only baseline и явное подтверждение перед правкой хоста.
- Перед правкой хоста сохранять оригинал и локальную копию патча в `patches/`.
- Коммитить и пушить только по явной просьбе.
- Коммит-сообщения краткие, в стиле `Initial commit: Qidi Q2 1.1.1 offline tweaks`.
