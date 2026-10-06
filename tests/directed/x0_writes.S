// x0_writes.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  // Every instruction class targeting x0 must leave x0 == 0, and x0 used as
  // a source must always read 0 (even right after an attempted write).
  li a0, 0x1234
  li a1, 0x0f0f
  addi x0, a0, 5;   CHECK( 2, x0, 0)
  add  x0, a0, a1;  add a2, x0, x0;   CHECK( 3, a2, 0)
  lui  x0, 0xabcde; addi a2, x0, 1;   CHECK( 4, a2, 1)
  auipc x0, 0x1;    or a2, x0, a1;    CHECK( 5, a2, 0x0f0f)
  la t0, 1f
  jalr x0, 0(t0)
1:addi a2, x0, 0;   CHECK( 6, a2, 0)
  jal x0, 2f
2:CHECK( 7, x0, 0)
  la s0, D
  lw x0, 0(s0);     add a2, x0, a1;   CHECK( 8, a2, 0x0f0f)
  sub x0, x0, a0;   sub a2, x0, a0;   CHECK( 9, a2, 0xffffedcc)  // 0 - 0x1234
  sll x0, a0, a1;   sltu a2, x0, a0;  CHECK(10, a2, 1)
  sw x0, 4(s0);     lw a2, 4(s0);     CHECK(11, a2, 0)           // store of x0
  j pass
  .data
  .align 2
D: .word 0xdeadbeef
   .word 0xffffffff
  .text
TEST_END
