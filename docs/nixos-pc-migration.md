# План переезда рабочего ПК на NixOS

ПК работает на Arch. Конфигурация `gkpc` пока только собирается и проверяется,
дата переезда не назначена. Команды в этом плане ещё никто не выполнял на ПК.
Цифры сняты 28.12.2026, перед переездом их нужно обновить.

## Что готово

| Часть | Где описана |
| --- | --- |
| Хост, железо, сеть | [nix/hosts/gkpc](../nix/hosts/gkpc) |
| Профиль Home Manager | [gkpc.nix](../nix/home/gws/profiles/gkpc.nix), общая с Arch часть в [pc.nix](../nix/home/gws/profiles/pc.nix) |
| Проверка в виртуальной машине | [tests/gkpc-vm.nix](../tests/gkpc-vm.nix) |
| Проверка в GitHub Actions | [nix/checks/gkpc-system.nix](../nix/checks/gkpc-system.nix) |

Полная система занимает 37 ГиБ, поэтому GitHub Actions её не собирает. CI
вычисляет всю конфигурацию, компилирует модули NVIDIA и `v4l2loopback` для
текущего ядра, собирает initrd и проверяет настройки udev, sysctl и modprobe.

Собрать всю систему на Arch, ничего не активируя:

```sh
nix build --out-link /tmp/gkpc .#nixosConfigurations.gkpc.config.system.build.toplevel
```

Проверить её в виртуальной машине. Нужны KVM и 10 ГБ свободной памяти, тест идёт
около минуты, образ диска удаляется сам:

```sh
nix build -L --impure --file tests/gkpc-vm.nix --out-link /tmp/gkpc-vm
```

### Что проверено в виртуальной машине

- Запуск служб, вход через tuigreet, Hyprland, панель и автозапуск ПК.
- Окна Zen, Telegram, MailCraft, Herdr и T3 Code, запуск ещё 15 программ с `--version`.
- Блокировка экрана и разблокировка паролем.
- Расшифровка секретов ключом хоста. Для теста созданы свои секреты и свой ключ.
- Настройки ARP, правило udev, подсети Docker, файрвол, вход по SSH только по ключу.

### Что без железа проверить нельзя

- Драйвер на RTX 4070 SUPER: ускорение, NVENC, CUDA, игры. В виртуальной машине
  модуль загружается и сообщает, что карты нет.
- Два монитора, их частоты и переключение входа LG по DDC/CI.
- Bluetooth, Wi-Fi, Wave:3, веб-камеру, счётчик энергии, принтер и сканер.
- Обои. `hyprpaper` в виртуальной машине падает при программной отрисовке, с
  библиотеками NVIDIA и без них.
- PS5, экран на iPad, Steam и PortProton.

## Как ПК загружается сейчас

ПК загружается в режиме BIOS (CSM), а не UEFI. Каталога `/sys/firmware/efi` нет,
GRUB установлен для `i386-pc`, а таблица разделов на NVMe имеет формат MBR. Оба
раздела вместе занимают весь диск, свободного места между ними нет.

`gkpc` рассчитан на UEFI и systemd-boot, как и ноутбук. Плата ROG STRIX B650E-F
умеет загружаться и так, и так. Пока нужен Arch, CSM в настройках платы
выключать нельзя.

### Размер загрузочного раздела

| | Размер |
| --- | --- |
| Ядро NixOS 6.18 | 13,0 МиБ |
| initrd | 26,3 МиБ |
| Одно поколение со своим ядром | 39,3 МиБ |
| Файловая система текущего `/boot` | 199,9 МиБ |
| Из них занимает Arch | 43,1 МиБ |

Рядом с Arch поместятся три разных ядра, без Arch пять. При обновлении новое ядро
записывается раньше, чем удаляется старое, поэтому одно место всегда нужно держать
свободным. Текущего раздела мало.

Новый раздел EFI должен быть размером 2 ГиБ. `gkpc` хранит до 10 поколений, это не
больше 0,4 ГиБ. Остальное остаётся на случай, если initrd вырастет, например из-за
загрузки драйвера NVIDIA в нём.

## Куда ставить

**Рекомендую вариант А, новый диск.** Arch при этом остаётся нетронутым, а старый
диск заменяет разовую копию.

| | А. Новый NVMe от 2 ТБ | Б. Тот же диск |
| --- | --- | --- |
| Что купить | NVMe. Сначала проверить свободный слот M.2 | Внешний диск от 1,5 ТБ для копии |
| Изменения на диске Arch | Нет | Уменьшить ext4 и добавить два раздела |
| Место | Помещается всё | Около 540 ГБ на NixOS и новые файлы. Steam придётся читать с раздела Arch |
| Возврат на Arch | Выбрать старый диск в меню загрузки | Выбрать старую загрузку, если разделы не повреждены. Иначе восстановить копию |

Для варианта Б уменьшать раздел нужно с установочной флешки, только после
проверенной копии. До начала нужно убедиться, что плата находит раздел EFI на
диске с MBR. Дальше план описывает вариант А.

Второй диск с Windows в плане не участвует. Его состояние проверяется отдельно.

## Что переносить

| Данные | Размер | Как |
| --- | --- | --- |
| Домашняя папка без строк ниже | около 400 ГБ | `rsync` с выключенного Arch |
| Steam | 445 ГБ | Вместе с домашней папкой, путь тот же |
| Другие игры и PortProton | 111 ГБ | Вместе с домашней папкой |
| Машины в `~/vms` | 10 ГБ | Вместе с домашней папкой |
| `~/.cache` | 42 ГБ | Не переносить |
| Тома Docker | 11 ГБ | Скопировать `volumes`, для баз ещё и дампы |
| Образы и кэш сборки Docker | 68 ГБ | Не переносить, собрать заново |
| `/nix` | 39 ГБ | Не переносить |
| Соединения NetworkManager, сопряжения Bluetooth | меньше 1 МБ | Скопировать от root |

## Подготовка на Arch

Эти шаги не меняют систему, их можно сделать заранее.

1. **Обновить конфигурацию.** Запустить `make -C nix update`, `make check`, полную
   сборку и тест в виртуальной машине. Версия в
   [zen-browser.nix](../nix/packages/zen-browser.nix) должна быть не старее Zen на
   Arch, иначе Zen откажется открывать профиль. То же проверить для Thunderbird.
2. **Создать ключ хоста.** NixOS расшифровывает секреты ключом SSH хоста. Если
   создать его до установки, секреты будут доступны с первой загрузки, а личный
   ключ никуда копировать не придётся.

   ```sh
   install -d -m 700 ~/gkpc-host-key
   ssh-keygen -t ed25519 -N "" -C root@gkpc -f ~/gkpc-host-key/ssh_host_ed25519_key
   nix shell nixpkgs#ssh-to-age -c ssh-to-age < ~/gkpc-host-key/ssh_host_ed25519_key.pub
   ```

   Последняя команда выводит открытый ключ. Его нужно добавить в
   [.sops.yaml](../nix/.sops.yaml) как `host_gkpc` и перешифровать секреты. Личный
   ключ для этого уже есть на ПК.

   ```sh
   cd ~/dotfiles/nix
   for file in secrets/*; do nix shell nixpkgs#sops -c sops updatekeys --yes "$file"; done
   ```

   Изменения закоммитить. Закрытый ключ остаётся только в `~/gkpc-host-key`.
   Правило в `.sops.yaml` одно на все файлы, поэтому ПК сможет прочитать и
   профиль eduroam, хотя не использует его.
3. **Записать список проектов Docker** и папки, из которых они запускаются:
   `docker compose ls --all`. Образы, для которых нет Dockerfile, сохранить через
   `docker save`.
4. **Сохранить задания cron:** `crontab -l > ~/crontab.arch`. Пути к
   `~/.nix-profile/bin` заменить на `/etc/profiles/per-user/gws/bin`.
5. **Отправить в Git** все незакоммиченные изменения проектов, в том числе
   `~/dotfiles`.
6. **Скачать установочный образ NixOS 26.05**, проверить контрольную сумму и
   записать на флешку. Образ должен загружаться в режиме UEFI.

## День переезда

### 1. Остановить Arch

Сделать дампы баз, пока контейнеры работают. Имя пользователя и пароль каждый
контейнер берёт из своих переменных.

```sh
install -d -m 700 ~/db-dumps
docker exec postgres sh -c 'pg_dumpall -U "${POSTGRES_USER:-postgres}"' > ~/db-dumps/postgres.sql
docker exec mysql sh -c 'mysqldump --all-databases --single-transaction --routines --events -uroot -p"$MYSQL_ROOT_PASSWORD"' > ~/db-dumps/mysql.sql
tail -n 5 ~/db-dumps/*.sql
```

В конце обоих файлов должна быть строка о завершении дампа (`dump complete`,
`Dump completed`). Затем закрыть
программы, остановить Docker (`sudo systemctl stop docker.socket docker`) и
выключить ПК. Установить новый диск.

### 2. Разметить новый диск

Загрузиться с флешки в режиме UEFI и проверить, что `/sys/firmware/efi`
существует. Найти новый диск по модели и размеру через `lsblk -o NAME,SIZE,MODEL`.
**Старый диск тоже может называться `nvme0n1`, номера меняются между загрузками.**

```sh
sudo -i
new=/dev/nvmeXn1        # новый диск
arch=/dev/nvmeYn1p2     # раздел Arch, 1,8T ext4
lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL "$new" "$arch"
```

Новый диск должен быть пустым. Только после этого продолжать:

```sh
parted --script "$new" mklabel gpt mkpart ESP fat32 1MiB 2GiB set 1 esp on mkpart root ext4 2GiB 100%
mkfs.vfat -F 32 -n GKPC-BOOT "${new}p1"
mkfs.ext4 -L gkpc-root "${new}p2"
mount /dev/disk/by-label/gkpc-root /mnt
mount --mkdir -o umask=077 /dev/disk/by-label/GKPC-BOOT /mnt/boot
mount --mkdir -o ro,noload "$arch" /arch
```

Конфигурация ищет разделы по этим меткам. Arch подключён только для чтения.

### 3. Скопировать данные

`--groupmap` нужен, потому что группа `gws` на Arch имеет номер 1000, а в NixOS
пользователь входит в `users` с номером 100. Владельцы остальных файлов
сохраняются.

```sh
rsync -aHAX --numeric-ids --groupmap=1000:100 --info=progress2 \
  --exclude=/.cache --exclude=/.nix-profile --exclude=/.local/state/nix \
  --exclude=/.local/state/home-manager \
  /arch/home/gws/ /mnt/home/gws/
rsync -aHAX --numeric-ids /arch/var/lib/docker/volumes/ /mnt/var/lib/docker/volumes/
rsync -a /arch/etc/NetworkManager/system-connections/ /mnt/etc/NetworkManager/system-connections/
rsync -a /arch/var/lib/bluetooth/ /mnt/var/lib/bluetooth/
chmod 710 /mnt/var/lib/docker
```

Ссылки Home Manager из Arch указывают в старый `/nix/store`. Сначала посмотреть
список, потом удалить:

```sh
find /mnt/home/gws -xdev -type l \( -lname '/nix/store/*' -o -lname '*/.config/sops-nix/*' \) > /tmp/links
less /tmp/links
xargs -d '\n' rm -- < /tmp/links
```

### 4. Установить NixOS

Папка `~/dotfiles` уже скопирована. Рабочий стол ссылается на неё, без неё Home
Manager не активируется.

```sh
install -d -m 755 /mnt/etc/ssh
install -m 600 /mnt/home/gws/gkpc-host-key/ssh_host_ed25519_key /mnt/etc/ssh/
install -m 644 /mnt/home/gws/gkpc-host-key/ssh_host_ed25519_key.pub /mnt/etc/ssh/
git config --global --add safe.directory /mnt/home/gws/dotfiles
nixos-install --flake /mnt/home/gws/dotfiles#gkpc --no-root-passwd \
  --option extra-substituters https://gakawarstone.cachix.org \
  --option extra-trusted-public-keys gakawarstone.cachix.org-1:/7OF/5iTdONA4XPxuCK3jgPORZ6gqVhorrIMn4btW84=
nixos-enter --root /mnt -c 'passwd gws'
```

Если задать `gws` тот же пароль, что и на Arch, хранилище паролей GNOME Keyring
откроется при входе. Затем перезагрузиться и выбрать в меню платы новый диск.

### 5. Проверить

- [ ] `systemctl --failed` и `systemctl --user --failed` пусты.
- [ ] `ls -l /run/secrets` показывает секреты, `git config user.email` выводит адрес.
- [ ] `nvidia-smi` видит карту. `hyprctl monitors` показывает LG на 165 Гц слева и
      Samsung на 75 Гц справа. Обои видны на обоих экранах.
- [ ] Звук, микрофон Wave:3, веб-камера, Bluetooth и геймпад.
- [ ] `ip -4 route get` до PS5 идёт через `eno1`. `cat /proc/sys/net/ipv4/conf/eno1/arp_ignore`
      выводит 1.
- [ ] `omaenergy now` показывает процессор и видеокарту.
- [ ] Вход с ноутбука по SSH, LocalSend, VPN университета, печать и сканирование.
- [ ] Zen и Thunderbird открыли прежние профили. После первого запуска Zen
      выполнить `make switch`.
- [ ] Запись OBS через NVENC, `local-qwen`, диктовка, экран на iPad.
- [ ] Steam и игра с Proton. Затем игра из PortProton.
- [ ] `flatpak update --user` скачал драйвер новой версии для Chiaki.

После проверки удалить `~/gkpc-host-key` на новой системе.

### 6. Вернуть Docker

`docker volume ls` должен показать прежние тома. Проекты запускать по одному через
`docker compose up -d` из их папок, начиная с баз. Если база не открывается на
скопированном томе, остановить её, создать новый том и загрузить дамп. `mysql` и
`postgres` должны иметь те же основные версии, что на Arch: 8.4 и 16.

### 7. Вернуть cron

Загрузить исправленный файл: `crontab ~/crontab.arch`.

## Как вернуться на Arch

Диск Arch во время переезда только читается, поэтому возврат занимает одну
перезагрузку: открыть меню загрузки платы и выбрать старый диск, запись без `UEFI`.
Если её нет, проверить, что CSM включён.

Файлы, созданные в NixOS, на Arch не появятся. Их нужно скопировать отдельно, а
проекты взять из Git. Нельзя копировать на Arch весь профиль Zen, Thunderbird или
Telegram, если в NixOS программа была новее.

Если NixOS загружается, но не работает последнее изменение, Arch не нужен:
достаточно `make rollback` или прошлого поколения в меню systemd-boot.

Старый диск не менять, пока все пункты проверки не отмечены и ПК не проработал на
NixOS хотя бы месяц. Стирать его нужно отдельным решением. После этого копии данных
больше не будет, потому что регулярное резервное копирование не настроено.

## Отличия от Arch

- **Ядро и драйвер.** Вместо `linux-zen` 7.3 обычное ядро NixOS 6.18, вместо NVIDIA
  620.85 версия 595.112. Более новой ветки в NixOS 26.05 нет.
- **Hyprland и Quickshell** старее: 0.55.4 вместо 0.57.2 и 0.3.0 вместо 0.3.2. Это
  те же версии, что на ноутбуке.
- **Вход.** tuigreet вместо SDDM с темой Orbit, как на ноутбуке.
- **Файрвол.** На Arch он выключен. В NixOS открыты SSH, mDNS, LocalSend, T3
  Code, Lan Mouse и Sunshine. Опубликованные порты Docker доступны из сети, как и
  раньше. Для серверов разработки, например Vite на 5173, порт нужно открыть.
- **IDEA** из nixpkgs хранит настройки в `IntelliJIdea2026.2`, а не в
  `IdeaIC2026.2`. При первом запуске она предложит импорт.
- **Пути Arch.** Скрипты PS5 и локальных моделей вызывают программы из `/usr/bin`.
  В NixOS там созданы ссылки только на нужные программы.

## Не перенесено

- `nvidia-container-toolkit`: ни один контейнер не использует видеокарту.
- HPLIP и очереди печати: принтер работает без драйвера.
- Профиль eduroam и настройки Oracle SSH с ноутбука: на ПК они не используются.
- Пересылка X11 через SSH.

## Что решить до переезда

- [ ] Купить новый NVMe или выбрать вариант Б.
- [ ] **Chiaki с генерацией кадров.** Программа собрана с библиотеками Arch и в
      NixOS не запустится. От неё зависят ярлыки игр и `PS5 PRO HDMI`. Нужен пакет Nix.
- [ ] **PortProton.** Он запускается через `steam-run`. Проверить это можно только на
      видеокарте. Запасной вариант: PortProton из Flatpak.
- [ ] **Имя процесса swaylock.** В NixOS он называется `.swaylock-wrapp`, а
      `bins/lock` и [idle.nix](../nix/home/gws/desktop/idle.nix) ищут `swaylock`.
      Поэтому второе правило выключения экрана не срабатывает. На ноутбуке то же
      условие останавливает отложенный сон от батареи. Исправление изменит поведение ноутбука.
- [ ] **Waydroid.** Данные есть, служба выключена. Нужен ли он?
- [ ] **Вторая учётная запись** на Arch. В NixOS её нет. Нужны ли она и её папка?
- [ ] **Старые данные** в `/opt`, `/srv` и `/var/lib/mysql`. Проверить от root, что
      там нет нужного.
- [ ] **Ядро.** Нужен ли `linux-zen`? Он есть в nixpkgs.
