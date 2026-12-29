#define _GNU_SOURCE
#include <errno.h>
#include <pthread.h>
#include <sched.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include "packs.h"

static void print(const char *format, va_list args) {
    fflush(stdout);
    flockfile(stderr);      // several threads can have something to say
    fputs("packs: ", stderr);
    vfprintf(stderr, format, args);
    fputc('\n', stderr);
    funlockfile(stderr);
}

void error(const char *format, ...) {
    va_list args;

    va_start(args, format);
    print(format, args);
    va_end(args);
}

void die(const char *format, ...) {
    va_list args;

    va_start(args, format);
    print(format, args);
    va_end(args);
    exit(1);
}

void *resize(void *memory, size_t size) {
    memory = realloc(memory, size ? size : 1);

    if (!memory)
        die("out of memory");

    return memory;
}

void *allocate(size_t size) {
    return memset(resize(NULL, size), 0, size);
}

char *copy_text(const char *text) {
    return strcpy(resize(NULL, strlen(text) + 1), text);
}

char *join(const char *a, const char *b) {
    size_t length = strlen(a);
    char *result = resize(NULL, length + strlen(b) + 2);

    strcpy(result, a);

    if (length && a[length - 1] != '/' && *b != '/')
        strcat(result, "/");

    return strcat(result, b);
}

void add_text(char ***list, size_t *count, const char *text) {
    *list = resize(*list, (*count + 1) * sizeof(**list));
    (*list)[(*count)++] = copy_text(text);
}

bool contains(char **list, size_t count, const char *text) {
    for (size_t i = 0; i < count; i++) {
        if (!strcmp(list[i], text)) return true;
    }

    return false;
}

// Tables ------------------------------------------------------------------------

static size_t find_slot(const struct table *table, const char *text) {
    uint32_t hash = 2166136261;

    for (const char *c = text; *c; c++)
        hash = (hash ^ (uint8_t)*c) * 16777619;

    size_t slot = hash & (table->space - 1);

    while (table->slots[slot].text && strcmp(table->slots[slot].text, text))
        slot = (slot + 1) & (table->space - 1);

    return slot;
}

void table_add(struct table *table, const char *text, size_t number) {
    if (table->count * 2 >= table->space) {
        struct table larger = { .space = table->space ? table->space * 2 : 64, .count = table->count };

        larger.slots = allocate(larger.space * sizeof(*larger.slots));

        for (size_t i = 0; i < table->space; i++) {
            if (table->slots[i].text)
                larger.slots[find_slot(&larger, table->slots[i].text)] = table->slots[i];
        }

        free(table->slots);
        *table = larger;
    }

    size_t slot = find_slot(table, text);

    table->count += !table->slots[slot].text;
    table->slots[slot].text = text;
    table->slots[slot].number = number;
}

size_t table_find(const struct table *table, const char *text) {
    size_t slot = table->space ? find_slot(table, text) : 0;

    return table->space && table->slots[slot].text ? table->slots[slot].number : SIZE_MAX;
}

void table_free(struct table *table) {
    free(table->slots);
    memset(table, 0, sizeof(*table));
}

// Threads -----------------------------------------------------------------------

struct work
{
    void (*function)(void *context, size_t number);
    void *context;
    size_t count, next;
};

static void *work(void *argument) {
    struct work *work = argument;
    size_t i;

    while ((i = __atomic_fetch_add(&work->next, 1, __ATOMIC_RELAXED)) < work->count)
        work->function(work->context, i);

    return NULL;
}

size_t processors(void) {
    cpu_set_t set;
    int count = sched_getaffinity(0, sizeof(set), &set) ? 1 : CPU_COUNT(&set);

    return count > MAX_THREADS ? MAX_THREADS : count;
}

bool start_thread(pthread_t *thread, void *(*function)(void *), void *argument) {
    pthread_attr_t attributes;

    // The default of musl is small for paths on the stack
    pthread_attr_init(&attributes);
    pthread_attr_setstacksize(&attributes, 1024 * 1024);

    bool good = !pthread_create(thread, &attributes, function, argument);

    pthread_attr_destroy(&attributes);

    return good;
}

void parallel(size_t count, size_t threads, void (*function)(void *context, size_t number), void *context) {
    struct work shared = { .function = function, .context = context, .count = count };
    pthread_t others[MAX_THREADS];
    size_t started = 0;

    // This thread works, too, so it goes on without any others
    while (started < MAX_THREADS && started + 1 < threads && started + 1 < count &&
           start_thread(&others[started], work, &shared))
        started++;

    work(&shared);

    while (started)
        pthread_join(others[--started], NULL);
}

// Files -------------------------------------------------------------------------

uint8_t *read_file(const char *path, size_t limit, size_t *size) {
    FILE *file = fopen(path, "rb");
    struct stat st;

    if (!file) return NULL;

    if (fstat(fileno(file), &st) || !S_ISREG(st.st_mode)) {
        fclose(file);
        errno = EINVAL;
        return NULL;
    }

    size_t wanted = limit && limit < (size_t)st.st_size ? limit : (size_t)st.st_size;
    uint8_t *data = resize(NULL, wanted + 1);

    *size = fread(data, 1, wanted, file);
    data[*size] = 0;

    bool failed = ferror(file) || *size != wanted;

    fclose(file);

    if (failed) {
        free(data);
        errno = EIO;
        return NULL;
    }

    return data;
}

// Row n tells what a byte does to the sum if n more bytes follow it
static uint32_t crc_table[8][256];

static void make_crc_table(void) {
    for (uint32_t i = 0; i < 256; i++) {
        uint32_t value = i;

        for (int bit = 0; bit < 8; bit++)
            value = value >> 1 ^ (value & 1 ? 0xEDB88320 : 0);

        crc_table[0][i] = value;
    }

    for (int row = 1; row < 8; row++) {
        for (int i = 0; i < 256; i++)
            crc_table[row][i] = crc_table[row - 1][i] >> 8 ^ crc_table[0][crc_table[row - 1][i] & 0xFF];
    }
}

uint32_t crc32(const void *data, size_t size) {
    static pthread_once_t once = PTHREAD_ONCE_INIT;
    const uint8_t *bytes = data;
    uint32_t crc = ~0U;

    pthread_once(&once, make_crc_table);

    for (; size >= 8; size -= 8, bytes += 8) {
        crc ^= bytes[0] | bytes[1] << 8 | bytes[2] << 16 | (uint32_t)bytes[3] << 24;
        crc = crc_table[7][crc & 0xFF] ^ crc_table[6][crc >> 8 & 0xFF] ^ crc_table[5][crc >> 16 & 0xFF] ^
              crc_table[4][crc >> 24] ^ crc_table[3][bytes[4]] ^ crc_table[2][bytes[5]] ^ crc_table[1][bytes[6]] ^
              crc_table[0][bytes[7]];
    }

    while (size--)
        crc = crc >> 8 ^ crc_table[0][(crc ^ *bytes++) & 0xFF];

    return ~crc;
}

// "<address> <key>"
static void read_repository(const char *path, char *value) {
    struct repository new;
    char *key = strchr(value, ' ');

    if (key)
        *key++ = 0;

    if (strncmp(value, "http://", 7) && strncmp(value, "https://", 8))
        die("%s: the address of a repository must start with http:// or https://", path);
    if (!key || strlen(key) != 2 * KEY_SIZE || !read_hex(key, new.key, KEY_SIZE))
        die("%s: behind the address of a repository, its key is needed: %d hexadecimal digits", path, 2 * KEY_SIZE);

    new.url = copy_text(value);
    config.repositories = resize(config.repositories, (config.repositoryc + 1) * sizeof(new));
    config.repositories[config.repositoryc++] = new;
}

void config_read(const char *path) {
    size_t size;
    char *text = (char *)read_file(path, 0, &size), *save;

    strcpy(config.installed_path, "/var/lib/packs");
    strcpy(config.package_path, "/packages");

    if (!text) {
        if (errno != ENOENT)
            die("%s: %s", path, strerror(errno));

        return;
    }

    for (char *line = strtok_r(text, "\n", &save); line; line = strtok_r(NULL, "\n", &save)) {
        char *value = strchr(line, '=');

        if (*line == '#') continue;

        if (value)
            *value++ = 0;

        if (value && !strcmp(line, "repository")) {
            read_repository(path, value);
            continue;
        }

        char *field = !value ? NULL : !strcmp(line, "installed_path") ? config.installed_path :
                      !strcmp(line, "package_path") ? config.package_path : NULL;

        if (!field)
            die("%s: unknown setting: %s", path, line);
        if (*value != '/' || strlen(value) >= sizeof(config.installed_path))
            die("%s: %s must be a path that starts with /", path, line);

        strcpy(field, value);
    }

    free(text);
}
