# Wolayta

An Omarchy theme after the dunguza, the red, yellow and black cloth of Wolayta
and the Gamo highlands. It comes with
[nooxshell](https://github.com/whonoox/nooxshell):

```bash
./install.sh --theme        # from a clone of nooxshell, with the shell
omarchy theme set wolayta
```

- `colors.toml`: the yarns, and the few colors a terminal needs that are not in
  the cloth.
- `nooxshell.toml`: how the shell is drawn with it, with stepped corners,
  hems and stitches. What each key does is in
  [docs/skins.md](../../docs/skins.md). Without nooxshell the file does nothing
  and the rest is an ordinary theme.
- `backgrounds/`: nine wallpapers at 3840x2160, drawn by
  [`src/weave.py`](../../src/weave.py) and not by hand; to change one, change it
  there. They are bright out to the edge on purpose: the islands' border is the
  wallpaper, blurred, and does not show over a dark one.
  The people and the hat in six of them are cut from photographs and a film
  (`src/cuts/`); everything round them is drawn.
- `backgrounds/intros/9.dance.mp4`: the same five dancing, woven like the
  picture, which Omarchy plays once before it. Its last frame is the wallpaper,
  so a change to `dance()` in `src/weave.py` needs the intro made again.

The installer leaves a copy you already have alone, apart from adding a missing
`nooxshell.toml`. To take this one's again, delete
`~/.config/omarchy/themes/wolayta` and install with `--theme`.
