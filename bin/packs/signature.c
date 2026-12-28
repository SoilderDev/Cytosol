#include <stdlib.h>
#include <string.h>
#include "packs.h"

// SHA-512, and checking Ed25519 signatures (RFC 8032). The arithmetic follows TweetNaCl,
// which is in the public domain. Nothing here is secret, so it need not take the same time.

typedef int64_t field[16];      // a number modulo 2^255 - 19, in 16 digits of 16 bits

// SHA-512 ---------------------------------------------------------------------

static const uint64_t round_keys[80] = {
    0x428a2f98d728ae22, 0x7137449123ef65cd, 0xb5c0fbcfec4d3b2f, 0xe9b5dba58189dbbc, 0x3956c25bf348b538,
    0x59f111f1b605d019, 0x923f82a4af194f9b, 0xab1c5ed5da6d8118, 0xd807aa98a3030242, 0x12835b0145706fbe,
    0x243185be4ee4b28c, 0x550c7dc3d5ffb4e2, 0x72be5d74f27b896f, 0x80deb1fe3b1696b1, 0x9bdc06a725c71235,
    0xc19bf174cf692694, 0xe49b69c19ef14ad2, 0xefbe4786384f25e3, 0x0fc19dc68b8cd5b5, 0x240ca1cc77ac9c65,
    0x2de92c6f592b0275, 0x4a7484aa6ea6e483, 0x5cb0a9dcbd41fbd4, 0x76f988da831153b5, 0x983e5152ee66dfab,
    0xa831c66d2db43210, 0xb00327c898fb213f, 0xbf597fc7beef0ee4, 0xc6e00bf33da88fc2, 0xd5a79147930aa725,
    0x06ca6351e003826f, 0x142929670a0e6e70, 0x27b70a8546d22ffc, 0x2e1b21385c26c926, 0x4d2c6dfc5ac42aed,
    0x53380d139d95b3df, 0x650a73548baf63de, 0x766a0abb3c77b2a8, 0x81c2c92e47edaee6, 0x92722c851482353b,
    0xa2bfe8a14cf10364, 0xa81a664bbc423001, 0xc24b8b70d0f89791, 0xc76c51a30654be30, 0xd192e819d6ef5218,
    0xd69906245565a910, 0xf40e35855771202a, 0x106aa07032bbd1b8, 0x19a4c116b8d2d0c8, 0x1e376c085141ab53,
    0x2748774cdf8eeb99, 0x34b0bcb5e19b48a8, 0x391c0cb3c5c95a63, 0x4ed8aa4ae3418acb, 0x5b9cca4f7763e373,
    0x682e6ff3d6b2b8a3, 0x748f82ee5defb2fc, 0x78a5636f43172f60, 0x84c87814a1f0ab72, 0x8cc702081a6439ec,
    0x90befffa23631e28, 0xa4506cebde82bde9, 0xbef9a3f7b2c67915, 0xc67178f2e372532b, 0xca273eceea26619c,
    0xd186b8c721c0c207, 0xeada7dd6cde0eb1e, 0xf57d4f7fee6ed178, 0x06f067aa72176fba, 0x0a637dc5a2c898a6,
    0x113f9804bef90dae, 0x1b710b35131c471b, 0x28db77f523047d84, 0x32caab7b40c72493, 0x3c9ebe0a15c9bebc,
    0x431d67c49c100d4c, 0x4cc5d4becb3e42b6, 0x597f299cfc657e2a, 0x5fcb6fab3ad6faec, 0x6c44198c4a475817
};

static uint64_t rotate(uint64_t value, int bits) {
    return value >> bits | value << (64 - bits);
}

static void hash_block(uint64_t state[8], const uint8_t *block) {
    uint64_t w[80], s[8];

    for (int i = 0; i < 16; i++) {
        w[i] = 0;

        for (int j = 0; j < 8; j++)
            w[i] = w[i] << 8 | block[i * 8 + j];
    }

    for (int i = 16; i < 80; i++) {
        uint64_t a = w[i - 15], b = w[i - 2];

        w[i] = w[i - 16] + w[i - 7] + (rotate(a, 1) ^ rotate(a, 8) ^ a >> 7) + (rotate(b, 19) ^ rotate(b, 61) ^ b >> 6);
    }

    memcpy(s, state, sizeof(s));

    for (int i = 0; i < 80; i++) {
        uint64_t one = s[7] + (rotate(s[4], 14) ^ rotate(s[4], 18) ^ rotate(s[4], 41)) +
                       ((s[4] & s[5]) ^ (~s[4] & s[6])) + round_keys[i] + w[i];
        uint64_t two = (rotate(s[0], 28) ^ rotate(s[0], 34) ^ rotate(s[0], 39)) +
                       ((s[0] & s[1]) ^ (s[0] & s[2]) ^ (s[1] & s[2]));

        memmove(s + 1, s, 7 * sizeof(*s));
        s[4] += one;
        s[0] = one + two;
    }

    for (int i = 0; i < 8; i++)
        state[i] += s[i];
}

void sha512(const uint8_t *data, size_t size, uint8_t hash[HASH_SIZE]) {
    uint64_t state[8] = {
        0x6a09e667f3bcc908, 0xbb67ae8584caa73b, 0x3c6ef372fe94f82b, 0xa54ff53a5f1d36f1,
        0x510e527fade682d1, 0x9b05688c2b3e6c1f, 0x1f83d9abfb41bd6b, 0x5be0cd19137e2179
    };
    uint8_t end[256] = { 0 };
    size_t rest = size % 128, length = rest < 112 ? 128 : 256;

    for (size_t at = 0; at + 128 <= size; at += 128)
        hash_block(state, data + at);

    if (rest)
        memcpy(end, data + size - rest, rest);

    end[rest] = 0x80;

    for (int i = 0; i < 8; i++)
        end[length - 1 - i] = (uint64_t)size * 8 >> i * 8;

    hash_block(state, end);

    if (length == 256)
        hash_block(state, end + 128);

    for (int i = 0; i < HASH_SIZE; i++)
        hash[i] = state[i / 8] >> (56 - i % 8 * 8);
}

// Numbers modulo 2^255 - 19 ---------------------------------------------------

static const field zero, one = { 1 };
static const field curve_d = {
    0x78a3, 0x1359, 0x4dca, 0x75eb, 0xd8ab, 0x4141, 0x0a4d, 0x0070,
    0xe898, 0x7779, 0x4079, 0x8cc7, 0xfe73, 0x2b6f, 0x6cee, 0x5203
};
static const field curve_2d = {
    0xf159, 0x26b2, 0x9b94, 0xebd6, 0xb156, 0x8283, 0x149a, 0x00e0,
    0xd130, 0xeef3, 0x80f2, 0x198e, 0xfce7, 0x56df, 0xd9dc, 0x2406
};
static const field base_x = {
    0xd51a, 0x8f25, 0x2d60, 0xc956, 0xa7b2, 0x9525, 0xc760, 0x692c,
    0xdc5c, 0xfdd6, 0xe231, 0xc0a4, 0x53fe, 0xcd6e, 0x36d3, 0x2169
};
static const field base_y = {
    0x6658, 0x6666, 0x6666, 0x6666, 0x6666, 0x6666, 0x6666, 0x6666,
    0x6666, 0x6666, 0x6666, 0x6666, 0x6666, 0x6666, 0x6666, 0x6666
};
static const field root_of_minus_one = {
    0xa0b0, 0x4a0e, 0x1b27, 0xc4ee, 0xe478, 0xad2f, 0x1806, 0x2f43,
    0xd7a7, 0x3dfb, 0x0099, 0x2b4d, 0xdf0b, 0x4fc1, 0x2480, 0x2b83
};

static void copy(field out, const field a) {
    memcpy(out, a, sizeof(field));
}

static void carry(field a) {
    for (int i = 0; i < 16; i++) {
        int64_t over = a[i] >> 16;

        a[i] -= over * 65536;

        if (i < 15)
            a[i + 1] += over;
        else
            a[0] += 38 * over;
    }
}

static void add(field out, const field a, const field b) {
    for (int i = 0; i < 16; i++)
        out[i] = a[i] + b[i];
}

static void subtract(field out, const field a, const field b) {
    for (int i = 0; i < 16; i++)
        out[i] = a[i] - b[i];
}

static void multiply(field out, const field a, const field b) {
    int64_t product[31] = { 0 };

    for (int i = 0; i < 16; i++) {
        for (int j = 0; j < 16; j++)
            product[i + j] += a[i] * b[j];
    }

    for (int i = 0; i < 15; i++)
        product[i] += 38 * product[i + 16];

    memcpy(out, product, sizeof(field));
    carry(out);
    carry(out);
}

static void to_bytes(uint8_t out[32], const field a) {
    field value, less;

    copy(value, a);
    carry(value);
    carry(value);
    carry(value);

    // Takes the modulus away as long as that is possible
    for (int round = 0; round < 2; round++) {
        less[0] = value[0] - 0xffed;

        for (int i = 1; i < 16; i++) {
            less[i] = value[i] - (i < 15 ? 0xffff : 0x7fff) - (less[i - 1] >> 16 & 1);
            less[i - 1] &= 0xffff;
        }

        bool negative = less[15] >> 16 & 1;

        less[15] &= 0xffff;

        if (!negative)
            copy(value, less);
    }

    for (int i = 0; i < 32; i++)
        out[i] = value[i / 2] >> i % 2 * 8;
}

static bool equal(const field a, const field b) {
    uint8_t one[32], two[32];

    to_bytes(one, a);
    to_bytes(two, b);

    return !memcmp(one, two, 32);
}

// a to the power of the number with bits + 1 binary ones, except for those in `skip`
static void power(field out, const field a, int bits, uint32_t skip) {
    field value;

    copy(value, a);

    for (int i = bits - 1; i >= 0; i--) {
        multiply(value, value, value);

        if (i > 31 || !(skip >> i & 1))
            multiply(value, value, a);
    }

    copy(out, value);
}

// Points on the curve ---------------------------------------------------------

typedef field point[4];         // x = X/Z, y = Y/Z, x*y = T/Z

static void add_point(point p, point q) {
    field a, b, c, d, t, e, f, g, h;

    subtract(a, p[1], p[0]);
    subtract(t, q[1], q[0]);
    multiply(a, a, t);
    add(b, p[0], p[1]);
    add(t, q[0], q[1]);
    multiply(b, b, t);
    multiply(c, p[3], q[3]);
    multiply(c, c, curve_2d);
    multiply(d, p[2], q[2]);
    add(d, d, d);
    subtract(e, b, a);
    subtract(f, d, c);
    add(g, d, c);
    add(h, b, a);
    multiply(p[0], e, f);
    multiply(p[1], h, g);
    multiply(p[2], g, f);
    multiply(p[3], e, h);
}

static void multiply_point(point out, point p, const uint8_t factor[32]) {
    copy(out[0], zero);
    copy(out[1], one);
    copy(out[2], one);
    copy(out[3], zero);

    for (int i = 255; i >= 0; i--) {
        point same;

        memcpy(same, out, sizeof(point));
        add_point(out, same);

        if (factor[i / 8] >> i % 8 & 1)
            add_point(out, p);
    }
}

// The point for a public key, but with -x
static bool read_point(point out, const uint8_t bytes[32]) {
    field top, bottom, check, bottom2, bottom4, bottom6, t;
    uint8_t x[32], again[32];

    for (int i = 0; i < 16; i++)
        out[1][i] = bytes[2 * i] | (int64_t)bytes[2 * i + 1] << 8;

    out[1][15] &= 0x7fff;
    to_bytes(again, out[1]);

    // Each point has only one correct form
    if (memcmp(again, bytes, 31) || again[31] != (bytes[31] & 0x7f)) return false;

    // x^2 = (y^2 - 1) / (d*y^2 + 1)
    copy(out[2], one);
    multiply(top, out[1], out[1]);
    multiply(bottom, top, curve_d);
    subtract(top, top, one);
    add(bottom, bottom, one);

    multiply(bottom2, bottom, bottom);
    multiply(bottom4, bottom2, bottom2);
    multiply(bottom6, bottom4, bottom2);
    multiply(t, bottom6, top);
    multiply(t, t, bottom);
    power(t, t, 251, 1 << 1);           // 2^252 - 3
    multiply(t, t, top);
    multiply(t, t, bottom);
    multiply(t, t, bottom2);
    copy(out[0], t);

    multiply(check, out[0], out[0]);
    multiply(check, check, bottom);

    if (!equal(check, top))
        multiply(out[0], out[0], root_of_minus_one);

    multiply(check, out[0], out[0]);
    multiply(check, check, bottom);

    if (!equal(check, top)) return false;

    to_bytes(x, out[0]);

    if ((x[0] & 1) == bytes[31] >> 7)
        subtract(out[0], zero, out[0]);

    multiply(out[3], out[0], out[1]);

    return true;
}

// Signatures ------------------------------------------------------------------

// The number of points: 2^252 + 27742317777372353535851937790883648493
static const uint8_t order[32] = {
    0xed, 0xd3, 0xf5, 0x5c, 0x1a, 0x63, 0x12, 0x58, 0xd6, 0x9c, 0xf7, 0xa2, 0xde, 0xf9, 0xde, 0x14,
    [31] = 0x10
};

static bool is_below_order(const uint8_t number[32]) {
    for (int i = 31; i >= 0; i--) {
        if (number[i] != order[i]) return number[i] < order[i];
    }

    return false;
}

// The rest of a hash divided by the order, bit by bit
static void reduce(uint8_t out[32], const uint8_t hash[HASH_SIZE]) {
    memset(out, 0, 32);

    for (int bit = 511; bit >= 0; bit--) {
        int over = hash[bit / 8] >> bit % 8 & 1;

        for (int i = 0; i < 32; i++) {
            over |= out[i] << 1;
            out[i] = over;
            over >>= 8;
        }

        if (is_below_order(out)) continue;

        for (int i = 0, borrow = 0; i < 32; i++) {
            int value = out[i] - order[i] - borrow;

            borrow = value < 0;
            out[i] = value;
        }
    }
}

bool signature_check(const uint8_t signature[SIGNATURE_SIZE], const uint8_t key[KEY_SIZE],
                     const uint8_t *data, size_t size) {
    uint8_t hash[HASH_SIZE], factor[32], result[32], x[32], *all;
    point p, q, base;
    field inverse, t;

    if (!is_below_order(signature + 32) || !read_point(p, key)) return false;

    all = resize(NULL, 64 + size);
    memcpy(all, signature, 32);
    memcpy(all + 32, key, 32);
    memcpy(all + 64, data, size);
    sha512(all, 64 + size, hash);
    free(all);

    // R has to be s*B - h*A
    reduce(factor, hash);
    multiply_point(q, p, factor);
    copy(base[0], base_x);
    copy(base[1], base_y);
    copy(base[2], one);
    multiply(base[3], base_x, base_y);
    multiply_point(p, base, signature + 32);
    add_point(p, q);

    power(inverse, p[2], 254, 1 << 4 | 1 << 2);     // 2^255 - 21
    multiply(t, p[0], inverse);
    to_bytes(x, t);
    multiply(t, p[1], inverse);
    to_bytes(result, t);
    result[31] ^= (x[0] & 1) << 7;

    return !memcmp(result, signature, 32);
}
