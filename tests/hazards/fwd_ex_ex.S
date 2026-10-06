// fwd_ex_ex.S - hazard test: EX/MEM -> EX forwarding (distance 1) on rs1, rs2 and both
#include "test.h"
TEST_BEGIN
  li a0, 5
  li a1, 7
  add a2, a0, a1          // rs2 (a1) from EX/MEM, rs1 (a0) from MEM/WB
  add a3, a2, a2          // rs1 and rs2 both from EX/MEM
  sub a4, a3, a0          // rs1 from EX/MEM
  sub a5, a0, a4          // rs2 from EX/MEM
  xor a6, a5, a4          // both distance 1 / 2
  CHECK(2, a2, 12)
  CHECK(3, a3, 24)
  CHECK(4, a4, 19)
  CHECK(5, a5, 0xfffffff2)   // 5 - 19 = -14
  CHECK(6, a6, 0xffffffe1)   // -14 ^ 19
  // 10-deep chain of dependent ALU ops (every op forwards from EX/MEM)
  addi t0, zero, 1
  addi t0, t0, 1
  slli t0, t0, 2
  addi t0, t0, -3
  sub  t0, zero, t0
  srai t0, t0, 1
  xori t0, t0, 0x55
  andi t0, t0, 0x7f
  or   t0, t0, a0
  sltu t1, t0, a1
  CHECK(7, t0, 0x2d)      // 1,2,8,5,-5,-3,^0x55=..a8,&0x7f=0x28,|5=0x2d
  CHECK(8, t1, 0)
  // shift amount forwarded on rs2
  li a0, 0x80000000
  li a1, 3
  sra a2, a0, a1
  CHECK(9, a2, 0xf0000000)
  // LUI/AUIPC results forwarded
  lui a3, 0x12345
  addi a3, a3, 0x678
  CHECK(10, a3, 0x12345678)
1:auipc a4, 0
  sub a5, a4, a4
  CHECK(11, a5, 0)
TEST_END
