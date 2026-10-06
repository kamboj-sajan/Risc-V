// runtime.c - libgcc helpers for RV32I (no M extension) plus memset/memcpy.
//
// The toolchain's rv32i/ilp32 libgcc is not linked on purpose, so programs
// build the same way with any RISC-V GCC (some distro packages ship no rv32i
// multilib).  Semantics follow the RISC-V M extension for the corner cases:
// x/0 = -1 (all ones), x%0 = x, INT_MIN/-1 = INT_MIN, INT_MIN%-1 = 0.
// Build with -fno-tree-loop-distribute-patterns so GCC cannot turn the
// memset/memcpy loops back into calls to themselves.
#include "runtime.h"

unsigned int __mulsi3(unsigned int a, unsigned int b) {
  unsigned int r = 0;
  while (b) {
    if (b & 1u) r += a;
    a <<= 1;
    b >>= 1;
  }
  return r;
}

static unsigned int udivmod(unsigned int n, unsigned int d, unsigned int *rem) {
  unsigned int q = 0, r = 0;
  if (d == 0) {
    *rem = n;
    return 0xffffffffu;
  }
  for (int i = 31; i >= 0; i--) {
    r = (r << 1) | ((n >> i) & 1u);
    if (r >= d) {
      r -= d;
      q |= 1u << i;
    }
  }
  *rem = r;
  return q;
}

unsigned int __udivsi3(unsigned int n, unsigned int d) {
  unsigned int r;
  return udivmod(n, d, &r);
}

unsigned int __umodsi3(unsigned int n, unsigned int d) {
  unsigned int r;
  udivmod(n, d, &r);
  return r;
}

int __divsi3(int a, int b) {
  if (b == 0) return -1;
  if (a == (int)0x80000000 && b == -1) return a;
  unsigned int ua = a < 0 ? -(unsigned int)a : (unsigned int)a;
  unsigned int ub = b < 0 ? -(unsigned int)b : (unsigned int)b;
  unsigned int r;
  unsigned int q = udivmod(ua, ub, &r);
  return ((a < 0) != (b < 0)) ? -(int)q : (int)q;
}

int __modsi3(int a, int b) {
  if (b == 0) return a;
  if (a == (int)0x80000000 && b == -1) return 0;
  unsigned int ua = a < 0 ? -(unsigned int)a : (unsigned int)a;
  unsigned int ub = b < 0 ? -(unsigned int)b : (unsigned int)b;
  unsigned int r;
  udivmod(ua, ub, &r);
  return a < 0 ? -(int)r : (int)r;      // remainder takes the dividend's sign
}

void *memset(void *dst, int c, unsigned int n) {
  unsigned char *d = dst;
  while (n--) *d++ = (unsigned char)c;
  return dst;
}

void *memcpy(void *dst, const void *src, unsigned int n) {
  unsigned char *d = dst;
  const unsigned char *s = src;
  while (n--) *d++ = *s++;
  return dst;
}
