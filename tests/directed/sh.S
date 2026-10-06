// sh.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  la s0, S0
  la s1, S1
  li t0, 0xaabbccdd
  li a1, 0x5555beef                             // only the low half is stored
  sw t0, 0(s0); sh a1, 0(s0); lw a2, 0(s0); CHECK( 2, a2, 0xaabbbeef)
  sw t0, 0(s0); sh a1, 2(s0); lw a2, 0(s0); CHECK( 3, a2, 0xbeefccdd)
  sw t0, 0(s0); sh a1, -2(s1); lw a2, 0(s0); CHECK( 4, a2, 0xbeefccdd) // negative offset
  sw t0, 0(s0); sh x0, 0(s0); lw a2, 0(s0); CHECK( 5, a2, 0xaabb0000)
  lhu a2, 2(s0); CHECK( 6, a2, 0xaabb)
  lh  a2, 2(s0); CHECK( 7, a2, 0xffffaabb)
  li a3, 0x8001
  sh a3, 0(s1); sh a3, 2(s1); lw a2, 0(s1); CHECK( 8, a2, 0x80018001)
  lw a2, 4(s1); CHECK(9, a2, 0x5a5a5a5a)
  j pass

  .data
  .align 4
S0: .word 0
S1: .word 0
S2: .word 0x5a5a5a5a     // guard word, must never change
  .text
TEST_END
