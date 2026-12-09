# Initialization

tuckr operations need to be done from the root of the tuckr project.

on Linux, symlink the `linux` and `shared` groups and run their hooks with:

```bash
tuckr set linux shared
```

For MacOS:

```bash
tuckr set mac shared
```

`tuckr add` only symlinks; `tuckr set` also runs the scripts in `Hooks/<group>/`.

Note: `tuckr` status will return an error about conflicts after running either of the above commands. This is because the app isn't designed to be used to sync dotfiles across different operating systems, so it assumes that all groups will be added on every system. Because of this duplicate paths between groups are flagged as conficts.

# Paths

`tuckr` requires that MacOS uses either an application directory, or `$HOME/.dotfiles`. On Linux, the home path is `$HOME/dotfiles`.

# herdr plugins

herdr has no declarative plugin list, so plugins are pinned to commits in `Hooks/shared/herdr-plugins.txt`. `Hooks/shared/post_herdr_plugins.sh` runs on `tuckr set shared` and installs any plugin that is missing or at a different commit. Plugins already at the pinned commit are skipped. It needs `herdr`, `jq`, `git` and `go` (for the Sesh plugin's build).

To add or update a plugin, either edit the commit in the spec and run the script, or install it by hand with `herdr plugin install` and refresh the pins:

```bash
Hooks/shared/post_herdr_plugins.sh --freeze > Hooks/shared/herdr-plugins.txt
```

Plugin config files (e.g. `plugins/config/fullerzz.sesh/config.toml`) live under `Configs/shared/.config/herdr/` and need a matching exception in `.gitignore`.

# yabai

yabai is built from source, not Homebrew: upstream has no macOS 27 support, so it's the AhsanFazal fork with upstream master merged in. Both commits are pinned in `Hooks/mac/yabai-pins.txt`. `Hooks/mac/post_yabai.sh` runs on `tuckr set mac`; if `~/src/yabai` isn't installed at the pinned commits, it clones the fork there, merges upstream with `-X theirs` on a `dotfiles-pinned` branch, and runs `make install-local` (installs to `/opt/homebrew/bin/yabai`). That asks for sudo and needs the self-signed `yabai-cert` code-signing certificate in the login keychain, so create the cert first on a new Mac. Don't `brew install yabai`; it would overwrite the build.

To bump, edit the commits in the pin file and re-run the hook, or merge by hand in `~/src/yabai`, run `make install-local`, and refresh the pins:

```bash
Hooks/mac/post_yabai.sh --freeze > Hooks/mac/yabai-pins.txt
```

# Microsoft mail OAuth

The `assistant` session reads the university Microsoft mailbox over IMAP with an OAuth token from `~/Scripts/mutt_oauth2.py` (tracked in `Configs/shared/Scripts/`). The token itself, `~/Scripts/mutt_token`, is a secret and is gitignored. When the refresh token expires, re-authorize with the browser flow; `devicecode` fails at the token step (AADSTS7000218) for this registration:

```bash
~/Scripts/mutt_oauth2.py ~/Scripts/mutt_token --verbose --authorize --authflow localhostauthcode
```
