#include <dirent.h>
#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>
#include "packs.h"

// Packages can have scripts, as their files alone are not always enough:
//
//   /usr/share/packs/setup/NAME      runs after the package NAME was installed or updated, for
//                                    example to add a user
//   /usr/share/packs/hooks/NAME      runs once after files below certain directories have
//                                    changed. They are in its second line: "# after: /a/b /c"
//
// They run in the system that is changed, after all packages are there.
#define SETUP_PATH "/usr/share/packs/setup"
#define HOOKS_PATH "/usr/share/packs/hooks"

static char **changed_names, **changed_files;
static size_t changed_namec, changed_filec;

void scripts_note(const struct pack_manifest *manifest, bool is_installed) {
    if (is_installed)
        add_text(&changed_names, &changed_namec, manifest->name);

    for (size_t i = 0; i < manifest->filec; i++)
        add_text(&changed_files, &changed_filec, manifest->targets[i]);
}

static bool is_changed(const char *directory) {
    size_t length = strlen(directory);

    for (size_t i = 0; i < changed_filec; i++) {
        const char *file = changed_files[i];

        if (!strncmp(file, directory, length) && (!file[length] || file[length] == '/')) return true;
    }

    return false;
}

static bool run_script(const char *path) {
    // The script, or one of its programs, would write over the lines of the progress
    fflush(stdout);

    pid_t pid = fork();

    if (!pid) {
        if (*root && (chroot(root) || chdir("/"))) {
            error("%s: %s", root, strerror(errno));
            _exit(1);
        }

        setenv("PATH", "/bin", 1);
        execl("/bin/sh", "sh", path, (char *)NULL);
        error("/bin/sh: %s", strerror(errno));
        _exit(1);
    }

    int status = 1;

    while (pid > 0 && waitpid(pid, &status, 0) < 0 && errno == EINTR)
        ;

    if (status)
        error("%s%s failed", root, path);

    return !status;
}

static bool is_wanted(const char *path) {
    char real[PATH_MAX], *save;
    size_t size;

    if (!root_path(path, false, real, sizeof(real))) return false;

    char *text = (char *)read_file(real, 0, &size), *line = text ? strstr(text, "\n# after:") : NULL;
    bool wanted = false;

    if (line) {
        line += 9;
        line[strcspn(line, "\n")] = 0;

        for (char *word = strtok_r(line, " ", &save); word && !wanted; word = strtok_r(NULL, " ", &save))
            wanted = is_changed(word);
    }

    free(text);

    return wanted;
}

static int by_name(const void *a, const void *b) {
    return strcmp(*(char *const *)a, *(char *const *)b);
}

bool scripts_run(void) {
    char real[PATH_MAX], **paths = NULL;
    size_t count = 0;
    bool good = true;
    struct dirent *entry;
    DIR *folder = root_path(HOOKS_PATH, false, real, sizeof(real)) ? opendir(real) : NULL;

    // First users and the like, which the others can need
    for (size_t i = 0; i < changed_namec; i++) {
        char *path = join(SETUP_PATH, changed_names[i]);

        if (root_path(path, false, real, sizeof(real)) && !access(real, F_OK))
            add_text(&paths, &count, path);

        free(path);
    }

    size_t setups = count;

    while (folder && (entry = readdir(folder))) {
        char *path = join(HOOKS_PATH, entry->d_name);

        if (*entry->d_name != '.' && is_wanted(path))
            add_text(&paths, &count, path);

        free(path);
    }

    if (folder)
        closedir(folder);

    if (count > setups)
        qsort(paths + setups, count - setups, sizeof(*paths), by_name);

    if (count && geteuid()) {
        error("note: only root can run the scripts of packages: %s%s", paths[0], count > 1 ? " and others" : "");
        return true;
    }

    if (count && progress_visible())
        say("Setting up...");

    for (size_t i = 0; i < count; i++)
        good = run_script(paths[i]) && good;

    return good;
}
