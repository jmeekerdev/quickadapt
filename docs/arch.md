# Arch Linux: from boot to niri with quickAdapt

quickAdapt runs as two systemd user services, the daemon and the Quickshell
shell. Both start with `graphical-session.target`, which `niri-session` starts.
Plain `niri` gives a compositor with no bar or dock.

## 1. Install

There are two packages in `arch/`, both built from the latest commit on GitHub:

- `quickadapt-git`: the daemon, the shell, `qa`, the Firefox bridge, the user
  units, the niri key bindings and `quickadapt-claude-hooks`.
- `quickadapt-dialog-git`: only the dialogs for [Calypso](https://github.com/jmeekerdev/calypso).
  The first package needs it, and Calypso can use it alone.

```sh
git clone https://github.com/jmeekerdev/quickadapt
(cd quickadapt/arch/quickadapt-dialog && makepkg -si)
(cd quickadapt/arch/quickadapt && makepkg -si)
```

To update, run both `makepkg -si` again, then
`systemctl --user restart quickadaptd quickadapt-shell`.

## 2. A login screen that runs niri-session

Any login manager works if it starts `niri-session`. greetd with tuigreet is
small and fits a compositor-only system:

```sh
sudo pacman -S greetd-tuigreet
```

In `/etc/greetd/config.toml`:

```toml
[terminal]
vt = 1

[default_session]
command = "tuigreet --time --remember --asterisks --cmd niri-session"
user = "greeter"
```

```sh
sudo systemctl enable greetd
```

To unlock gnome-keyring with the login password, add `pam_gnome_keyring.so` to
`/etc/pam.d/greetd`; see the Arch Wiki page "GNOME/Keyring".

## 3. Per user

```sh
systemctl --user enable quickadaptd quickadapt-shell
ln -s /usr/share/quickadapt/niri/quickadapt.kdl ~/.config/niri/
echo 'include "quickadapt.kdl"' >> ~/.config/niri/config.kdl
quickadapt-claude-hooks      # Claude Code sessions in the bar
```

Log out and back in through `niri-session`. Logs:
`journalctl --user -u quickadaptd -u quickadapt-shell`.

## Firefox

The package installs the native-messaging host in
`/usr/lib/mozilla/native-messaging-hosts/quickadapt.json`. The extension itself
is not packaged. Install the signed `.xpi` (see "Permanent Firefox install" in
the README), or load `extension/manifest.json` from `about:debugging`.

## Lock screen

The lock screen checks the password with the PAM service in
`/etc/pam.d/quickadapt`, which includes `login`. Lock with `loginctl lock-session`.

## Dark apps

Settings › Appearance › Apps switches GTK apps between light and dark through
dconf. For Qt 6 apps to follow GTK, set the platform theme for your session:

```sh
mkdir -p ~/.config/environment.d
echo QT_QPA_PLATFORMTHEME=gtk3 > ~/.config/environment.d/qt.conf
```
