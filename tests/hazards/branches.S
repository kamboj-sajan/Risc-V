// branches.S - hazard test: taken / not-taken / back-to-back branches, shadow squashing, forwarded operands
#include "test.h"
TEST_BEGIN
  li s9, 0                 // incremented only by wrong-path instructions
  li a0, 1
  beq a0, a0, B1           // taken: the 2 shadow instructions are flushed
  addi s9, s9, 1
  addi s9, s9, 1
B1:
  CHECK(2, s9, 0)
  beq x0, x0, B2           // two taken branches back to back
  addi s9, s9, 1
B2:
  beq x0, x0, B3
  addi s9, s9, 1
B3:
  CHECK(3, s9, 0)
  li a2, 5
  bne a2, a2, BAD          // not taken, immediately followed by taken
  beq a2, a2, B4
  addi s9, s9, 1
B4:
  beq x0, x0, B5           // branches in the shadow of a taken branch
  beq x0, x0, BAD          //   (would be taken -> must be squashed)
  jal x0, BAD
B5:
  bne x0, x0, BAD          // two not-taken branches back to back
  bne x0, x0, BAD
  li a3, 10
  addi a4, a3, 0
  beq a3, a4, B6           // rs2 from EX/MEM, rs1 from MEM/WB
  j BAD
B6:
  li a5, -1
  bltu x0, a5, B7          // unsigned compare on a forwarded value: taken
  j BAD
B7:
  blt x0, a5, BAD          // signed: not taken
  li t0, 0                 // loop: backward taken branch, counter forwarded
  li t1, 20
L1:
  addi t0, t0, 1
  blt t0, t1, L1
  CHECK(4, t0, 20)
  li t2, 0                 // nested loops 4 x 3
  li t3, 0
L2:
  li t4, 0
L3:
  addi t4, t4, 1
  addi t3, t3, 1
  li t5, 3
  bne t4, t5, L3
  addi t2, t2, 1
  li t5, 4
  bne t2, t5, L2
  CHECK(5, t3, 12)
  CHECK(6, s9, 0)
  j pass
BAD:
  j fail
TEST_END
