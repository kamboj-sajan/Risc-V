// fwd_priority.S - hazard test: EX/MEM must win over MEM/WB when both write the same register
#include "test.h"
TEST_BEGIN
  li a0, 1
  li a0, 2                // MEM/WB has a0=1, EX/MEM has a0=2 when add executes
  add a1, a0, a0
  CHECK(2, a1, 4)
  addi a2, x0, 10
  addi a2, a2, 1
  addi a2, a2, 1          // three in a row writing a2
  add a3, a2, a2
  CHECK(3, a3, 24)
  li a4, 100
  li a5, 1
  li a5, 2
  li a5, 3
  sub a6, a4, a5          // rs2: newest of three writes
  CHECK(4, a6, 97)
  // load in MEM/WB and ALU op in EX/MEM writing the same register
  la s0, val
  lw t0, 0(s0)            // t0 = 0x1111
  addi t0, x0, 0x222      // newer t0
  add t1, t0, x0
  CHECK(5, t1, 0x222)
  j pass
  .data
  .align 2
val: .word 0x1111
  .text
TEST_END
