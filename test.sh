#!/bin/bash
# Install, update and uninstall in a throwaway home, away from your real desktop. Needs kde-material-you-colors to have run.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${1-}" != inside ]; then
    T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
    mkdir -m 700 "$T/run" "$T/home" "$T/bin"
    printf '#!/bin/sh\n' > "$T/bin/systemctl"; chmod +x "$T/bin/systemctl"  # never reach the real session
    # stand-in spicetify that keeps its config in a file and never touches Spotify
    cat > "$T/bin/spicetify" <<'END'
#!/bin/bash
f=~/spicetify.conf; touch "$f"
[ "$1" = config ] || exit 0
shift
if [ $# -eq 1 ]; then grep -oP "^$1=\K.*" "$f" || true; exit; fi
while [ $# -ge 2 ]; do sed -i "/^$1=/d" "$f"; echo "$1=$2" >> "$f"; shift 2; done
END
    chmod +x "$T/bin/spicetify"
    env -u WAYLAND_DISPLAY -u DISPLAY -u XDG_CONFIG_HOME -u XDG_DATA_HOME -u XDG_STATE_HOME -u XDG_CACHE_HOME \
        HOME="$T/home" XDG_RUNTIME_DIR="$T/run" PATH="$T/bin:$PATH" QT_QPA_PLATFORM=offscreen \
        dbus-run-session -- "$PWD/test.sh" inside
    exit
fi
[[ $HOME == /*/home && -x $HOME/../bin/systemctl ]] || { echo "Run ./test.sh without arguments"; exit 1; }  # not a real home
key() { kreadconfig6 --file "$1" --group "$2" --key "$3"; }
is() { [ "$1" = "$2" ] || { echo "FAILED: expected '$2', got '$1'"; exit 1; }; }
TEAMS=~/.var/app/com.github.IsmaelMartinez.teams_for_linux/config/teams-for-linux
mkdir -p "$TEAMS" ~/.config/gtk-3.0 ~/.t3/userdata/themes
echo "@import 'colors.css';" > ~/dotfile.css
ln -s ~/dotfile.css ~/.config/gtk-3.0/gtk.css
kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle Breeze
kwriteconfig6 --file kdeglobals --group General --key toolBarFont 'Noto Sans,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1'
kwriteconfig6 --file kwinrc --group Plugins --key glideEnabled true
kwriteconfig6 --file kdeglobals --group Colors:Header --key BackgroundNormal '#112233'
kwriteconfig6 --file klassy/klassyrc --group TitleBarOpacity --key ActiveTitleBarOpacity 50
echo current_theme=Dribbblish > ~/spicetify.conf; echo color_scheme=nord >> ~/spicetify.conf
font_before=$(key kdeglobals General font)
cp ~/.config/kdeglobals ~/original-kdeglobals

# One part alone must not need or create the others
./install.sh spring
[ ! -e ~/.local/bin/m3e-roles ] && [ ! -e ~/.config/gtk-4.0/m3e-roles.css ] && [ ! -e ~/.local/share/union/styles/m3e ]
is "$(key kwinrc Plugins glideEnabled)" false
./uninstall.sh
is "$(key kwinrc Plugins glideEnabled)" true

for _ in 1 2; do ./install.sh app plasma gtk spring font teams spotify menufix; done  # the second run is an update
is "$(key kdeglobals KDE widgetStyle)" Union
is "$(key kdeglobals General font)" "Google Sans Flex,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
is "$(key kdeglobals General toolBarFont | cut -d, -f1-2)" "Google Sans Flex,11"  # your size kept
is "$(fc-list : family | grep -cx "Google Sans Flex")" 1
is "$(flatpak override --user --show | grep -c xdg-data/union)" 1
is "$(key plasmarc Theme name)" m3e
is "$(key kdeglobals Colors:Header BackgroundNormal)" "#7f112233"
backups=(~/.local/share/m3e-desktop/backups/*)
is "${#backups[@]}" 3
cmp ~/original-kdeglobals "${backups[0]}/.config/kdeglobals"
is "$(stat -c %a "${backups[0]}")" 700
is "$(cat "${backups[0]}/.config/gtk-3.0/gtk.css")" "@import 'colors.css';"
is "$(grep -c "m3e.css" ~/.config/gtk-3.0/gtk.css)" 1
grep -q -- '--m3-primary' "$TEAMS/themes/m3e/theme.css"
grep -q '^button  *= [0-9a-f]\{6\}$' ~/.config/spicetify/Themes/m3e/color.ini
is "$(spicetify config current_theme)" m3e
t3_css() { python3 -c 'import json, os; print(json.load(open(os.path.expanduser("~/.t3/userdata/themes/m3e.json")))["css"])'; }
is "$(t3_css)" "$(cat t3-theme/theme.css)"
sed -i 's|"css": "/\* m3e-desktop:|"css": "/* mine:|' ~/.t3/userdata/themes/m3e.json
./install.sh gtk  # your own CSS survives an update
[[ $(t3_css) == "/* mine:"* ]]
[ -e ~/.local/share/union/styles/m3e/contents/css/overrides.css ] && [ -e ~/.local/lib/m3e-qt-plugins/styles/menufix.so ]

./uninstall.sh
is "$(key kdeglobals KDE widgetStyle)" Breeze
is "$(key kdeglobals KDE unionStyle)" ""
grep -qF '"css": "/* mine:' ~/.local/share/m3e-desktop/backups/t3-theme-with-your-css.json  # your own CSS is not lost
is "$(key kdeglobals General font)" "$font_before"
is "$(key kdeglobals General toolBarFont | cut -d, -f1-2)" "Noto Sans,11"
is "$(flatpak override --user --show | grep -c xdg-data/union || true)" 0
is "$(key kdeglobals Colors:Header BackgroundNormal)" "#112233"
[ -L ~/.config/gtk-3.0/gtk.css ]
[ "$(key plasmarc Theme name)" != m3e ]
is "$(key kwinrc Plugins glideEnabled)" true
is "$(key kwinrc Plugins m3e_springEnabled)" ""
is "$(spicetify config current_theme) $(spicetify config color_scheme)" "Dribbblish nord"
is "$(grep -v '^$' ~/.config/gtk-3.0/gtk.css)" "@import 'colors.css';"
is "$(find ~ -path '*m3e*' ! -path '*/m3e-desktop/backups/*' ! -type d)" ""
cp -r "${backups[0]}/." ~/  # the full restore from the README
cmp ~/original-kdeglobals ~/.config/kdeglobals
echo "All tests passed"
