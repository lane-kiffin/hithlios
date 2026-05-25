/** libkeccak-tiny — CC0, David Leon Gil / Ethereum web3.swift bundle */
#include "keccak-tiny.h"

#include <stddef.h>
#include <stdint.h>
#include <string.h>

static const uint8_t rho[24] = {
    1, 3, 6, 10, 15, 21, 28, 36, 45, 55, 2, 14,
    27, 41, 56, 8, 25, 43, 62, 18, 39, 61, 20, 44
};
static const uint8_t pi[24] = {
    10, 7, 11, 17, 18, 3, 5, 16, 8, 21, 24, 4,
    15, 23, 19, 13, 12, 2, 20, 14, 22, 9, 6, 1
};
static const uint64_t RC[24] = {
    1ULL, 0x8082ULL, 0x800000000000808aULL, 0x8000000080008000ULL,
    0x808bULL, 0x80000001ULL, 0x8000000080008081ULL, 0x8000000000008009ULL,
    0x8aULL, 0x88ULL, 0x80008009ULL, 0x8000000aULL,
    0x8000808bULL, 0x800000000000008bULL, 0x8000000000008089ULL, 0x8000000000008003ULL,
    0x8000000000008002ULL, 0x8000000000000080ULL, 0x800aULL, 0x800000008000000aULL,
    0x8000000080008081ULL, 0x8000000000008080ULL, 0x80000001ULL, 0x8000000080008008ULL
};

#define rol(x, s) (((x) << s) | ((x) >> (64 - s)))

static void keccakf(void *state) {
    uint64_t *a = (uint64_t *)state;
    uint64_t b[5];
    uint64_t t;
    uint8_t x, y;

    for (int i = 0; i < 24; i++) {
        for (x = 0; x < 5; x++) {
            b[x] = 0;
            for (y = 0; y < 5; y++) {
                b[x] ^= a[x + y];
            }
        }
        for (x = 0; x < 5; x++) {
            for (y = 0; y < 5; y++) {
                a[y + x] ^= b[(x + 4) % 5] ^ rol(b[(x + 1) % 5], 1);
            }
        }
        t = a[1];
        x = 0;
        for (int r = 0; r < 24; r++) {
            b[0] = a[pi[x]];
            a[pi[x]] = rol(t, rho[x]);
            t = b[0];
            x++;
        }
        for (y = 0; y < 5; y++) {
            for (x = 0; x < 5; x++) {
                b[x] = a[y + x];
            }
            for (x = 0; x < 5; x++) {
                a[y + x] = b[x] ^ ((~b[(x + 1) % 5]) & b[(x + 2) % 5]);
            }
        }
        a[0] ^= RC[i];
    }
}

static void xorin(uint8_t *dst, const uint8_t *src, size_t len) {
    for (size_t i = 0; i < len; i++) {
        dst[i] ^= src[i];
    }
}

static void setout(const uint8_t *src, uint8_t *dst, size_t len) {
    memcpy(dst, src, len);
}

static int hash(uint8_t *out, size_t outlen, const uint8_t *in, size_t inlen, size_t rate, uint8_t delim) {
    if ((out == NULL) || ((in == NULL) && inlen != 0) || (rate >= 200)) {
        return -1;
    }

    uint8_t a[200] = {0};

    while (inlen >= rate) {
        xorin(a, in, rate);
        keccakf(a);
        in += rate;
        inlen -= rate;
    }

    a[inlen] ^= delim;
    a[rate - 1] ^= 0x80;
    xorin(a, in, inlen);
    keccakf(a);

    while (outlen >= rate) {
        setout(a, out, rate);
        keccakf(a);
        out += rate;
        outlen -= rate;
    }

    setout(a, out, outlen);
    memset(a, 0, sizeof(a));
    return 0;
}

int keccak_256(uint8_t *out, size_t outlen, const uint8_t *in, size_t inlen) {
    if (outlen > 32) {
        return -1;
    }
    return hash(out, outlen, in, inlen, 200 - (256 / 4), 0x01);
}
