#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>
#include "packs.h"

// Repositories: folders on a web server with packages, and a file named "index":
//
//   <signature of everything behind this line, in hexadecimal>
//   packs-index 1
//   <name> <version> <intversion> <size> <SHA-512> <file> [what it needs...]
//
// Neither the server nor the network has to be trusted: the key in /etc/packs.conf
// decides whether the index is right, and the index whether a package is.

#define INDEX_LIMIT (4 * 1024 * 1024)

bool read_hex(const char *text, uint8_t *out, size_t size) {
    for (size_t i = 0; i < size * 2; i++) {
        char c = text[i];
        int digit = c >= '0' && c <= '9' ? c - '0' : c >= 'a' && c <= 'f' ? c - 'a' + 10 :
                    c >= 'A' && c <= 'F' ? c - 'A' + 10 : -1;

        if (digit < 0) return false;

        out[i / 2] = i % 2 ? out[i / 2] | digit : digit << 4;
    }

    return true;
}

// What curl says: "curl: (<number>) <reason>", and sometimes advice behind it
static void print_reason(const char *url, FILE *messages) {
    char line[512], *reason = NULL;

    rewind(messages);

    while (!reason && fgets(line, sizeof(line), messages)) {
        line[strcspn(line, "\n")] = 0;
        reason = strncmp(line, "curl: (", 7) ? line : strstr(line, ") ");
    }

    if (reason && reason != line)
        reason += 2;

    error("%s: %s", url, reason && *reason ? reason : "the download has failed");
}

static void show_progress(const char *label, size_t now, size_t size) {
    static size_t shown;

    if (!label || !isatty(1)) return;

    size_t percent = size ? now * 100 / size : 100;

    if (now && percent == shown) return;

    shown = percent;
    printf("\r  %-28s %7zu KB %3zu%%", label, (size + 1023) / 1024, percent);
    fflush(stdout);
}

// Downloads into memory, but never more than `limit`
static uint8_t *download(const char *url, size_t limit, size_t *size, const char *label) {
    FILE *messages = tmpfile();
    size_t space = label ? limit + 1 : 65536, used = 0;
    uint8_t *data = resize(NULL, space + 1);
    int ends[2], status;
    ssize_t count;

    if (!messages || pipe2(ends, O_CLOEXEC))
        die("cannot start curl: %s", strerror(errno));

    fflush(stdout);

    pid_t child = fork();

    if (child < 0)
        die("cannot start curl: %s", strerror(errno));

    if (!child) {
        dup2(open("/dev/null", O_RDONLY), 0);
        dup2(ends[1], 1);
        dup2(fileno(messages), 2);
        execlp("curl", "curl", "-qfsSL", "--connect-timeout", "20", "--speed-limit", "1", "--speed-time", "20",
               "--", url, (char *)NULL);
        fprintf(stderr, "curl is needed for this: %s\n", strerror(errno));
        _exit(127);
    }

    close(ends[1]);
    show_progress(label, 0, limit);

    while ((count = read(ends[0], data + used, space - used)) > 0 || (count < 0 && errno == EINTR)) {
        if (count < 0) continue;

        used += count;

        if (used > limit) break;

        show_progress(label, used, limit);

        if (used == space)
            data = resize(data, (space *= 2) + 1);
    }

    // If it is still busy, there is too much
    close(ends[0]);

    while (waitpid(child, &status, 0) < 0 && errno == EINTR);

    if (label && isatty(1))
        putchar('\n');

    if (used > limit) {
        error("%s: this is larger than it should be", url);
    } else if (!WIFEXITED(status) || WEXITSTATUS(status)) {
        print_reason(url, messages);
    } else {
        fclose(messages);
        data[used] = 0;
        *size = used;
        return data;
    }

    fclose(messages);
    free(data);

    return NULL;
}

static bool is_plain(const char *name) {
    return *name && *name != '.' && !strpbrk(name, "/?#%\\");
}

static bool parse_line(struct pack_index *index, const char *url, char *line) {
    struct index_entry entry = { .is_remote = true };
    char *words[6], *save, *word = strtok_r(line, " ", &save);
    size_t count = 0;

    for (; word && count < 6; word = strtok_r(NULL, " ", &save))
        words[count++] = word;

    if (count < 6 || strlen(words[4]) != 2 * HASH_SIZE || !read_hex(words[4], entry.hash, HASH_SIZE) ||
        !is_plain(words[5]))
        return false;

    char *end, *text = resize(NULL, strlen(words[0]) + strlen(words[1]) + strlen(words[2]) + 64);
    long long size = strtoll(words[3], &end, 10);

    // The same rules as for other manifests
    sprintf(text, "name=%s\nversion=%s\nintversion=%s\n", words[0], words[1], words[2]);

    bool good = !*end && size > 0 && size <= 0x7FFFFFFF && manifest_parse(&entry.manifest, text, url);

    free(text);

    if (!good) return false;

    for (; word; word = strtok_r(NULL, " ", &save))
        add_text(&entry.manifest.depends, &entry.manifest.dependc, word);

    entry.size = size;
    entry.path = join(url, words[5]);
    index->entries = resize(index->entries, (index->count + 1) * sizeof(entry));
    index->entries[index->count++] = entry;

    return true;
}

static bool add_repository(struct pack_index *index, const struct repository *repository) {
    uint8_t signature[SIGNATURE_SIZE];
    char *url = join(repository->url, "index"), *save;
    size_t size, start = 2 * SIGNATURE_SIZE + 1;
    char *text = (char *)download(url, INDEX_LIMIT, &size, NULL);
    bool good = text;

    if (good && (size < start || text[start - 1] != '\n' || !read_hex(text, signature, SIGNATURE_SIZE))) {
        error("%s: this is no list of packages", url);
        good = false;
    } else if (good && !signature_check(signature, repository->key, (uint8_t *)text + start, size - start)) {
        error("%s: the signature is wrong, so nothing from there is used", url);
        good = false;
    }

    char *line = good ? strtok_r(text + start, "\n", &save) : NULL;

    if (good && (!line || strcmp(line, "packs-index 1"))) {
        error("%s: this needs a newer version of packs", url);
        good = false;
    }

    while (good && (line = strtok_r(NULL, "\n", &save))) {
        good = parse_line(index, repository->url, line);

        if (!good)
            error("%s: there is a wrong line in it", url);
    }

    free(text);
    free(url);

    return good;
}

bool remote_enabled(void) {
    return config.repositoryc && !options.offline && !options.package_path;
}

bool remote_add(struct pack_index *index) {
    bool good = true;

    for (size_t i = 0; remote_enabled() && i < config.repositoryc; i++)
        good = add_repository(index, &config.repositories[i]) && good;

    return good;
}

bool remote_get(struct index_entry *entry) {
    char label[600];
    uint8_t hash[HASH_SIZE];
    size_t size = 0;

    snprintf(label, sizeof(label), "%s %s", entry->manifest.name, entry->manifest.version);
    entry->data = download(entry->path, entry->size, &size, label);

    if (!entry->data) return false;

    sha512(entry->data, size, hash);

    if (size != entry->size || memcmp(hash, entry->hash, HASH_SIZE)) {
        error("%s: this is not the file that the list of packages describes", entry->path);
        return false;
    }

    // The list does not have the names of the files
    struct pack *pack = pack_open(entry);

    if (!pack) return false;

    bool same = !strcmp(pack->manifest.name, entry->manifest.name) &&
                pack->manifest.intversion == entry->manifest.intversion;

    if (same) {
        manifest_free(&entry->manifest);
        entry->manifest = pack->manifest;
        memset(&pack->manifest, 0, sizeof(pack->manifest));
    } else {
        error("%s: this is another package than the list says", entry->path);
    }

    pack_close(pack);

    return same;
}
