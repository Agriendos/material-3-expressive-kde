#!/bin/bash
# Remove everything install.sh added for this user and put the old settings back.
set -euo pipefail
STATE=~/.local/state/m3e-desktop/previous
TEAMS=~/.var/app/com.github.IsmaelMartinez.teams_for_linux/config/teams-for-linux
SPICETIFY=$(command -v spicetify || echo ~/.spicetify/spicetify)

if [ -e "$STATE" ]; then
    while IFS='|' read -r file group key new old; do
        # Leave anything you have changed since
        [ "$(kreadconfig6 --file "$file" --group "$group" --key "$key")" = "$new" ] || continue
        if [ "$file" = plasmarc ]; then  # this command also tells the running Plasma
            [ "$old" != '<unset>' ] && [ "$old" != m3e ] || old=default
            plasma-apply-desktoptheme "$old" || echo "Could not switch the Plasma style: pick one in System Settings" >&2
            continue
        fi
        if [ "$old" = '<unset>' ]; then
            kwriteconfig6 --file "$file" --group "$group" --key "$key" --delete
        else
            kwriteconfig6 --file "$file" --group "$group" --key "$key" "$old"
        fi
    done < "$STATE"
fi

# m3e-roles may have made the header colour see-through: #AARRGGBB back to #RRGGBB
header=$(kreadconfig6 --file kdeglobals --group Colors:Header --key BackgroundNormal)
if [ -d ~/.local/share/union/styles/m3e ] && [[ $header =~ ^#[0-9a-fA-F]{8}$ ]]; then
    kwriteconfig6 --file kdeglobals --group Colors:Header --key BackgroundNormal "#${header:3}"
fi

# T3 Code's theme can hold CSS you wrote yourself: keep a copy, as the file goes below
t3=~/.t3/userdata/themes/m3e.json
if grep -qs '"css": ' "$t3" && ! grep -qF '"css": "/* m3e-desktop:' "$t3"; then
    mkdir -p ~/.local/share/m3e-desktop/backups
    cp "$t3" ~/.local/share/m3e-desktop/backups/t3-theme-with-your-css.json
    echo "T3 Code: your own theme CSS is kept in ~/.local/share/m3e-desktop/backups/t3-theme-with-your-css.json"
fi
rm -rf ~/.local/share/union/styles/m3e ~/.local/share/union/styles/m3e-nightly ~/.local/share/plasma/desktoptheme/m3e ~/.local/share/kwin/effects/m3e_spring \
    ~/.local/lib/m3e-qt-plugins "$TEAMS/themes/m3e" "$t3"
for v in 3 4; do
    css=~/.config/gtk-$v.0
    if [ -e "$css/gtk.css" ]; then sed -i --follow-symlinks "/^@import 'm3e\(-gtk4\)\?\.css';\$/d" "$css/gtk.css"; fi
    rm -f "$css/m3e.css" "$css/m3e-gtk4.css" "$css/m3e-roles.css"
done
if grep -qsxF '{ "appearance": { "cssName": "custom:m3e", "followSystemTheme": true } }' "$TEAMS/config.json"; then
    rm "$TEAMS/config.json"
fi
if [ -e ~/.local/share/fonts/m3e ]; then
    rm -rf ~/.local/share/fonts/m3e
    if command -v fc-cache >/dev/null; then fc-cache -f ~/.local/share/fonts; fi
fi
marker=~/.local/state/m3e-desktop/flatpak-override
if [ -e "$marker" ]; then  # only if install.sh added it: you may have set it yourself
    sed -i 's|xdg-data/union:ro;||' ~/.local/share/flatpak/overrides/global 2>/dev/null || true
    rm "$marker"
fi
if [ -e ~/.local/state/m3e-desktop/kwi-override ]; then
    flatpak override --user --unset-env=UNION_STYLE_NAME org.kde.kwi 2>/dev/null || true
    rm ~/.local/state/m3e-desktop/kwi-override
fi
saved=~/.local/state/m3e-desktop/spicetify-theme
# put your spicetify theme back (spicetify's default if none was saved), unless you have changed it since
if [ -x "$SPICETIFY" ] && [ "$("$SPICETIFY" config current_theme </dev/null)" = m3e ]; then
    theme= scheme=
    if [ -e "$saved" ]; then { read -r theme; read -r scheme; } < "$saved" || true; fi
    "$SPICETIFY" config current_theme "$theme" color_scheme "$scheme" </dev/null >/dev/null
    echo "Spotify: run \"$SPICETIFY apply\" to switch back to your theme"
fi
rm -f "$saved"
rm -rf ~/.config/spicetify/Themes/m3e
dropin=~/.config/systemd/user/plasma-plasmashell.service.d/menufix.conf
if [ -e "$dropin" ]; then rm "$dropin"; systemctl --user daemon-reload; fi
rm -f ~/.local/bin/m3e-roles "$STATE"

echo "Removed. Take m3e-roles out of the kde-material-you-colors hook, then log out and back in."
if [ -d ~/.local/share/m3e-desktop/backups ]; then
    echo "Full copies of your settings files from before each install are kept in ~/.local/share/m3e-desktop/backups"
fi
