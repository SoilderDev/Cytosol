#ifndef _PACKS_H
#define _PACKS_H

#include <pthread.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/types.h>

#define HASH_SIZE 64
#define KEY_SIZE 32
#define SIGNATURE_SIZE 64
#define MAX_THREADS 16
#define SIZE_TEXT 32

struct repository
{
    char *url;
    uint8_t key[KEY_SIZE];          // which its list of packages has to be signed with
};

struct packs_config
{
    char installed_path[4096];      // what is installed; inside of the root directory
    char package_path[4096];        // where packages are found by their name
    struct repository *repositories;    // and where else, on the internet
    size_t repositoryc;
};

// Finds texts quickly. They still belong to whoever has added them.
struct table
{
    struct slot
    {
        const char *text;
        size_t number;
    } *slots;
    size_t space, count;
};

struct pack_manifest
{
    char name[255];
    char version[255];
    int  intversion;

    char **depends;                 // names of other packages
    size_t dependc;

    char **files;                   // where they are in the package
    char **targets;                 // and where they belong
    size_t filec;
    struct table by_target;         // numbers of the files
};

// A file, directory or symbolic link in a package
struct pack_item
{
    mode_t mode;
    const uint8_t *data;            // of a file; or the target of a link, with a zero at the end
    size_t size;
    void *owned;                    // memory that belongs to it, or NULL
};

// How far a package is, shown as a line in the terminal
struct bar
{
    char label[600];
    size_t done, total;             // in bytes, or whatever is counted
    bool is_download, finished;
    double start;
};

struct archive_entry
{
    char *name;
    mode_t mode;
    const uint8_t *data;
    size_t size;
};

// A package that has been opened: a folder or an archive
struct pack
{
    char *path;
    struct pack_manifest manifest;

    bool is_archive;
    uint8_t *contents;              // of the archive, unpacked
    struct archive_entry *entries;
    size_t entryc;
    struct table by_name;
};

// The packages in a folder, without their contents
struct pack_index
{
    struct index_entry
    {
        char *path;                 // or its address
        struct pack_manifest manifest;

        bool is_remote;             // then the manifest has no files until it is downloaded
        uint8_t hash[HASH_SIZE];
        uint8_t *data;
        size_t size;
    } *entries;
    size_t count;
};

struct options
{
    bool force;
    bool offline;
    const char *package_path;       // instead of the one of the configuration
};

extern struct packs_config config;
extern struct options options;
extern const char *root;            // the directory of the system to change, "" for this one

// util.c
void die(const char *format, ...) __attribute__((noreturn, format(printf, 1, 2)));
void error(const char *format, ...) __attribute__((format(printf, 1, 2)));
void *allocate(size_t size);
void *resize(void *memory, size_t size);
char *copy_text(const char *text);
char *join(const char *a, const char *b);           // a/b
void add_text(char ***list, size_t *count, const char *text);
bool contains(char **list, size_t count, const char *text);
void table_add(struct table *table, const char *text, size_t number);   // replaces the number of the same text
size_t table_find(const struct table *table, const char *text);         // or SIZE_MAX
void table_free(struct table *table);
size_t processors(void);
bool start_thread(pthread_t *thread, void *(*function)(void *), void *argument);
// Calls the function for each number below `count`, in several threads, and waits for all
void parallel(size_t count, size_t threads, void (*function)(void *context, size_t number), void *context);
uint8_t *read_file(const char *path, size_t limit, size_t *size);   // with a zero behind it, or NULL; 0: all of it
uint32_t crc32(const void *data, size_t size);
void config_read(const char *path);

// progress.c: all of it can be used by several threads
bool progress_visible(void);        // whether there is a terminal
void progress_hold(void);           // makes room for a message
void progress_release(void);
void say(const char *format, ...) __attribute__((format(printf, 1, 2)));    // a line on stdout
const char *size_text(double size, char out[SIZE_TEXT]);
void bar_start(struct bar *bar, size_t total, bool is_download, const char *format, ...)
    __attribute__((format(printf, 4, 5)));  // shows it; 0: `total` is known already
void bar_add(struct bar *bar, size_t amount);       // the bar can be NULL
void bar_second_half(struct bar *bar, size_t total);    // begins to count again, from the middle
void bar_end(struct bar *bar, bool good);           // removes it, or leaves the full one there

// inflate.c: unpacks gzip. With a limit, it may stop when it has that much.
uint8_t *gunzip(const uint8_t *data, size_t size, size_t limit, size_t *result, bool *complete, struct bar *bar);

// manifest.c
bool manifest_parse(struct pack_manifest *manifest, char *text, const char *origin);
bool manifest_write(const struct pack_manifest *manifest, const char *path);
void manifest_free(struct pack_manifest *manifest);
bool has_target(const struct pack_manifest *manifest, const char *target);

// pack.c
bool is_pack(const char *path);
struct pack *pack_open(const struct index_entry *entry, struct bar *bar);    // counts the bytes of the archive
struct pack *pack_peek(const struct index_entry *entry);    // may leave out what is behind the manifest
void pack_close(struct pack *pack);
bool pack_read(struct pack *pack, const char *name, struct pack_item *item);
void item_free(struct pack_item *item);
bool index_pack(struct pack_index *index, const char *path);
void index_add(struct pack_index *index, const char *folder);
const struct index_entry *index_find(const struct pack_index *index, const char *name);     // the newest

// signature.c
void sha512(const uint8_t *data, size_t size, uint8_t hash[HASH_SIZE]);
bool signature_check(const uint8_t signature[SIGNATURE_SIZE], const uint8_t key[KEY_SIZE],
                     const uint8_t *data, size_t size);

// remote.c: packages on the internet
bool read_hex(const char *text, uint8_t *out, size_t size);
bool remote_enabled(void);
bool remote_add(struct pack_index *index);          // all that there are; false if a repository fails
bool remote_get(struct index_entry **entries, size_t count);    // downloads and checks them

// root.c: paths of the system that is changed. Links in it cannot lead out of it.
bool root_path(const char *path, bool create, char *out, size_t size);
bool root_write(const char *path, const struct pack_item *item, bool fresh, struct bar *bar);
void root_remove(const char *path);

// installed.c
struct installed
{
    struct pack_manifest manifest;
    char **checksums;               // "crc path" of files in /etc, as they were in the package
    size_t checksumc;
};

extern struct installed *installed;
extern size_t installedc;

void installed_open(bool change);
struct installed *installed_find(const char *name);
struct installed *installed_owner(const char *target);      // of a file, not of a directory
bool installed_checksum(const struct installed *pack, const char *target, uint32_t *sum);
bool installed_save(struct installed *pack);     // takes it over
void installed_forget(const char *name);

// scripts.c
void scripts_note(const struct pack_manifest *manifest, bool is_installed);     // whose files have changed
bool scripts_run(void);

// install.c
int command_install(char **names, size_t count);
int command_update(char **names, size_t count);
int command_remove(char **names, size_t count);
int command_strap(const char *directory, char **names, size_t count);

#endif // _PACKS_H
