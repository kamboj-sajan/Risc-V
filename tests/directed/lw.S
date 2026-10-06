// lw.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  la s0, W0
  lw a2, 0(s0);   CHECK( 2, a2, 0xff007f81)
  lw a2, 4(s0);   CHECK( 3, a2, 0x12345678)
  lw a2, 8(s0);   CHECK( 4, a2, 0x7fff8000)
  lw a2, 12(s0);  CHECK( 5, a2, 0xdeadbeef)
  la s1, W3
  lw a2, -12(s1); CHECK( 6, a2, 0xff007f81)   // negative offset
  la s2, W0-2000
  lw a2, 2000(s2); CHECK(7, a2, 0xff007f81)   // large positive offset
  la s2, W0+2048
  lw a2, -2048(s2); CHECK(8, a2, 0xff007f81)  // most negative offset
  j pass

  .data
  .align 4
W0: .word 0xff007f81      // bytes: 81 7f 00 ff
W1: .word 0x12345678      // bytes: 78 56 34 12
W2: .word 0x7fff8000      // halves: 8000 7fff
W3: .word 0xdeadbeef      // bytes: ef be ad de
  .text
TEST_END
