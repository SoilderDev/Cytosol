// The few functions of libelf that Mesa needs, to read programs for CUDA from memory. This
// saves porting the whole library. Everything is checked against the size of the file.

#ifndef _LIBELF_H
#define _LIBELF_H

#include <elf.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

typedef struct { void* d_buf; size_t d_size; } Elf_Data;
typedef struct Elf_Scn { Elf64_Shdr* header; Elf_Data data; } Elf_Scn;
typedef struct Elf { char* image; size_t size, count; Elf_Scn* sections; } Elf;
typedef enum { ELF_K_NONE, ELF_K_ELF = 3 } Elf_Kind;

static inline unsigned elf_version(unsigned version) { return version == EV_CURRENT ? EV_CURRENT : EV_NONE; }
static inline int elf_errno(void) { return 0; }
static inline const char* elf_errmsg(int error) { (void)error; return "damaged file"; }

static inline void elf_end(Elf* elf) {
    if (elf)
        free(elf->sections);

    free(elf);
}

// Only files for this machine's order of bytes, with 64 bits
static inline Elf* elf_memory(char* image, size_t size) {
    const Elf64_Ehdr* header = (const Elf64_Ehdr*)image;
    Elf* elf = calloc(1, sizeof(*elf));

    if (!elf) return NULL;
    if (size < sizeof(*header) || memcmp(image, ELFMAG, SELFMAG) || header->e_ident[EI_CLASS] != ELFCLASS64 ||
        header->e_ident[EI_DATA] != ELFDATA2LSB || header->e_shoff > size || header->e_shoff % 8 ||
        (header->e_shnum && header->e_shentsize != sizeof(Elf64_Shdr)) ||
        header->e_shnum > (size - header->e_shoff) / sizeof(Elf64_Shdr))
        return elf;

    elf->sections = calloc(header->e_shnum + 1, sizeof(*elf->sections));

    if (!elf->sections) return elf;

    elf->image = image;
    elf->size = size;
    elf->count = header->e_shnum;

    for (size_t i = 0; i < elf->count; i++) {
        Elf64_Shdr* section = (Elf64_Shdr*)(image + header->e_shoff) + i;

        elf->sections[i].header = section;

        if (section->sh_type != SHT_NOBITS && section->sh_offset <= size && section->sh_size <= size - section->sh_offset)
            elf->sections[i].data = (Elf_Data) { image + section->sh_offset, section->sh_size };
    }

    return elf;
}

static inline Elf_Kind elf_kind(Elf* elf) { return elf && elf->image ? ELF_K_ELF : ELF_K_NONE; }
static inline Elf64_Ehdr* elf64_getehdr(Elf* elf) { return (Elf64_Ehdr*)elf->image; }
static inline Elf64_Shdr* elf64_getshdr(Elf_Scn* section) { return section ? section->header : NULL; }
static inline Elf_Scn* elf_getscn(Elf* elf, size_t index) { return index < elf->count ? &elf->sections[index] : NULL; }

static inline Elf_Scn* elf_nextscn(Elf* elf, Elf_Scn* section) {
    return elf_getscn(elf, section ? (size_t)(section - elf->sections) + 1 : 1);
}

static inline Elf_Data* elf_getdata(Elf_Scn* section, Elf_Data* last) {
    return section && section->data.d_buf && !last ? &section->data : NULL;
}

static inline int elf_getshdrstrndx(Elf* elf, size_t* index) {
    *index = elf64_getehdr(elf)->e_shstrndx;

    return *index < elf->count ? 0 : -1;
}

static inline char* elf_strptr(Elf* elf, size_t index, size_t offset) {
    Elf_Data* data = elf_getdata(elf_getscn(elf, index), NULL);

    if (!data || offset >= data->d_size || !memchr((char*)data->d_buf + offset, 0, data->d_size - offset)) return NULL;

    return (char*)data->d_buf + offset;
}

#endif // _LIBELF_H
