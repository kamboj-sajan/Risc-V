// load_use_rs2.S - hazard test: load-use stall on rs2 (ALU and branch operands)
#include "test.h"
TEST_BEGIN
  la s0, d
  li a0, 100
  lw a1, 0(s0)            // a1 = 7
  add a2, a0, a1          // load-use on rs2
  CHECK(2, a2, 107)
  lw a1, 4(s0)            // a1 = -3
  sub a3, a0, a1          // load-use on rs2
  CHECK(3, a3, 103)
  lw a4, 0(s0)
  sltu a5, a0, a4         // rs2
  CHECK(4, a5, 0)
  lw a6, 0(s0)            // load-use into branch rs2: taken
  li TESTNUM, 5
  li a7, 7
  lw a6, 0(s0)
  beq a7, a6, 1f
  j fail
1:lw t0, 4(s0)            // load-use into branch rs1: not taken
  li TESTNUM, 6
  bge t0, x0, fail_near
  j 2f
fail_near: j fail
2:lw t1, 0(s0)            // both operands loaded (rs2 = loaded value)
  lw t2, 0(s0)
  bne t1, t2, fail_near
  // load to x0 then use x0: no stall, no forwarding
  lw x0, 0(s0)
  add t3, x0, a0
  CHECK(7, t3, 100)
  j pass
  .data
  .align 2
d: .word 7, -3
  .text
TEST_END
