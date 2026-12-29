#include <pthread.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <time.h>
#include <unistd.h>
#include "packs.h"

// One line with a bar for each package that is busy, at the bottom of the terminal. Finished
// ones and messages go above them. Without a terminal, nothing of this is shown.

#define MAX_BARS 16
#define MAX_COLUMNS 160
#define REDRAW_TIME 0.05        // seconds
#define INFO_SIZE 28            // size, speed and time of a download
#define LABEL_SIZE 26           // that stays free for the name in a small terminal
#define BAR_EXTRA 8             // " [", "] " and "100%"

static struct bar *bars[MAX_BARS];
static size_t barc, drawn;      // lines on the terminal
static double last_draw;
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;

static double now(void) {
    struct timespec time;

    clock_gettime(CLOCK_MONOTONIC, &time);

    return time.tv_sec + time.tv_nsec / 1e9;
}

bool progress_visible(void) {
    static int visible = -1;    // first asked before there are other threads

    if (visible < 0) {
        const char *terminal = getenv("TERM");

        visible = isatty(1) && terminal && *terminal && strcmp(terminal, "dumb");
    }

    return visible;
}

const char *size_text(double size, char out[SIZE_TEXT]) {
    static const char *units[] = { "B", "KB", "MB", "GB" };
    size_t unit = 0;

    for (; size >= 999.95 && unit < 3; unit++)
        size /= 1000;

    snprintf(out, SIZE_TEXT, "%.*f %s", unit ? 1 : 0, size, units[unit]);

    return out;
}

static void draw_bar(struct bar *bar, int columns) {
    size_t total = __atomic_load_n(&bar->total, __ATOMIC_RELAXED);
    size_t done = __atomic_load_n(&bar->done, __ATOMIC_RELAXED);
    double part = bar->finished || !total ? bar->finished : done >= total ? 1 : (double)done / total;
    bool colors = !getenv("NO_COLOR");
    int width = columns - INFO_SIZE - LABEL_SIZE - BAR_EXTRA, label;
    char info[96] = "";

    width = width > 40 ? 40 : width < 5 ? 5 : width;
    label = columns - width - BAR_EXTRA;

    if (bar->is_download && label > INFO_SIZE + 10) {
        double time = now() - bar->start, speed = time > 0.001 ? done / time : 0;
        double left = bar->finished ? time + 0.5 : speed > 0 ? (total - done) / speed + 0.5 : 0;
        char size[SIZE_TEXT], fast[SIZE_TEXT];

        if (left > 5999)
            left = 5999;

        snprintf(info, sizeof(info), "%9s %9s/s %02d:%02d", size_text(bar->finished ? total : done, size),
                 size_text(speed, fast), (int)left / 60, (int)left % 60);
        label -= INFO_SIZE;
    }

    if (label < 1)
        label = 1;

    int full = part * width;

    printf("\r%-*.*s%s%s [%s", label, label, bar->label, *info ? " " : "", info, colors ? "\033[32m" : "");

    for (int i = 0; i < width; i++)
        putchar(i < full ? '#' : '-');

    printf("%s] %3d%%\033[K\n", colors ? "\033[m" : "", (int)(part * 100));
}

// The cursor is always in the line below the bars
static void clear(void) {
    if (drawn)
        printf("\033[%zuA\r\033[J", drawn);

    drawn = 0;
}

static void size_of_terminal(int *columns, int *rows) {
    struct winsize size;
    bool known = !ioctl(1, TIOCGWINSZ, &size) && size.ws_col && size.ws_row;

    *columns = known ? size.ws_col - 1 : 79;    // the last one can begin a new line
    *rows = known ? size.ws_row : 24;

    if (*columns > MAX_COLUMNS)
        *columns = MAX_COLUMNS;
}

static void draw(void) {
    int columns, rows;

    size_of_terminal(&columns, &rows);

    size_t count = rows < 3 ? 1 : (size_t)rows - 2;

    if (count > barc)
        count = barc;

    // Over the old ones, as clearing them first flickers
    if (drawn > count)
        clear();
    else if (drawn)
        printf("\033[%zuA", drawn);

    for (size_t i = 0; i < count; i++)
        draw_bar(bars[i], columns);

    drawn = count;
    __atomic_store(&last_draw, &(double) { now() }, __ATOMIC_RELAXED);
    fflush(stdout);
}

void progress_hold(void) {
    pthread_mutex_lock(&lock);

    if (progress_visible())
        clear();

    fflush(stdout);
}

void progress_release(void) {
    if (progress_visible())
        draw();

    pthread_mutex_unlock(&lock);
}

void say(const char *format, ...) {
    va_list args;

    progress_hold();
    va_start(args, format);
    vprintf(format, args);
    va_end(args);
    putchar('\n');
    fflush(stdout);
    progress_release();
}

void bar_start(struct bar *bar, size_t total, bool is_download, const char *format, ...) {
    va_list args;

    va_start(args, format);
    vsnprintf(bar->label, sizeof(bar->label), format, args);
    va_end(args);
    bar->is_download = is_download;
    bar->start = now();

    // It can have begun before it is shown
    if (total)
        __atomic_store_n(&bar->total, total, __ATOMIC_RELAXED);

    if (!progress_visible()) return;

    pthread_mutex_lock(&lock);

    if (barc < MAX_BARS)
        bars[barc++] = bar;

    draw();
    pthread_mutex_unlock(&lock);
}

void bar_add(struct bar *bar, size_t amount) {
    double last;

    if (!bar || !progress_visible()) return;

    __atomic_add_fetch(&bar->done, amount, __ATOMIC_RELAXED);
    __atomic_load(&last_draw, &last, __ATOMIC_RELAXED);

    if (now() - last < REDRAW_TIME || pthread_mutex_trylock(&lock)) return;

    if (barc)
        draw();

    pthread_mutex_unlock(&lock);
}

void bar_second_half(struct bar *bar, size_t total) {
    pthread_mutex_lock(&lock);

    // A folder has no first half
    bool half = bar->done;

    __atomic_store_n(&bar->total, half ? 2 * total : total, __ATOMIC_RELAXED);
    __atomic_store_n(&bar->done, half ? total : 0, __ATOMIC_RELAXED);
    pthread_mutex_unlock(&lock);
}

void bar_end(struct bar *bar, bool good) {
    int columns, rows;

    if (!progress_visible()) return;

    pthread_mutex_lock(&lock);

    for (size_t i = 0; i < barc; i++) {
        if (bars[i] != bar) continue;

        memmove(&bars[i], &bars[i + 1], (--barc - i) * sizeof(*bars));
        break;
    }

    clear();

    // It stays there, above the others
    if (good) {
        bar->finished = true;
        size_of_terminal(&columns, &rows);
        draw_bar(bar, columns);
    }

    draw();
    pthread_mutex_unlock(&lock);
}
