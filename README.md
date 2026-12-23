# Material 3 Expressive for KDE Plasma

Material shapes and colour roles for Plasma 6, kept at KDE's compact sizes. Colours follow your wallpaper, in dark and light.

![Buttons, fields, sliders and tabs](previews/widgets.png)
![Application launcher](previews/launcher.png)

**Early days:** so far it has only been used on one Fedora 45 laptop (Plasma 6.8.4, Wayland).

## What's in it

| Part | What it does | Installed by default |
|---|---|---|
| `app` | Style for Qt 6 and KDE apps, built on KDE's Union style engine. Also lets Flatpak apps read it | Yes |
| `plasma` | Panel, launcher, pop-ups and sliders | Yes |
| `gtk` | GTK 3, GTK 4 and libadwaita apps | Yes |
| `spring` | Windows spring open | Yes |
| `font` | Google Sans Flex as the system font, keeping your sizes. Downloaded from Google's font repository | Yes |
| `teams` | Theme for Teams for Linux (Flatpak). A Teams update may break parts of it | No |
| `spotify` | Theme for Spotify, through [spicetify](https://spicetify.app). Colours follow the wallpaper from Spotify's next start. A Spotify update may break parts of it | No |
| T3 Code | When T3 Code is installed, the colour hook also writes a "Material 3 Expressive" theme for it, light and dark, and `install.sh` adds its shapes, font and motion (`t3-theme/theme.css`), keeping any CSS you wrote yourself. Choose it once in T3 Code's appearance settings, or run `~/.t3/bin/t3 theme set m3e` | Automatic |
| `menufix` | Stops two-line rows in panel menus being cut off, a Union bug. Compiled on your machine | No |

## Requirements

- Plasma 6
- For `app` and `menufix`: **Union**, KDE's new style engine (package `plasma-union` on Fedora). Only tried with 6.8. Kwi's nightly Flatpak bundles a newer Union, so `app` points it at `m3e-nightly`, the same style built on that newer Breeze
- [kde-material-you-colors](https://github.com/luisbocanegra/kde-material-you-colors), running: it makes the colours for `app`, `gtk`, `teams` and `spotify`
- Python 3.12 or newer
- For `font`: `curl`
- For `spotify`: [spicetify](https://spicetify.app), set up on Spotify (`spicetify backup apply` has run)
- For `gtk`: KDE's GTK settings (`kde-gtk-config`), which most Plasma desktops have
- For `menufix`: CMake, a C++ compiler and the Qt 6 development files (`qt6-qtbase-devel` on Fedora)

## Install

```sh
./install.sh                    # the default parts
./install.sh app plasma         # or choose parts
```

No Union in your distro, as on Ubuntu 26.10 and older? Leave out the app style:

```sh
./install.sh plasma gtk spring
```

Then follow what it prints: set the colour hook, and log out and back in. To update, run it again.

It installs for your user only and doesn't need root.

### Login screen

The login screen runs as its own system user and can't read your home folder, so it falls back to Breeze. Fedora 45 KDE uses Plasma Login Manager, not SDDM: SDDM themes and settings do nothing there.

Copy the Plasma style and font, plus your icon theme if it lives in your home folder (without it, the login button loses its arrow):

```sh
sudo cp -r ~/.local/share/plasma/desktoptheme/m3e /usr/share/plasma/desktoptheme/
sudo install -Dm 644 ~/.local/share/fonts/m3e/GoogleSansFlex.ttf /usr/share/fonts/m3e/GoogleSansFlex.ttf && sudo fc-cache -f
sudo cp -r ~/.local/share/icons/YOUR-ICON-THEME /usr/share/icons/
sudo restorecon -R /usr/share/plasma/desktoptheme/m3e /usr/share/fonts/m3e /usr/share/icons/YOUR-ICON-THEME   # Fedora (SELinux) only
```

Then in System Settings > Login Screen, apply your Plasma settings. These copies don't update with `./install.sh`: after an update, delete `/usr/share/plasma/desktoptheme/m3e` and copy it again.

## Uninstall

```sh
./uninstall.sh
```

This removes every part and puts back the app style, Plasma style, fonts and window animation you had before. Settings you changed since are left alone. Then take `m3e-roles` out of the colour hook.

### Full backup

Each install first copies every settings file it may change to `~/.local/share/m3e-desktop/backups/<date and time>/`. You normally won't need them. Pick the folder from before you **first** installed, usually the oldest: later ones already contain this theme's settings. To go back to those exact files, run `./uninstall.sh`, then:

```sh
cp -r ~/.local/share/m3e-desktop/backups/<date and time>/. ~/
```

This also undoes any other changes made to those files since. Log out and back in afterwards. Uninstalling keeps the backups.

## Known limits

- Qt 5 and Electron apps can't use these styles.
- Open apps keep their old colours until you reopen them.
- After a big Qt update, run `./install.sh menufix` again if two-line menu rows are cut off.
- Buttons in Plasma's own pop-ups have 8px corners, not pills, because Plasma draws its checkboxes with the same frame.

## On-purpose differences from Material

Sizes, corners and colours follow Google's [token files](https://github.com/androidx/androidx/tree/androidx-main/compose/material3/material3/src/commonMain/kotlin/androidx/compose/material3/tokens). These differ by choice, so don't "fix" them:

- Touch sizes are scaled to KDE's 32px rows: switches to 5/8, sliders to 1/2, tabs to 32px high.
- Selected list rows are primary, not secondary-container: many KDE apps draw their own text on them, readable only on primary.
- Icon buttons that are switched on get a secondary-container background, not just a primary icon, so they stand out with coloured icons too.
- Every text field looks like a search bar, because KDE's search boxes can't be told apart from other fields.
- Focus rings are 2px, not 3px, in KDE and GTK apps, to fit the compact sizes.

## Changing it

- App style: `union-style/m3e/contents/css/overrides.css`
- Plasma style: `plasma-style/build.py`
- `./test.sh` installs and uninstalls everything in a throwaway home folder, without touching your desktop. It needs the `menufix` requirements too.

## Licence

BSD-2-Clause, except the window effect, which is GPL-2.0-or-later. See [LICENSE.md](LICENSE.md).
