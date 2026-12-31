#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <unistd.h>
#include "packs.h"

// How much unpacked packages may take while they wait for their turn, estimated from their size
#define AHEAD_LIMIT (128 * 1024 * 1024)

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
            return !has_target(manifest, target);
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
    uint8_t *data = read_file(path, 0, &size);
    bool same = data && size == item->size && !memcmp(data, item->data, size);

    free(data);

    return same;
}

// Everything that could be in the way, before the first file is changed
static bool check_file(struct pack *pack, size_t i, const struct installed *old, const struct plan *plan,
                       size_t *size) {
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

    *size += item.size;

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

    if (lstat(real, &st)) return root_write(target, item, true, NULL);

    uint8_t *data = S_ISREG(st.st_mode) ? read_file(real, 0, &size) : NULL;
    uint32_t now = data ? crc32(data, size) : 0;
    bool readable = data;

    free(data);

    if (readable && now == sum) return true;
    if (readable && had_before && now == before) return root_write(target, item, false, NULL);
    if (had_before && before == sum) return true;       // only the user has changed it

    char *beside = resize(NULL, strlen(target) + 5);

    sprintf(beside, "%s.new", target);

    bool good = root_write(beside, item, true, NULL);

    if (good)
        say("  %s%s was changed and stays; the new version is %s.new", root, target, target);

    free(beside);

    return good;
}

static void remove_target(const struct installed *pack, const char *target) {
    uint32_t before;
    char real[PATH_MAX];
    size_t size;

    for (size_t i = 0; i < installedc; i++) {
        if (&installed[i] != pack && has_target(&installed[i].manifest, target))
            return;
    }

    if (installed_checksum(pack, target, &before) && root_path(target, false, real, sizeof(real))) {
        uint8_t *data = read_file(real, 0, &size);
        bool changed = data && crc32(data, size) != before;

        free(data);

        if (changed) {
            say("  %s%s was changed and stays", root, target);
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

struct writing
{
    struct pack *pack;
    struct bar *bar;
    size_t *files;                  // numbers in the manifest
    size_t count;
    bool fresh, failed;
};

static void write_file(void *context, size_t i) {
    struct writing *writing = context;
    const struct pack_manifest *manifest = &writing->pack->manifest;
    size_t file = writing->files[i];
    struct pack_item item;

    if (__atomic_load_n(&writing->failed, __ATOMIC_RELAXED)) return;

    bool good = pack_read(writing->pack, manifest->files[file], &item) &&
                root_write(manifest->targets[file], &item, writing->fresh, writing->bar);

    item_free(&item);

    if (!good)
        __atomic_store_n(&writing->failed, true, __ATOMIC_RELAXED);
}

// Services start because there is a link to them. Users remove it if they do not want one.
static bool is_switched_off(const char *target, const struct installed *old) {
    char real[PATH_MAX];
    struct stat st;

    return !strncmp(target, "/etc/", 5) && has_target(&old->manifest, target) &&
           root_path(target, false, real, sizeof(real)) && lstat(real, &st) && errno == ENOENT;
}

// Settings, directories and links one after the other, as files can be behind them, and then
// the files in several threads
static bool write_files(struct pack *pack, const struct installed *old, struct installed *new, struct bar *bar) {
    const struct pack_manifest *manifest = &pack->manifest;
    struct writing writing = { .pack = pack, .bar = bar, .fresh = !old };
    bool good = true;

    writing.files = allocate(manifest->filec * sizeof(*writing.files));

    for (size_t i = 0; good && i < manifest->filec; i++) {
        const char *target = manifest->targets[i];
        struct pack_item item;

        // If one is named twice, the last one counts
        if (table_find(&manifest->by_target, target) != i) continue;

        good = pack_read(pack, manifest->files[i], &item);

        if (!good) break;

        if (old && S_ISLNK(item.mode) && is_switched_off(target, old))
            ;
        else if (is_setting(target, &item))
            good = write_setting(target, &item, old, new);
        else if (S_ISREG(item.mode))
            writing.files[writing.count++] = i;
        else
            good = root_write(target, &item, !old, NULL);

        item_free(&item);
    }

    if (good)
        parallel(writing.count, processors(), write_file, &writing);

    free(writing.files);

    return good && !writing.failed;
}

static bool apply(struct pack *pack, const struct plan *plan, struct bar *bar) {
    struct installed *old = installed_find(pack->manifest.name), new = { 0 };
    bool good = true;
    size_t size = 0;

    for (size_t i = 0; i < pack->manifest.filec; i++)
        good = check_file(pack, i, old, plan, &size) && good;

    bar_second_half(bar, size);
    good = good && write_files(pack, old, &new, bar);

    if (good) {
        // Before the new manifest replaces the old one
        for (size_t i = 0; old && i < old->manifest.filec; i++) {
            if (!has_target(&pack->manifest, old->manifest.targets[i]))
                remove_target(old, old->manifest.targets[i]);
        }

        // With a terminal, its line says so
        if (progress_visible())
            ;
        else if (old)
            printf("updated %s %s to %s\n", old->manifest.name, old->manifest.version, pack->manifest.version);
        else
            printf("installed %s %s\n", pack->manifest.name, pack->manifest.version);

        scripts_note(&pack->manifest, true);
        new.manifest = pack->manifest;
        memset(&pack->manifest, 0, sizeof(pack->manifest));
        good = installed_save(&new);
    } else {
        error("%s is not %s", pack->manifest.name, old ? "updated" : "installed");
    }

    fflush(stdout);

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
            pack_close(pack_open(&(struct index_entry) { .path = names[i] }, NULL));     // says why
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
    struct index_entry **entries = allocate(plan->count * sizeof(*entries));
    size_t count = 0;

    for (size_t i = 0; i < plan->count; i++) {
        struct index_entry *entry = &plan->index.entries[plan->steps[i]];

        if (entry->is_remote)
            entries[count++] = entry;
    }

    bool good = remote_get(entries, count);

    free(entries);

    if (!good)
        error("nothing was changed");

    return good;
}

// Packages are changed one after the other, but the next ones are already unpacked meanwhile
struct queue
{
    struct plan *plan;
    struct step
    {
        struct pack *pack;
        size_t size;
        struct bar bar;
        bool ready;
    } *steps;
    size_t next;                    // which nobody has begun to unpack
    size_t ahead;                   // size of all that are unpacked, or will be
    bool stop;
    pthread_mutex_t lock;
    pthread_cond_t changed;
};

static size_t archive_size(const struct index_entry *entry) {
    struct stat st;

    if (entry->is_remote) return entry->size;

    return stat(entry->path, &st) || !S_ISREG(st.st_mode) ? 0 : (size_t)st.st_size;
}

// Unpacks the next one. Returns false if there is none. The lock is held before and after.
static bool unpack_next(struct queue *queue) {
    if (queue->stop || queue->next >= queue->plan->count) return false;

    struct step *step = &queue->steps[queue->next];
    struct index_entry *entry = &queue->plan->index.entries[queue->plan->steps[queue->next++]];

    queue->ahead += step->size;
    pthread_mutex_unlock(&queue->lock);

    struct pack *pack = pack_open(entry, &step->bar);

    // The archive is not needed any more
    free(entry->data);
    entry->data = NULL;

    pthread_mutex_lock(&queue->lock);
    step->pack = pack;
    step->ready = true;
    pthread_cond_broadcast(&queue->changed);

    return true;
}

static void *unpack_ahead(void *argument) {
    struct queue *queue = argument;

    pthread_mutex_lock(&queue->lock);

    do {
        while (!queue->stop && queue->next < queue->plan->count &&
               queue->ahead + queue->steps[queue->next].size > AHEAD_LIMIT)
            pthread_cond_wait(&queue->changed, &queue->lock);
    } while (unpack_next(queue));

    pthread_mutex_unlock(&queue->lock);

    return NULL;
}

static void show_step(const struct plan *plan, size_t i, struct bar *bar) {
    const struct pack_manifest *manifest = &plan->index.entries[plan->steps[i]].manifest;
    const struct installed *old = installed_find(manifest->name);

    if (!old)
        bar_start(bar, 0, false, "(%zu/%zu) installing %s %s", i + 1, plan->count, manifest->name, manifest->version);
    else if (old->manifest.intversion == manifest->intversion)
        bar_start(bar, 0, false, "(%zu/%zu) reinstalling %s %s", i + 1, plan->count, manifest->name,
                  manifest->version);
    else
        bar_start(bar, 0, false, "(%zu/%zu) updating %s %s to %s", i + 1, plan->count, manifest->name,
                  old->manifest.version, manifest->version);
}

static bool apply_all(struct plan *plan) {
    struct queue queue = { .plan = plan, .lock = PTHREAD_MUTEX_INITIALIZER, .changed = PTHREAD_COND_INITIALIZER };
    pthread_t threads[MAX_THREADS];
    size_t threadc = 0, wanted = plan->count > 1 ? processors() : 0;
    bool good = true;

    queue.steps = allocate(plan->count * sizeof(*queue.steps));

    // Folders have no size, as they are read file by file
    for (size_t i = 0; i < plan->count; i++) {
        size_t size = archive_size(&plan->index.entries[plan->steps[i]]);

        queue.steps[i].size = 4 * size;
        queue.steps[i].bar.total = 2 * size;    // unpacking is the first half
    }

    while (threadc < wanted && threadc < MAX_THREADS && start_thread(&threads[threadc], unpack_ahead, &queue))
        threadc++;

    for (size_t i = 0; good && i < plan->count; i++) {
        struct step *step = &queue.steps[i];

        show_step(plan, i, &step->bar);
        pthread_mutex_lock(&queue.lock);

        // It can be too large for the limit, or there are no other threads
        if (queue.next == i)
            unpack_next(&queue);

        while (!step->ready)
            pthread_cond_wait(&queue.changed, &queue.lock);

        pthread_mutex_unlock(&queue.lock);

        good = step->pack && apply(step->pack, plan, &step->bar);
        bar_end(&step->bar, good);
        pack_close(step->pack);
        step->pack = NULL;

        pthread_mutex_lock(&queue.lock);
        queue.ahead -= step->size;
        queue.stop = !good;
        pthread_cond_broadcast(&queue.changed);
        pthread_mutex_unlock(&queue.lock);
    }

    while (threadc)
        pthread_join(threads[--threadc], NULL);

    for (size_t i = 0; i < plan->count; i++)
        pack_close(queue.steps[i].pack);

    free(queue.steps);

    return good;
}

// "Packages (2):", and their names in as many lines as they need
static void show_plan(const struct plan *plan) {
    struct winsize terminal;
    size_t columns = ioctl(1, TIOCGWINSZ, &terminal) || !terminal.ws_col ? 80 : terminal.ws_col, size = 0;
    size_t indent = printf("Packages (%zu):", plan->count), used = indent;
    char text[SIZE_TEXT];

    for (size_t i = 0; i < plan->count; i++) {
        const struct index_entry *entry = &plan->index.entries[plan->steps[i]];
        size_t length = strlen(entry->manifest.name) + strlen(entry->manifest.version) + 3;

        if (used > indent && used + length >= columns)
            used = printf("\n%*s", (int)indent, "") - 1;

        used += printf("  %s %s", entry->manifest.name, entry->manifest.version);
        size += entry->is_remote ? entry->size : 0;
    }

    putchar('\n');

    if (size)
        printf("Download: %s\n", size_text(size, text));

    putchar('\n');
}

// The system can still have much in memory that is not on the disk yet
static void finish(void) {
    if (geteuid()) return;

    if (progress_visible())
        say("Waiting for the disk...");

    sync();
}

static int run(struct plan *plan) {
    if (!plan->count) return 0;

    if (progress_visible())
        show_plan(plan);

    bool good = get_remote(plan) && apply_all(plan);

    good = scripts_run() && good;
    finish();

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
            // This is what -r was for in the past
            if (strchr(names[i], '/'))
                error("%s is no name of a package; to change the system in a directory, use -R", names[i]);
            else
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

        struct bar bar = { 0 };

        bar_start(&bar, 2 * pack->manifest.filec, false, "(%zu/%zu) removing %s %s", i + 1, count, names[i],
                  pack->manifest.version);

        // The contents of a directory before the directory
        for (size_t j = pack->manifest.filec; j-- > 0; bar_add(&bar, 1))
            remove_target(pack, pack->manifest.targets[j]);

        // Again, if the manifest does not name them in that order
        for (size_t j = pack->manifest.filec; j-- > 0; bar_add(&bar, 1)) {
            uint32_t sum;

            if (!installed_checksum(pack, pack->manifest.targets[j], &sum))
                remove_target(pack, pack->manifest.targets[j]);
        }

        bar_end(&bar, true);

        if (!progress_visible())
            printf("removed %s %s\n", names[i], pack->manifest.version);

        scripts_note(&pack->manifest, false);
        installed_forget(names[i]);
    }

    good = scripts_run();
    finish();

    return !good;
}
