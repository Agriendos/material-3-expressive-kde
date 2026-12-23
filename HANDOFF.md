# Handoff: Material 3 Expressive for KDE (2026-12-23)

## Goal
Keep the theme in line with Google's official M3 Expressive (AndroidX Compose tokens) and the ai-kit `m3e` skill's design principles.

## Done
- PR #12 merged into `main` (merge `7157c82`, commit `eded66d`): spec review of menus, switches, GTK controls, Teams and Spotify. Details are in the PR.
- README has a new section, "On-purpose differences from Material".
- `uninstall.sh` now backs up a T3 theme holding the user's own CSS before deleting it.
- Checked on Aether:
  - GTK 3 and 4 rendered before/after, light and dark: correct.
  - Throwaway-home install and uninstall of `gtk spring`, plus the T3 CSS backup: pass.
  - CSS braces and variables, `bash -n` on `uninstall.sh` and `test.sh`: pass.
  - `plasma-style/build.py`: builds.

## Not checked
- The full `./test.sh` (Aether lacks the Union tools). The repo has no CI.
- The KDE/Union, Teams and Spotify changes have not been seen on screen.

## Next 3 steps
1. On the laptop:
   ```sh
   cd ~/Projects/material-3-expressive-kde
   git switch main && git pull
   ./test.sh && ./install.sh
   ```
   With Teams or Spotify, name every part: `./install.sh app plasma gtk spring font teams spotify`. Then log out and back in.
2. Look at a right-click menu (16px corners), a menu with tick boxes, a switch held down (handle grows), and a Teams and Spotify menu if used.
3. Fix whatever looks wrong. To undo PR #12 on the laptop: `git switch --detach 4b553da && ./install.sh` with the same parts.

## Optional, not started
- Teams still uses its own font.
- About 30 Teams variables are set on every element, which may be slow (not measured).
- KDE combobox pop-ups keep Breeze's 5px corners.

## Gotchas
- `parts-old.css` (Union up to 6.8) and `parts-new.css` (6.8.80+) use different selectors: change both together.
- GTK slider "min width/height -2" warnings also appear with stock Breeze; not ours.
- GTK 4 number boxes: Breeze already puts 8px padding on the text node, so set the padding there.
- `m3e-roles`: a new colour role must be in `ROLES`, and in `GTK_ROLES` too if GTK or Teams uses it.

## Files touched in PR #12
`union-style/`, `gtk-style/`, `teams-theme/base.css`, `spotify-theme/user.css`, `uninstall.sh`, `test.sh`, `README.md`

## Branches
- `handoff`: `main` plus this file only.
- `m3e-spec-review`: merged. `t3-shape-css` (local on Aether): old commit, left alone.
