// lbu.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  la s0, W0
  lbu a2, 0(s0);  CHECK( 2, a2, 0x00000081)   // zero-extend
  lbu a2, 1(s0);  CHECK( 3, a2, 0x0000007f)
  lbu a2, 2(s0);  CHECK( 4, a2, 0x00000000)
  lbu a2, 3(s0);  CHECK( 5, a2, 0x000000ff)
  la s1, W3
  lbu a2, 0(s1);  CHECK( 6, a2, 0x000000ef)
  lbu a2, 1(s1);  CHECK( 7, a2, 0x000000be)
  lbu a2, 2(s1);  CHECK( 8, a2, 0x000000ad)
  lbu a2, 3(s1);  CHECK( 9, a2, 0x000000de)
  lbu a2, -7(s1); CHECK(10, a2, 0x00000056)   // W1 byte 1 (W3-7)
  j pass

  .data
  .align 4
W0: .word 0xff007f81      // bytes: 81 7f 00 ff
W1: .word 0x12345678      // bytes: 78 56 34 12
W2: .word 0x7fff8000      // halves: 8000 7fff
W3: .word 0xdeadbeef      // bytes: ef be ad de
  .text
TEST_END
