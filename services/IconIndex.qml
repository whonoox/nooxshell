pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Where the app icons are: one scan of the icon themes, for the menu and the
// workspaces bar, which each made its own.
//
// The themes hold one icon in a dozen sizes. The scan leaves the first of each
// name and hands the shell that list in one piece, so the shell reads about a
// thousand lines once and not some eight thousand one by one, on the thread
// that draws.
QtObject {
    id: root

    // The icon's file by its name ("firefox"): an SVG before a PNG, the
    // user's own icons before the system's.
    property var files: ({})
    // The same by the name in lower case, for window classes.
    property var foldedFiles: ({})
    // The icon a desktop entry names, by the entry's id and by its
    // StartupWMClass, both in lower case.
    property var entryIcons: ({})

    readonly property bool scanning: root.scanProc.running
    property double scannedAt: 0

    // A scan ended and the maps above are new.
    signal indexed()

    // Asked for while one is running, it goes again after it: the one running
    // may be past the directory that changed.
    property bool again: false
    function scan() {
        if (root.scanProc.running) root.again = true
        else root.scanProc.running = true
    }

    function scanIfOlder(ms) {
        if (!root.scanProc.running && Date.now() - root.scannedAt >= ms) root.scan()
    }

    // The app list changed: something was installed or removed. Its icons
    // land about when its entry does.
    readonly property Timer settle: Timer {
        interval: 750
        onTriggered: root.scan()
    }

    readonly property Connections appList: Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { root.settle.restart() }
    }

    readonly property Process scanProc: Process {
        command: ["bash", "-c", root.scanCommand()]
        stdout: StdioCollector {
            onStreamFinished: root.read(this.text)
        }
        onExited: {
            if (!root.again) return
            root.again = false
            Qt.callLater(root.scan)
        }
    }

    Component.onCompleted: root.scan()

    // One walk of the themes for both kinds of file. awk holds the PNGs back
    // until every SVG is out, which is the order they are preferred in.
    // XDG_DATA_DIRS can name a directory twice ("/usr/share" and
    // "/usr/share/"); it is walked once.
    function scanCommand() {
        return [
            'dirs=("$HOME/.icons" "$HOME/.local/share/icons");',
            'IFS=":"; for d in ${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do dirs+=("${d%/}/icons"); done; unset IFS;',
            'declare -A seen; bases=();',
            'for d in "${dirs[@]}"; do',
            '  [[ -d $d && -z ${seen[$d]} ]] && { seen[$d]=1; bases+=("$d"); };',
            'done;',
            '{',
            '  (( ${#bases[@]} )) && find "${bases[@]}" \\( -name "*.svg" -o -name "*.png" \\) \\( -path "*/apps/*" -o -path "*/devices/*" \\) 2>/dev/null;',
            '  find /usr/share/pixmaps -maxdepth 1 \\( -name "*.svg" -o -name "*.png" \\) 2>/dev/null;',
            '} | awk \'',
            '  { name = $0; sub(/.*\\//, "", name); svg = (name ~ /\\.svg$/); sub(/\\.[^.]*$/, "", name) }',
            '  name in have { next }',
            '  svg { have[name]; print; next }',
            '  !(name in later) { later[name] = $0; order[++n] = name }',
            '  END { for (i = 1; i <= n; i++) if (!(order[i] in have)) print later[order[i]] }',
            '\';',
            'awk -F= \'',
            '  BEGINFILE { icon=""; wm="" }',
            '  /^\\[Desktop Entry\\]/ { in_de=1; next }',
            '  /^\\[/ { in_de=0 }',
            '  in_de && /^Icon=/ { icon=$2 }',
            '  in_de && /^StartupWMClass=/ { wm=$2 }',
            '  ENDFILE {',
            '    fn = FILENAME; sub(/.*\\//, "", fn); sub(/\\.desktop$/, "", fn);',
            '    if (icon != "") {',
            '      target = (icon ~ /^\\//) ? icon : tolower(icon);',
            '      print "MAP:" tolower(fn) "\\t" target;',
            '      if (wm != "") print "MAP:" tolower(wm) "\\t" target;',
            '    }',
            '    icon=""; wm="";',
            '  }',
            '\' /usr/share/applications/*.desktop ~/.local/share/applications/*.desktop 2>/dev/null'
        ].join('\n')
    }

    function read(text) {
        const files = {}
        const folded = {}
        const entries = {}
        for (const line of String(text || "").split("\n")) {
            const value = line.trim()
            if (value.length === 0) continue
            if (value.startsWith("MAP:")) {
                const parts = value.slice(4).split("\t")
                if (parts.length < 2) continue
                const entry = parts[0].trim().toLowerCase()
                const icon = parts[1].trim()
                if (entry.length > 0 && icon.length > 0) entries[entry] = icon
                continue
            }
            const file = value.slice(value.lastIndexOf("/") + 1)
            const dot = file.lastIndexOf(".")
            const name = dot > 0 ? file.slice(0, dot) : file
            const low = name.toLowerCase()
            if (files[name] === undefined) files[name] = value
            if (folded[low] === undefined) folded[low] = value
        }
        root.files = files
        root.foldedFiles = folded
        root.entryIcons = entries
        root.scannedAt = Date.now()
        root.indexed()
    }
}
