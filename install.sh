#!/usr/bin/env bash
# Installer for the Quickshell island desktop shell.
#
# Usage:
#   ./install.sh                 interactive install
#   ./install.sh --dry-run       show what would change, touch nothing
#   ./install.sh --yes           accept all defaults, no prompts
#   ./install.sh --skip-deps     assume dependencies are already installed
#   ./install.sh --no-start      do not start the shell afterwards
#   ./install.sh --theme         also install the shell's themes, no prompt
#   ./install.sh --no-theme      do not offer the themes
#   ./install.sh --no-font       do not install NooxFont (or remove it)
#   ./install.sh --fn-lock       on a Dell, show the Fn lock (adds a system file)
#   ./install.sh --no-fn-lock    on a Dell, do not (or remove that file)
#
# One-liner install:
#   bash <(curl -fsSL https://github.com/whonoox/nooxshell/raw/master/install.sh)
#
# Every file this script touches is copied into a timestamped backup
# directory first, and the exact list is written to a manifest so
# uninstall.sh can roll back precisely.

set -euo pipefail

REPO_URL="${NOOXSHELL_REPO_URL:-https://github.com/whonoox/nooxshell.git}"
REPO_REF="${NOOXSHELL_REPO_REF:-master}"
CACHE_DIR="${NOOXSHELL_CACHE_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/nooxshell}"

HOME_DIR="$HOME"
CONFIG_DIR="$HOME_DIR/.config/quickshell"
HYPR_DIR="$HOME_DIR/.config/hypr"
BIN_DIR="$HOME_DIR/.local/bin"
FONT_DIR="$HOME_DIR/.local/share/fonts"
STATE_DIR="$HOME_DIR/.local/state/nooxshell"
OMARCHY_CONFIG="$HOME_DIR/.config/omarchy/shell.json"
# System file for Dell laptops; see install_dell_fnlock.
DELL_FNLOCK_CONF="/etc/modprobe.d/nooxshell-dell-fnlock.conf"

DRY_RUN=0
ASSUME_YES=0
SKIP_DEPS=0
NO_START=0
# The companion themes: "" asks, "yes" installs them, "no" skips them.
THEME_CHOICE=""
# NooxFont: "" follows the last install's answer, or asks (default yes);
# "yes" installs it, "no" skips it and removes a copy an earlier install
# put there.
FONT_CHOICE=""
# The Dell Fn lock file: "" follows the last install's answer, or asks;
# "yes" adds it, "no" skips it and removes a copy an earlier install added.
FNLOCK_CHOICE=""

# Per-run backup of everything touched, plus a one-time pristine copy of the
# files that existed before the first install.
BACKUP_DIR=""
PRISTINE_DIR=""

# Set when the pristine backup already exists, so it is left frozen.
PRISTINE_FROZEN=0

# Marker used to fence the block this installer owns inside hyprland.lua.
HYPR_BEGIN_MARKER="-- quickshell-islands:begin"
HYPR_END_MARKER="-- quickshell-islands:end"

info() { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m::\033[0m %s\n' "$*" >&2; }
fail() {
  printf '\033[1;31m::\033[0m %s\n' "$*" >&2
  exit 1
}
ok() { printf '\033[1;32m::\033[0m %s\n' "$*"; }

# The installer deploys the shell from this directory: the manifest, the
# QML files, the shims and the CLI all live here. When the script is
# piped in rather than run from a checkout, that directory is a process
# substitution (/dev/fd/63) and holds nothing, so the repository is
# fetched first and the script re-executes from the clone.
bootstrap() {
  local script_dir
  script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || true)"

  if [[ -n $script_dir && -f $script_dir/manifest.json ]]; then
    REPO_DIR="$script_dir"
    MANIFEST="$REPO_DIR/manifest.json"
    return 0
  fi

  info "No checkout found; fetching $REPO_URL"
  command -v git >/dev/null 2>&1 ||
    fail "git is required to install from a URL"

  mkdir -p "$CACHE_DIR"

  if [[ -d $CACHE_DIR/repo/.git ]]; then
    info "Updating the cached checkout"
    git -C "$CACHE_DIR/repo" fetch --depth 1 origin "$REPO_REF" ||
      fail "could not fetch $REPO_URL"
    # FETCH_HEAD, not origin/$REPO_REF: the cache is a single-branch clone,
    # so a ref other than the one it was cloned on (nightly after master,
    # or back) never gets a remote-tracking branch.
    git -C "$CACHE_DIR/repo" reset --hard FETCH_HEAD ||
      fail "could not update the cached checkout"
  else
    info "Cloning into $CACHE_DIR/repo"
    git clone --depth 1 --branch "$REPO_REF" "$REPO_URL" "$CACHE_DIR/repo" ||
      fail "could not clone $REPO_URL"
  fi

  [[ -f $CACHE_DIR/repo/manifest.json ]] ||
    fail "the fetched checkout has no manifest.json"

  # Re-exec from the clone so the rest of the script runs against a real
  # directory. The arguments are passed through unchanged.
  exec bash "$CACHE_DIR/repo/install.sh" "$@"
}

REPO_DIR=""
MANIFEST=""

run() {
  if (( DRY_RUN )); then
    printf '  would run: %s\n' "$*"
    return 0
  fi
  "$@"
}

usage() {
  cat <<'USAGE'
Usage: install.sh [options]

Options:
  --dry-run     show what would change, touch nothing
  --yes, -y     accept all defaults, no prompts
  --skip-deps   assume dependencies are already installed
  --no-start    do not start the shell afterwards
  --theme       also install the shell's themes, Nooxnpaints and Wolayta, and
                make Nooxnpaints current unless one of them is; one that is
                already installed is left as it is
  --no-theme    do not offer the themes
  --font        install NooxFont, the shell's typeface, without asking
  --no-font     do not install NooxFont; removes it if an earlier
                install added it (titles use the system font)
  --fn-lock     on a Dell, let the toggles island show the Fn lock
                (adds a file to /etc/modprobe.d with sudo), no prompt
  --no-fn-lock  on a Dell, do not; removes that file if an earlier
                install added it
  -h, --help    show this help

One-liner install:
  bash <(curl -fsSL https://github.com/whonoox/nooxshell/raw/master/install.sh)
USAGE
}

confirm() {
  (( ASSUME_YES )) && return 0
  (( DRY_RUN )) && return 0
  local reply
  read -r -p "$1 [y/N] " reply
  [[ $reply == "y" || $reply == "Y" ]]
}

expand_path() {
  local path="$1"
  path="${path/#\~/$HOME_DIR}"
  printf '%s' "$path"
}

# Reads a dotted path out of the manifest.
manifest_get() {
  jq -r "$1 // empty" "$MANIFEST"
}

manifest_list() {
  jq -c -r "$1[]?" "$MANIFEST"
}

require_tools() {
  local missing=()
  local tool
  for tool in jq git; do
    command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
  done
  (( ${#missing[@]} == 0 )) || fail "missing required tools: ${missing[*]}"
}

# The CLI was named "omarchy-islands" before it became "nooxshell", and
# the state directory was renamed with it. Move an existing installation's
# state across so the pristine backup — the only record of the user's
# original files — is not lost, and remove the old command so it does not
# linger on PATH.
migrate_old_state() {
  local old_state="$HOME_DIR/.local/state/omarchy-islands"
  local old_cli="$HOME_DIR/.local/bin/omarchy-islands"

  if [[ -d $old_state && ! -d $STATE_DIR ]]; then
    mv "$old_state" "$STATE_DIR"
    info "Migrated state directory to $STATE_DIR"
  elif [[ -d $old_state ]]; then
    # Both exist: keep the new one, but rescue the pristine backup if the
    # new directory does not have one yet.
    if [[ ! -f $STATE_DIR/pristine/backup_manifest.json && -f $old_state/pristine/backup_manifest.json ]]; then
      cp -a "$old_state/pristine" "$STATE_DIR/pristine"
      info "Recovered the pristine backup from $old_state"
    fi
    rm -rf "$old_state"
  fi

  if [[ -e $old_cli ]]; then
    rm -f "$old_cli"
    info "Removed the old omarchy-islands command"
  fi
}

# Keeps only the most recent per-run backups. The pristine copy is never
# pruned: it is what the uninstaller restores from.
prune_backups() {
  local keep="${OMARCHY_ISLANDS_BACKUP_KEEP:-3}"
  local root="$STATE_DIR/backups"

  [[ -d $root ]] || return 0

  local count
  count="$(find "$root" -mindepth 1 -maxdepth 1 -type d | wc -l)"
  (( count > keep )) || return 0

  local old
  while read -r old; do
    [[ -n $old ]] || continue
    rm -rf "$old"
  done < <(find "$root" -mindepth 1 -maxdepth 1 -type d | sort | head -n "$((count - keep))")

  info "Pruned old backups, keeping the $keep most recent"
}

# Removes shims that an earlier version installed and this one no longer
# does. They are not in the manifest's shim list, so the uninstaller
# would not know about them either.
remove_retired_shims() {
  local entry

  # The awww wallpaper bridge ran as a daemon. Stop it, and the awww daemon
  # it kept, before its script goes: Omarchy's background plugin and OWE
  # draw the wallpaper now, and awww's layer would sit underneath unused.
  local bridge_lock="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nooxshell-awww-bridge.lock"
  if [[ -e $bridge_lock ]] && ! ( exec 200>"$bridge_lock"; flock -n 200 ) 2>/dev/null; then
    if (( DRY_RUN )); then
      printf '  would stop the retired awww wallpaper bridge and awww-daemon\n'
    else
      pkill -f -- "$HOME/.local/bin/awww-omarchy-bridge" 2>/dev/null || true
      pkill -x awww-daemon 2>/dev/null || true
      rm -f "$bridge_lock" "$HOME/.local/state/nooxshell/awww-bridge.pid"
      info "Stopped the retired awww wallpaper bridge"
    fi
  fi

  while IFS= read -r entry; do
    [[ -n $entry ]] || continue
    local dest
    dest="$(expand_path "$entry")"

    [[ -e $dest ]] || continue

    if (( DRY_RUN )); then
      printf '  would remove retired shim: %s\n' "$dest"
    else
      rm -f "$dest"
      info "Removed the retired shim $dest"
    fi
  done < <(manifest_list '.retiredShims')
}

# The manifest's retiredFiles, expanded, one per line: what an earlier
# version installed under the config directory and this one does not (a
# dest that moved or was dropped). A path the manifest still installs, or
# one outside the config directory, is never returned: the list must not
# be able to delete anything else.
retired_files() {
  local -A current=()
  local entry dest
  while IFS= read -r dest; do
    [[ -n $dest ]] && current["$(expand_path "$dest")"]=1
  done < <(jq -r '[.files[]?.dest, .fonts[]?.dest, .shims[]?.dest, .hypr.module.dest, .cli.dest] | .[] | select(. != null)' "$MANIFEST")

  while IFS= read -r entry; do
    [[ -n $entry ]] || continue
    dest="$(expand_path "$entry")"
    if [[ -n ${current[$dest]:-} ]]; then
      warn "retiredFiles lists $entry, which the manifest still installs; keeping it"
    elif [[ $dest != "$CONFIG_DIR"/* || $dest == *"/.."* ]]; then
      warn "retiredFiles lists $entry, outside $CONFIG_DIR; keeping it"
    else
      printf '%s\n' "$dest"
    fi
  done < <(manifest_list '.retiredFiles')
}

# Removes the retired files an earlier version left in the config
# directory. A stale root-level QML file is not harmless: shell.qml
# imports every uppercase .qml beside it, so an old WifiBar.qml would
# compete with the one that replaced it. Each file is backed up as any
# replaced file is (on a first install, into the pristine copy, so a
# file of the user's own that happens to share the path comes back on
# uninstall). The directories it leaves empty go with it.
remove_retired_files() {
  # A checkout at the config path is a development copy: its files belong
  # to the repository, whatever the manifest says.
  if [[ -e $CONFIG_DIR/.git ]]; then
    info "Leaving retired files alone: $CONFIG_DIR is a git checkout"
    return 0
  fi

  local dest dir count=0
  while IFS= read -r dest; do
    [[ -f $dest || -L $dest ]] || continue

    if (( DRY_RUN )); then
      printf '  would remove retired file: %s\n' "$dest"
      continue
    fi

    backup_file "$dest"
    rm -f -- "$dest"
    count=$((count + 1))

    dir="$(dirname "$dest")"
    while [[ $dir == "$CONFIG_DIR"/* ]] && rmdir -- "$dir" 2>/dev/null; do
      dir="$(dirname "$dir")"
    done
  done < <(retired_files)

  (( count == 0 )) || info "Removed $count files an earlier version installed"
}

check_dependencies() {
  (( SKIP_DEPS )) && {
    info "Skipping dependency check"
    return 0
  }

  local packages
  packages="$(manifest_list '.dependencies.pacman')"
  [[ -n $packages ]] || return 0

  local missing=()
  local package
  for package in $packages; do
    pacman -Q "$package" >/dev/null 2>&1 || missing+=("$package")
  done

  if (( ${#missing[@]} == 0 )); then
    ok "All dependencies installed"
    return 0
  fi

  warn "Missing packages: ${missing[*]}"

  if ! command -v pacman >/dev/null 2>&1; then
    fail "pacman is required to install: ${missing[*]}"
  fi

  if ! confirm "Install missing packages with sudo pacman -S --needed?"; then
    fail "Install the missing packages first, then re-run: ${missing[*]}"
  fi

  # A non-interactive sudo (as in `curl | bash`) has no terminal to prompt on,
  # so ask for the password up front and let paclock read it from the tty.
  if (( ! DRY_RUN )); then
    if [[ -t 0 ]]; then
      sudo -v || fail "sudo authentication failed"
    else
      fail "Cannot install packages without an interactive terminal. Run: sudo pacman -S --needed ${missing[*]}"
    fi
    sudo pacman -S --needed --noconfirm "${missing[@]}" || fail "pacman failed"
  else
    printf '  would run: sudo pacman -S --needed %s\n' "${missing[*]}"
  fi
}

# backup_file PATH [SOURCE]
#
# SOURCE is the repository file about to be installed at PATH, when there
# is one. A PATH that already matches it is the shell's own copy rather
# than the user's original, so it is kept out of the pristine backup:
# recorded there, the uninstaller would put the shell back instead of
# removing it. That is the case on the machine the shell is developed on,
# and after an install whose state directory was lost.
backup_file() {
  local path="$1"
  local source="${2:-}"
  (( DRY_RUN )) && return 0
  [[ -e $path ]] || return 0

  local relative="${path#$HOME_DIR/}"

  local ours=0
  if [[ -n $source && -f $source ]] && cmp -s "$source" "$path"; then
    ours=1
  fi

  # The pristine copy records the state before the *first* install, and it
  # is frozen once it exists. Checking per file is not enough: a second
  # install would add the files the first install deployed, and the
  # uninstaller would then restore the shell's own copies instead of the
  # user's originals.
  if (( ! PRISTINE_FROZEN && ! ours )) && [[ ! -e $PRISTINE_DIR/files/$relative ]]; then
    mkdir -p "$(dirname "$PRISTINE_DIR/files/$relative")"
    cp -a "$path" "$PRISTINE_DIR/files/$relative"
    printf '%s\n' "$relative" >>"$PRISTINE_DIR/backup_manifest.json"
  fi

  # Every run also gets its own timestamped snapshot of what it touched.
  mkdir -p "$BACKUP_DIR/files/$(dirname "$relative")"
  cp -a "$path" "$BACKUP_DIR/files/$relative"
  printf '%s\n' "$relative" >>"$BACKUP_DIR/backup_manifest.json"
}

# Copies SOURCE to DEST, replacing whatever is there. The old file is
# removed first rather than written over: a leftover the user cannot write
# to (one created by root, or read-only) would otherwise stop the install
# halfway. Removing it only needs the directory to be writable.
replace_file() {
  local source="$1" dest="$2"
  rm -f -- "$dest" 2>/dev/null || true
  cp -a -- "$source" "$dest" ||
    fail "could not write $dest; check the ownership of $(dirname "$dest")"
}

install_files() {
  local entry
  local count=0

  while IFS= read -r entry; do
    local src dest
    src="$(jq -r '.src' <<<"$entry")"
    dest="$(expand_path "$(jq -r '.dest' <<<"$entry")")"

    [[ -f $REPO_DIR/$src ]] || fail "manifest source missing: $src"

    # User settings ship with a default but are never overwritten: a
    # reinstall or update must keep the user's edits.
    if [[ $(jq -r '.preserve // false' <<<"$entry") == "true" && -e $dest ]]; then
      if (( DRY_RUN )); then
        printf '  would keep: %s\n' "$dest"
      fi
      count=$((count + 1))
      continue
    fi

    if (( DRY_RUN )); then
      printf '  would install: %s\n' "$dest"
      count=$((count + 1))
      continue
    fi

    backup_file "$dest" "$REPO_DIR/$src"

    # When the repo is itself the config directory, source and destination
    # are the same file; copying it onto itself is an error.
    if [[ $(readlink -f "$REPO_DIR/$src") == $(readlink -f "$dest") ]]; then
      count=$((count + 1))
      continue
    fi

    mkdir -p "$(dirname "$dest")"
    replace_file "$REPO_DIR/$src" "$dest"
    count=$((count + 1))
  done < <(manifest_list '.files')

  ok "Installed $count shell files"
}

install_shims() {
  local entry
  local count=0

  while IFS= read -r entry; do
    local src dest mode
    src="$(jq -r '.src' <<<"$entry")"
    dest="$(expand_path "$(jq -r '.dest' <<<"$entry")")"
    mode="$(jq -r '.mode' <<<"$entry")"

    [[ -f $REPO_DIR/$src ]] || fail "manifest source missing: $src"

    if (( DRY_RUN )); then
      printf '  would install: %s (mode %s)\n' "$dest" "$mode"
      count=$((count + 1))
      continue
    fi

    backup_file "$dest" "$REPO_DIR/$src"
    mkdir -p "$(dirname "$dest")"
    rm -f -- "$dest" 2>/dev/null || true
    install -Dm"$mode" "$REPO_DIR/$src" "$dest"
    count=$((count + 1))
  done < <(manifest_list '.shims')

  ok "Installed $count shims"
}

# NooxFont is the shell's typeface, shipped in fonts/ with its license
# (SIL OFL 1.1). It is installed per user into its own directory under
# ~/.local/share/fonts, where fontconfig finds it, so the uninstaller can
# remove exactly what was put there.
#
# It is opt-out: the prompt defaults to yes, and --yes or a run without a
# terminal takes that default. The answer is recorded in state.json, so
# `nooxshell update` keeps the font current without asking again, and an
# update never brings back a font the user declined. An install from
# before the font shipped has no answer recorded, so its first update
# asks. --font and --no-font override the recorded answer.
install_fonts() {
  local entries=()
  local entry
  while IFS= read -r entry; do
    entries+=("$entry")
  done < <(manifest_list '.fonts')
  (( ${#entries[@]} > 0 )) || return 0

  local choice="$FONT_CHOICE"
  local recorded=""
  if [[ -f $STATE_DIR/state.json ]]; then
    recorded="$(jq -r '.font // empty' "$STATE_DIR/state.json" 2>/dev/null || true)"
  fi
  if [[ -z $choice ]]; then
    choice="$recorded"
  fi
  if [[ -z $choice ]]; then
    choice="yes"
    if (( ! ASSUME_YES && ! DRY_RUN )) && [[ -t 0 ]]; then
      local reply
      read -r -p "Install NooxFont, the shell's typeface? [Y/n] " reply
      if [[ $reply == "n" || $reply == "N" ]]; then
        choice="no"
      fi
    fi
  fi
  FONT_CHOICE="$choice"

  local changed=0 count=0
  local src dest
  for entry in "${entries[@]}"; do
    src="$(jq -r '.src' <<<"$entry")"
    dest="$(expand_path "$(jq -r '.dest' <<<"$entry")")"
    [[ -f $REPO_DIR/$src ]] || fail "manifest source missing: $src"

    if [[ $choice == "no" ]]; then
      # Only a file that is the shell's own copy is removed: one that
      # differs was put there by someone else.
      if [[ -f $dest ]] && cmp -s "$REPO_DIR/$src" "$dest"; then
        if (( DRY_RUN )); then
          printf '  would remove: %s\n' "$dest"
        else
          rm -f -- "$dest"
        fi
        changed=1
      fi
      continue
    fi

    count=$((count + 1))
    if [[ -f $dest ]] && cmp -s "$REPO_DIR/$src" "$dest"; then
      continue
    fi
    if (( DRY_RUN )); then
      printf '  would install: %s\n' "$dest"
      continue
    fi
    backup_file "$dest" "$REPO_DIR/$src"
    mkdir -p "$(dirname "$dest")"
    replace_file "$REPO_DIR/$src" "$dest"
    changed=1
  done

  local dir
  dir="$(dirname "$(expand_path "$(jq -r '.dest' <<<"${entries[0]}")")")"
  if [[ $choice == "no" ]]; then
    if (( changed && ! DRY_RUN )); then
      rmdir "$dir" 2>/dev/null || true
      fc-cache -f "$FONT_DIR" >/dev/null 2>&1 || true
      info "Removed NooxFont; titles use the system font"
    else
      info "Skipping NooxFont; titles use the system font (install it with --font)"
    fi
    return 0
  fi

  # The shell reads the installed families when it starts, and the
  # restart hook that follows starts it against the new cache.
  if (( changed && ! DRY_RUN )); then
    fc-cache -f "$dir" >/dev/null 2>&1 || warn "fc-cache failed; run: fc-cache -f"
    ok "Installed NooxFont into $dir"
  elif (( ! DRY_RUN )); then
    ok "NooxFont is up to date"
  fi
}

# Removes the empty lines at the end of a file, in place. The file is
# rewritten rather than replaced, so its permissions are kept.
strip_trailing_blank_lines() {
  local file="$1" tmp
  tmp="$(mktemp)"
  awk '{ lines[NR] = $0 } END { n = NR; while (n > 0 && lines[n] ~ /^[ \t]*$/) n--; for (i = 1; i <= n; i++) print lines[i] }' "$file" >"$tmp"
  cat "$tmp" >"$file"
  rm -f "$tmp"
}

# Installs the Hyprland module and the single require line that loads it.
install_hypr() {
  local module_src module_dest
  module_src="$(manifest_get '.hypr.module.src')"
  module_dest="$(expand_path "$(manifest_get '.hypr.module.dest')")"
  local require_file
  require_file="$(expand_path "$(manifest_get '.hypr.require.file')")"
  local require_line
  require_line="$(manifest_get '.hypr.require.line')"

  [[ -f $REPO_DIR/$module_src ]] || fail "manifest source missing: $module_src"

  if (( DRY_RUN )); then
    printf '  would install: %s\n' "$module_dest"
    printf '  would add to %s: %s\n' "$require_file" "$require_line"
    return 0
  fi

  backup_file "$module_dest" "$REPO_DIR/$module_src"
  backup_file "$require_file"
  mkdir -p "$(dirname "$module_dest")"
  rm -f -- "$module_dest" 2>/dev/null || true
  install -Dm644 "$REPO_DIR/$module_src" "$module_dest"

  [[ -f $require_file ]] || fail "Hyprland config not found: $require_file"

  # Idempotent: remove a previously installed block, then append a fresh one.
  if grep -qF -- "$HYPR_BEGIN_MARKER" "$require_file"; then
    local tmp
    tmp="$(mktemp)"
    awk -v b="$HYPR_BEGIN_MARKER" -v e="$HYPR_END_MARKER" '
      $0 == b { skip = 1; next }
      $0 == e { skip = 0; next }
      !skip { print }
    ' "$require_file" >"$tmp"
    cat "$tmp" >"$require_file"
    rm -f "$tmp"
  fi

  # Drop the blank lines at the end of the file before appending, so the
  # one blank line written below does not pile up on every reinstall.
  strip_trailing_blank_lines "$require_file"

  {
    echo ""
    echo "$HYPR_BEGIN_MARKER"
    echo "$require_line"
    echo "$HYPR_END_MARKER"
  } >>"$require_file"

  ok "Installed Hyprland module and require line"
}

# Removes the hand-written island bindings, layer rule and autostart entries
# that the module now owns, so nothing is bound or launched twice.
deconflict_hypr() {
  local bindings="$HYPR_DIR/bindings.lua"
  local looknfeel="$HYPR_DIR/looknfeel.lua"
  local autostart="$HYPR_DIR/autostart.lua"

  if (( DRY_RUN )); then
    printf '  would deconflict: %s, %s, %s\n' "$bindings" "$looknfeel" "$autostart"
    return 0
  fi

  local file
  for file in "$bindings" "$looknfeel" "$autostart"; do
    [[ -f $file ]] || continue
    backup_file "$file"
  done

  # The module owns the quickshell:* dispatches, the X-Ray layer rule and the
  # qs autostart. Strip the previous hand-written equivalents, including the
  # retired awww wallpaper bridge's autostart.
  if [[ -f $bindings ]]; then
    sed -i \
      -e '/^hl\.unbind("SUPER + SPACE")$/d' \
      -e '/^o\.bind("SUPER + SPACE", "Omarchy menu", hl\.dsp\.global("quickshell:menuToggle"))$/d' \
      -e '/^hl\.unbind("SUPER + ALT + SPACE")$/d' \
      -e '/^o\.bind("SUPER + ALT + SPACE", "Apps menu", hl\.dsp\.global("quickshell:appsToggle"))$/d' \
      -e '/^hl\.unbind("SUPER + CTRL + W")$/d' \
      -e '/^o\.bind("SUPER + CTRL + W", "Wifi HUD and Panel", hl\.dsp\.global("quickshell:wifiToggle"))$/d' \
      -e '/^hl\.unbind("SUPER + CTRL + B")$/d' \
      -e '/^o\.bind("SUPER + CTRL + B", "Bluetooth HUD and Panel", hl\.dsp\.global("quickshell:bluetoothToggle"))$/d' \
      -e '/^hl\.unbind("SUPER + CTRL + T")$/d' \
      -e '/^o\.bind("SUPER + CTRL + T", "Time HUD and Panel", hl\.dsp\.global("quickshell:timeToggle"))$/d' \
      -e '/^hl\.unbind("SUPER + CTRL + P")$/d' \
      -e '/^o\.bind("SUPER + CTRL + P", "Power HUD and Panel", hl\.dsp\.global("quickshell:batteryToggle"))$/d' \
      -e '/^hl\.unbind("SUPER + CTRL + D")$/d' \
      -e '/^o\.bind("SUPER + CTRL + D", "Brightness HUD and Panel", hl\.dsp\.global("quickshell:brightnessToggle"))$/d' \
      -e '/^hl\.unbind("SUPER + CTRL + SPACE")$/d' \
      -e '/^o\.bind("SUPER + CTRL + SPACE", "Wallpaper switcher", hl\.dsp\.global("quickshell:wallpaperToggle"))$/d' \
      -e '/^hl\.unbind("XF86AudioRaiseVolume")$/d' \
      -e '/^o\.bind("XF86AudioRaiseVolume", "Volume up", "omarchy-audio-output-volume +10", { locked = true, repeating = true })$/d' \
      -e '/^hl\.unbind("XF86AudioLowerVolume")$/d' \
      -e '/^o\.bind("XF86AudioLowerVolume", "Volume down", "omarchy-audio-output-volume -10", { locked = true, repeating = true })$/d' \
      -e '/^hl\.unbind("XF86MonBrightnessUp")$/d' \
      -e '/^o\.bind("XF86MonBrightnessUp", "Brightness up", "omarchy-brightness-display +10%", { locked = true, repeating = true })$/d' \
      -e '/^hl\.unbind("XF86MonBrightnessDown")$/d' \
      -e '/^o\.bind("XF86MonBrightnessDown", "Brightness down", "omarchy-brightness-display 10%-", { locked = true, repeating = true })$/d' \
      -e '/^hl\.unbind("SUPER + ALT + N")$/d' \
      -e '/^o\.bind("SUPER + ALT + N", "Notification DND toggle", hl\.dsp\.global("quickshell:notifToggle"))$/d' \
      -e '/^hl\.unbind("SUPER + ALT + M")$/d' \
      -e '/^o\.bind("SUPER + ALT + M", "Microphone mute toggle", hl\.dsp\.global("quickshell:micToggle"))$/d' \
      -e '/^hl\.unbind("XF86AudioMicMute")$/d' \
      -e '/^o\.bind("XF86AudioMicMute", "Microphone mute toggle", "omarchy-audio-input-mute", { locked = true, repeating = true })$/d' \
      "$bindings"
  fi

  if [[ -f $looknfeel ]]; then
    # Remove any previous hl.layer_rule block that matched the island
    # namespaces, together with the blank and comment lines above it.
    # Matching the rule itself rather than one specific comment means a
    # user's own wording cannot leave a duplicate blur behind.
    #
    # The body is matched non-greedily across newlines: the namespace
    # pattern is itself a regex containing braces and parentheses, so it
    # cannot be described by counting braces.
    #
    # The pattern is written on one line on purpose. In perl's extended
    # mode (/x) the whitespace is stripped, which would break the literal
    # spaces around the "="; without /x, a pattern broken across lines
    # would match those newlines literally and never match.
    perl -0pi -e 's{\n(?:[ \t]*(?:--[^\n]*)?\n)*hl\.layer_rule\(\{.*?namespace\s*=\s*"[^"]*(?:-panel-main|quickshell-omarchy-menu|scoop-v2-inspector|notification-panel-main)[^"]*".*?\}\)\n}{}gs' "$looknfeel"
  fi

  if [[ -f $autostart ]]; then
    sed -i \
      -e '\|^o\.launch_on_start(os\.getenv("HOME") \.\. "/\.local/bin/awww-omarchy-bridge")$|d' \
      -e '/^o\.launch_on_start("qs")$/d' \
      "$autostart"
  fi

  ok "Deconflicted Hyprland bindings, layer rules and autostart"
}

# Newer apps tell Hyprland whether to blur behind their windows
# (ext-background-effect), and ask for none unless something in them wants
# it. Their windows then stay see-through but show the wallpaper sharp, with
# no blur or grain, even with the shell's window opacity. Each setting below
# makes one kind of app ask for the blur. They are written between markers,
# like Omarchy's own Glassy blocks, so a reinstall replaces them and the
# uninstaller takes them out. A file that already sets the value is left as
# it is, and a change its app rejects is taken back.
APP_BLUR_BEGIN="nooxshell blur begin"
APP_BLUR_END="nooxshell blur end"

# remove_blur_block FILE OPEN CLOSE: OPEN and CLOSE wrap the markers in the
# file's comment syntax ("#" "" or "/*" " */").
remove_blur_block() {
  local file="$1" open="$2" close="$3" tmp
  [[ -f $file ]] && grep -qxF -- "$open $APP_BLUR_BEGIN$close" "$file" || return 0
  tmp="$(mktemp)"
  awk -v b="$open $APP_BLUR_BEGIN$close" -v e="$open $APP_BLUR_END$close" '
    $0 == b { skip = 1; next }
    skip && $0 == e { skip = 0; next }
    !skip { print }
  ' "$file" >"$tmp"
  # Rewritten in place to keep the file's permissions.
  cat "$tmp" >"$file"
  rm -f "$tmp"
}

# append_blur_block FILE OPEN CLOSE LINE...
append_blur_block() {
  local file="$1" open="$2" close="$3"
  shift 3
  # A file that does not end in a newline gets one, or the marker would
  # join its last line.
  if [[ -s $file && -n $(tail -c 1 "$file") ]]; then
    printf '\n' >>"$file"
  fi
  printf '%s\n' "$open $APP_BLUR_BEGIN$close" "$@" "$open $APP_BLUR_END$close" >>"$file"
}

# prepend_blur_block FILE LINE...: for foot.ini, whose block has to come
# before the theme include (see below).
prepend_blur_block() {
  local file="$1" tmp
  shift
  tmp="$(mktemp)"
  {
    printf '%s\n' "# $APP_BLUR_BEGIN" "$@"
    # Keys at the top of the file before any section header belong to
    # [main]; after the block they would land in its section instead.
    if [[ $(grep -vE '^[[:space:]]*(#.*)?$' "$file" | head -1) != \[* ]]; then
      printf '[main]\n'
    fi
    printf '%s\n' "# $APP_BLUR_END"
    cat "$file"
  } >"$tmp"
  cat "$tmp" >"$file"
  rm -f "$tmp"
}

enable_app_blur() {
  local config="$HOME_DIR/.config"
  local ghostty="$config/ghostty/config"
  local foot="$config/foot/foot.ini"
  local gtk="$config/gtk-4.0/gtk.css"

  # GTK 4.24 is the first to ask for no blur, and older GTK does not know
  # backdrop-filter and would warn about it in every app.
  local gtk_version want_gtk=0
  gtk_version="$(pacman -Q gtk4 2>/dev/null | awk '{ print $2 }')"
  if [[ -n $gtk_version ]] && command -v vercmp >/dev/null 2>&1 &&
    (( $(vercmp "$gtk_version" 4.24) >= 0 )); then
    want_gtk=1
  fi

  if (( DRY_RUN )); then
    command -v ghostty >/dev/null 2>&1 && [[ -f $ghostty ]] &&
      printf '  would add background-blur to: %s\n' "$ghostty"
    command -v foot >/dev/null 2>&1 && [[ -f $foot ]] &&
      printf '  would add alpha=0.99 to: %s\n' "$foot"
    (( want_gtk )) && printf '  would add a backdrop-filter to: %s\n' "$gtk"
    return 0
  fi

  # Ghostty 1.4: background-blur makes it ask for the blur.
  if command -v ghostty >/dev/null 2>&1 && [[ -f $ghostty ]]; then
    backup_file "$ghostty"
    remove_blur_block "$ghostty" "#" ""
    if grep -qE '^[[:space:]]*background-blur[[:space:]]*=' "$ghostty"; then
      info "Ghostty sets background-blur itself; left as it is"
    else
      local valid_before=0
      timeout 10 ghostty +validate-config --config-file="$ghostty" >/dev/null 2>&1 && valid_before=1
      append_blur_block "$ghostty" "#" "" \
        "# Ask Hyprland to blur behind the window; without it Ghostty asks for" \
        "# none and the wallpaper shows through sharp, with no blur or grain." \
        "background-blur = true"
      if (( valid_before )) && ! timeout 10 ghostty +validate-config --config-file="$ghostty" >/dev/null 2>&1; then
        remove_blur_block "$ghostty" "#" ""
        warn "This Ghostty does not take background-blur; its windows may show no blur"
      else
        ok "Ghostty asks for the window blur"
      fi
    fi
  fi

  # foot asks for the blur only while its background is see-through, so
  # 0.99 is just enough. It goes at the top, before the theme include, so a
  # theme or Omarchy's Glassy windows (alpha=0.65) still set their own.
  if command -v foot >/dev/null 2>&1 && [[ -f $foot ]]; then
    backup_file "$foot"
    remove_blur_block "$foot" "#" ""
    if grep -qE '^[[:space:]]*alpha[[:space:]]*=' "$foot"; then
      info "foot sets its own alpha; left as it is"
    else
      local valid_before=0
      foot --config="$foot" --check-config >/dev/null 2>&1 && valid_before=1
      prepend_blur_block "$foot" \
        "# Just short of opaque, so foot asks Hyprland to blur behind it." \
        "[colors-dark]" \
        "alpha=0.99"
      if (( valid_before )) && ! foot --config="$foot" --check-config >/dev/null 2>&1; then
        remove_blur_block "$foot" "#" ""
        warn "This foot does not take [colors-dark] alpha; its windows may show no blur"
      else
        ok "foot asks for the window blur"
      fi
    fi
  fi

  # Every GTK 4 app (Files and the rest) reads the user's gtk.css. GTK asks
  # for the blur only where a backdrop-filter covers the window; Hyprland
  # draws its own blur, so the radius is not used.
  if (( want_gtk )); then
    backup_file "$gtk"
    mkdir -p "$(dirname "$gtk")"
    [[ -e $gtk ]] || : >"$gtk"
    remove_blur_block "$gtk" "/*" " */"
    if grep -qE '^[[:space:]]*window[[:space:]]*\{' "$gtk" && grep -qF 'backdrop-filter' "$gtk"; then
      info "gtk.css already gives windows a backdrop-filter; left as it is"
    else
      append_blur_block "$gtk" "/*" " */" \
        "/* Ask Hyprland to blur behind GTK 4 windows, which ask for none" \
        "   unless a backdrop-filter covers them. */" \
        "window {" \
        "  backdrop-filter: blur(10px);" \
        "}"
      ok "GTK 4 apps ask for the window blur"
    fi
  fi
}

# The toggles island shows the input language and pops up when it changes,
# so Fcitx's own box by the text cursor ("sera (M17N)") is turned off:
# ShowInputMethodInformation in its global config. Fcitx is told to read the
# file again, so it takes effect at once. Without Fcitx this does nothing.
quiet_fcitx_popup() {
  command -v fcitx5 >/dev/null 2>&1 || return 0
  local config="$HOME_DIR/.config/fcitx5/config"
  local key="ShowInputMethodInformation"

  if [[ -f $config ]] && grep -qE "^[[:space:]]*$key[[:space:]]*=[[:space:]]*False[[:space:]]*$" "$config"; then
    return 0
  fi
  if (( DRY_RUN )); then
    printf '  would set %s=False in: %s\n' "$key" "$config"
    return 0
  fi

  backup_file "$config"
  mkdir -p "$(dirname "$config")"
  [[ -e $config ]] || : >"$config"
  if grep -qE "^[[:space:]]*$key[[:space:]]*=" "$config"; then
    sed -i -E "s/^[[:space:]]*$key[[:space:]]*=.*/$key=False/" "$config"
  elif grep -qE '^\[Behavior\][[:space:]]*$' "$config"; then
    sed -i -E "/^\[Behavior\][[:space:]]*$/a $key=False" "$config"
  else
    printf '\n[Behavior]\n%s=False\n' "$key" >>"$config"
  fi
  pgrep -x fcitx5 >/dev/null 2>&1 && { fcitx5-remote -r >/dev/null 2>&1 || true; }
  ok "Fcitx's input method popup is off; the toggles island shows the language"
}

# Suppresses the stock Omarchy bar and popups by disabling the plugins our
# shell replaces, and re-enables the ones an earlier version disabled but
# this one relies on (the background plugin, which draws the wallpaper and
# its intros through OWE). Omarchy's own helper normalizes and commits
# shell.json.
configure_omarchy() {
  local plugins enable
  plugins="$(manifest_list '.omarchy.disablePlugins')"
  enable="$(manifest_list '.omarchy.enablePlugins')"
  [[ -n $plugins || -n $enable ]] || return 0

  if (( DRY_RUN )); then
    printf '  would disable omarchy plugins: %s\n' "$(echo "$plugins" | tr '\n' ' ')"
    [[ -z $enable ]] || printf '  would enable omarchy plugins: %s\n' "$(echo "$enable" | tr '\n' ' ')"
    return 0
  fi

  backup_file "$OMARCHY_CONFIG"

  local helper="/usr/share/omarchy/bin/omarchy-shell-config"
  if [[ -f $helper ]]; then
    # shellcheck source=/dev/null
    source "$helper"
    # Keep the plugins Omarchy already disabled and add ours on top, minus
    # the ones this version needs enabled.
    # Also ensure omarchy.lock is NOT kept in disabledPlugins unless a custom lock is present.
    local program="$NORMALIZE"'
      | . as $root
      | .disabledPlugins = (
          ((.disabledPlugins // []) | array_or_empty)
          + $plugins
          - $enable
          | unique
          | if (any(($root.plugins // [])[]; .id | endswith(".lock"))) then . else map(select(. != "omarchy.lock")) end
        )
    '
    local plugin_json enable_json
    plugin_json="$(printf '%s\n' "$plugins" | jq -R 'select(length > 0)' | jq -s .)"
    enable_json="$(printf '%s\n' "$enable" | jq -R 'select(length > 0)' | jq -s .)"
    if commit "$program" --argjson plugins "$plugin_json" --argjson enable "$enable_json" >/dev/null; then
      ok "Configured Omarchy shell.json"
      # If notifications were disabled, restart the stock shell so it releases org.freedesktop.Notifications
      if [[ $plugins == *"omarchy.notifications"* ]] && command -v omarchy-restart-shell >/dev/null 2>&1; then
        omarchy-restart-shell >/dev/null 2>&1 || true
      fi
    else
      warn "could not update shell.json"
    fi
    return 0
  fi

  warn "omarchy-shell-config helper not found; skipping shell.json update"
}

# Dell laptops keep the Fn lock (Fn+Esc) in the BIOS, readable only by root,
# and report a change only as a kernel debug message. Most have no light for
# it. A modprobe file opens both up so the toggles island can show the lock;
# system/nooxshell-dell-fnlock.conf says how. It is a system file, so it asks
# first and needs sudo. Other machines skip this.
#
# The answer is recorded in state.json, so an update never asks again or
# brings back a file the user declined. --fn-lock and --no-fn-lock override
# it; --no-fn-lock also removes the file an earlier install added.
install_dell_fnlock() {
  local recorded=""
  if [[ -f $STATE_DIR/state.json ]]; then
    recorded="$(jq -r '.dell_fn_lock // empty' "$STATE_DIR/state.json" 2>/dev/null || true)"
  fi
  local choice="${FNLOCK_CHOICE:-$recorded}"
  # Kept as it is on other machines, so the answer survives their installs.
  FNLOCK_CHOICE="$choice"

  local value
  value="$(compgen -G '/sys/class/firmware-attributes/*/attributes/FnLockMode/current_value' | head -n 1)" || true
  [[ -n $value ]] || return 0

  if [[ $choice == "no" ]]; then
    [[ -e $DELL_FNLOCK_CONF ]] && remove_dell_fnlock "$value"
    info "Skipping the Dell Fn lock (set it up with --fn-lock)"
    return 0
  fi

  local src="$REPO_DIR/system/nooxshell-dell-fnlock.conf"
  [[ -f $src ]] || return 0
  if cmp -s "$src" "$DELL_FNLOCK_CONF" && [[ -r $value ]]; then
    FNLOCK_CHOICE="yes"
    ok "Dell Fn lock is visible to the shell"
    return 0
  fi

  if [[ -z $choice ]]; then
    info "This Dell keeps its Fn lock in the BIOS, where only root can read it"
    if (( ASSUME_YES || DRY_RUN )); then
      choice="yes"
    elif [[ ! -t 0 ]]; then
      # Nothing to ask on: leave the question for an install in a terminal.
      warn "No terminal to ask on; the Dell Fn lock is left for the next install"
      return 0
    else
      local reply
      read -r -p "Let the toggles island show it? This adds $DELL_FNLOCK_CONF with sudo [y/N] " reply
      if [[ $reply == "y" || $reply == "Y" ]]; then
        choice="yes"
      else
        FNLOCK_CHOICE="no"
        info "Skipped: the toggles island will not show the Fn lock here (set it up with --fn-lock)"
        return 0
      fi
    fi
  fi
  FNLOCK_CHOICE="yes"

  if (( DRY_RUN )); then
    printf '  would install %s and apply it to the loaded modules\n' "$DELL_FNLOCK_CONF"
    return 0
  fi
  if [[ ! -t 0 ]]; then
    warn "No terminal to ask for the sudo password; Fn lock skipped. Re-run install.sh in a terminal to set it up"
    return 0
  fi
  sudo -v || { warn "sudo authentication failed; Fn lock skipped"; return 0; }
  sudo install -Dm644 "$src" "$DELL_FNLOCK_CONF" || { warn "could not write $DELL_FNLOCK_CONF"; return 0; }

  # The file takes effect when the modules next load. Do now what it does,
  # so the island shows the lock without a reboot.
  sudo chmod 0444 "$value" || warn "could not make $value readable"
  if [[ -e /proc/dynamic_debug/control ]]; then
    printf 'module dell_wmi +p\n' | sudo tee /proc/dynamic_debug/control >/dev/null ||
      warn "could not turn on dell_wmi's debug messages"
  fi
  ok "Installed $DELL_FNLOCK_CONF"
}

# remove_dell_fnlock VALUE_FILE: takes the file back out, for --no-fn-lock,
# and undoes what it did to the loaded modules.
remove_dell_fnlock() {
  local value="$1"
  if (( DRY_RUN )); then
    printf '  would remove (sudo): %s\n' "$DELL_FNLOCK_CONF"
    return 0
  fi
  if [[ ! -t 0 ]] || ! sudo -v; then
    warn "$DELL_FNLOCK_CONF is left; remove it with: sudo rm $DELL_FNLOCK_CONF"
    return 0
  fi
  sudo rm -f "$DELL_FNLOCK_CONF" || { warn "could not remove $DELL_FNLOCK_CONF"; return 0; }
  sudo chmod 0600 "$value" || true
  if [[ -e /proc/dynamic_debug/control ]]; then
    printf 'module dell_wmi -p\n' | sudo tee /proc/dynamic_debug/control >/dev/null || true
  fi
  ok "Removed $DELL_FNLOCK_CONF"
}

install_cli() {
  local src dest mode
  src="$(manifest_get '.cli.src')"
  dest="$(expand_path "$(manifest_get '.cli.dest')")"
  mode="$(manifest_get '.cli.mode')"

  [[ -f $REPO_DIR/$src ]] || fail "manifest source missing: $src"

  # The CLI is the one file a user is likely to have edited in the
  # repository and then run from ~/.local/bin without reinstalling. Say so
  # when the deployed copy is out of date, so a fix that appears to have no
  # effect is explained.
  if [[ -f $dest ]] && ! cmp -s "$REPO_DIR/$src" "$dest"; then
    warn "$dest is out of date; updating it"
  fi

  if (( DRY_RUN )); then
    printf '  would install: %s\n' "$dest"
    return 0
  fi

  backup_file "$dest" "$REPO_DIR/$src"
  mkdir -p "$(dirname "$dest")"
  rm -f -- "$dest" 2>/dev/null || true
  install -Dm"$mode" "$REPO_DIR/$src" "$dest"
  ok "Installed nooxshell CLI"
}

check_path_order() {
  # The greps below exit 1 when a path is not in PATH, which under set -e
  # would abort the install. An explicit "|| true" keeps that from
  # happening; the results are checked explicitly below.
  local bin_dir
  bin_dir="$(printf '%s' "$PATH" | tr ':' '\n' | grep -n -x "$BIN_DIR" | head -1 | cut -d: -f1 || true)"

  if [[ -z $bin_dir ]]; then
    warn "$BIN_DIR is not in PATH; add it to your shell profile"
    return 0
  fi

  local usr_bin
  usr_bin="$(printf '%s' "$PATH" | tr ':' '\n' | grep -n -x "/usr/bin" | head -1 | cut -d: -f1 || true)"
  [[ -n $usr_bin ]] || return 0

  if (( bin_dir > usr_bin )); then
    warn "$BIN_DIR comes after /usr/bin in PATH; the shims would not shadow the stock commands"
  else
    ok "$BIN_DIR precedes /usr/bin in PATH"
  fi
}

write_state() {
  (( DRY_RUN )) && return 0

  # The branch the shell came from, so `nooxshell update` and the
  # uninstaller fetch the same one. The cached clone keeps the name of the
  # branch it was first cloned on even after a reset to another, so for it
  # the requested ref is the truth; a local checkout reports its own.
  local ref="$REPO_REF"
  if [[ $REPO_DIR != "$CACHE_DIR/repo" && -d $REPO_DIR/.git ]]; then
    ref="$(git -C "$REPO_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null || printf '%s' "$REPO_REF")"
  fi

  # The exact revision, so `nooxshell version` can tell two installs of the
  # same nightly version apart. A local checkout installed with uncommitted
  # edits is marked as such, since it matches no published commit.
  local commit=""
  if commit="$(git -C "$REPO_DIR" rev-parse --short HEAD 2>/dev/null)"; then
    if [[ -n $(git -C "$REPO_DIR" status --porcelain 2>/dev/null) ]]; then
      commit="$commit-dirty"
    fi
  else
    commit=""
  fi

  jq -n \
    --arg name "$(manifest_get '.name')" \
    --arg version "$(manifest_get '.version')" \
    --arg installed_at "$(date -Iseconds)" \
    --arg repo "$REPO_DIR" \
    --arg repo_url "$REPO_URL" \
    --arg ref "$ref" \
    --arg commit "$commit" \
    --arg config "$CONFIG_DIR" \
    --arg hypr_module "$(expand_path "$(manifest_get '.hypr.module.dest')")" \
    --arg hypr_require "$(expand_path "$(manifest_get '.hypr.require.file')")" \
    --arg omarchy_config "$OMARCHY_CONFIG" \
    --arg font "$FONT_CHOICE" \
    --arg dell_fn_lock "$FNLOCK_CHOICE" \
    '{
       name: $name,
       version: $version,
       installed_at: $installed_at,
       repo: $repo,
       repo_url: $repo_url,
       ref: $ref,
       commit: $commit,
       config: $config,
       hypr_module: $hypr_module,
       hypr_require: $hypr_require,
       omarchy_config: $omarchy_config,
       font: $font,
       dell_fn_lock: $dell_fn_lock
     }' >"$STATE_DIR/state.json"

  ok "Wrote state to $STATE_DIR/state.json"
}

# The X-Ray effect only works while the global decoration blur is on. The
# shell's Hyprland module turns it on, but that needs a reload to take
# effect, so this is checked after the reload rather than here.
check_decoration_blur() {
  local state
  state="$(hyprctl getoption decoration:blur:enabled 2>/dev/null | head -1)"

  if [[ $state == "bool: true"* ]]; then
    ok "Decoration blur is enabled; the X-Ray edge will render"
    return 0
  fi

  warn "Decoration blur is disabled; the islands will render flat"
  warn "  the shell's Hyprland module enables it on the next reload"
  warn "  check with: hyprctl getoption decoration:blur:enabled"
}

current_theme() {
  cat "$HOME_DIR/.local/state/omarchy/current/theme.name" 2>/dev/null || true
}

theme_dir() {
  printf '%s' "$HOME_DIR/.config/omarchy/themes/$1"
}

# A link counts, dangling or not: the name is taken, and by the user.
theme_installed() {
  [[ -e $(theme_dir "$1") || -L $(theme_dir "$1") ]]
}

# "a", "a and b", "a, b and c".
join_names() {
  local last="${*: -1}"
  (( $# > 1 )) || { printf '%s' "$last"; return 0; }
  local rest
  rest="$(printf ', %s' "${@:1:$#-1}")"
  printf '%s and %s' "${rest#, }" "$last"
}

# A theme carries its look in a nooxshell.toml (services/Skin.qml), and a
# copy of one of ours from before there were skins has none: the shell would
# draw it plain. It gets that one file, whatever is said to the themes
# themselves; a file already there is the user's, and so is everything else
# in the directory. A link or a checkout is somebody's working copy and is
# left alone.
#
# The current theme is a copy Omarchy made when it was set, so there the file
# goes into the copy as well, before the shell that will read it starts.
add_missing_skins() {
  local entry name src label dir skin staged
  while IFS= read -r entry; do
    name="$(jq -r '.name // empty' <<<"$entry")"
    label="$(jq -r '.label // .name // empty' <<<"$entry")"
    src="$(jq -r '.src // empty' <<<"$entry")"
    skin="$REPO_DIR/$src/nooxshell.toml"
    [[ -n $name && -n $src && -f $skin ]] || continue

    dir="$(theme_dir "$name")"
    [[ -d $dir && ! -e $dir/nooxshell.toml && ! -L $dir/nooxshell.toml ]] || continue
    if [[ -L $dir || -e $dir/.git ]]; then
      info "The $label theme in $dir is a link or a git checkout; not adding its skin"
      info "  to wear it: cp $skin $dir/ && omarchy theme set $name"
      continue
    fi

    staged=""
    if [[ $(current_theme) == "$name" ]]; then
      staged="$HOME_DIR/.local/state/omarchy/current/theme"
      [[ -d $staged && ! -e $staged/nooxshell.toml && ! -L $staged/nooxshell.toml ]] || staged=""
    fi

    if (( DRY_RUN )); then
      printf '  would add the %s theme'\''s skin: %s\n' "$label" "$dir/nooxshell.toml"
      [[ -z $staged ]] || printf '  would add it to the current theme: %s\n' "$staged/nooxshell.toml"
      continue
    fi

    cp -- "$skin" "$dir/nooxshell.toml" || {
      warn "could not add the $label theme's skin to $dir"
      continue
    }
    [[ -z $staged ]] || cp -- "$skin" "$staged/nooxshell.toml" ||
      warn "could not add the $label theme's skin to the current theme; run: omarchy theme set $name"
    ok "Added the $label theme's skin: $dir/nooxshell.toml"
  done < <(manifest_list '.themes')
}

# How to ask for the themes later. The cached clone does not know which
# branch it was fetched for, so there it goes through the CLI, which does.
themes_hint() {
  if [[ $REPO_DIR == "$CACHE_DIR/repo" ]]; then
    case "$REPO_REF" in
      master) printf 'nooxshell switch main --theme'; return 0 ;;
      nightly) printf 'nooxshell switch nightly --theme'; return 0 ;;
    esac
    printf 'NOOXSHELL_REPO_REF=%s ' "$REPO_REF"
  fi
  printf '%s/install.sh --theme' "$REPO_DIR"
}

# install_theme NAME LABEL REPO SRC: one that is not there yet.
#
# One with a repository goes through `omarchy theme install`, which clones it
# into ~/.config/omarchy/themes and makes it current. One that ships here is
# only copied. Neither is ever run over a theme that is there: `omarchy theme
# install` deletes the directory before cloning, and with it any local work.
install_theme() {
  local name="$1" label="$2" repo="$3" src="$4" dir part
  dir="$(theme_dir "$name")"

  if [[ -n $src ]]; then
    [[ -d $REPO_DIR/$src ]] || { warn "manifest source missing: $src"; return 1; }
    info "Installing the $label theme"
    if (( DRY_RUN )); then
      printf '  would copy: %s to %s\n' "$REPO_DIR/$src" "$dir"
      return 0
    fi
    # Into place in one step: half a theme would pass for an installed one.
    mkdir -p "$(dirname "$dir")" &&
      part="$(mktemp -d "$(dirname "$dir")/.$name.XXXXXX")" ||
      { warn "could not write to $(dirname "$dir")"; return 1; }
    if cp -r -- "$REPO_DIR/$src" "$part/theme" && mv -T -- "$part/theme" "$dir"; then
      rmdir -- "$part"
      return 0
    fi
    rm -rf -- "$part"
    warn "could not copy the $label theme to $dir"
    return 1
  fi

  info "Installing the $label theme from $repo"
  run omarchy theme install "$repo" || {
    warn "omarchy theme install failed; try it again with:"
    warn "  omarchy theme install $repo"
    return 1
  }
}

# Offers the themes named in the manifest. They are opt-in: the prompt
# defaults to no, and --yes does not count as a yes here, only --theme or an
# answer at the prompt does.
#
# A yes installs every one that is missing, and then makes the default
# current, unless one of them already was: that one stays.
offer_themes() {
  local entries=() missing=() missing_labels=() labels=()
  local entry name label current keep="" keep_label="" default="" default_label=""
  current="$(current_theme)"

  while IFS= read -r entry; do
    name="$(jq -r '.name // empty' <<<"$entry")"
    label="$(jq -r '.label // .name // empty' <<<"$entry")"
    [[ -n $name && $(jq -r '.repo // .src // empty' <<<"$entry") ]] || continue
    entries+=("$entry")
    labels+=("$label")
    if [[ -z $default || $(jq -r '.default // false' <<<"$entry") == "true" ]]; then
      default="$name"
      default_label="$label"
    fi
    if [[ $name == "$current" ]]; then
      keep="$name"
      keep_label="$label"
    fi
    theme_installed "$name" || {
      missing+=("$entry")
      missing_labels+=("$label")
    }
  done < <(manifest_list '.themes')
  (( ${#entries[@]} > 0 )) || return 0

  local what="theme"
  (( ${#labels[@]} == 1 )) || what="themes"
  if [[ $THEME_CHOICE == "no" ]]; then
    info "Skipping the $(join_names "${labels[@]}") $what (--no-theme)"
    return 0
  fi

  # Setting a theme restyles the running desktop, which a test install
  # pointed at a scratch HOME must not do.
  if (( NO_START )); then
    info "Skipping the $(join_names "${labels[@]}") $what (--no-start)"
    return 0
  fi

  if ! command -v omarchy >/dev/null 2>&1; then
    warn "omarchy not found; skipping the $(join_names "${labels[@]}") $what"
    return 0
  fi

  if (( ${#missing[@]} == 0 )); then
    if [[ -n $keep ]]; then
      ok "The $keep_label theme is already the current theme"
      return 0
    fi
    # With all of them there, wearing another is a choice already made.
    if [[ $THEME_CHOICE != "yes" ]]; then
      info "The $(join_names "${labels[@]}") $what: installed; pick one with: nooxshell toggle theme"
      return 0
    fi
  elif [[ $THEME_CHOICE != "yes" ]]; then
    what="theme"
    (( ${#missing[@]} == 1 )) || what="themes"
    local reply=""
    if (( ! ASSUME_YES && ! DRY_RUN )) && [[ -t 0 ]]; then
      local question
      question="Also install the $(join_names "${missing_labels[@]}") $what"
      [[ -n $keep ]] || question+=" and make $default_label the current theme"
      read -r -p "$question? [y/N] " reply || true
    elif (( DRY_RUN && ! ASSUME_YES )) && [[ -t 0 ]]; then
      reply="y"
    fi
    if [[ $reply != "y" && $reply != "Y" ]]; then
      info "Skipping the $(join_names "${missing_labels[@]}") $what; install later with:"
      info "  $(themes_hint)"
      return 0
    fi
  fi

  if [[ -z $keep ]]; then
    keep="$default"
    keep_label="$default_label"
  fi

  local repo src failed=0 restored=0
  for entry in "${missing[@]}"; do
    name="$(jq -r '.name' <<<"$entry")"
    label="$(jq -r '.label // .name' <<<"$entry")"
    repo="$(jq -r '.repo // empty' <<<"$entry")"
    src="$(jq -r '.src // empty' <<<"$entry")"
    install_theme "$name" "$label" "$repo" "$src" || {
      failed=1
      continue
    }
    # The current theme, whose folder was gone: what is on the screen is
    # still the copy Omarchy made of the old one.
    [[ $name != "$current" || -z $src ]] || restored=1
    # `omarchy theme install` has made it the current one.
    if (( DRY_RUN )) && [[ -z $src ]]; then
      current="$name"
    fi
  done
  (( DRY_RUN )) || current="$(current_theme)"

  if [[ $current != "$keep" ]] || (( restored )); then
    if (( ! DRY_RUN )) && ! theme_installed "$keep"; then
      return 0
    fi
    info "Making $keep_label the current theme"
    run omarchy theme set "$keep" || {
      warn "omarchy theme set $keep failed"
      return 0
    }
  fi

  (( DRY_RUN )) && return 0
  current="$(current_theme)"
  if [[ $current != "$keep" ]]; then
    warn "The $keep_label theme did not become current (current: ${current:-unknown})"
  elif (( failed == 0 )); then
    ok "The $(join_names "${labels[@]}") $what: installed; the current theme is $keep_label"
  else
    ok "The current theme is $keep_label"
  fi
}

# The shell sits on the Omarchy shell, its plugins and the Lua Hyprland
# config, which all came with Omarchy 4.0. Video wallpapers and background
# intros are played by OWE, whose handover with the shell came with 4.5, so
# on 4.0.x the shell works with still wallpapers only.
check_omarchy_version() {
  local version=""
  version="$(pacman -Q omarchy 2>/dev/null | awk '{print $2}')"
  [[ -n $version ]] || version="$(omarchy version 2>/dev/null | head -1)"
  if [[ -z $version ]] || ! command -v vercmp >/dev/null 2>&1; then
    warn "Could not read the Omarchy version; assuming 4.5 or newer"
    return 0
  fi

  if (( $(vercmp "$version" 4.0.0) < 0 )); then
    fail "Omarchy $version is too old: the shell needs Omarchy 4.0 or newer (run: omarchy update)"
  fi

  if (( $(vercmp "$version" 4.5.0) < 0 )); then
    warn "Omarchy $version: the shell works, with still wallpapers only"
    warn "  video wallpapers and intros need Omarchy 4.5 or newer (run: omarchy update)"
    return 0
  fi

  if ! command -v owe >/dev/null 2>&1; then
    warn "OWE is not installed: video wallpapers and intros will not play"
    warn "  install it with: omarchy pkg add owe"
    return 0
  fi

  ok "Omarchy $version with OWE: still and video wallpapers, and intros"
}

verify() {
  local failures=0

  local entry
  while IFS= read -r entry; do
    local src dest
    src="$(jq -r '.src' <<<"$entry")"
    dest="$(expand_path "$(jq -r '.dest' <<<"$entry")")"
    [[ -f $dest ]] || {
      warn "missing: $dest"
      failures=$((failures + 1))
    }
  done < <(manifest_list '.files')

  while IFS= read -r entry; do
    local dest mode
    dest="$(expand_path "$(jq -r '.dest' <<<"$entry")")"
    mode="$(jq -r '.mode' <<<"$entry")"
    # 0644 entries are sourced helpers, not executables.
    [[ $mode == "0644" ]] && continue
    [[ -x $dest ]] || {
      warn "not executable: $dest"
      failures=$((failures + 1))
    }
  done < <(manifest_list '.shims')

  if [[ $FONT_CHOICE == "yes" ]]; then
    while IFS= read -r entry; do
      local dest
      dest="$(expand_path "$(jq -r '.dest' <<<"$entry")")"
      [[ -f $dest ]] || {
        warn "missing: $dest"
        failures=$((failures + 1))
      }
    done < <(manifest_list '.fonts')
  fi

  # remove_retired_files skips a checkout, so it is not checked there.
  if [[ ! -e $CONFIG_DIR/.git ]]; then
    local retired
    while IFS= read -r retired; do
      [[ -e $retired || -L $retired ]] || continue
      warn "retired file still present: $retired"
      failures=$((failures + 1))
    done < <(retired_files 2>/dev/null)
  fi

  (( failures == 0 )) || fail "$failures verification checks failed"
  ok "All manifest entries verified"
}

main() {
  # The options as given, for bootstrap: the loop below shifts them away.
  local args=("$@")

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --dry-run)
        DRY_RUN=1
        shift
        ;;
      --yes | -y)
        ASSUME_YES=1
        shift
        ;;
      --skip-deps)
        SKIP_DEPS=1
        shift
        ;;
      --no-start)
        # Do not start or restart the shell. Used by test installs that
        # point HOME at a scratch directory: a shell started there would
        # run with the wrong theme and keep drawing panels over the real
        # desktop.
        NO_START=1
        shift
        ;;
      --theme)
        THEME_CHOICE="yes"
        shift
        ;;
      --no-theme)
        THEME_CHOICE="no"
        shift
        ;;
      --font)
        FONT_CHOICE="yes"
        shift
        ;;
      --no-font)
        FONT_CHOICE="no"
        shift
        ;;
      --fn-lock)
        FNLOCK_CHOICE="yes"
        shift
        ;;
      --no-fn-lock)
        FNLOCK_CHOICE="no"
        shift
        ;;
      -h | --help)
        usage
        exit 0
        ;;
      *)
        fail "unknown option: $1"
        ;;
    esac
  done

  # A piped script has no checkout next to it, so fetch one and re-exec
  # from there with the same options, or a --dry-run piped in would be
  # dropped and the clone would install for real.
  bootstrap "${args[@]}"

  [[ -f $MANIFEST ]] || fail "manifest not found: $MANIFEST"
  require_tools

  if (( DRY_RUN )); then
    info "Dry run: no changes will be made"
  else
    migrate_old_state
    mkdir -p "$STATE_DIR"
    BACKUP_DIR="$STATE_DIR/backups/$(date +%Y%m%d-%H%M%S)"
    PRISTINE_DIR="$STATE_DIR/pristine"
    mkdir -p "$BACKUP_DIR/files" "$PRISTINE_DIR/files"
    : >"$BACKUP_DIR/backup_manifest.json"
    if [[ -f $PRISTINE_DIR/backup_manifest.json ]]; then
      # The pristine copy already exists: it records the state before the
      # first install and is frozen from here on.
      PRISTINE_FROZEN=1
    else
      : >"$PRISTINE_DIR/backup_manifest.json"
    fi
    info "Backup directory: $BACKUP_DIR"
    prune_backups
  fi

  check_dependencies
  check_omarchy_version
  install_files
  remove_retired_files
  install_shims
  remove_retired_shims
  install_fonts
  install_hypr
  deconflict_hypr
  enable_app_blur
  configure_omarchy
  quiet_fcitx_popup
  install_dell_fnlock
  install_cli
  check_path_order
  write_state
  # Before the hooks: they reload Hyprland and restart the shell, and both
  # read the current theme's skin.
  add_missing_skins

  # The manifest declares the activation hooks; they are run from there so
  # the manifest stays the single source of truth.
  local hook
  while IFS= read -r hook; do
    [[ -n $hook ]] || continue
    # A hook that starts the shell is skipped under --no-start.
    if (( NO_START )) && [[ $hook == *"nooxshell restart"* || $hook == *"nooxshell start"* ]]; then
      info "Skipping hook (--no-start): $hook"
      continue
    fi
    info "Running hook: $hook"
    # The hook targets the config that was just installed, not whatever
    # $HOME resolves to. Without this, an install pointed at a scratch
    # directory would start a shell against the wrong tree.
    run env OMARCHY_ISLANDS_QS_PATH="$CONFIG_DIR" bash -c "$hook" || warn "hook failed: $hook"
  done < <(manifest_list '.hooks.post_install')

  # After the hooks, so the theme lands on the shell they just started.
  offer_themes

  if (( DRY_RUN )); then
    info "Dry run complete"
    return 0
  fi

  verify

  # The decoration blur is set by the Hyprland module, which only takes
  # effect on a reload. The reload is one of the hooks above, so the
  # check happens after them.
  check_decoration_blur

  ok "Install complete"
  cat <<'SUMMARY'

Shortcuts
  Super+Space         Omarchy menu
  Super+Alt+Space     Apps menu
  Super+Esc           System menu
  Super+Ctrl+W        Wifi
  Super+Ctrl+B        Bluetooth
  Super+Ctrl+T        Time
  Super+Ctrl+P        Power
  Super+Ctrl+A        Volume and output devices
  Super+Ctrl+Space    Wallpaper picker

Management
  nooxshell status | log -f | restart | toggle menu
SUMMARY
}

main "$@"
