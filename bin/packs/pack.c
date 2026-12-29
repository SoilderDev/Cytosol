#include <dirent.h>
#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include "packs.h"

#define TAR_BLOCK 512
#define START_SIZE (256 * 1024)     // usually enough to find the manifest

static bool is_folder(const char *path) {
    struct stat st;

    return !stat(path, &st) && S_ISDIR(st.st_mode);
}

static bool has_ending(const char *text, const char *ending) {
    size_t length = strlen(text), end = strlen(ending);

    return length > end && !strcmp(text + length - end, ending);
}

bool is_pack(const char *path) {
    char *manifest = join(path, "manifest");
    bool result = is_folder(path) ? !access(manifest, F_OK) :
                  has_ending(path, ".tar") || has_ending(path, ".tar.gz") || has_ending(path, ".tgz");

    free(manifest);

    return result;
}

// Archives --------------------------------------------------------------------

static bool number(const uint8_t *field, size_t length, uint64_t *out) {
    uint64_t value = 0;

    // Numbers that are too large for octal digits
    if (field[0] & 0x80) {
        value = field[0] & 0x7F;

        for (size_t i = 1; i < length; i++)
            value = value << 8 | field[i];

        *out = value;
        return true;
    }

    size_t i = 0;

    while (i < length && field[i] == ' ')
        i++;

    for (; i < length && field[i] && field[i] != ' '; i++) {
        if (field[i] < '0' || field[i] > '7') return false;

        value = value << 3 | (field[i] - '0');
    }

    *out = value;

    return true;
}

static char *field_text(const uint8_t *field, size_t length) {
    char *text = allocate(length + 1);

    return memcpy(text, field, strnlen((const char *)field, length));
}

// The names in a pax header: "<length> path=<name>\n"
static void read_pax(const uint8_t *data, size_t size, char **name, char **link) {
    const char *at = (const char *)data, *end = at + size;

    while (at < end) {
        char *text;
        size_t length = strtoul(at, &text, 10);

        if (!length || length > (size_t)(end - at) || *text != ' ' || text >= at + length) return;

        const char *next = at + length;
        char **out = !strncmp(++text, "path=", 5) ? name : !strncmp(text, "linkpath=", 9) ? link : NULL;

        if (out) {
            const char *value = strchr(text, '=') + 1;

            free(*out);
            *out = field_text((const uint8_t *)value, next - 1 - value);
        }

        at = next;
    }
}

static const char *plain_name(char *name) {
    while (!strncmp(name, "./", 2) || *name == '/')
        name += *name == '/' ? 1 : 2;

    for (size_t length = strlen(name); length && name[length - 1] == '/'; length--)
        name[length - 1] = 0;

    return name;
}

static struct archive_entry *find_entry(struct pack *pack, const char *name) {
    size_t number = table_find(&pack->by_name, name);

    return number == SIZE_MAX ? NULL : &pack->entries[number];
}

// `complete` is false if the end of the archive is missing on purpose
static bool read_tar(struct pack *pack, size_t size, bool complete) {
    char *long_name = NULL, *long_link = NULL;
    const uint8_t *data = pack->contents;
    size_t at = 0;
    bool good = true, ended = false;

    while (good && at + TAR_BLOCK <= size) {
        const uint8_t *h = data + at;
        uint64_t length, mode, sum;
        uint32_t real_sum = 0;

        if (!*h) {
            ended = true;
            break;
        }

        for (int i = 0; i < TAR_BLOCK; i++)
            real_sum += i >= 148 && i < 156 ? ' ' : h[i];

        good = number(h + 124, 12, &length) && number(h + 100, 8, &mode) && number(h + 148, 8, &sum) &&
               sum == real_sum;

        if (!good) break;

        at += TAR_BLOCK;

        if (length > size - at) {
            good = !complete;
            break;
        }

        const uint8_t *body = data + at;
        char type = h[156];

        at += (length + TAR_BLOCK - 1) / TAR_BLOCK * TAR_BLOCK;

        if (type == 'L' || type == 'K') {
            char **out = type == 'L' ? &long_name : &long_link;

            free(*out);
            *out = field_text(body, length);
            continue;
        }

        if (type == 'x') {
            read_pax(body, length, &long_name, &long_link);
            continue;
        }

        if (type == 'g') continue;

        char *name = long_name, *link = long_link ? long_link : field_text(h + 157, 100);

        if (!name) {
            char *prefix = memcmp(h + 257, "ustar", 6) ? copy_text("") : field_text(h + 345, 155);
            char *rest = field_text(h, 100);

            name = *prefix ? join(prefix, rest) : copy_text(rest);
            free(prefix);
            free(rest);
        }

        struct archive_entry entry = { .name = copy_text(plain_name(name)), .mode = mode & 07777 };

        if (type == '0' || !type || type == '7') {
            entry.mode |= S_IFREG;
            entry.data = body;
            entry.size = length;
        } else if (type == '5') {
            entry.mode |= S_IFDIR;
        } else if (type == '2') {
            entry.mode |= S_IFLNK;
            entry.data = (const uint8_t *)copy_text(link);
            entry.size = strlen(link);
        } else if (type == '1') {
            struct archive_entry *first = find_entry(pack, plain_name(link));

            if (first) {
                char *own = entry.name;

                entry = *first;
                entry.name = own;
            } else {
                good = false;
            }
        } else {
            entry.mode = 0;         // devices and the like, which nobody can install
        }

        free(name);
        free(link);
        long_name = long_link = NULL;
        // The last one of a name counts, as in tar
        table_add(&pack->by_name, entry.name, pack->entryc);
        pack->entries = resize(pack->entries, (pack->entryc + 1) * sizeof(entry));
        pack->entries[pack->entryc++] = entry;
    }

    free(long_name);
    free(long_link);

    return good && (ended || !complete || at >= size);
}

static void forget_entries(struct pack *pack) {
    // Not the targets of symbolic links, as hard links can share them. They are tiny.
    for (size_t i = 0; i < pack->entryc; i++)
        free(pack->entries[i].name);

    free(pack->entries);
    free(pack->contents);
    table_free(&pack->by_name);
    pack->entries = NULL;
    pack->contents = NULL;
    pack->entryc = 0;
}

// With a limit, only as much of it
static bool unpack(struct pack *pack, const uint8_t *data, size_t size, size_t limit, bool *complete,
                   struct bar *bar) {
    size_t length = size;

    *complete = !limit;

    if (size > 2 && data[0] == 0x1F && data[1] == 0x8B) {
        pack->contents = gunzip(data, size, limit, &length, complete, bar);
    } else {
        length = limit && limit < size ? limit : size;
        pack->contents = resize(NULL, length + 1);
        memcpy(pack->contents, data, length);
    }

    return pack->contents && read_tar(pack, length, *complete);
}

static bool open_archive(struct pack *pack, const uint8_t *memory, size_t size, bool only_manifest,
                         struct bar *bar) {
    size_t limit = only_manifest ? START_SIZE : 0;
    bool good, complete;

    for (;; limit = 0) {
        // Twice the limit is always enough for it, also if the contents cannot be compressed
        uint8_t *file = memory ? NULL : read_file(pack->path, 2 * limit, &size);
        const uint8_t *data = memory ? memory : file;

        if (!data) {
            error("%s: %s", pack->path, strerror(errno));
            return false;
        }

        good = unpack(pack, data, size, limit, &complete, bar);
        free(file);

        if (!limit || (good && find_entry(pack, "manifest"))) break;

        // Not at the beginning, so all of it
        forget_entries(pack);
    }

    if (!good && !only_manifest)
        error("%s: this is no tar archive, or it is damaged", pack->path);

    return good;
}

// Both kinds ------------------------------------------------------------------

// Folders can also have archives of other kinds, so these are no errors with `only_manifest`
static struct pack *open_pack(const char *path, const uint8_t *data, size_t size, bool only_manifest,
                              struct bar *bar) {
    struct pack *pack = allocate(sizeof(*pack));
    struct pack_item item;

    pack->path = copy_text(path);
    pack->is_archive = data || !is_folder(path);

    if (pack->is_archive && !open_archive(pack, data, size, only_manifest, bar)) {
        pack_close(pack);
        return NULL;
    }

    if (!pack_read(pack, "manifest", &item) || !S_ISREG(item.mode)) {
        if (!only_manifest)
            error("%s: this is no package, as it has no manifest", path);

        pack_close(pack);
        return NULL;
    }

    char *text = allocate(item.size + 1);

    memcpy(text, item.data, item.size);
    item_free(&item);

    bool good = manifest_parse(&pack->manifest, text, path);

    free(text);

    if (!good) {
        pack_close(pack);
        return NULL;
    }

    return pack;
}

struct pack *pack_open(const struct index_entry *entry, struct bar *bar) {
    return open_pack(entry->path, entry->data, entry->size, false, bar);
}

struct pack *pack_peek(const struct index_entry *entry) {
    return open_pack(entry->path, entry->data, entry->size, true, NULL);
}

void pack_close(struct pack *pack) {
    if (!pack) return;

    forget_entries(pack);
    manifest_free(&pack->manifest);
    free(pack->path);
    free(pack);
}

bool pack_read(struct pack *pack, const char *name, struct pack_item *item) {
    memset(item, 0, sizeof(*item));

    if (pack->is_archive) {
        struct archive_entry *entry = find_entry(pack, name);

        if (!entry || !entry->mode) return false;

        item->mode = entry->mode;
        item->data = entry->data;
        item->size = entry->size;

        return true;
    }

    char *path = join(pack->path, name);
    struct stat st;
    bool good = !lstat(path, &st) && (S_ISREG(st.st_mode) || S_ISDIR(st.st_mode) || S_ISLNK(st.st_mode));

    item->mode = st.st_mode;

    if (good && S_ISREG(st.st_mode)) {
        item->owned = read_file(path, 0, &item->size);
        good = item->owned;
    } else if (good && S_ISLNK(st.st_mode)) {
        char *target = allocate(PATH_MAX);
        ssize_t length = readlink(path, target, PATH_MAX - 1);

        item->owned = target;
        item->size = length;
        good = length > 0;
    }

    item->data = item->owned;
    free(path);

    if (!good)
        item_free(item);

    return good;
}

void item_free(struct pack_item *item) {
    free(item->owned);
    memset(item, 0, sizeof(*item));
}

static bool add_entry(struct pack_index *index, struct pack *pack) {
    if (!pack) return false;

    index->entries = resize(index->entries, (index->count + 1) * sizeof(*index->entries));
    index->entries[index->count++] = (struct index_entry) { .path = copy_text(pack->path), .manifest = pack->manifest };
    memset(&pack->manifest, 0, sizeof(pack->manifest));     // the index has it now
    pack_close(pack);

    return true;
}

bool index_pack(struct pack_index *index, const char *path) {
    return add_entry(index, open_pack(path, NULL, 0, true, NULL));
}

struct search
{
    char **paths;
    size_t count;
    struct pack **packs;
};

static void open_found(void *context, size_t i) {
    struct search *search = context;

    if (is_pack(search->paths[i]))
        search->packs[i] = open_pack(search->paths[i], NULL, 0, true, NULL);
}

void index_add(struct pack_index *index, const char *folder) {
    struct search search = { 0 };
    DIR *dir = opendir(folder);
    struct dirent *entry;

    if (!dir) return;

    while ((entry = readdir(dir))) {
        char *path = join(folder, entry->d_name);

        if (*entry->d_name != '.')
            add_text(&search.paths, &search.count, path);

        free(path);
    }

    closedir(dir);
    search.packs = allocate(search.count * sizeof(*search.packs));
    parallel(search.count, processors(), open_found, &search);

    for (size_t i = 0; i < search.count; i++) {
        add_entry(index, search.packs[i]);
        free(search.paths[i]);
    }

    free(search.paths);
    free(search.packs);
}

const struct index_entry *index_find(const struct pack_index *index, const char *name) {
    const struct index_entry *found = NULL;

    for (size_t i = 0; i < index->count; i++) {
        const struct index_entry *entry = &index->entries[i];

        if (!strcmp(entry->manifest.name, name) &&
            (!found || entry->manifest.intversion > found->manifest.intversion))
            found = entry;
    }

    return found;
}
