#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "packs.h"

static void free_list(char **list, size_t count) {
    for (size_t i = 0; i < count; i++)
        free(list[i]);

    free(list);
}

void manifest_free(struct pack_manifest *manifest) {
    free_list(manifest->depends, manifest->dependc);
    free_list(manifest->files, manifest->filec);

    for (size_t i = 0; i < manifest->filec; i++)
        free(manifest->targets[i]);

    free(manifest->targets);
    table_free(&manifest->by_target);
    memset(manifest, 0, sizeof(*manifest));
}

bool has_target(const struct pack_manifest *manifest, const char *target) {
    return table_find(&manifest->by_target, target) != SIZE_MAX;
}

static bool is_name(const char *text) {
    return *text && *text != '.' && *text != '-' &&
           strspn(text, "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._+-") == strlen(text);
}

// No way out of the package or the root directory
static bool is_safe(const char *path) {
    for (const char *part = path; part; part = strchr(part, '/')) {
        while (*part == '/')
            part++;

        if (!strncmp(part, "..", 2) && (!part[2] || part[2] == '/')) return false;
    }

    return true;
}

static bool set(char *field, size_t size, const char *value) {
    if (strlen(value) >= size) return false;

    strcpy(field, value);

    return true;
}

static bool parse_file(struct pack_manifest *m, char *line) {
    char *target = strrchr(line, '>');
    size_t count = m->filec;

    if (!target || target == line || target[1] != '/' || !target[2]) return false;

    *target++ = 0;

    if (*line == '/' || !is_safe(line) || !is_safe(target)) return false;

    for (size_t length = strlen(target); target[length - 1] == '/'; length--)
        target[length - 1] = 0;

    add_text(&m->files, &count, line);
    add_text(&m->targets, &m->filec, target);
    table_add(&m->by_target, m->targets[m->filec - 1], m->filec - 1);

    return true;
}

bool manifest_parse(struct pack_manifest *m, char *text, const char *origin) {
    bool in_files = false;
    int number = 0;
    char *save;

    memset(m, 0, sizeof(*m));
    m->intversion = -1;

    // Not with strtok(), which would leave out empty lines, and so count wrong
    for (char *line = text, *next; line; line = next) {
        bool good;

        next = strchr(line, '\n');
        number++;

        if (next)
            *next++ = 0;

        size_t length = strlen(line);

        if (length && line[length - 1] == '\r')
            line[--length] = 0;

        if (!length || *line == '#') continue;

        if (in_files) {
            good = parse_file(m, line);
        } else if (!strncmp(line, "name=", 5)) {
            good = is_name(line + 5) && set(m->name, sizeof(m->name), line + 5);
        } else if (!strncmp(line, "version=", 8)) {
            good = set(m->version, sizeof(m->version), line + 8);
        } else if (!strncmp(line, "intversion=", 11)) {
            char *end;
            long value = strtol(line + 11, &end, 10);

            good = end != line + 11 && !*end && value >= 0 && value <= 0x7FFFFFFF;
            m->intversion = good ? value : -1;
        } else if (!strncmp(line, "depends=", 8)) {
            good = true;

            for (char *name = strtok_r(line + 8, " ", &save); name && good; name = strtok_r(NULL, " ", &save)) {
                good = is_name(name);
                add_text(&m->depends, &m->dependc, name);
            }
        } else {
            in_files = good = !strcmp(line, "files=");
        }

        if (!good) {
            error("%s: line %d of the manifest is wrong: %s", origin, number, line);
            manifest_free(m);
            return false;
        }
    }

    if (!*m->name || !*m->version || m->intversion < 0) {
        error("%s: the manifest needs a name, a version and an intversion", origin);
        manifest_free(m);
        return false;
    }

    return true;
}

bool manifest_write(const struct pack_manifest *m, const char *path) {
    FILE *file = fopen(path, "w");

    if (!file) return false;

    fprintf(file, "name=%s\nversion=%s\nintversion=%d\n", m->name, m->version, m->intversion);

    if (m->dependc) {
        fputs("depends=", file);

        for (size_t i = 0; i < m->dependc; i++)
            fprintf(file, "%s%s", i ? " " : "", m->depends[i]);

        fputc('\n', file);
    }

    fputs("files=\n", file);

    for (size_t i = 0; i < m->filec; i++)
        fprintf(file, "%s>%s\n", m->files[i], m->targets[i]);

    bool good = !ferror(file);

    return !fclose(file) && good;
}
