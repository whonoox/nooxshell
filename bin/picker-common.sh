# Shared helpers for the wallpaper and theme pickers. Sourced, not run.
#
# The scans run each time a picker opens, so the helpers return through
# REPLY rather than printing into $(...): a subshell per lookup per theme
# added more than half a second to opening the theme picker.

state_dir="$HOME/.local/state/omarchy"
current_link="$state_dir/current/background"
thumb_dir="${XDG_CACHE_HOME:-$HOME/.cache}/nooxshell/thumbnails"
mkdir -p "$thumb_dir"

is_video() {
  [[ ${1,,} =~ \.(mp4|m4v|mov|webm|mkv|avi)$ ]]
}

is_image() {
  [[ ${1,,} =~ \.(jpg|jpeg|png|gif|bmp|webp|jxl)$ ]]
}

# Writes a JPEG of an image, cropped to fill the given size. It is written
# under a plain name and moved into place: vipsthumbnail reads -o as a
# pattern (%s is the input's name) and the cache's names are full of %, and
# the move keeps Qt from opening half a file.
scale_to() {
  local img="$1" size="$2" out="$3" tmp="$thumb_dir/.scaling-$BASHPID.jpg"
  vipsthumbnail "$img" --size "$size" --smartcrop=centre -o "${tmp}[Q=90,strip]" 2>/dev/null ||
    magick "${img}[0]" -resize "$size^" -gravity center -extent "$size" -quality 90 "$tmp" 2>/dev/null
  if [[ -s $tmp ]]; then mv -f "$tmp" "$out"; else rm -f "$tmp"; fi
}

# REPLY = a copy of the image Qt can decode, at the given size. Qt has no
# JPEG-XL plugin, so a .jxl is converted once and cached (named after the
# file, and redone when the file is newer); anything else is used as is.
displayable() {
  local img="$1" size="$2"
  REPLY="$img"
  [[ -n $img && ${img,,} == *.jxl ]] || return 0
  REPLY="$thumb_dir/jxl-$size-${img//\//%}.jpg"
  [[ -f $REPLY && ! $img -nt $REPLY ]] || scale_to "$img" "$size" "$REPLY"
  [[ -f $REPLY ]] || REPLY=""
}

# The picture on a grid card, at twice the card's size on a 1080p screen.
card="880x496"

scaler=false
if command -v vipsthumbnail >/dev/null 2>&1 || command -v magick >/dev/null 2>&1; then scaler=true; fi

# REPLY = what a grid card shows for an image: its card-size copy in the
# cache, or the image itself until that copy exists. Qt decodes a grid's
# pictures one after another, and the originals (5K backgrounds,
# full-screen previews) took it most of a second each time a picker
# opened; the copies take it a few milliseconds each. A copy that is
# missing or older than its image is queued for build_cards. Qt cannot
# show a .jxl at all, so that one is made on the spot.
#
# A background in the current theme's directory keeps its path when the
# theme changes, so its copy is named after the theme too (the second
# argument).
card_src=()
card_dst=()
declare -A card_queued=()
card_image() {
  local img="$1" key="${1//\//%}" copy
  REPLY="$img"
  [[ -n $img && $scaler == true ]] || return 0
  [[ $img == "$state_dir/current/"* ]] && key="${2:-}$key"
  copy="$thumb_dir/card-$card-$key.jpg"
  if [[ -f $copy && ! $img -nt $copy ]]; then
    REPLY="$copy"
  elif [[ ${img,,} == *.jxl ]]; then
    scale_to "$img" "$card" "$copy"
    [[ -f $copy ]] && REPLY="$copy"
  elif [[ -z ${card_queued[$copy]:-} ]]; then
    card_queued[$copy]=1
    card_src+=("$img")
    card_dst+=("$copy")
  fi
}

# Makes the queued copies once the scan has printed its list, behind it:
# the picker opens on the originals this once rather than wait, and finds
# the copies there the next time. Detached from the scan's output, so the
# picker is not kept waiting for the end of it.
build_cards() {
  (( ${#card_src[@]} > 0 )) || return 0
  (
    exec </dev/null >/dev/null 2>&1
    renice -n 10 -p "$BASHPID"
    limit=$(( $(nproc 2>/dev/null || echo 4) / 2 ))
    (( limit > 0 )) || limit=1
    running=0
    for i in "${!card_src[@]}"; do
      scale_to "${card_src[$i]}" "$card" "${card_dst[$i]}" &
      if (( ++running >= limit )); then
        wait -n
        (( running-- ))
      fi
    done
    wait
  ) &
  disown
}

# Intros need OWE and the background handover that came with Omarchy 4.5,
# which also shipped omarchy-theme-bg-intro. On an older Omarchy an intro
# never starts, and the picker would wait out its timeout for nothing.
intros_supported() {
  command -v owe >/dev/null 2>&1 &&
    [[ -x ${OMARCHY_PATH:-/usr/share/omarchy}/bin/omarchy-theme-bg-intro ||
      -x /usr/share/omarchy/bin/omarchy-theme-bg-intro ]]
}

intros_enabled() {
  intros_supported &&
    [[ ! -f $state_dir/toggles/background-intros-off ]] &&
    [[ $(hyprctl -j getoption animations:enabled 2>/dev/null | jq -r '.bool' 2>/dev/null) != "false" ]]
}

# REPLY = the intro OWE plays for a background, backgrounds/intros/<stem>.<video>,
# found the way omarchy-theme-bg-boot-intro --resolve-only finds it.
resolve_intro() {
  local background="$1" stem ext
  REPLY=""
  [[ -L $background ]] && background=$(readlink -f "$background")
  [[ ${background,,} =~ \.(jpg|jpeg|png|bmp|webp)$ ]] || return 0
  stem=${background##*/}
  stem=${stem%.*}
  for ext in mp4 m4v mov webm mkv avi; do
    if [[ -f ${background%/*}/intros/$stem.$ext ]]; then
      REPLY="${background%/*}/intros/$stem.$ext"
      return 0
    fi
  done
}

# REPLY = the first frame of a background intro, which is where the picker's
# zoom lands so OWE can take over from it.
intro_first_frame() {
  local intro="$1" size="$2"
  REPLY="$thumb_dir/intro-$size-${intro//\//%}.jpg"
  if [[ ! -f $REPLY || $intro -nt $REPLY ]]; then
    ffmpeg -v error -y -i "$intro" -frames:v 1 \
      -vf "scale=${size%x*}:${size#*x}:force_original_aspect_ratio=increase" -q:v 2 "$REPLY" 2>/dev/null
  fi
  [[ -f $REPLY ]] || REPLY=""
}
