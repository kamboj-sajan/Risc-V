// stall_flush.S - hazard test: load-use stall followed by a taken branch / JALR flush
#include "test.h"
TEST_BEGIN
  la s0, d
  li s9, 0
  li a1, 3
  lw a0, 0(s0)             // a0 = 3
  beq a0, a1, S1           // load-use stall, then taken -> flush
  addi s9, s9, 1
  addi s9, s9, 1
S1:
  CHECK(2, s9, 0)
  lw t0, 4(s0)             // load-use into JALR (stall + redirect)
  jalr x0, 0(t0)
  addi s9, s9, 1
S2:
  CHECK(3, s9, 0)
  li a3, 0
  beq x0, x0, S3           // wrong-path load + use (would stall) is squashed
  lw a2, 0(s0)
  add a3, a2, a2
S3:
  CHECK(4, a3, 0)
  lw a4, 0(s0)
  add a5, a4, a4           // stall
  bne a5, x0, S4           // operand from EX/MEM right after the stall: taken
  j fail
S4:
  CHECK(5, a5, 6)
  lw a6, 0(s0)             // back-to-back load-use pairs
  addi a6, a6, 1
  lw a7, 0(s0)
  addi a7, a7, 2
  add t1, a6, a7
  CHECK(6, t1, 9)
  lw t2, 0(s0)             // load-use on both rs1 and rs2 of the same instruction
  add t3, t2, t2
  CHECK(7, t3, 6)
  beq x0, x0, S5           // branch target starts with a load-use pair
  j fail
S5:
  lw t4, 0(s0)
  sub t5, x0, t4
  CHECK(8, t5, 0xfffffffd)
  CHECK(9, s9, 0)
  j pass
  .data
  .align 2
d: .word 3, S2
  .text
TEST_END
