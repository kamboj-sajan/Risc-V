// x0_chain.S - hazard test: dependency chains through x0: writes to x0 are never forwarded
#include "test.h"
TEST_BEGIN
  li a0, 0x55
  addi x0, a0, 1           // EX/MEM has rd=x0 when the next instruction reads x0
  add a1, x0, x0
  CHECK(2, a1, 0)
  add x0, a0, a0           // MEM/WB has rd=x0
  nop
  or a2, x0, a0
  CHECK(3, a2, 0x55)
  la s0, d
  lw x0, 0(s0)             // load into x0: no load-use stall, no forward
  add a3, x0, a0
  CHECK(4, a3, 0x55)
  lui x0, 0xfffff
  sub a4, a0, x0
  CHECK(5, a4, 0x55)
  jal x0, X1               // jal x0: link value discarded
X1:
  addi a5, x0, 3
  CHECK(6, a5, 3)
  addi a6, x0, 1
  addi x0, a6, 5           // x0 in EX/MEM, real a6 in MEM/WB
  addi a6, a6, 1
  CHECK(7, a6, 2)
  addi x0, x0, 1
  addi x0, x0, 1
  add a7, x0, x0
  CHECK(8, a7, 0)
  addi x0, a0, 7           // store x0 right after a write to x0
  sw x0, 4(s0)
  lw t0, 4(s0)
  CHECK(9, t0, 0)
  auipc x0, 0x1
  beq x0, zero, X2         // branch on x0 right after a write to x0
  j fail
X2:
  j pass
  .data
  .align 2
d: .word 0xffffffff, 0x12345678
  .text
TEST_END
