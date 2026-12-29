#include <errno.h>
#include <getopt.h>
#include <sys/stat.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "packs.h"

#ifndef CONFIG_FILE
#define CONFIG_FILE "/etc/packs.conf"
#endif

struct packs_config config;
struct options options;
const char *root = "";

static void usage(FILE *out) {
    fputs("Usage: packs [OPTIONS] COMMAND\n"
          "\n"
          "  install PACKAGE...              installs packages, and what they need\n"
          "  remove NAME...                  removes them; changed settings in /etc stay\n"
          "  update                          updates everything\n"
          "  update FOLDER                   updates everything from the packages in a folder\n"
          "  update PACKAGE...               updates only these\n"
          "  strap DIRECTORY [PACKAGE...]    installs packs and these packages as a new system\n"
          "\n"
          "  list                            what is installed\n"
          "  available                       what can be installed\n"
          "  files NAME                      the files of an installed package\n"
          "\n"
          "Packages are looked up by their name in /packages, and then on the internet.\n"
          "A PACKAGE is a name, a folder with a manifest, or an archive of one (.tar, .tar.gz).\n"
          "\n"
          "  -r DIRECTORY    change the system in this directory instead of the running one\n"
          "  -p FOLDER       look for packages only in this folder\n"
          "  -o              offline: do not use the internet\n"
          "  -f              replace files that belong to no package, install again, and\n"
          "                  remove what others need\n"
          "  -h              this help\n", out);
}

// Better now than with the first file that cannot be written. A directory for another system
// can belong to a user.
static void check_rights(const char *directory, char **argv) {
    if (!geteuid() || (*directory && !access(directory, W_OK))) return;

    fputs("packs: only root may change ", stderr);
    fputs(*directory ? directory : "the system", stderr);
    fputs(access("/bin/sudo", X_OK) ? ". Log in as root for this.\n" : ". Try it with sudo:\n  sudo packs", stderr);

    for (size_t i = 1; !access("/bin/sudo", X_OK) && argv[i]; i++)
        fprintf(stderr, " %s", argv[i]);

    if (!access("/bin/sudo", X_OK))
        fputc('\n', stderr);

    exit(1);
}

static int command_list(void) {
    installed_open(false);

    for (size_t i = 0; i < installedc; i++)
        printf("%-14s %s\n", installed[i].manifest.name, installed[i].manifest.version);

    return 0;
}

static int by_name(const void *a, const void *b) {
    return strcmp(((const struct index_entry *)a)->manifest.name, ((const struct index_entry *)b)->manifest.name);
}

static int command_available(void) {
    const char *folder = options.package_path ? options.package_path : config.package_path;
    struct pack_index index = { 0 };

    installed_open(false);
    index_add(&index, folder);

    bool complete = remote_add(&index);

    if (!index.count) {
        if (complete)
            error("there are no packages in %s", folder);

        return 1;
    }

    qsort(index.entries, index.count, sizeof(*index.entries), by_name);

    for (size_t i = 0; i < index.count; i++) {
        const struct pack_manifest *manifest = &index.entries[i].manifest;
        const struct installed *old = installed_find(manifest->name);

        // The same package can be in several places
        if (index_find(&index, manifest->name) != &index.entries[i]) continue;

        printf("%-14s %-14s %s%s\n", manifest->name, manifest->version, !old ? "" : "installed",
               old && old->manifest.intversion < manifest->intversion ? ", older" : "");
    }

    return !complete;
}

static int command_files(const char *name) {
    installed_open(false);

    const struct installed *pack = installed_find(name);

    if (!pack)
        die("%s is not installed", name);

    for (size_t i = 0; i < pack->manifest.filec; i++)
        puts(pack->manifest.targets[i]);

    return 0;
}

int main(int argc, char **argv) {
    char **all = argv;
    int option;

    umask(022);

    while ((option = getopt(argc, argv, "r:p:ofh")) != -1) {
        switch (option) {
        case 'r':
            root = realpath(optarg, NULL);

            if (!root)
                die("%s: %s", optarg, strerror(errno));
            if (!strcmp(root, "/"))
                root = "";
            break;
        case 'p': options.package_path = optarg; break;
        case 'o': options.offline = true; break;
        case 'f': options.force = true; break;
        case 'h': usage(stdout); return 0;
        default: usage(stderr); return 2;
        }
    }

    argv += optind;
    argc -= optind;
    config_read(CONFIG_FILE);

    const char *command = argc ? *argv++ : "";

    argc--;

    bool changes = !strcmp(command, "update") || (argc > 0 && (!strcmp(command, "install") ||
                   !strcmp(command, "remove")));

    if (changes)
        check_rights(root, all);
    else if (!strcmp(command, "strap") && argc > 0 && !access(argv[0], F_OK))
        check_rights(argv[0], all);

    if (!strcmp(command, "install") && argc > 0) return command_install(argv, argc);
    if (!strcmp(command, "remove") && argc > 0) return command_remove(argv, argc);
    if (!strcmp(command, "update")) return command_update(argv, argc);
    if (!strcmp(command, "strap") && argc > 0) return command_strap(argv[0], argv + 1, argc - 1);
    if (!strcmp(command, "list") && !argc) return command_list();
    if (!strcmp(command, "available") && !argc) return command_available();
    if (!strcmp(command, "files") && argc == 1) return command_files(*argv);

    usage(stderr);

    return 2;
}
