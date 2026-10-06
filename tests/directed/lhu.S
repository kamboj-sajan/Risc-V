// lhu.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  la s0, W0
  lhu a2, 0(s0);  CHECK( 2, a2, 0x00007f81)
  lhu a2, 2(s0);  CHECK( 3, a2, 0x0000ff00)   // zero-extend
  lhu a2, 8(s0);  CHECK( 4, a2, 0x00008000)
  lhu a2, 10(s0); CHECK( 5, a2, 0x00007fff)
  lhu a2, 12(s0); CHECK( 6, a2, 0x0000beef)
  lhu a2, 14(s0); CHECK( 7, a2, 0x0000dead)
  la s1, W3
  lhu a2, -8(s1); CHECK( 8, a2, 0x00005678)
  j pass

  .data
  .align 4
W0: .word 0xff007f81      // bytes: 81 7f 00 ff
W1: .word 0x12345678      // bytes: 78 56 34 12
W2: .word 0x7fff8000      // halves: 8000 7fff
W3: .word 0xdeadbeef      // bytes: ef be ad de
  .text
TEST_END
