// lb.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  la s0, W0
  lb a2, 0(s0);  CHECK( 2, a2, 0xffffff81)    // sign-extend 0x81
  lb a2, 1(s0);  CHECK( 3, a2, 0x0000007f)
  lb a2, 2(s0);  CHECK( 4, a2, 0x00000000)
  lb a2, 3(s0);  CHECK( 5, a2, 0xffffffff)
  lb a2, 4(s0);  CHECK( 6, a2, 0x00000078)
  lb a2, 5(s0);  CHECK( 7, a2, 0x00000056)
  lb a2, 6(s0);  CHECK( 8, a2, 0x00000034)
  lb a2, 7(s0);  CHECK( 9, a2, 0x00000012)
  la s1, W1
  lb a2, -1(s1); CHECK(10, a2, 0xffffffff)    // negative offset
  lb a2, -4(s1); CHECK(11, a2, 0xffffff81)
  lb x0, 0(s0);  CHECK(12, x0, 0)             // load into x0 is dropped
  j pass

  .data
  .align 4
W0: .word 0xff007f81      // bytes: 81 7f 00 ff
W1: .word 0x12345678      // bytes: 78 56 34 12
W2: .word 0x7fff8000      // halves: 8000 7fff
W3: .word 0xdeadbeef      // bytes: ef be ad de
  .text
TEST_END
