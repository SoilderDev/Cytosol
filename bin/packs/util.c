#include <errno.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include "packs.h"

static void print(const char *format, va_list args) {
    fflush(stdout);
    fputs("packs: ", stderr);
    vfprintf(stderr, format, args);
    fputc('\n', stderr);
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

uint8_t *read_file(const char *path, size_t *size) {
    FILE *file = fopen(path, "rb");
    struct stat st;

    if (!file) return NULL;

    if (fstat(fileno(file), &st) || !S_ISREG(st.st_mode)) {
        fclose(file);
        errno = EINVAL;
        return NULL;
    }

    uint8_t *data = resize(NULL, st.st_size + 1);

    *size = fread(data, 1, st.st_size, file);
    data[*size] = 0;

    bool failed = ferror(file) || *size != (size_t)st.st_size;

    fclose(file);

    if (failed) {
        free(data);
        errno = EIO;
        return NULL;
    }

    return data;
}

uint32_t crc32(const void *data, size_t size) {
    static uint32_t table[256];
    const uint8_t *bytes = data;
    uint32_t crc = ~0U;

    for (uint32_t i = 0; !table[255] && i < 256; i++) {
        uint32_t value = i;

        for (int bit = 0; bit < 8; bit++)
            value = value >> 1 ^ (value & 1 ? 0xEDB88320 : 0);

        table[i] = value;
    }

    while (size--)
        crc = crc >> 8 ^ table[(crc ^ *bytes++) & 0xFF];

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
    char *text = (char *)read_file(path, &size), *save;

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
