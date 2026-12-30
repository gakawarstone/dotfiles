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
вычисляет всю конфигурацию, компилирует модули NVIDIA для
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
- Окна Zen, Telegram, MailCraft, Herdr, T3 Code и Chiaki, запуск ещё 15 программ с `--version`.
- Блокировка экрана и разблокировка паролем.
- Расшифровка секретов ключом хоста. Для теста созданы свои секреты и свой ключ.
- Настройки ARP, правило udev, подсети Docker, файрвол, вход по SSH только по ключу.
- Сеть Waydroid до и после перезапуска Docker: DHCP, DNS, исходящие соединения и запрет
  входящих. В постоянном тесте вместо Android работает сетевое пространство имён.
- Разово, 28.12.2026: `/var/lib/waydroid` с ПК скопирована командой из этого плана, Android
  загрузился с программной отрисовкой и вышел в интернет. Данные приложений были новые.
  После перезагрузки машины приложение открылось командой из ярлыка, а сервер Clash Royale
  был доступен до и после перезапуска Docker. Сама игра в виртуальной машине закрывается
  при запуске: её защита бросает исключение с кодом `02`. Причина не установлена.

### Что без железа проверить нельзя

- Драйвер на RTX 4070 SUPER: ускорение, NVENC, CUDA, игры. В виртуальной машине
  модуль загружается и сообщает, что карты нет.
- Два монитора, их частоты и переключение входа LG по DDC/CI.
- Bluetooth, Wi-Fi, Wave:3, веб-камеру, счётчик энергии, принтер и сканер.
- Обои. `hyprpaper` в виртуальной машине падает при программной отрисовке, с
  библиотеками NVIDIA и без них.
- PS5, экран на iPad, Steam и PortProton.
- Waydroid на драйвере NVIDIA, с прежними данными приложений и с Clash Royale.

## Как ПК загружается сейчас

ПК загружается в режиме BIOS (CSM), а не UEFI. Каталога `/sys/firmware/efi` нет,
GRUB установлен для `i386-pc`, а таблица разделов на NVMe имеет формат MBR. Оба
раздела вместе занимают весь диск, свободного места между ними нет.

`gkpc` рассчитан на UEFI и systemd-boot, как и ноутбук. Плата ROG STRIX B650E-F
умеет загружаться и так, и так. Пока нужен Arch, CSM в настройках платы
выключать нельзя.

`systemd-boot` устанавливается только на диск с таблицей GPT. Поэтому таблицу нужно
преобразовать, а GRUB для Arch записать в отдельный раздел BIOS на 2 МиБ. Он
помещается в свободное место перед `/boot`.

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

Решение от 28.12.2026: новый диск не покупать, ставить NixOS рядом с Arch на тот же
NVMe. Большая часть данных не нужна, её удаляем до переезда.

| Раздел | Размер | Что это |
| --- | --- | --- |
| `p3` | 2 МиБ | Загрузчик Arch для режима BIOS |
| `p1` | 203 МиБ | `/boot` Arch, не меняется |
| `p2` | 900 ГиБ вместо 1,8 ТиБ | Arch, уменьшенный |
| `p4` | 2 ГиБ | `GKPC-BOOT`, раздел EFI для NixOS |
| `p5` | около 960 ГиБ | `gkpc-root`, NixOS |

Arch остаётся рабочим и служит откатом. Но диск один: ошибка при разметке или
поломка диска затронет обе системы. Поэтому ценные данные до разметки нужно
скопировать на второй диск ПК, WALRAM на 447 ГиБ. 28.12.2026 его
[проверили](../.tasks/windows-second-disk/task.md): он исправен и пуст, но после первых
120 ГБ пишет около 33 МБ/с. Копия на 200 ГБ займёт примерно час. Для долгого хранения
он не годится, NixOS на него не ставим. Windows на него ставить только после переезда.

### Что проверено на копии разметки

28.12.2026 команды разметки выполнены в виртуальной машине на диске 8 ГиБ с такими же
границами разделов. Файлы на уменьшенном разделе не изменились. Затем с этого
диска загрузились GRUB в режиме BIOS и `systemd-boot` в режиме UEFI. Сам Arch, плата
и `nixos-install` в этой проверке не участвовали.

## Что переносить

Сейчас занято 1,2 ТБ. Чтобы раздел Arch уменьшился до 900 ГиБ, на нём должно
остаться не больше 800 ГиБ. Что удалить, решает пользователь по этому списку:

| Данные | Размер | Предложение |
| --- | --- | --- |
| Steam | 445 ГБ | Удалить игры, скачать нужные заново. Сначала проверить сохранения игр без Steam Cloud |
| `~/Games` и `~/PortProton` | 111 ГБ | Оставить игры, в которые играешь, и их сохранения |
| `~/.t3/worktrees` | 66 ГБ | Удалить через еженедельную очистку, сначала закоммитить изменения |
| `~/misc` | 48 ГБ | Просмотреть. Самое большое: `gkfeedproddb` 15 ГБ, `raspberry` 11 ГБ, `minecraft` 7 ГБ |
| `~/.cache` | 42 ГБ | Удалить, не переносить |
| `~/.local/share/llama` | 35 ГБ | Не переносить, `make models` скачает заново |
| Корзина | 31 ГБ | Просмотреть и очистить |
| `~/.soft` | 21 ГБ | Просмотреть, там старая IDEA и лаунчеры Minecraft с мирами |
| Android SDK и `~/.android` | 31 ГБ | Оставить, если нужен эмулятор |
| Flatpak | 7 ГБ | Не переносить |
| Образы и кэш сборки Docker | 68 ГБ | Не переносить, собрать заново |
| Тома Docker | 11 ГБ | Скопировать, для баз ещё и дампы |
| `/nix` | 39 ГБ | Не переносить |
| Машины в `~/vms` | 10 ГБ | Перенести |
| Waydroid: `/var/lib/waydroid` и `~/.local/share/waydroid` | 2,3 ГБ и не меньше 1,4 ГБ | Перенести, владельцев файлов не менять |
| Остальное в домашней папке | около 130 ГБ | Перенести |
| Соединения NetworkManager, сопряжения Bluetooth | меньше 1 МБ | Скопировать от root |

В `/srv` пусто. В `/opt`, кроме пакетов Arch, лежит сервер Seafile. Его журнал
начинается и заканчивается 14.04.2025, контейнера уже нет. Папка с загруженными
файлами закрыта, её размер покажет
`sudo du -sh /opt/seafile-data/seafile/seafile-data`. `/var/lib/mysql` не нужна.
Всё это остаётся на Arch.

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
5. **Удалить лишнее** по таблице выше и проверить `df -h /`: занято не больше 800 ГиБ.
6. **Скопировать ценные данные на второй диск.** Проверить через `lsblk -f`, что он
   по-прежнему пуст, создать на нём раздел ext4 с меткой `gkpc-copy` и подключить в
   `/ext`. Скопировать данные через `rsync -aHAX`, затем повторить команду с
   `--checksum --dry-run --itemize-changes`: список отличий должен быть пустым. Туда же
   скопировать `~/gkpc-host-key` и ключ SOPS. После копирования на диске окажутся
   секретные ключи, поэтому потом его нужно очистить. Это разовая копия.
7. **Отправить в Git** все незакоммиченные изменения проектов, в том числе
   `~/dotfiles`.
8. **Скачать установочный образ NixOS 26.05**, проверить контрольную сумму и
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
выключить ПК.

### 2. Разметить диск

Загрузиться с флешки в режиме UEFI и проверить, что `/sys/firmware/efi`
существует. Команды `sudo -i` и `nix-shell` открывают новую оболочку, переменные туда
не переходят. Поэтому запускать их по одной, до выбора диска:

```sh
sudo -i
```

```sh
nix-shell -p gptfdisk
```

Не выходить из этой оболочки до перезагрузки. Найти NVMe по модели и размеру:

```sh
lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL
```

Записать его путь в `disk`, заменив `X` на номер, и проверить:

```sh
disk=/dev/nvmeXn1
lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL "${disk:?}"
```

Команда должна показать только Samsung 990 PRO на 1,8T и два его раздела: `p1` с vfat и
`p2` с ext4. Если вывод другой или появилась ошибка, дальше не идти.

Сохранить старую таблицу и начало диска рядом с копией данных:

```sh
mount --mkdir /dev/disk/by-label/gkpc-copy /ext
sfdisk --dump "$disk" > /ext/table.mbr
dd if="$disk" of=/ext/disk-start.img bs=1M count=3
```

Уменьшить файловую систему Arch. `resize2fs` может работать несколько часов, прерывать
его нельзя.

```sh
e2fsck -f "${disk}p2"
resize2fs -p "${disk}p2" 880G
```

Если `resize2fs` закончился без ошибок, уменьшить раздел, преобразовать таблицу и
добавить новые разделы. Раздел должен быть больше файловой системы, поэтому здесь 900,
а не 880.

```sh
echo ',900G' | sfdisk -N 2 "$disk"
sgdisk --mbrtogpt "$disk"
sgdisk --set-alignment=1 --new=3:2048:6143 --typecode=3:ef02 "$disk"
sgdisk --new=4:0:+2G --typecode=4:ef00 --new=5:0:0 --typecode=5:8300 "$disk"
partprobe "$disk"
sgdisk --verify --print "$disk"
e2fsck -f "${disk}p2" && resize2fs "${disk}p2"
```

Преобразование таблицы стирает прежний загрузчик Arch. Его нужно записать заново до
перезагрузки:

```sh
mount --mkdir "${disk}p2" /arch
mount "${disk}p1" /arch/boot
for dir in dev proc sys; do mount --rbind "/$dir" "/arch/$dir"; done
chroot /arch /usr/bin/grub-install --target=i386-pc "$disk"
```

Перезагрузиться, выбрать в меню платы диск без пометки `UEFI` и убедиться, что **Arch
работает**. Только после этого продолжать. Затем снова загрузиться с флешки и
открыть оболочку root:

```sh
sudo -i
```

После перезагрузки переменная `disk` пуста, а номер диска мог измениться. Снова найти
NVMe через `lsblk`, задать `disk` и проверить:

```sh
disk=/dev/nvmeXn1
lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL "${disk:?}"
```

Должен быть виден Samsung 990 PRO с пятью разделами, `p4` и `p5` без файловой системы.
Только тогда создать файловые системы:

```sh
mkfs.vfat -F 32 -n GKPC-BOOT "${disk}p4"
mkfs.ext4 -L gkpc-root "${disk}p5"
mount /dev/disk/by-label/gkpc-root /mnt
mount --mkdir -o umask=077 /dev/disk/by-label/GKPC-BOOT /mnt/boot
mount --mkdir -o ro "${disk}p2" /arch
```

Конфигурация ищет разделы по этим меткам. Arch подключён только для чтения.

### 3. Скопировать данные

На новом разделе ещё нет каталогов `/home`, `/var/lib` и `/etc`. Параметр
`--mkpath` создаёт недостающие родительские каталоги.

`--groupmap` нужен, потому что группа `gws` на Arch имеет номер 1000, а в NixOS
пользователь входит в `users` с номером 100. Владельцы остальных файлов
сохраняются.

Данные Waydroid копируются отдельно и без `--groupmap`. Файлы в них принадлежат
пользователям Android, и группа 1000 там означает `system`, а не `gws`.

```sh
rsync --mkpath -aHAX --numeric-ids --groupmap=1000:100 --info=progress2 \
  --exclude=/.cache --exclude=/.nix-profile --exclude=/.local/state/nix \
  --exclude=/.local/state/home-manager --exclude=/.local/share/Trash \
  --exclude=/.local/share/flatpak --exclude=/.local/share/llama \
  --exclude=/.local/share/waydroid \
  /arch/home/gws/ /mnt/home/gws/
rsync --mkpath -aHAX --numeric-ids /arch/home/gws/.local/share/waydroid /mnt/home/gws/.local/share/
rsync --mkpath -aHAX --numeric-ids --exclude='/overlay_work/*' /arch/var/lib/waydroid/ /mnt/var/lib/waydroid/
rsync --mkpath -aHAX --numeric-ids /arch/var/lib/docker/volumes/ /mnt/var/lib/docker/volumes/
rsync --mkpath -a /arch/etc/NetworkManager/system-connections/ /mnt/etc/NetworkManager/system-connections/
rsync --mkpath -a /arch/var/lib/bluetooth/ /mnt/var/lib/bluetooth/
chmod 710 /mnt/var/lib/docker
```

В `overlay_work` лежат служебные файлы OverlayFS. Waydroid создаст их заново.

Chiaki в NixOS берётся из nixpkgs и хранит сопряжение с PS5 в `~/.config/Chiaki`.
Скопировать его из профиля Flatpak:

```sh
cp -a /mnt/home/gws/.var/app/io.github.streetpea.Chiaki4deck/config/Chiaki /mnt/home/gws/.config/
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
откроется при входе. Затем перезагрузиться и выбрать в меню платы `Linux Boot Manager`.

### 5. Проверить

- [ ] `systemctl --failed` и `systemctl --user --failed` пусты.
- [ ] `ls -l /run/secrets` показывает секреты, `git config user.email` выводит адрес.
- [ ] `nvidia-smi` видит карту. `hyprctl monitors` показывает LG на 165 Гц слева и
      Samsung на 75 Гц справа. Обои видны на обоих экранах.
- [ ] Звук, микрофон Wave:3, веб-камера, Bluetooth и геймпад.
- [ ] `ip -4 route get` до PS5 идёт через `eno1`. `cat /proc/sys/net/ipv4/conf/eno1/arp_ignore`
      выводит 1.
- [ ] `omaenergy now` показывает процессор и видеокарту.
- [ ] В [laptop.nix](../nix/home/gws/profiles/laptop.nix) `dotfiles.localModels.remoteHost`
      заменён на `gkpc`. После `ssh gkpc` и `make switch` на ноутбуке там работает `local-qwen`.
- [ ] Вход с ноутбука по SSH, LocalSend, VPN университета, печать и сканирование.
- [ ] Zen и Thunderbird открыли прежние профили. После первого запуска Zen
      выполнить `make switch`.
- [ ] Запись OBS через NVENC, `local-qwen`, диктовка, экран на iPad.
- [ ] Steam и игра с Proton. Затем игра из PortProton.
- [ ] `ps5-pro --check` находит консоль. Работают `PS5 PRO`, `PS5 PRO HDMI` и ярлык игры.

После проверки удалить `~/gkpc-host-key` на новой системе.

### 6. Вернуть Docker

`docker volume ls` должен показать прежние тома. Проекты запускать по одному через
`docker compose up -d` из их папок, начиная с баз. Если база не открывается на
скопированном томе, остановить её, создать новый том и загрузить дамп. `mysql` и
`postgres` должны иметь те же основные версии, что на Arch: 8.4 и 16.

### 7. Вернуть cron

Загрузить исправленный файл: `crontab ~/crontab.arch`.

### 8. Вернуть Waydroid

Один раз обновить настройки контейнера под новую систему. `--offline` оставляет
прежние образы. `waydroid init` не запускать.

```sh
sudo waydroid upgrade --offline
grep egl /var/lib/waydroid/waydroid_base.prop     # ro.hardware.egl=swiftshader
stat -c %u:%g ~/.local/share/waydroid/data        # 1000:1000
```

При загрузке ПК Waydroid не запускается. Служба `waydroid-container` стартует
сама, когда открывается ярлык приложения или выполняется `waydroid session start`.
Остановить её можно командой `sudo systemctl stop waydroid-container`.

Проверяй игру в полном интерфейсе (`waydroid show-full-ui`). С ярлыка, который создаёт
сам Waydroid, её окно остаётся чёрным, даже если сеть работает.

- [ ] Clash Royale загружается после перезагрузки ПК без ручных команд.
- [ ] Clash Royale подключается к серверу после `sudo systemctl restart docker`.

## Как вернуться на Arch

Раздел Arch остаётся на диске и после разметки только читается. Для возврата открыть
меню загрузки платы и выбрать этот же диск без пометки `UEFI`. Если такой строки
нет, проверить, что CSM включён.

Если Arch не загружается после разметки, запустить флешку, выполнить `sudo -i`, заново
задать и проверить `disk`, затем повторить весь блок с `grub-install`: после перезагрузки
разделы тоже нужно подключить снова. Если повреждены файлы, остаётся копия на втором диске. Вернуть
старую таблицу из `table.mbr` можно только до создания файловых систем на `p4` и `p5`.
Файловая система Arch при этом останется уменьшенной, это не мешает работе.

Файлы, созданные в NixOS, на Arch не появятся. Их нужно скопировать отдельно, а
проекты взять из Git. Нельзя копировать на Arch весь профиль Zen, Thunderbird или
Telegram, если в NixOS программа была новее.

Если NixOS загружается, но не работает последнее изменение, Arch не нужен:
достаточно `make rollback` или прошлого поколения в меню systemd-boot.

Раздел Arch не менять, пока все пункты проверки не отмечены и ПК не проработал на
NixOS хотя бы месяц. Затем отдельным решением его можно стереть и сделать разделом
для игр. Копию на втором диске до этого не удалять: регулярное резервное копирование
не настроено.

## Отличия от Arch

- **Ядро и драйвер.** Вместо `linux-zen` 7.3 обычное ядро NixOS 6.18, вместо NVIDIA
  620.85 версия 595.112. Более новой ветки в NixOS 26.05 нет.
- **Hyprland и Quickshell** старее: 0.55.4 вместо 0.57.2 и 0.3.0 вместо 0.3.2. Это
  те же версии, что на ноутбуке.
- **Вход.** tuigreet вместо SDDM с темой Orbit, как на ноутбуке.
- **Файрвол.** На Arch он выключен. В NixOS открыты SSH, mDNS, LocalSend, T3
  Code, Lan Mouse и Sunshine. Опубликованные порты Docker доступны из сети, как и
  раньше. Для серверов разработки, например Vite на 5173, порт нужно открыть.
- **Waydroid** той же версии 1.6.3, но в сборке для nftables: ядро NixOS не поддерживает
  `iptables-legacy`, который выбирает обычная сборка. Правила для `waydroid0` в
  `DOCKER-USER` возвращаются при каждом запуске Docker. Из Android доступны все
  порты самого ПК, как и на Arch.
- **IDEA** из nixpkgs хранит настройки в `IntelliJIdea2026.2`, а не в
  `IdeaIC2026.2`. При первом запуске она предложит импорт.
- **Chiaki** из nixpkgs вместо Flatpak. Flatpak в `gkpc` не установлен. Сборка с
  генерацией кадров удалена из репозитория.
- **Пути Arch.** Скрипты PS5 и локальных моделей вызывают программы из `/usr/bin`.
  В NixOS там созданы ссылки только на нужные программы.

## Не перенесено

- `nvidia-container-toolkit`: ни один контейнер не использует видеокарту.
- HPLIP и очереди печати: принтер работает без драйвера.
- Профиль eduroam и настройки Oracle SSH с ноутбука: на ПК они не используются.
- Пересылка X11 через SSH.

## Что решить до переезда

- [ ] **Какие данные удалить.** Отметить по таблице в разделе «Что переносить».
- [ ] **Второй диск** занять под разовую копию на время переезда.
- [ ] **PortProton.** Он запускается через `steam-run`, без Flatpak. Проверить игры можно
      только на видеокарте.

Уже решено 28.12.2026: генерация кадров в Chiaki не нужна, `linux-zen` не нужен,
MySQL из `/var/lib/mysql` не нужна. Имя процесса swaylock вынесено в
отдельный PR. Waydroid нужен, он описан в [waydroid.nix](../nix/hosts/gkpc/waydroid.nix).

Решено 29.12.2026: вторая учётная запись Arch и её папка не нужны, их не переносим.
