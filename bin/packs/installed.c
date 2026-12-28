#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <unistd.h>
#include "packs.h"

// Each installed package has a folder with its manifest, and the checksums of its settings

struct installed *installed;
size_t installedc;

static char folder[PATH_MAX];

static void load(const char *name) {
    char *path = join(folder, name), *manifest = join(path, "manifest"), *sums = join(path, "checksums"), *save;
    struct installed pack = { 0 };
    size_t size;
    char *text = (char *)read_file(manifest, &size);

    // Without a manifest, the installation was interrupted
    if (text && manifest_parse(&pack.manifest, text, manifest)) {
        free(text);
        text = (char *)read_file(sums, &size);

        for (char *line = text ? strtok_r(text, "\n", &save) : NULL; line; line = strtok_r(NULL, "\n", &save))
            add_text(&pack.checksums, &pack.checksumc, line);

        installed = resize(installed, (installedc + 1) * sizeof(*installed));
        installed[installedc++] = pack;
    }

    free(text);
    free(path);
    free(manifest);
    free(sums);
}

static int by_name(const void *a, const void *b) {
    return strcmp(((const struct installed *)a)->manifest.name, ((const struct installed *)b)->manifest.name);
}

void installed_open(bool change) {
    struct dirent *entry;
    struct stat st;

    // The part behind the root may have links, so its parents are looked up like all others
    char *inside = join(config.installed_path, ".");

    if (!root_path(inside, change, folder, sizeof(folder))) {
        if (change || errno != ENOENT)
            die("%s%s: %s", root, config.installed_path, strerror(errno));

        free(inside);
        return;
    }

    free(inside);

    if (change && stat(folder, &st) && mkdir(folder, 0755))
        die("%s: %s", folder, strerror(errno));

    DIR *dir = opendir(folder);

    if (!dir) {
        if (change || errno != ENOENT)
            die("%s: %s", folder, strerror(errno));

        return;
    }

    if (change) {
        char *path = join(folder, ".lock");
        int fd = open(path, O_RDWR | O_CREAT | O_CLOEXEC, 0644);

        // Stays locked until this program ends
        if (fd < 0 || flock(fd, LOCK_EX | LOCK_NB))
            die("%s: %s", path, errno == EWOULDBLOCK ? "packs is already running" : strerror(errno));

        free(path);
    }

    while ((entry = readdir(dir))) {
        if (*entry->d_name != '.')
            load(entry->d_name);
    }

    closedir(dir);

    if (installedc)
        qsort(installed, installedc, sizeof(*installed), by_name);
}

struct installed *installed_find(const char *name) {
    for (size_t i = 0; i < installedc; i++) {
        if (!strcmp(installed[i].manifest.name, name)) return &installed[i];
    }

    return NULL;
}

struct installed *installed_owner(const char *target) {
    for (size_t i = 0; i < installedc; i++) {
        if (contains(installed[i].manifest.targets, installed[i].manifest.filec, target)) return &installed[i];
    }

    return NULL;
}

bool installed_checksum(const struct installed *pack, const char *target, uint32_t *sum) {
    for (size_t i = 0; pack && i < pack->checksumc; i++) {
        const char *line = pack->checksums[i];

        if (strlen(line) > 9 && !strcmp(line + 9, target)) {
            *sum = strtoul(line, NULL, 16);
            return true;
        }
    }

    return false;
}

static bool write_checksums(char **checksums, size_t count, const char *path) {
    FILE *file = fopen(path, "w");

    if (!file) return false;

    for (size_t i = 0; i < count; i++)
        fprintf(file, "%s\n", checksums[i]);

    bool good = !ferror(file);

    return !fclose(file) && good;
}

bool installed_save(struct installed *pack) {
    char *path = join(folder, pack->manifest.name), *sums = join(path, "checksums"), *final = join(path, "manifest");
    char *temporary = join(path, ".manifest");

    // The manifest comes last, as it says that everything is there
    bool good = (!mkdir(path, 0755) || errno == EEXIST) && write_checksums(pack->checksums, pack->checksumc, sums) &&
                manifest_write(&pack->manifest, temporary) && !rename(temporary, final);

    if (!good)
        error("%s: %s", path, strerror(errno));

    struct installed *old = installed_find(pack->manifest.name);

    if (good && old) {
        manifest_free(&old->manifest);
        *old = *pack;
    } else if (good) {
        installed = resize(installed, (installedc + 1) * sizeof(*installed));
        installed[installedc++] = *pack;
    }

    free(path);
    free(sums);
    free(final);
    free(temporary);

    return good;
}

void installed_forget(const char *name) {
    static const char *const files[] = { "manifest", "checksums", ".manifest" };
    char *path = join(folder, name);

    for (size_t i = 0; i < sizeof(files) / sizeof(*files); i++) {
        char *file = join(path, files[i]);

        unlink(file);
        free(file);
    }

    if (rmdir(path))
        error("%s: %s", path, strerror(errno));

    free(path);

    struct installed *pack = installed_find(name);

    if (pack) {
        manifest_free(&pack->manifest);
        memmove(pack, pack + 1, (char *)&installed[installedc--] - (char *)(pack + 1));
    }
}
