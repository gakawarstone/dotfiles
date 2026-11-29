# WinApps on the Arch PC

WinApps uses Docker to run Windows and FreeRDP to open Windows applications.
The container is named `WinApps` and its Windows disk lives in the
`winapps_data` Docker volume.

## Install WinApps

Install the Arch packages and start Docker.

```bash
sudo pacman -Syu --needed docker docker-compose curl dialog freerdp git iproute2 libnotify openbsd-netcat
sudo systemctl enable --now docker.service
```

The desktop user needs access to Docker and the host needs `/dev/kvm`.
Use [Arch's Docker setup guide](https://wiki.archlinux.org/title/Docker#Installation)
to configure access. On a fresh installation, clone the WinApps source used by
the per-user installer.

```bash
mkdir -p "$HOME/.local/bin"
git clone https://github.com/winapps-org/winapps.git "$HOME/.local/bin/winapps-src"
```

## Restore an existing Windows installation

Before reinstalling Arch, shut down Windows and back up the
`~/.config/winapps` directory and the `winapps_data` Docker volume privately.
After reinstalling, restore them under the same paths and volume name. The
volume contains Windows and its installed applications. The configuration
directory includes local credentials and any custom OEM files. See
[Docker's volume backup and restore procedure](https://docs.docker.com/engine/storage/volumes/#back-up-restore-or-migrate-data-volumes).

## Set up a new Windows VM

For an empty WinApps configuration directory, copy the templates and
Windows setup files.

```bash
config_dir="$HOME/.config/winapps"
install -d -m 700 "$config_dir"
install -m 600 "$HOME/dotfiles/configs/winapps/compose.yaml.example" "$config_dir/compose.yaml"
install -m 600 "$HOME/dotfiles/configs/winapps/winapps.conf.example" "$config_dir/winapps.conf"
cp -R "$HOME/.local/bin/winapps-src/oem" "$config_dir/oem"
install -m 600 /dev/null "$config_dir/.env"
```

Set `WINAPPS_RDP_USER` and `WINAPPS_RDP_PASSWORD` in the local `.env` file.
Use the same Windows account in `winapps.conf`. The
[WinApps configuration guide](https://github.com/winapps-org/winapps#step-3-create-a-winapps-configuration-file)
describes the available RDP authentication options.

## Start Windows and create shortcuts

Run Docker Compose from the configuration directory.

```bash
cd "$HOME/.config/winapps"
docker compose up -d
```

For a fresh VM, open `http://127.0.0.1:8006` to finish Windows setup. Once
Windows is running and accepts RDP, run the installer as your desktop user.

```bash
bash "$HOME/.local/bin/winapps-src/setup.sh" --user
```

Select the Windows apps to add to the launcher. Use `winapps windows` to
open the full Windows desktop. See the
[WinApps installer guide](https://github.com/winapps-org/winapps#step-5-run-the-winapps-installer)
for managing shortcuts.
