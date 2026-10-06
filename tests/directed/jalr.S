// jalr.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  li TESTNUM, 2
  la t0, T1
LR1: jalr ra, 0(t0)
  j fail
T1:
  lui t6, %hi(LR1+4); addi t6, t6, %lo(LR1+4)
  CHECK_REG(3, ra, t6)

  li TESTNUM, 4                    // negative offset
  la t0, T2+8
  jalr ra, -8(t0)
  j fail
T2:
  li TESTNUM, 5                    // positive offset
  la t0, T3-16
  jalr ra, 16(t0)
  j fail
T3:
  li TESTNUM, 6                    // target LSB is cleared: (rs1+imm) & ~1
  la t0, T4
  jalr x0, 1(t0)
  j fail
T4:
  li TESTNUM, 7
  la t0, T5
  addi t0, t0, 1
  jalr x0, 0(t0)
  j fail
T5:
  la ra, T6                        // rd == rs1: target uses old rs1 value
LR6: jalr ra, 0(ra)
  j fail
T6:
  lui t6, %hi(LR6+4); addi t6, t6, %lo(LR6+4)
  CHECK_REG(8, ra, t6)

  li TESTNUM, 9                    // call / ret pair
  li a3, 0
  jal ra, SUB
  CHECK(10, a3, 0x123)
  j DONE
SUB:
  li a3, 0x123
  jalr x0, 0(ra)
  j fail
DONE:
TEST_END
