#!/usr/bin/env python3
"""Tests of bin/plugins: python3 src/plugins/test.py

Everything happens in a temporary home, with a hyprctl and a qs of its own
on PATH that only write down what they were told: nothing here reaches the
desktop. `qs` has no shell to answer for it, as when none is running.
"""
import json
import os
import re
import subprocess
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BINDS = [
    {"modmask": 64, "key": "G", "keycode": 0, "submap": "", "description": "Toggle window grouping"},
    {"modmask": 64, "key": "", "keycode": 12, "submap": "", "description": "Switch to workspace 3"},
    {"modmask": 68, "key": "M", "keycode": 0, "submap": "", "description": "Mine (plugin)"},
    {"modmask": 68, "key": "Z", "keycode": 0, "submap": "resize", "description": "In a submap"},
]
GOOD = "import QtQuick\nimport qs.api\nControlsPlugin { content: Component { Item {} } }\n"


class Plugins(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.home = self.tmp.name
        self.bin = os.path.join(self.home, "path")
        os.makedirs(self.bin)
        self.told = os.path.join(self.home, "told")
        with open(os.path.join(self.home, "binds.json"), "w") as file:
            json.dump(BINDS, file)
        self.program("hyprctl", f'if [ "$1" = binds ]; then cat {self.home}/binds.json; '
                                f'else printf "%s\\n" "$2" >>{self.told}; fi')
        self.program("qs", "exit 1")

    def tearDown(self):
        self.tmp.cleanup()

    def program(self, name, text):
        path = os.path.join(self.bin, name)
        with open(path, "w") as file:
            file.write("#!/bin/sh\n" + text + "\n")
        os.chmod(path, 0o755)

    def plugin(self, folder_name, qml=GOOD, raw=None, **manifest):
        folder = os.path.join(self.home, ".config/nooxshell/plugins", folder_name)
        os.makedirs(folder, exist_ok=True)
        data = {"id": folder_name, "name": folder_name.capitalize(), "api": 1, "area": "controls", **manifest}
        with open(os.path.join(folder, "plugin.json"), "w") as file:
            file.write(raw if raw is not None else json.dumps(data))
        if qml is not None:
            with open(os.path.join(folder, "Main.qml"), "w") as file:
                file.write(qml)
        return folder

    @property
    def toml(self):
        return os.path.join(self.home, ".config/nooxshell/plugins.toml")

    def settings(self, text):
        os.makedirs(os.path.dirname(self.toml), exist_ok=True)
        with open(self.toml, "w") as file:
            file.write(text)

    def read(self):
        with open(self.toml) as file:
            return file.read()

    def run_it(self, *args, stdin=""):
        env = {"HOME": self.home, "PATH": self.bin + ":" + os.environ["PATH"], "LC_ALL": "C.UTF-8"}
        return subprocess.run([os.path.join(ROOT, "bin/plugins"), *args], env=env, input=stdin,
                              capture_output=True, text=True)

    def scan(self, *args):
        out = json.loads(self.run_it("scan", *args).stdout)
        return {p["id"]: p for p in out["plugins"]}, out["error"]

    def problems(self, name="one"):
        self.settings(f"[{name}]\nenabled = true\n")
        return " ".join(self.scan()[0][name]["problems"])

    def test_nothing(self):
        out = self.run_it("list")
        self.assertEqual(out.returncode, 0)
        self.assertNotIn("*", out.stdout)  # nothing is on, the shipped ones neither
        self.assertEqual(self.scan()[0], {})
        self.assertEqual(self.scan()[1], "")
        self.assertFalse(os.path.exists(self.toml))

    def test_off_until_enabled(self):
        self.plugin("one")
        self.assertNotIn("one", self.scan()[0])
        self.assertEqual(self.run_it("enable", "one").returncode, 1)  # nobody to ask
        self.assertNotIn("one", self.scan()[0])
        self.assertEqual(self.run_it("enable", "-y", "one").returncode, 0)
        self.assertEqual(self.scan()[0]["one"]["problems"], [])
        self.assertEqual(self.run_it("disable", "one").returncode, 0)
        self.assertNotIn("one", self.scan()[0])

    def test_enable_keeps_the_file(self):
        self.plugin("one", settings={"host": {"default": 'a "b"', "about": "Where to"}, "n": {"default": 2},
                                     "on": {"default": True}})
        self.settings('# mine\n[other]\nenabled = false # no\nx = 1\n')
        self.run_it("enable", "-y", "one")
        text = self.read()
        self.assertTrue(text.startswith("# mine\n[other]\nenabled = false # no\nx = 1\n"))
        self.assertIn('# Where to\nhost = "a \\"b\\""\nn = 2\non = true\n', text)
        self.assertEqual(self.scan()[0]["one"]["settings"], {"host": 'a "b"', "n": 2, "on": True})
        self.settings(text.replace("n = 2", "n = 3"))
        self.run_it("disable", "one")
        self.run_it("enable", "-y", "one")
        self.assertEqual(self.read().count("[one]"), 1)
        self.assertEqual(self.scan()[0]["one"]["settings"]["n"], 3)

    def test_bad_settings_keep_defaults(self):
        self.plugin("one", settings={"host": {"default": "h"}, "n": {"default": 2}, "on": {"default": False}})
        self.settings('[one]\nenabled = true\nhost = 5\nn = "x"\non = 1\nwhat = 1\n')
        self.assertEqual(self.scan()[0]["one"]["settings"], {"host": "h", "n": 2, "on": False})
        out = self.run_it("check", "one").stdout
        for word in ("host is text", "n is a number", "on is true or false", 'no setting "what"'):
            self.assertIn(word, out)

    def test_broken_toml(self):
        self.plugin("one")
        self.settings("[one\nenabled = true\n")
        self.assertIn("plugins.toml", self.scan("--bind")[1])
        self.assertFalse(os.path.exists(self.told))
        self.assertEqual(self.run_it("disable", "one").returncode, 1)
        self.assertEqual(self.read(), "[one\nenabled = true\n")

    def test_manifest(self):
        self.plugin("one", raw="{")
        self.assertIn("plugin.json", self.problems())
        self.plugin("one", raw="[]")
        self.assertIn("not an object", self.problems())
        self.plugin("one", id="two")
        self.assertIn("folder is called", self.problems())
        self.plugin("one", area="moon")
        self.assertIn("area", self.problems())
        self.plugin("one", api=99)
        self.assertIn("update nooxshell", self.problems())
        self.plugin("one", api=0)
        self.assertIn("update the plugin", self.problems())
        self.plugin("one", api="1")
        self.assertIn("api", self.problems())
        self.plugin("one", key="SUPER + CTRL")
        self.assertIn("not a key", self.problems())
        self.plugin("one", root=["bin/no"])
        self.assertIn("bin/no", self.problems())
        self.plugin("one", settings={"key": {"default": ""}})
        self.assertIn("cannot be the name", self.problems())
        self.plugin("one", settings={"x": 1}, commands=["a"])
        self.assertIn("default", self.problems())
        self.plugin("wifi")
        self.assertIn("own names", self.problems("wifi"))
        self.plugin("Bad_name")
        self.assertIn("small letters", self.problems("Bad_name"))
        self.assertIn("no folder", self.problems("gone"))

    def test_no_main(self):
        self.plugin("one", qml=None)
        self.assertIn("no Main.qml", self.problems())

    def test_rules(self):
        for text in ("PanelWindow {}", "Item { WlrLayershell.layer: 1 }", "IpcHandler {}", "GlobalShortcut {}",
                     "Item { function f() { Qt.quit() } }"):
            self.plugin("one", qml=text)
            self.assertIn("uses", self.problems(), text)
        self.plugin("one", qml='// PanelWindow\n/* IpcHandler\n */ Item { property string s: "Qt.quit" }')
        self.assertEqual(self.problems(), "")

    def test_background(self):
        clock = "ControlsPlugin { %s }"
        busy = "Timer { interval: 5; running: true }"
        self.plugin("one", qml=clock % busy)
        self.assertIn("closed", self.problems())
        self.plugin("one", qml=clock % busy, background="It counts.")
        self.assertEqual(self.problems(), "")
        for fine in ("content: Component { Item { %s } }", "content: Item { %s }", "Component { id: c; Item { %s } }"):
            self.plugin("one", qml=clock % (fine % busy))
            self.assertEqual(self.problems(), "", fine)
        self.plugin("one", qml=clock % "Timer { running: root.open }")
        self.assertEqual(self.problems(), "")

    def test_missing_command(self):
        self.plugin("one", commands={"sh": "bash", "no-such-thing": "nothing"})
        self.settings("[one]\nenabled = true\n")
        self.assertEqual(self.scan()[0]["one"]["missing"], [{"command": "no-such-thing", "package": "nothing"}])
        self.assertIn("omarchy pkg add nothing", self.run_it("check", "one").stdout)

    def bound(self):
        try:
            with open(self.told) as file:
                return re.findall(r'id = "([^"]*)", key = "([^"]*)".*?force = (\w+)', file.read().splitlines()[-1])
        finally:
            os.remove(self.told)

    def test_keys(self):
        self.plugin("one", key="SUPER + G")
        self.plugin("two", key="SUPER + CTRL + M")
        self.plugin("three", key="CTRL + SUPER + m")
        on = "enabled = true\n"
        self.settings(f"[one]\n{on}[two]\n{on}[three]\n{on}")
        self.scan("--bind")
        # Taken by Hyprland; free but for a plugin's own; wanted by the one before.
        self.assertEqual(self.bound(), [("two", "SUPER + CTRL + M", "false")])
        out = self.run_it("check").stdout
        self.assertIn('taken by "Toggle window grouping"', out)
        self.assertIn('taken by "Two"', out)
        # The user's own word goes before all of them.
        self.settings(f'[one]\n{on}key = "SUPER + G"\n[two]\n{on}key = ""\n[three]\n{on}')
        self.scan("--bind")
        self.assertEqual(self.bound(), [("one", "SUPER + G", "true"), ("three", "CTRL + SUPER + m", "false")])
        # Omarchy's number row, and a submap that does not count.
        self.settings(f'[two]\n{on}[three]\n{on}')
        self.plugin("two", key="SUPER + 3")
        self.plugin("three", key="SUPER + CTRL + Z")
        self.scan("--bind")
        self.assertEqual(self.bound(), [("three", "SUPER + CTRL + Z", "false")])

    def test_names_cannot_reach_lua(self):
        self.plugin("one", name='x" }) os.execute("boom', key="SUPER + CTRL + Y")
        self.settings("[one]\nenabled = true\n")
        self.scan("--bind")
        with open(self.told) as file:
            self.assertIn('desc = "x }) os.execute(boom (plugin)"', file.read())

    def test_order_is_the_users(self):
        for name in ("a", "b", "c"):
            self.plugin(name)
        self.settings("".join(f"[{n}]\nenabled = true\n" for n in "cab"))
        self.assertEqual(list(self.scan()[0]), ["c", "a", "b"])

    def test_check_a_folder(self):
        folder = self.plugin("one", qml="PanelWindow {}")
        out = self.run_it("check", folder)
        self.assertEqual(out.returncode, 1)
        self.assertIn("nooxshell makes the window", out.stdout)

    def test_shipped_ones_are_sound(self):
        base = os.path.join(ROOT, "plugins")
        for name in os.listdir(base) if os.path.isdir(base) else ():
            out = self.run_it("check", os.path.join(base, name))
            self.assertEqual(out.returncode, 0, out.stdout)

    def test_reserved_names(self):
        """Every module of `nooxshell toggle` is closed to plugins."""
        with open(os.path.join(ROOT, "bin/nooxshell")) as file:
            table = re.search(r"IPC_TARGETS=\((.*?)\n\)", file.read(), re.S).group(1)
        for name in re.findall(r"\[(\w+)\]", table):
            self.plugin(name)
            self.assertIn("own names", self.problems(name), name)


if __name__ == "__main__":
    unittest.main()
