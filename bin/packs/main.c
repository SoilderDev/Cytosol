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

static const struct option long_options[] = {
    { "install", no_argument, NULL, 'i' },
    { "remove", no_argument, NULL, 'r' },
    { "update", no_argument, NULL, 'u' },
    { "strap", no_argument, NULL, 's' },
    { "list", no_argument, NULL, 'l' },
    { "available", no_argument, NULL, 'a' },
    { "files", no_argument, NULL, 'F' },
    { "root", required_argument, NULL, 'R' },
    { "packages", required_argument, NULL, 'p' },
    { "offline", no_argument, NULL, 'o' },
    { "force", no_argument, NULL, 'f' },
    { "help", no_argument, NULL, 'h' },
    { NULL, 0, NULL, 0 }
};

#define COMMANDS 7      // the first ones; they can also be written without "--"

static void usage(FILE *out) {
    fputs("Usage: packs COMMAND [OPTIONS]\n"
          "\n"
          "  -i, install PACKAGE...              installs packages, and what they need\n"
          "  -r, remove NAME...                  removes them; changed settings in /etc stay\n"
          "  -u, update                          updates everything\n"
          "      update FOLDER                   updates everything from the packages in a folder\n"
          "      update PACKAGE...               updates only these\n"
          "  -s, strap DIRECTORY [PACKAGE...]    installs packs and these packages as a new system\n"
          "\n"
          "  -l, list                            what is installed\n"
          "  -a, available                       what can be installed\n"
          "  -F, files NAME                      the files of an installed package\n"
          "\n"
          "Packages are looked up by their name in /packages, and then on the internet.\n"
          "A PACKAGE is a name, a folder with a manifest, or an archive of one (.tar, .tar.gz).\n"
          "\n"
          "  -f, --force               replace files that belong to no package, install again,\n"
          "                            and remove what others need\n"
          "  -o, --offline             do not use the internet\n"
          "  -p, --packages FOLDER     look for packages only in this folder\n"
          "  -R, --root DIRECTORY      change the system in this directory, not the running one\n"
          "  -h, --help                this help\n", out);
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
    char *all[argc + 1];        // getopt changes the order
    int option, command = 0;

    memcpy(all, argv, sizeof(all));
    umask(022);

    while ((option = getopt_long(argc, argv, "iruslaFR:p:ofh", long_options, NULL)) != -1) {
        switch (option) {
        case 'R':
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
        case '?': usage(stderr); return 2;
        default:
            if (command && command != option)
                die("only one command at a time; \"packs -h\" shows them");

            command = option;
        }
    }

    argv += optind;
    argc -= optind;

    for (size_t i = 0; !command && argc && i < COMMANDS; i++) {
        if (strcmp(argv[0], long_options[i].name)) continue;

        command = long_options[i].val;
        argv++;
        argc--;
        break;
    }

    config_read(CONFIG_FILE);

    if (command == 'u' || (argc && (command == 'i' || command == 'r')))
        check_rights(root, all);
    else if (command == 's' && argc && !access(argv[0], F_OK))
        check_rights(argv[0], all);

    switch (command) {
    case 'i': if (argc) return command_install(argv, argc); break;
    case 'r': if (argc) return command_remove(argv, argc); break;
    case 'u': return command_update(argv, argc);
    case 's': if (argc) return command_strap(argv[0], argv + 1, argc - 1); break;
    case 'l': if (!argc) return command_list(); break;
    case 'a': if (!argc) return command_available(); break;
    case 'F': if (argc == 1) return command_files(*argv); break;
    }

    usage(stderr);

    return 2;
}
