// fwd_mem_ex.S - hazard test: MEM/WB -> EX forwarding (distance 2) and WB->ID write-through (distance 3)
#include "test.h"
TEST_BEGIN
  li a0, 0x100
  li a1, 0x23
  add a2, a0, a1
  nop
  add a3, a2, x0          // rs1 from MEM/WB
  nop
  sub a4, a0, a3          // rs2 from MEM/WB
  CHECK(2, a3, 0x123)
  CHECK(3, a4, 0xffffffdd)
  addi a5, x0, 0x11
  addi a6, x0, 0x22       // a5 in MEM/WB, a6 in EX/MEM when next executes
  add a7, a5, a6          // rs1 MEM/WB + rs2 EX/MEM
  CHECK(4, a7, 0x33)
  // distance 3: producer in WB while consumer is in ID (regfile write-through)
  addi s2, x0, 0x77
  nop
  nop
  addi s3, s2, 1
  CHECK(5, s3, 0x78)
  addi s4, x0, 0x40
  nop
  nop
  add s5, s4, s4          // both ports through the write-through path
  CHECK(6, s5, 0x80)
TEST_END
