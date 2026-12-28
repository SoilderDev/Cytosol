#ifndef _PACKS_H
#define _PACKS_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/types.h>

#define HASH_SIZE 64
#define KEY_SIZE 32
#define SIGNATURE_SIZE 64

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
};

// A file, directory or symbolic link in a package
struct pack_item
{
    mode_t mode;
    const uint8_t *data;            // of a file; or the target of a link, with a zero at the end
    size_t size;
    void *owned;                    // memory that belongs to it, or NULL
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
uint8_t *read_file(const char *path, size_t *size); // with a zero behind it, or NULL
uint32_t crc32(const void *data, size_t size);
void config_read(const char *path);

// inflate.c: unpacks gzip. With a limit, it may stop when it has that much.
uint8_t *gunzip(const uint8_t *data, size_t size, size_t limit, size_t *result, bool *complete);

// manifest.c
bool manifest_parse(struct pack_manifest *manifest, char *text, const char *origin);
bool manifest_write(const struct pack_manifest *manifest, const char *path);
void manifest_free(struct pack_manifest *manifest);

// pack.c
bool is_pack(const char *path);
struct pack *pack_open(const struct index_entry *entry);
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
bool remote_get(struct index_entry *entry);         // downloads and checks one

// root.c: paths of the system that is changed. Links in it cannot lead out of it.
bool root_path(const char *path, bool create, char *out, size_t size);
bool root_write(const char *path, const struct pack_item *item, bool fresh);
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

// install.c
int command_install(char **names, size_t count);
int command_update(char **names, size_t count);
int command_remove(char **names, size_t count);
int command_strap(const char *directory, char **names, size_t count);

#endif // _PACKS_H
