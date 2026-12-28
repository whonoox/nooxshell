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
- `nooxshell.toml`: how the shell is drawn with it, with stepped corners, a
  thread round the screen, hems and stitches. What each key does is in
  [docs/skins.md](../../docs/skins.md). Without nooxshell the file does nothing
  and the rest is an ordinary theme.
- `backgrounds/`: nine wallpapers at 3840x2160, drawn by
  [`src/weave.py`](../../src/weave.py) and not by hand; to change one, change it
  there.

The installer leaves a copy you already have alone, apart from adding a missing
`nooxshell.toml`. To take this one's again, delete
`~/.config/omarchy/themes/wolayta` and install with `--theme`.
