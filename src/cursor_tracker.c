// cursor-tracker: tells the X-Ray cursor where the pointer is and what it
// looks like. One line per change on stdout:
//
//   X Y           pointer position, in layout coordinates
//   shape NAME    the cursor shape now wanted, as a CSS cursor name
//   real STATE    what the real cursor is: theme, hidden or other
//   ready         first line: shapes are being reported
//   legacy        first line: only the position is
//
// Hyprland has no way to ask for the cursor shape, so it is made to say it
// by other means. The shell swaps in a cursor theme of its own while X-Ray is
// on, nooxshell-xray, written out below: every image in it is transparent,
// and the width of the image is the number of the shape. The cursor capture
// protocol (ext-image-copy-capture-v1) then reports the size of the cursor
// image each time it changes, and the size is the shape. Nothing is ever
// captured; only the size and the hotspot are read.
//
// The hotspot says the rest. Every image of the theme has the same one, so:
// that hotspot means the transparent cursor is showing and the shell has to
// draw it; 0,0 means there is no cursor (hidden while typing, or by the
// application); anything else is a cursor an application drew itself, which
// stays visible, so the shell draws nothing over it.
//
// The same protocol reports the position on every frame the monitor shows,
// so nothing is polled. Without the protocol (another compositor, an older
// Hyprland) "legacy" is printed in place of "ready", and the position alone
// follows, polled from Hyprland's socket.
//
// Build: src/build-cursor-tracker.sh

#define _GNU_SOURCE
#include <limits.h>
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <unistd.h>
#include <wayland-client.h>

#include "ext-image-capture-source-v1.h"
#include "ext-image-copy-capture-v1.h"

// ---- The encoding, shared with nothing else: the theme is written here
// and read back here. Bump THEME_VERSION when any of it changes.

#define THEME_NAME "nooxshell-xray"
#define THEME_VERSION "1"

// An image is (WIDTH_BASE + shape number) wide and HEIGHT high.
#define WIDTH_BASE 8
#define HEIGHT 28

// The hotspot Hyprland reports for the theme. It is one no drawn cursor
// has: arrows point near 1,1, hands near the top, the rest at the centre.
#define HOT_X 2
#define HOT_Y 7

// Hyprland loads the theme at 24 times the largest monitor scale, rounded
// up, and divides the hotspot by that factor. One image per factor, with
// the hotspot multiplied to match, keeps what it reports the same at any
// scale.
#define MAX_FACTOR 4

// wp_cursor_shape_device_v1's shapes, in its order: the index is the shape
// number Hyprland uses too.
static const char *const SHAPES[] = {
    NULL, "default", "context-menu", "help", "pointer", "progress", "wait",
    "cell", "crosshair", "text", "vertical-text", "alias", "copy", "move",
    "no-drop", "not-allowed", "grab", "grabbing", "e-resize", "n-resize",
    "ne-resize", "nw-resize", "s-resize", "se-resize", "sw-resize",
    "w-resize", "ew-resize", "ns-resize", "nesw-resize", "nwse-resize",
    "col-resize", "row-resize", "all-scroll", "zoom-in", "zoom-out",
    "dnd-ask", "all-resize",
};
#define SHAPE_COUNT ((int)(sizeof(SHAPES) / sizeof(SHAPES[0])))

// The names Hyprland asks for besides those: its own arrow, and the edges
// of a window being resized.
static const struct {
    const char *name;
    int shape;
} ALIASES[] = {
    { "left_ptr", 1 }, { "arrow", 1 },
    { "right_side", 18 }, { "top_side", 19 }, { "top_right_corner", 20 },
    { "top_left_corner", 21 }, { "bottom_side", 22 },
    { "bottom_right_corner", 23 }, { "bottom_left_corner", 24 },
    { "left_side", 25 },
};

// ---- The theme

static int write_cursor(const char *dir, const char *name, int shape) {
    char path[PATH_MAX];
    snprintf(path, sizeof(path), "%s/cursors/%s", dir, name);
    FILE *file = fopen(path, "wb");
    if (!file) return -1;

    const uint32_t image = 0xfffd0002; // Xcursor's image chunk
    const uint32_t width = WIDTH_BASE + shape, height = HEIGHT;
    const uint32_t chunk = 36 + width * height * 4;
    static const uint32_t blank[(WIDTH_BASE + SHAPE_COUNT) * HEIGHT];

    const uint32_t header[] = { 0x72756358 /* "Xcur" */, 16, 0x10000, MAX_FACTOR };
    fwrite(header, sizeof(header), 1, file);
    for (uint32_t k = 1; k <= MAX_FACTOR; k++) {
        const uint32_t entry[] = { image, 24 * k, 16 + 12 * MAX_FACTOR + (k - 1) * chunk };
        fwrite(entry, sizeof(entry), 1, file);
    }
    for (uint32_t k = 1; k <= MAX_FACTOR; k++) {
        const uint32_t head[] = { 36, image, 24 * k, 1, width, height, HOT_X * k, HOT_Y * k, 0 };
        fwrite(head, sizeof(head), 1, file);
        fwrite(blank, 4, width * height, file);
    }
    return fclose(file);
}

// Writes the theme where Hyprland looks for cursor themes, unless this
// version of it is there already.
static int ensure_theme(void) {
    const char *home = getenv("HOME");
    if (!home) return -1;

    char dir[PATH_MAX - 64], path[PATH_MAX], line[128];
    snprintf(dir, sizeof(dir), "%s/.local/share/icons/" THEME_NAME, home);
    snprintf(path, sizeof(path), "%s/index.theme", dir);

    FILE *index = fopen(path, "r");
    if (index) {
        int current = 0;
        while (fgets(line, sizeof(line), index))
            if (!strcmp(line, "X-Nooxshell-Version=" THEME_VERSION "\n")) current = 1;
        fclose(index);
        if (current) return 0;
    }

    char parent[PATH_MAX];
    snprintf(parent, sizeof(parent), "%s/.local", home);
    mkdir(parent, 0755);
    snprintf(parent, sizeof(parent), "%s/.local/share", home);
    mkdir(parent, 0755);
    snprintf(parent, sizeof(parent), "%s/.local/share/icons", home);
    mkdir(parent, 0755);
    mkdir(dir, 0755);
    snprintf(parent, sizeof(parent), "%s/cursors", dir);
    mkdir(parent, 0755);

    for (int shape = 1; shape < SHAPE_COUNT; shape++)
        if (write_cursor(dir, SHAPES[shape], shape)) return -1;
    for (size_t i = 0; i < sizeof(ALIASES) / sizeof(ALIASES[0]); i++)
        if (write_cursor(dir, ALIASES[i].name, ALIASES[i].shape)) return -1;

    // Last, so a theme cut short is written again.
    index = fopen(path, "w");
    if (!index) return -1;
    fputs("[Icon Theme]\n"
          "Name=Nooxshell X-Ray\n"
          "Comment=Blank cursors the X-Ray cursor is drawn over. Not for use as a theme.\n"
          "X-Nooxshell-Version=" THEME_VERSION "\n", index);
    return fclose(index);
}

// ---- The cursor, as the capture protocol reports it

struct output {
    struct output *next;
    uint32_t name;
    struct wl_output *wl;
    struct ext_image_capture_source_v1 *source;
    struct ext_image_copy_capture_cursor_session_v1 *cursor;
    struct ext_image_copy_capture_session_v1 *capture;
    int x, y;         // where the output is in the layout
    int entered;      // the cursor is on it
    int hot_x, hot_y; // the hotspot last reported for it
    uint32_t width, height;
};

static struct wl_seat *g_seat;
static struct wl_pointer *g_pointer;
static struct ext_output_image_capture_source_manager_v1 *g_sources;
static struct ext_image_copy_capture_manager_v1 *g_manager;
static struct output *g_outputs;
static struct output *g_current; // the output the cursor is on

static int g_shape;
static const char *g_real;

// Hyprland only reports a hotspot when it differs from the one it last
// sent for that output, and a new session starts from 0,0. So the hotspot
// held for the output the cursor is on is the cursor's.
static void update_real(void) {
    if (!g_current) return;
    const char *real = "other";
    if (g_current->hot_x == HOT_X && g_current->hot_y == HOT_Y) real = "theme";
    else if (g_current->hot_x == 0 && g_current->hot_y == 0) real = "hidden";
    if (real == g_real) return;
    g_real = real;
    printf("real %s\n", real);
}

static void cursor_enter(void *data, struct ext_image_copy_capture_cursor_session_v1 *session) {
    (void)session;
    struct output *output = data;
    output->entered = 1;
    g_current = output;
    update_real();
}

static void cursor_leave(void *data, struct ext_image_copy_capture_cursor_session_v1 *session) {
    (void)session;
    struct output *output = data;
    output->entered = 0;
    if (g_current != output) return;
    for (struct output *other = g_outputs; other; other = other->next)
        if (other->entered) g_current = other;
    update_real();
}

static void cursor_position(void *data, struct ext_image_copy_capture_cursor_session_v1 *session, int32_t x, int32_t y) {
    (void)session;
    struct output *output = data;
    if (output != g_current) return;
    printf("%d %d\n", output->x + x, output->y + y);
}

static void cursor_hotspot(void *data, struct ext_image_copy_capture_cursor_session_v1 *session, int32_t x, int32_t y) {
    (void)session;
    struct output *output = data;
    output->hot_x = x;
    output->hot_y = y;
    update_real();
}

static const struct ext_image_copy_capture_cursor_session_v1_listener cursor_listener = {
    cursor_enter, cursor_leave, cursor_position, cursor_hotspot,
};

static void capture_buffer_size(void *data, struct ext_image_copy_capture_session_v1 *session, uint32_t width, uint32_t height) {
    (void)session;
    struct output *output = data;
    output->width = width;
    output->height = height;
}

static void capture_shm_format(void *data, struct ext_image_copy_capture_session_v1 *session, uint32_t format) {
    (void)data, (void)session, (void)format;
}

static void capture_dmabuf_device(void *data, struct ext_image_copy_capture_session_v1 *session, struct wl_array *device) {
    (void)data, (void)session, (void)device;
}

static void capture_dmabuf_format(void *data, struct ext_image_copy_capture_session_v1 *session, uint32_t format, struct wl_array *modifiers) {
    (void)data, (void)session, (void)format, (void)modifiers;
}

// The size of the cursor image: a shape, when it is one of the theme's.
// Any other size is another theme's image or an application's, and the
// shape last known stands.
static void capture_done(void *data, struct ext_image_copy_capture_session_v1 *session) {
    (void)session;
    struct output *output = data;
    int shape = (int)output->width - WIDTH_BASE;
    if (output->height != HEIGHT || shape < 1 || shape >= SHAPE_COUNT) return;
    if (shape == g_shape) return;
    g_shape = shape;
    printf("shape %s\n", SHAPES[shape]);
}

static void capture_stopped(void *data, struct ext_image_copy_capture_session_v1 *session) {
    (void)data, (void)session;
}

static const struct ext_image_copy_capture_session_v1_listener capture_listener = {
    capture_buffer_size, capture_shm_format, capture_dmabuf_device,
    capture_dmabuf_format, capture_done, capture_stopped,
};

static void output_geometry(void *data, struct wl_output *wl, int32_t x, int32_t y, int32_t physical_width,
                            int32_t physical_height, int32_t subpixel, const char *make, const char *model,
                            int32_t transform) {
    (void)wl, (void)physical_width, (void)physical_height, (void)subpixel, (void)make, (void)model, (void)transform;
    struct output *output = data;
    output->x = x;
    output->y = y;
}

static void output_mode(void *data, struct wl_output *wl, uint32_t flags, int32_t width, int32_t height, int32_t refresh) {
    (void)data, (void)wl, (void)flags, (void)width, (void)height, (void)refresh;
}

static const struct wl_output_listener output_listener = { .geometry = output_geometry, .mode = output_mode };

static void watch_output(struct output *output) {
    if (output->cursor || !g_pointer || !g_sources || !g_manager) return;
    output->source = ext_output_image_capture_source_manager_v1_create_source(g_sources, output->wl);
    output->cursor = ext_image_copy_capture_manager_v1_create_pointer_cursor_session(g_manager, output->source, g_pointer);
    ext_image_copy_capture_cursor_session_v1_add_listener(output->cursor, &cursor_listener, output);
    output->capture = ext_image_copy_capture_cursor_session_v1_get_capture_session(output->cursor);
    ext_image_copy_capture_session_v1_add_listener(output->capture, &capture_listener, output);
}

static void registry_global(void *data, struct wl_registry *registry, uint32_t name, const char *interface, uint32_t version) {
    (void)data, (void)version;
    if (!strcmp(interface, wl_seat_interface.name) && !g_seat) {
        g_seat = wl_registry_bind(registry, name, &wl_seat_interface, 1);
        g_pointer = wl_seat_get_pointer(g_seat);
    } else if (!strcmp(interface, ext_output_image_capture_source_manager_v1_interface.name)) {
        g_sources = wl_registry_bind(registry, name, &ext_output_image_capture_source_manager_v1_interface, 1);
    } else if (!strcmp(interface, ext_image_copy_capture_manager_v1_interface.name)) {
        g_manager = wl_registry_bind(registry, name, &ext_image_copy_capture_manager_v1_interface, 1);
    } else if (!strcmp(interface, wl_output_interface.name)) {
        struct output *output = calloc(1, sizeof(*output));
        if (!output) return;
        output->name = name;
        output->wl = wl_registry_bind(registry, name, &wl_output_interface, 1);
        wl_output_add_listener(output->wl, &output_listener, output);
        output->next = g_outputs;
        g_outputs = output;
        watch_output(output); // a monitor plugged in later; the first ones wait for the globals
    }
}

static void registry_global_remove(void *data, struct wl_registry *registry, uint32_t name) {
    (void)data, (void)registry;
    for (struct output **link = &g_outputs; *link; link = &(*link)->next) {
        struct output *output = *link;
        if (output->name != name) continue;
        *link = output->next;
        if (g_current == output) g_current = NULL;
        if (output->capture) ext_image_copy_capture_session_v1_destroy(output->capture);
        if (output->cursor) ext_image_copy_capture_cursor_session_v1_destroy(output->cursor);
        if (output->source) ext_image_capture_source_v1_destroy(output->source);
        wl_output_destroy(output->wl);
        free(output);
        return;
    }
}

static const struct wl_registry_listener registry_listener = { registry_global, registry_global_remove };

// Follows the cursor through the capture protocol until the shell ends this
// process. Returns at once, with -1, when the compositor does not have it.
static int follow_cursor(void) {
    struct wl_display *display = wl_display_connect(NULL);
    if (!display) return -1;

    struct wl_registry *registry = wl_display_get_registry(display);
    wl_registry_add_listener(registry, &registry_listener, NULL);
    if (wl_display_roundtrip(display) < 0 || !g_pointer || !g_sources || !g_manager || !g_outputs) {
        wl_display_disconnect(display);
        return -1;
    }
    if (ensure_theme()) {
        wl_display_disconnect(display);
        return -1;
    }

    for (struct output *output = g_outputs; output; output = output->next) watch_output(output);
    printf("ready\n");

    while (wl_display_dispatch(display) != -1) {}
    wl_display_disconnect(display);
    return 0;
}

// ---- The fallback: the position alone, asked of Hyprland 120 times a
// second.

static void poll_position(void) {
    char *runtime = getenv("XDG_RUNTIME_DIR");
    char *sig = getenv("HYPRLAND_INSTANCE_SIGNATURE");
    if (!runtime || !sig) {
        fprintf(stderr, "cursor_tracker: missing XDG_RUNTIME_DIR or HYPRLAND_INSTANCE_SIGNATURE\n");
        return;
    }

    struct sockaddr_un addr;
    memset(&addr, 0, sizeof(addr));
    addr.sun_family = AF_UNIX;
    snprintf(addr.sun_path, sizeof(addr.sun_path), "%s/hypr/%s/.socket.sock", runtime, sig);

    char last[64] = "";
    char buf[64];

    for (;;) {
        int fd = socket(AF_UNIX, SOCK_STREAM, 0);
        if (fd >= 0) {
            if (connect(fd, (struct sockaddr *)&addr, sizeof(addr)) == 0) {
                if (write(fd, "cursorpos", 9) == 9) {
                    ssize_t n = read(fd, buf, sizeof(buf) - 1);
                    if (n > 0) {
                        buf[n] = '\0';
                        if (strcmp(buf, last) != 0) {
                            snprintf(last, sizeof(last), "%s", buf);
                            int x = 0, y = 0;
                            if (sscanf(buf, "%d, %d", &x, &y) == 2) {
                                printf("%d %d\n", x, y);
                            }
                        }
                    }
                }
            }
            close(fd);
        }
        usleep(8000);
    }
}

int main(void) {
    // Signals are left alone: the shell ends this process with SIGTERM, and
    // a shell that died without doing so ends it with SIGPIPE.

    // One write per line, so the shell never waits on a buffer.
    setvbuf(stdout, NULL, _IOLBF, 0);

    if (follow_cursor() < 0) {
        printf("legacy\n");
        poll_position();
    }
    return 0;
}
