#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include "packs.h"

// What is going to be installed, in this order: numbers of entries in the index
struct plan
{
    struct pack_index index;
    size_t *steps;
    size_t count;
    bool has_remote;                // whether the index has the packages on the internet, too
};

// Whether another package gives a file away, as its new version is without it
static bool gives_away(const struct plan *plan, const struct installed *owner, const char *target) {
    for (size_t i = 0; i < plan->count; i++) {
        const struct pack_manifest *manifest = &plan->index.entries[plan->steps[i]].manifest;

        if (!strcmp(manifest->name, owner->manifest.name))
            return !contains(manifest->targets, manifest->filec, target);
    }

    return false;
}

// Users change these, so they are never replaced or deleted if they did
static bool is_setting(const char *target, const struct pack_item *item) {
    return !strncmp(target, "/etc/", 5) && S_ISREG(item->mode);
}

static bool is_same(const char *path, const struct stat *st, const struct pack_item *item) {
    if ((st->st_mode & S_IFMT) != (item->mode & S_IFMT)) return false;

    if (S_ISLNK(st->st_mode)) {
        char target[PATH_MAX];
        ssize_t length = readlink(path, target, sizeof(target));

        return length == (ssize_t)item->size && !memcmp(target, item->data, length);
    }

    if ((size_t)st->st_size != item->size) return false;

    size_t size;
    uint8_t *data = read_file(path, &size);
    bool same = data && size == item->size && !memcmp(data, item->data, size);

    free(data);

    return same;
}

// Everything that could be in the way, before the first file is changed
static bool check_file(struct pack *pack, size_t i, const struct installed *old, const struct plan *plan) {
    const char *target = pack->manifest.targets[i], *name = pack->manifest.name;
    struct installed *owner = installed_owner(target);
    struct pack_item item;
    char real[PATH_MAX];
    struct stat st;
    bool good = true;

    if (!pack_read(pack, pack->manifest.files[i], &item)) {
        error("%s: %s is in the manifest, but not in the package", name, pack->manifest.files[i]);
        return false;
    }

    if (S_ISDIR(item.mode)) return true;    // can belong to several packages

    if (owner && owner != old && !gives_away(plan, owner, target)) {
        error("%s: %s belongs to %s", name, target, owner->manifest.name);
        good = false;
    } else if (root_path(target, false, real, sizeof(real)) && !lstat(real, &st)) {
        if (S_ISDIR(st.st_mode)) {
            error("%s: %s%s is a directory", name, root, target);
            good = false;
        } else if (!owner && !options.force && !is_setting(target, &item) && !is_same(real, &st, &item)) {
            error("%s: %s%s exists, but belongs to no package; -f replaces it", name, root, target);
            good = false;
        }
    }

    item_free(&item);

    return good;
}

static bool write_setting(const char *target, const struct pack_item *item, const struct installed *old,
                          struct installed *new) {
    uint32_t sum = crc32(item->data, item->size), before;
    bool had_before = installed_checksum(old, target, &before);
    char real[PATH_MAX], *line = resize(NULL, strlen(target) + 10);
    struct stat st;
    size_t size;

    sprintf(line, "%08x %s", sum, target);
    add_text(&new->checksums, &new->checksumc, line);
    free(line);

    if (!root_path(target, true, real, sizeof(real))) {
        error("%s%s: %s", root, target, strerror(errno));
        return false;
    }

    if (lstat(real, &st)) return root_write(target, item, true);

    uint8_t *data = S_ISREG(st.st_mode) ? read_file(real, &size) : NULL;
    uint32_t now = data ? crc32(data, size) : 0;
    bool readable = data;

    free(data);

    if (readable && now == sum) return true;
    if (readable && had_before && now == before) return root_write(target, item, false);
    if (had_before && before == sum) return true;       // only the user has changed it

    char *beside = resize(NULL, strlen(target) + 5);

    sprintf(beside, "%s.new", target);

    bool good = root_write(beside, item, true);

    if (good)
        printf("  %s%s was changed and stays; the new version is %s.new\n", root, target, target);

    free(beside);

    return good;
}

static void remove_target(const struct installed *pack, const char *target) {
    uint32_t before;
    char real[PATH_MAX];
    size_t size;

    for (size_t i = 0; i < installedc; i++) {
        if (&installed[i] != pack && contains(installed[i].manifest.targets, installed[i].manifest.filec, target))
            return;
    }

    if (installed_checksum(pack, target, &before) && root_path(target, false, real, sizeof(real))) {
        uint8_t *data = read_file(real, &size);
        bool changed = data && crc32(data, size) != before;

        free(data);

        if (changed) {
            printf("  %s%s was changed and stays\n", root, target);
            return;
        }
    }

    root_remove(target);

    // Directories that nobody has named were made on the way
    char *parent = copy_text(target);

    for (char *end = strrchr(parent, '/'); end && end != parent; end = strrchr(parent, '/')) {
        *end = 0;

        if (installed_owner(parent)) break;

        root_remove(parent);
    }

    free(parent);
}

static bool apply(const struct index_entry *entry, const struct plan *plan) {
    struct pack *pack = pack_open(entry);

    if (!pack) return false;

    struct installed *old = installed_find(pack->manifest.name), new = { 0 };
    bool good = true;

    for (size_t i = 0; i < pack->manifest.filec; i++)
        good = check_file(pack, i, old, plan) && good;

    for (size_t i = 0; good && i < pack->manifest.filec; i++) {
        const char *target = pack->manifest.targets[i];
        struct pack_item item;

        good = pack_read(pack, pack->manifest.files[i], &item);

        if (good) {
            good = is_setting(target, &item) ? write_setting(target, &item, old, &new) :
                   root_write(target, &item, !old);
            item_free(&item);
        }
    }

    if (good) {
        // Before the new manifest replaces the old one
        for (size_t i = 0; old && i < old->manifest.filec; i++) {
            if (!contains(pack->manifest.targets, pack->manifest.filec, old->manifest.targets[i]))
                remove_target(old, old->manifest.targets[i]);
        }

        if (old)
            printf("updated %s %s to %s\n", old->manifest.name, old->manifest.version, pack->manifest.version);
        else
            printf("installed %s %s\n", pack->manifest.name, pack->manifest.version);

        new.manifest = pack->manifest;
        memset(&pack->manifest, 0, sizeof(pack->manifest));
        good = installed_save(&new);
    } else {
        error("%s is not %s", pack->manifest.name, old ? "updated" : "installed");
    }

    fflush(stdout);
    pack_close(pack);

    return good;
}

// Planning --------------------------------------------------------------------

static const char *package_path(void) {
    return options.package_path ? options.package_path : config.package_path;
}

static bool add_remote(struct plan *plan) {
    if (plan->has_remote) return true;

    plan->has_remote = true;

    return remote_add(&plan->index);
}

// The internet is only asked if the package is not here. This can move the index in memory.
static const struct index_entry *find(struct plan *plan, const char *name) {
    const struct index_entry *entry = index_find(&plan->index, name);

    if (entry || !remote_enabled()) return entry;

    add_remote(plan);

    return index_find(&plan->index, name);
}

static const char *places(void) {
    return remote_enabled() ? " or on the internet" : "";
}

static bool is_planned(const struct plan *plan, const char *name) {
    for (size_t i = 0; i < plan->count; i++) {
        if (!strcmp(plan->index.entries[plan->steps[i]].manifest.name, name)) return true;
    }

    return false;
}

static bool plan_add(struct plan *plan, size_t entry);

static bool plan_depends(struct plan *plan, struct pack_manifest manifest) {
    for (size_t i = 0; i < manifest.dependc; i++) {
        const char *name = manifest.depends[i];

        if (installed_find(name) || is_planned(plan, name)) continue;

        const struct index_entry *found = find(plan, name);

        if (!found) {
            error("%s needs %s, which is not in %s%s", manifest.name, name, package_path(), places());
            return false;
        }

        if (!plan_add(plan, found - plan->index.entries)) return false;
    }

    return true;
}

static bool plan_add(struct plan *plan, size_t entry) {
    const struct pack_manifest *manifest = &plan->index.entries[entry].manifest;

    if (is_planned(plan, manifest->name)) return true;

    // First itself, so that packages which need each other do not go on forever
    plan->steps = resize(plan->steps, (plan->count + 1) * sizeof(*plan->steps));
    plan->steps[plan->count++] = entry;

    return plan_depends(plan, *manifest);
}

// Finds the packages for names and paths. Each entry of `found` is a number in the index.
// With `newest`, those on the internet are compared, too.
static bool find_packages(struct plan *plan, char **names, size_t count, size_t *found, bool newest) {
    bool good = true, by_name = false;

    for (size_t i = 0; i < count; i++) {
        found[i] = SIZE_MAX;

        if (!is_pack(names[i]) && !strchr(names[i], '/')) {
            by_name = true;
            continue;
        }

        found[i] = plan->index.count;

        if (!index_pack(&plan->index, names[i])) {
            pack_close(pack_open(&(struct index_entry) { .path = names[i] }));     // says why
            return false;
        }

        // What it needs is often beside it
        char *folder = copy_text(names[i]);

        for (size_t length = strlen(folder); length > 1 && folder[length - 1] == '/'; length--)
            folder[length - 1] = 0;

        char *end = strrchr(folder, '/');

        if (end)
            end[end == folder] = 0;

        index_add(&plan->index, end ? folder : ".");
        free(folder);
    }

    index_add(&plan->index, package_path());

    if (by_name && newest)
        add_remote(plan);

    for (size_t i = 0; i < count; i++) {
        if (found[i] != SIZE_MAX) continue;

        const struct index_entry *entry = find(plan, names[i]);

        if (entry) {
            found[i] = entry - plan->index.entries;
        } else {
            error("there is no package %s in %s%s", names[i], package_path(), places());
            good = false;
        }
    }

    return good;
}

// Everything is downloaded and checked before the first change
static bool get_remote(struct plan *plan) {
    for (size_t i = 0; i < plan->count; i++) {
        struct index_entry *entry = &plan->index.entries[plan->steps[i]];

        if (entry->is_remote && !remote_get(entry)) {
            error("nothing was changed");
            return false;
        }
    }

    return true;
}

static int run(struct plan *plan) {
    bool good = get_remote(plan);

    for (size_t i = 0; good && i < plan->count; i++)
        good = apply(&plan->index.entries[plan->steps[i]], plan);

    if (!geteuid())
        sync();

    return !good;
}

// Commands --------------------------------------------------------------------

static int install(char **names, size_t count, bool skip_installed) {
    struct plan plan = { 0 };
    size_t found[count];
    bool good = find_packages(&plan, names, count, found, false);

    for (size_t i = 0; good && i < count; i++) {
        const struct pack_manifest *manifest = &plan.index.entries[found[i]].manifest;
        const struct installed *old = installed_find(manifest->name);

        if (!old || options.force) {
            good = plan_add(&plan, found[i]);
        } else if (skip_installed || old->manifest.intversion == manifest->intversion) {
            printf("%s %s is installed already\n", manifest->name, old->manifest.version);
        } else {
            error("%s %s is installed; use \"packs update\" to change it", manifest->name, old->manifest.version);
            good = false;
        }
    }

    return good ? run(&plan) : 1;
}

int command_install(char **names, size_t count) {
    installed_open(true);

    return install(names, count, false);
}

int command_strap(const char *directory, char **names, size_t count) {
    char *all[count + 1], *path = realpath(directory, NULL);
    struct stat st, own;

    if (!path || stat(path, &st))
        die("%s: %s", directory, strerror(errno));
    if (!S_ISDIR(st.st_mode))
        die("%s: %s", directory, strerror(ENOTDIR));
    if (!strcmp(path, "/"))
        die("this would be the running system; use \"packs install\" for it");

    if (!stat("/", &own) && own.st_dev == st.st_dev)
        error("note: nothing is mounted on %s, so this does not get to another disk", path);

    root = path;
    all[0] = "packs";

    for (size_t i = 0; i < count; i++)
        all[i + 1] = names[i];

    installed_open(true);

    return install(all, count + 1, true);
}

static int update_all(char **folders, size_t count) {
    struct plan plan = { 0 };
    bool good = true, complete = true;

    for (size_t i = 0; i < count; i++)
        index_add(&plan.index, folders[i]);

    if (!count) {
        index_add(&plan.index, package_path());
        complete = add_remote(&plan);
    }

    if (!plan.index.count) {
        if (complete)
            error("there are no packages in %s", count ? folders[0] : package_path());

        return 1;
    }

    for (size_t i = 0; good && i < installedc; i++) {
        const struct index_entry *entry = index_find(&plan.index, installed[i].manifest.name);

        if (entry && (entry->manifest.intversion > installed[i].manifest.intversion || options.force))
            good = plan_add(&plan, entry - plan.index.entries);
    }

    // Without an answer from the internet, nobody knows
    if (good && !plan.count && !complete) {
        error("there is nothing newer in %s", package_path());
        return 1;
    }

    if (good && !plan.count)
        printf("everything is up to date\n");

    return good ? run(&plan) : 1;
}

int command_update(char **names, size_t count) {
    bool only_folders = true;

    installed_open(true);

    // A folder with packages, and not one that is a package itself
    for (size_t i = 0; i < count; i++) {
        struct stat st;

        if (is_pack(names[i]) || stat(names[i], &st) || !S_ISDIR(st.st_mode))
            only_folders = false;
    }

    if (only_folders) return update_all(names, count);

    struct plan plan = { 0 };
    size_t found[count];
    bool good = find_packages(&plan, names, count, found, true);

    for (size_t i = 0; good && i < count; i++) {
        const struct pack_manifest *manifest = &plan.index.entries[found[i]].manifest;
        const struct installed *old = installed_find(manifest->name);

        if (!old) {
            error("%s is not installed; use \"packs install\"", manifest->name);
            good = false;
        } else if (manifest->intversion <= old->manifest.intversion && !options.force) {
            printf("%s %s is not older than %s\n", manifest->name, old->manifest.version, manifest->version);
        } else {
            good = plan_add(&plan, found[i]);
        }
    }

    return good ? run(&plan) : 1;
}

int command_remove(char **names, size_t count) {
    bool good = true;

    installed_open(true);

    for (size_t i = 0; i < count; i++) {
        if (!installed_find(names[i])) {
            error("%s is not installed", names[i]);
            good = false;
        }
    }

    for (size_t i = 0; !options.force && i < installedc; i++) {
        const struct pack_manifest *manifest = &installed[i].manifest;

        if (contains(names, count, manifest->name)) continue;

        for (size_t j = 0; j < manifest->dependc; j++) {
            if (contains(names, count, manifest->depends[j])) {
                error("%s needs %s", manifest->name, manifest->depends[j]);
                good = false;
            }
        }
    }

    if (!good) return 1;

    for (size_t i = 0; i < count; i++) {
        const struct installed *pack = installed_find(names[i]);

        if (!pack) continue;    // named twice

        // The contents of a directory before the directory
        for (size_t j = pack->manifest.filec; j-- > 0;)
            remove_target(pack, pack->manifest.targets[j]);

        // Again, if the manifest does not name them in that order
        for (size_t j = pack->manifest.filec; j-- > 0;) {
            uint32_t sum;

            if (!installed_checksum(pack, pack->manifest.targets[j], &sum))
                remove_target(pack, pack->manifest.targets[j]);
        }

        printf("removed %s %s\n", names[i], pack->manifest.version);
        installed_forget(names[i]);
    }

    if (!geteuid())
        sync();

    return 0;
}
