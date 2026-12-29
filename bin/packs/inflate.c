#include <stdlib.h>
#include <string.h>
#include "packs.h"

// Unpacking of gzip files (RFC 1951 and 1952)

#define MAX_BITS 15
#define FAST_BITS 10        // codes up to this length are found in one step

struct stream
{
    const uint8_t *in, *end;
    uint64_t bits;          // that were read ahead, the next one is the lowest
    int bitc;

    uint8_t *out;
    size_t size, capacity, limit;
    bool failed;
};

// How many codes there are of each length, and their symbols in the order of the codes
struct codes
{
    uint16_t count[MAX_BITS + 1];
    uint16_t symbol[288];
    uint16_t fast[1 << FAST_BITS];      // for the next bits: the symbol * 16 + how many of them it needs, or 0
};

static void fill(struct stream *s) {
    while (s->bitc <= 56 && s->in < s->end) {
        s->bits |= (uint64_t)*s->in++ << s->bitc;
        s->bitc += 8;
    }
}

static uint32_t take(struct stream *s, int count) {
    if (s->bitc < count) {
        fill(s);

        if (s->bitc < count) {
            s->failed = true;
            return 0;
        }
    }

    uint32_t result = s->bits & ((1U << count) - 1);

    s->bits >>= count;
    s->bitc -= count;

    return result;
}

// Goes on with the next whole byte, and gives those back that were read ahead
static void align(struct stream *s) {
    s->in -= s->bitc / 8;
    s->bits = s->bitc = 0;
}

static bool full(const struct stream *s) {
    return s->limit && s->size >= s->limit;
}

static void reserve(struct stream *s, size_t more) {
    if (s->size + more <= s->capacity) return;

    s->capacity = (s->size + more) * 2;
    s->out = resize(s->out, s->capacity);
}

static bool make_codes(struct codes *codes, const uint8_t *lengths, int count) {
    uint16_t start[MAX_BITS + 2] = { 0 }, code[MAX_BITS + 2] = { 0 };
    int left = 1;

    memset(codes, 0, sizeof(*codes));

    for (int i = 0; i < count; i++)
        codes->count[lengths[i]]++;

    codes->count[0] = 0;

    for (int length = 1; length <= MAX_BITS; length++) {
        left = left * 2 - codes->count[length];

        if (left < 0) return false;

        start[length + 1] = start[length] + codes->count[length];
        code[length + 1] = (code[length] + codes->count[length]) << 1;
    }

    for (int i = 0; i < count; i++) {
        int length = lengths[i], reversed = 0;

        if (!length) continue;

        codes->symbol[start[length]++] = i;

        // The first bit of a code is the highest one, but the first of the stream the lowest
        for (int bit = 0, own = code[length]++; bit < length; bit++)
            reversed |= (own >> bit & 1) << (length - 1 - bit);

        for (int next = reversed; length <= FAST_BITS && next < 1 << FAST_BITS; next += 1 << length)
            codes->fast[next] = i << 4 | length;
    }

    return true;
}

static int next_symbol(struct stream *s, const struct codes *codes) {
    int code = 0, first = 0, index = 0;

    if (s->bitc < MAX_BITS)
        fill(s);

    int fast = codes->fast[s->bits & ((1 << FAST_BITS) - 1)], needed = fast & 15;

    if (fast && needed <= s->bitc) {
        s->bits >>= needed;
        s->bitc -= needed;

        return fast >> 4;
    }

    for (int length = 1; length <= MAX_BITS; length++) {
        code |= take(s, 1);

        int count = codes->count[length];

        if (s->failed) return -1;
        if (code - first < count) return codes->symbol[index + code - first];

        index += count;
        first = (first + count) << 1;
        code <<= 1;
    }

    s->failed = true;

    return -1;
}

static void unpack_block(struct stream *s, const struct codes *literals, const struct codes *distances) {
    static const uint16_t length_base[] = { 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59,
                                            67, 83, 99, 115, 131, 163, 195, 227, 258 };
    static const uint8_t length_bits[] = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4,
                                           5, 5, 5, 5, 0 };
    static const uint16_t distance_base[] = { 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513,
                                              769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577 };

    while (!s->failed && !full(s)) {
        int symbol = next_symbol(s, literals);

        if (symbol < 0 || symbol == 256) return;

        reserve(s, 258);

        if (symbol < 256) {
            s->out[s->size++] = symbol;
            continue;
        }

        if ((symbol -= 257) > 28) break;

        size_t length = length_base[symbol] + take(s, length_bits[symbol]);
        int code = next_symbol(s, distances);

        if (code < 0 || code > 29) break;

        size_t distance = distance_base[code] + take(s, code < 2 ? 0 : code / 2 - 1);

        if (distance > s->size) break;

        if (distance >= length) {
            memcpy(s->out + s->size, s->out + s->size - distance, length);
            s->size += length;
            continue;
        }

        // Both parts overlap
        for (; length; length--, s->size++)
            s->out[s->size] = s->out[s->size - distance];
    }

    if (!full(s))
        s->failed = true;
}

static void unpack_stored(struct stream *s) {
    align(s);

    if (s->end - s->in < 4) {
        s->failed = true;
        return;
    }

    size_t length = s->in[0] | s->in[1] << 8, check = s->in[2] | s->in[3] << 8;

    s->in += 4;

    if (length != (~check & 0xFFFF) || (size_t)(s->end - s->in) < length) {
        s->failed = true;
        return;
    }

    reserve(s, length);
    memcpy(s->out + s->size, s->in, length);
    s->size += length;
    s->in += length;
}

static void unpack_fixed(struct stream *s) {
    struct codes literals, distances;
    uint8_t lengths[288];

    for (int i = 0; i < 288; i++)
        lengths[i] = i < 144 ? 8 : i < 256 ? 9 : i < 280 ? 7 : 8;

    make_codes(&literals, lengths, 288);
    memset(lengths, 5, 30);
    make_codes(&distances, lengths, 30);
    unpack_block(s, &literals, &distances);
}

static void unpack_dynamic(struct stream *s) {
    static const uint8_t order[] = { 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 };
    struct codes literals, distances;
    uint8_t lengths[320] = { 0 };
    int literalc = take(s, 5) + 257, distancec = take(s, 5) + 1, orderc = take(s, 4) + 4;

    for (int i = 0; i < orderc; i++)
        lengths[order[i]] = take(s, 3);

    if (s->failed || literalc > 286 || distancec > 30 || !make_codes(&literals, lengths, 19)) {
        s->failed = true;
        return;
    }

    memset(lengths, 0, sizeof(lengths));

    for (int i = 0; i < literalc + distancec;) {
        int symbol = next_symbol(s, &literals), value = 0, repeat = 1;

        if (symbol < 0) return;

        if (symbol < 16) {
            value = symbol;
        } else if (symbol == 16) {
            if (!i) break;

            value = lengths[i - 1];
            repeat = 3 + take(s, 2);
        } else {
            repeat = symbol == 17 ? 3 + take(s, 3) : 11 + take(s, 7);
        }

        if (i + repeat > literalc + distancec) {
            s->failed = true;
            return;
        }

        while (repeat--)
            lengths[i++] = value;
    }

    // Without the code for the end, it would never stop
    if (!lengths[256] || !make_codes(&literals, lengths, literalc) ||
        !make_codes(&distances, lengths + literalc, distancec))
        s->failed = true;
    else
        unpack_block(s, &literals, &distances);
}

static const uint8_t *skip_header(const uint8_t *in, const uint8_t *end) {
    if (end - in < 18 || in[0] != 0x1F || in[1] != 0x8B || in[2] != 8) return NULL;

    int flags = in[3];

    in += 10;

    if (flags & 4) {
        size_t length = in[0] | in[1] << 8;

        if ((size_t)(end - in) < length + 2) return NULL;

        in += length + 2;
    }

    // The name and a comment
    for (int bit = 8; bit <= 16; bit *= 2) {
        if (!(flags & bit)) continue;

        in = memchr(in, 0, end - in);

        if (!in) return NULL;

        in++;
    }

    if (flags & 2)
        in += 2;

    return in < end ? in : NULL;
}

uint8_t *gunzip(const uint8_t *data, size_t size, size_t limit, size_t *result, bool *complete, struct bar *bar) {
    struct stream s = { .in = skip_header(data, data + size), .end = data + size, .limit = limit };
    bool last = false;

    if (!s.in) return NULL;

    // The last four bytes tell the size, but do not have to be right
    if (!limit) {
        const uint8_t *in = s.end - 4;
        size_t hint = in[0] | in[1] << 8 | in[2] << 16 | (size_t)in[3] << 24;

        reserve(&s, (hint < size * 8 ? hint : size * 8) / 2 + 512);
    }

    while (!last && !s.failed && !full(&s)) {
        const uint8_t *before = s.in;

        last = take(&s, 1);

        switch (take(&s, 2)) {
        case 0: unpack_stored(&s); break;
        case 1: unpack_fixed(&s); break;
        case 2: unpack_dynamic(&s); break;
        default: s.failed = true;
        }

        bar_add(bar, s.in - before);
    }

    *complete = !full(&s);

    if (!s.failed && *complete) {
        align(&s);

        const uint8_t *in = s.in;

        s.failed = s.end - in < 8 ||
                   (in[0] | in[1] << 8 | in[2] << 16 | (uint32_t)in[3] << 24) != crc32(s.out, s.size);
    }

    if (s.failed) {
        free(s.out);
        return NULL;
    }

    reserve(&s, 1);
    s.out[s.size] = 0;
    *result = s.size;

    return s.out;
}
