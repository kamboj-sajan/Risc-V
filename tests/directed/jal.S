// jal.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  li TESTNUM, 2
LJ1: jal ra, T1                    // forward jump, link = pc+4
  j fail
T1:
  lui t6, %hi(LJ1+4); addi t6, t6, %lo(LJ1+4)
  CHECK_REG(3, ra, t6)

  li TESTNUM, 4                    // backward jump
  li a3, 0
  j F2
B2:
  li a3, 0x55
  j A2
F2:
  jal ra, B2
  j fail
A2:
  CHECK(5, a3, 0x55)

  li a4, 7                         // jal x0 (plain jump) writes nothing
  jal x0, T3
  j fail
T3:
  CHECK(6, a4, 7)
  CHECK(7, x0, 0)

LJ4: jal a5, T4                    // link into a non-ra register
  j fail
T4:
  lui t6, %hi(LJ4+4); addi t6, t6, %lo(LJ4+4)
  CHECK_REG(8, a5, t6)

  li a6, 0                         // skipped instructions must not execute
  jal ra, T5
  addi a6, a6, 1
  addi a6, a6, 1
T5:
  CHECK(9, a6, 0)
TEST_END
