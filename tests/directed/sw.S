// sw.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  la s0, S0
  la s1, S1
  li t0, 0x12345678
  sw t0, 0(s0); lw a2, 0(s0); CHECK( 2, a2, 0x12345678)
  li t0, 0xfedcba98
  sw t0, 4(s0); lw a2, 0(s1); CHECK( 3, a2, 0xfedcba98)
  lw a2, 0(s0); CHECK( 4, a2, 0x12345678)       // neighbour untouched
  li t0, 0x0badf00d
  sw t0, -4(s1); lw a2, 0(s0); CHECK( 5, a2, 0x0badf00d)  // negative offset
  sw x0, 0(s0); lw a2, 0(s0); CHECK( 6, a2, 0)
  la s2, S0+2047
  li t0, 0x600dcafe
  sw t0, -2047(s2); lw a2, 0(s0); CHECK( 7, a2, 0x600dcafe)
  lw a2, 8(s0); CHECK(8, a2, 0x5a5a5a5a)
  j pass

  .data
  .align 4
S0: .word 0
S1: .word 0
S2: .word 0x5a5a5a5a     // guard word, must never change
  .text
TEST_END
