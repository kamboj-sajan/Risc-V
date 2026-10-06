// jumps.S - hazard test: JAL / JALR flushes, link forwarding, JALR rs1 from EX/MEM, MEM/WB and a load
#include "test.h"
TEST_BEGIN
  li s9, 0
J1: jal ra, J1N            // link value forwarded to the very next instruction
J1N:
  addi a0, ra, 0
  lui t6, %hi(J1N); addi t6, t6, %lo(J1N)
  CHECK_REG(2, a0, t6)
  jal x0, J2               // JAL shadow is flushed
  addi s9, s9, 1
  addi s9, s9, 1
J2:
  CHECK(3, s9, 0)
  la t0, J3                // JALR rs1 produced by the previous instruction (EX/MEM)
  jalr x0, 0(t0)
  addi s9, s9, 1
  addi s9, s9, 1
J3:
  CHECK(4, s9, 0)
  la t0, J4                // JALR rs1 from MEM/WB (distance 2)
  nop
  jalr x0, 0(t0)
  addi s9, s9, 1
J4:
  la s0, ptrs
  lw t1, 0(s0)             // JALR rs1 from a load: load-use stall then MEM/WB forward
  jalr ra, 0(t1)
  addi s9, s9, 1
J5:
  CHECK(5, s9, 0)
  jal ra, SUB1             // call / return
  CHECK(6, a1, 0x99)
  la t3, J6                // odd target with forwarded rs1: LSB cleared
  addi t3, t3, 1
  jalr x0, 0(t3)
  j BAD
J6:
  jal x0, J7               // jump to a jump to a jalr
J7:
  jal x0, J8
J8:
  la t4, J9
  jalr ra, 0(t4)
J9R:
  j BAD
J9:
  lui t6, %hi(J9R); addi t6, t6, %lo(J9R)
  CHECK_REG(7, ra, t6)     // link of the JALR at J8+8
  la ra, J10               // rd == rs1 with rs1 forwarded
  jalr ra, 0(ra)
J10R:
  j BAD
J10:
  lui t6, %hi(J10R); addi t6, t6, %lo(J10R)
  CHECK_REG(8, ra, t6)
  jal ra, LEAF             // JAL immediately followed (at target) by JALR on ra
  CHECK(9, a2, 0)
  CHECK(10, s9, 0)
  j pass
SUB1:
  li a1, 0x99
  jalr x0, 0(ra)
  j BAD
LEAF:
  jalr x0, 0(ra)
  li a2, 1                 // shadow of the return: must be squashed
BAD:
  j fail
  .data
  .align 2
ptrs: .word J5
  .text
TEST_END
