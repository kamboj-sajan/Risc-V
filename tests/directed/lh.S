// lh.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  la s0, W0
  lh a2, 0(s0);   CHECK( 2, a2, 0x00007f81)
  lh a2, 2(s0);   CHECK( 3, a2, 0xffffff00)   // sign-extend 0xff00
  la s0, W2
  lh a2, 0(s0);   CHECK( 4, a2, 0xffff8000)
  lh a2, 2(s0);   CHECK( 5, a2, 0x00007fff)
  lh a2, 4(s0);   CHECK( 6, a2, 0xffffbeef)
  lh a2, 6(s0);   CHECK( 7, a2, 0xffffdead)
  la s1, W3
  lh a2, -2(s1);  CHECK( 8, a2, 0x00007fff)   // negative offsets
  lh a2, -4(s1);  CHECK( 9, a2, 0xffff8000)
  lh a2, -6(s1);  CHECK(10, a2, 0x00001234)
  j pass

  .data
  .align 4
W0: .word 0xff007f81      // bytes: 81 7f 00 ff
W1: .word 0x12345678      // bytes: 78 56 34 12
W2: .word 0x7fff8000      // halves: 8000 7fff
W3: .word 0xdeadbeef      // bytes: ef be ad de
  .text
TEST_END
