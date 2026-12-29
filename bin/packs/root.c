#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include "packs.h"

#define WRITE_SIZE (1024 * 1024)     // at once, so that the progress moves in large files

#define MAX_LINKS 40

// Where a path of the other system is for us. Its links count from its own root, so that
// /mnt/root/lib -> /usr/lib does not lead to our /usr/lib. The last part is not followed.
bool root_path(const char *path, bool create, char *out, size_t size) {
    size_t start = strlen(root), length = start;
    char *rest = copy_text(path);
    int links = 0;

    if (start >= size) die("%s: too long", root);

    strcpy(out, root);

    for (;;) {
        char *part = rest + strspn(rest, "/"), target[PATH_MAX];
        size_t part_length = strcspn(part, "/");
        bool last = !part[part_length + strspn(part + part_length, "/")];
        struct stat st;

        if (!part_length) break;

        if (part_length == 1 && *part == '.') {
            memmove(rest, part + 1, strlen(part + 1) + 1);
            continue;
        }

        if (part_length == 2 && !strncmp(part, "..", 2)) {
            while (length > start && out[length - 1] != '/')
                length--;

            if (length > start)
                length--;

            out[length] = 0;
            memmove(rest, part + 2, strlen(part + 2) + 1);
            continue;
        }

        if (length + part_length + 2 > size) {
            errno = ENAMETOOLONG;
            goto failed;
        }

        size_t before = length;

        out[length++] = '/';
        memcpy(out + length, part, part_length);
        length += part_length;
        out[length] = 0;

        if (last) break;

        memmove(rest, part + part_length, strlen(part + part_length) + 1);

        if (lstat(out, &st)) {
            if (errno != ENOENT || !create || (mkdir(out, 0755) && errno != EEXIST)) goto failed;
        } else if (S_ISLNK(st.st_mode)) {
            ssize_t got = readlink(out, target, sizeof(target) - 1);

            if (got < 0) goto failed;

            if (++links > MAX_LINKS) {
                errno = ELOOP;
                goto failed;
            }

            target[got] = 0;
            length = *target == '/' ? start : before;
            out[length] = 0;

            char *next = join(target, rest);

            free(rest);
            rest = next;
        } else if (!S_ISDIR(st.st_mode)) {
            errno = ENOTDIR;
            goto failed;
        }
    }

    free(rest);

    return true;

failed:
    free(rest);

    return false;
}

// File systems like FAT have no owners and permissions
static bool set_attributes(const char *path, mode_t mode, bool link) {
    if (!geteuid() && lchown(path, 0, 0) && errno != EPERM) return false;

    return link || !chmod(path, mode & 07777) || errno == EPERM;
}

static bool write_all(int fd, const uint8_t *data, size_t size, struct bar *bar) {
    while (size) {
        ssize_t written = write(fd, data, size < WRITE_SIZE ? size : WRITE_SIZE);

        if (written < 0 && errno == EINTR) continue;
        if (written <= 0) return false;

        data += written;
        size -= written;
        bar_add(bar, written);
    }

    return true;
}

static bool write_directory(const char *path, const struct pack_item *item, bool fresh) {
    struct stat st;

    // It can also be a link to one, as /lib often is
    if (stat(path, &st)) {
        if (mkdir(path, 0755)) return false;

        fresh = true;
    } else if (!S_ISDIR(st.st_mode)) {
        errno = ENOTDIR;
        return false;
    }

    return !fresh || set_attributes(path, item->mode, false);
}

// Replaces a file in one step: whoever uses it at the moment keeps the old one, and after a
// crash there is one of both, but no half of one
static bool write_item(const char *path, const struct pack_item *item, struct bar *bar) {
    char *temporary = resize(NULL, strlen(path) + 12);
    bool good, link = S_ISLNK(item->mode);

    sprintf(temporary, "%s.packs-tmp", path);
    unlink(temporary);

    if (link) {
        good = !symlink((const char *)item->data, temporary);
    } else {
        int fd = open(temporary, O_WRONLY | O_CREAT | O_EXCL, 0600);

        good = fd >= 0 && write_all(fd, item->data, item->size, bar);

        if (fd >= 0 && close(fd))
            good = false;
    }

    good = good && set_attributes(temporary, item->mode, link) && !rename(temporary, path);

    if (!good) {
        int saved = errno;

        unlink(temporary);
        errno = saved;
    }

    free(temporary);

    return good;
}

bool root_write(const char *path, const struct pack_item *item, bool fresh, struct bar *bar) {
    char real[PATH_MAX];
    bool good = root_path(path, true, real, sizeof(real) - 16) &&
                (S_ISDIR(item->mode) ? write_directory(real, item, fresh) : write_item(real, item, bar));

    if (!good)
        error("%s%s: %s", root, path, strerror(errno));

    return good;
}

void root_remove(const char *path) {
    char real[PATH_MAX];
    struct stat st;

    if (!root_path(path, false, real, sizeof(real)) || lstat(real, &st)) return;

    // Directories only go if nothing is left in them
    if (S_ISDIR(st.st_mode) ? rmdir(real) && errno != ENOTEMPTY && errno != EEXIST && errno != EBUSY : unlink(real))
        error("%s: %s", real, strerror(errno));
}
