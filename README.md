# netplan-networkd

Набор скриптов для безопасного перевода **Ubuntu Server 26.04** с управления сетью через `NetworkManager` на связку `netplan` + `systemd-networkd` без потери SSH-доступа.

## Зачем это нужно

Многие облачные провайдеры развертывают образы Ubuntu Server с активным `NetworkManager` или нестандартной маршрутизацией (например, IPv4 с маской `/32` и шлюзом вне подсети, а также link-local шлюзами IPv6 `fe80::1`).

Скрипты автоматически снимают рабочие параметры сети с живого сервера, формируют корректный YAML-конфиг и выполняют безопасное переключение с возможностью автоматического отката.

## Состав репозитория

migrate.sh — проверка ОС, сбор сетевых параметров и генерация ./netplan-sample.yaml.
netplan-tunnelbroker.sh — генератор конфигурации туннеля Hurricane Electric (~/netplan-tunnelbroker.yaml).

```bash
git clone https://github.com/adm1n5ky/netplan-networkd.git
cd netplan-networkd
chmod +x migrate.sh netplan-tunnelbroker.sh
```
