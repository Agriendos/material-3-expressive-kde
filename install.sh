#!/bin/bash
# Install for this user: ./install.sh [app] [plasma] [gtk] [spring] [font] [teams] [spotify] [menufix]
# With no arguments: app plasma gtk spring font. Run again to update. Undo everything: ./uninstall.sh
set -euo pipefail
cd "$(dirname "$0")"
die() { echo "$*" >&2; exit 1; }
STATE=~/.local/state/m3e-desktop/previous
TEAMS=~/.var/app/com.github.IsmaelMartinez.teams_for_linux/config/teams-for-linux
FONT=~/.local/share/fonts/m3e/GoogleSansFlex.ttf
SPICETIFY=$(command -v spicetify || echo ~/.spicetify/spicetify)  # its installer puts it in ~/.spicetify
# Pinned to one commit of Google's font repository, and checked, so the download can't change under us
FONT_URL='https://raw.githubusercontent.com/google/fonts/fa826bb2a3e26df8c1bee99351fc0d039aeed7d2/ofl/googlesansflex/GoogleSansFlex%5BROND,opsz,slnt,wdth,wght%5D.ttf'
FONT_SHA256=a9ac770798857d5e8ac593ced42b22e40a7c08cec98319f92b0eccc2783a77ba

# Check everything before changing anything
[ $# -gt 0 ] || set -- app plasma gtk spring font
[ "$EUID" -ne 0 ] || die "Run this as yourself, not root"
need=(kreadconfig6 kwriteconfig6 python3)
colours=
for part in "$@"; do
    case $part in
        app) need+=(union-styletool); colours=1
             [ -e /usr/share/union/styles/breeze/contents/css/style.css ] || die "app: Union's Breeze style is not in /usr/share/union" ;;
        plasma) need+=(plasma-apply-desktoptheme) ;;
        gtk) colours=1 ;;
        spring) ;;
        font) need+=(curl sha256sum fc-cache) ;;
        teams) colours=1
             [ -d "$TEAMS" ] || die "teams: start Teams for Linux (Flatpak) once first" ;;
        spotify) colours=1
             [ -x "$SPICETIFY" ] || die "spotify: install spicetify first (spicetify.app)" ;;
        menufix) need+=(cmake c++ systemctl)
             [ -d /usr/share/union ] || die "menufix: Union is not installed"
             [ -x /usr/bin/plasmashell ] || die "menufix: /usr/bin/plasmashell not found" ;;
        *) die "Unknown part: $part. Choose from: app plasma gtk spring font teams spotify menufix" ;;
    esac
done
for cmd in "${need[@]}"; do command -v "$cmd" >/dev/null || die "Missing command: $cmd"; done
python3 -c 'import sys; sys.exit(sys.version_info < (3, 12))' || die "Python 3.12 or newer is needed"
[ -z "$colours" ] || [ -e "/tmp/kde-material-you-colors-$(id -un).json" ] || die "Start kde-material-you-colors first: the colours come from it"
font_download= build= spotify_apply=
trap 'rm -rf "$font_download" "$build"' EXIT  # one trap: a second would replace the first
if [[ " $* " == *" font "* && ! -e $FONT ]]; then  # download now, so a failed download changes nothing
    font_download=$(mktemp)
    curl -fsSL --proto '=https' -o "$font_download" "$FONT_URL" || die "font: could not download Google Sans Flex"
    echo "$FONT_SHA256  $font_download" | sha256sum -c --quiet - || die "font: the download is not the expected file"
fi

# Full copies of every settings file this may change. uninstall.sh doesn't need them: they are a safety net
BACKUP=~/.local/share/m3e-desktop/backups/$(date +%Y-%m-%d-%H%M%S-%N)
mkdir -p "$BACKUP"; chmod 700 "$BACKUP"  # the Teams config can hold private settings
for file in .config/{kdeglobals,kwinrc,plasmarc} .config/gtk-{3,4}.0/gtk.css "${TEAMS#"$HOME"/}/config.json" .t3/userdata/themes/m3e.json; do
    if [ -e ~/"$file" ]; then (cd ~ && cp -L --preserve=mode,timestamps --parents "$file" "$BACKUP/"); fi
done
echo "Settings files backed up to $BACKUP"

set_key() {  # file group key value: remember the old value once, for uninstall.sh
    local old
    old=$(kreadconfig6 --file "$1" --group "$2" --key "$3" --default '<unset>')
    mkdir -p "${STATE%/*}"; touch "$STATE"
    grep -qF "$1|$2|$3|" "$STATE" || echo "$1|$2|$3|$4|$old" >> "$STATE"
    kwriteconfig6 --file "$1" --group "$2" --key "$3" "$4"
}
add_import() {  # KDE owns gtk.css and only appends its own import, so ours can live beside it
    grep -qF "$2" "$1" 2>/dev/null || printf '\n%s\n' "$2" >> "$1"
}

for part in "$@"; do
    case $part in
        app)
            for style in m3e m3e-nightly; do
                if [ -d ~/.local/share/union/styles/$style ]; then
                    union-styletool update --force "$PWD/union-style/$style"
                else
                    union-styletool install "$PWD/union-style/$style"
                fi
            done
            set_key kdeglobals ColorEffects:Inactive ChangeSelectionColor false
            set_key kdeglobals KDE unionStyle m3e
            set_key kdeglobals KDE widgetStyle Union
            # Flatpak apps can't see ~/.local/share and would fall back to Breeze. Read-only, this folder only
            if command -v flatpak >/dev/null && ! grep -qF 'xdg-data/union' <<<"$(flatpak override --user --show)"; then  # not piped: grep -q can SIGPIPE it
                flatpak override --user --filesystem=xdg-data/union:ro
                mkdir -p "${STATE%/*}"; touch "${STATE%/*}/flatpak-override"  # so uninstall.sh removes only what it added
            fi
            # Kwi's nightly Flatpak bundles a newer Union, which needs m3e-nightly
            if flatpak info org.kde.kwi >/dev/null 2>&1 && ! grep -q UNION_STYLE_NAME <<<"$(flatpak override --user --show org.kde.kwi)"; then
                flatpak override --user --env=UNION_STYLE_NAME=m3e-nightly org.kde.kwi
                mkdir -p "${STATE%/*}"; touch "${STATE%/*}/kwi-override"
            fi ;;
        plasma)
            python3 plasma-style/build.py ~/.local/share/plasma/desktoptheme/m3e
            set_key plasmarc Theme name m3e
            plasma-apply-desktoptheme default >/dev/null  # switching away and back makes Plasma reload it
            plasma-apply-desktoptheme m3e ;;
        gtk)
            mkdir -p ~/.config/gtk-3.0 ~/.config/gtk-4.0
            install -m 644 gtk-style/m3e.css ~/.config/gtk-3.0/
            install -m 644 gtk-style/m3e.css gtk-style/m3e-gtk4.css ~/.config/gtk-4.0/
            # Not loaded until the colours exist: see below
            ;;
        spring)
            mkdir -p ~/.local/share/kwin/effects
            cp -r kwin-effect/m3e_spring ~/.local/share/kwin/effects/
            for effect in scale glide fade; do set_key kwinrc Plugins "${effect}Enabled" false; done  # only one may run
            set_key kwinrc Plugins m3e_springEnabled true ;;
        font)
            if [ -n "$font_download" ]; then
                install -Dm 644 "$font_download" "$FONT"  # not mv: the file gets the fonts folder's SELinux label
                fc-cache -f "${FONT%/*}"
            fi
            for k in font:10 menuFont:10 toolBarFont:9 smallestReadableFont:8; do  # keep your sizes
                size=$(kreadconfig6 --file kdeglobals --group General --key "${k%:*}" | cut -d, -f2)
                [[ $size =~ ^[0-9]+(\.[0-9]+)?$ ]] || size=${k#*:}
                set_key kdeglobals General "${k%:*}" "Google Sans Flex,$size,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
            done ;;
        teams)
            mkdir -p "$TEAMS/themes/m3e"
            install -m 644 teams-theme/theme.json teams-theme/base.css "$TEAMS/themes/m3e/"
            if [ -e "$TEAMS/config.json" ]; then
                echo "Teams: choose Settings > Theme > Material 3 Expressive"
            else
                echo '{ "appearance": { "cssName": "custom:m3e", "followSystemTheme": true } }' > "$TEAMS/config.json"
            fi ;;
        spotify)
            install -Dm 644 spotify-theme/user.css ~/.config/spicetify/Themes/m3e/user.css
            theme=$("$SPICETIFY" config current_theme </dev/null)
            if [ "$theme" != m3e ]; then  # remember your theme once, for uninstall.sh
                mkdir -p "${STATE%/*}"
                printf '%s\n%s\n' "$theme" "$("$SPICETIFY" config color_scheme </dev/null)" > "${STATE%/*}/spicetify-theme"
            fi
            "$SPICETIFY" config current_theme m3e color_scheme m3e </dev/null >/dev/null
            spotify_apply=1 ;;
        menufix)
            build=$(mktemp -d)
            cmake -S menu-fix -B "$build" -DCMAKE_BUILD_TYPE=Release >/dev/null
            cmake --build "$build"
            install -D "$build/libmenufix.so" ~/.local/lib/m3e-qt-plugins/styles/menufix.so
            install -Dm 644 menu-fix/plasmashell.conf ~/.config/systemd/user/plasma-plasmashell.service.d/menufix.conf
            systemctl --user daemon-reload ;;
    esac
done

if [ -n "$colours" ]; then
    install -Dm 755 union-style/m3e-roles ~/.local/bin/m3e-roles
    ~/.local/bin/m3e-roles || echo "The colours could not be written (see above). Fix that, then run this again." >&2
    # T3 Code's shape and type. Only fills in missing CSS or updates ours: CSS without the marker is yours
    T3_THEME=~/.t3/userdata/themes/m3e.json
    if [ -e "$T3_THEME" ]; then
        python3 - "$T3_THEME" t3-theme/theme.css <<'END' || echo "T3 Code's theme CSS could not be written (see above)" >&2
import json, os, sys
path, css = sys.argv[1], open(sys.argv[2]).read()
theme = json.load(open(path))
if not theme.get("css") or theme["css"].startswith("/* m3e-desktop:"):
    with open(path + ".tmp", "w") as f:
        json.dump({**theme, "css": css}, f, indent=2)
    os.replace(path + ".tmp", path)  # atomic: T3 never reads a half-written file
else:
    print("T3 Code: kept your own theme CSS")
END
    fi
fi
if [ -e ~/.config/gtk-3.0/m3e-roles.css ]; then
    add_import ~/.config/gtk-3.0/gtk.css "@import 'm3e.css';"
    add_import ~/.config/gtk-4.0/gtk.css "@import 'm3e-gtk4.css';"
fi

echo; echo "Installed: $*"
if [ -n "$colours" ]; then
    cat <<END
So the colours follow your wallpaper, set the "on change hook" of kde-material-you-colors to:
   $HOME/.local/bin/m3e-roles
   If you already have a hook, join them with " & ". Don't use ";".
END
fi
[ -z "$spotify_apply" ] || echo "Spotify: run \"$SPICETIFY apply\" (it restarts Spotify)"
echo "Log out and back in to see everything."
