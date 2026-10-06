// auipc.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  // Expected values are built with absolute lui/addi (%hi/%lo) so they do
  // not depend on AUIPC itself.
L1: auipc a2, 0
  lui t6, %hi(L1); addi t6, t6, %lo(L1)
  CHECK_REG(2, a2, t6)
L2: auipc a2, 1                                   // +0x1000
  lui t6, %hi(L2+0x1000); addi t6, t6, %lo(L2+0x1000)
  CHECK_REG(3, a2, t6)
L3: auipc a2, 0x80000                             // large: +0x80000000
  lui t6, %hi(L3); addi t6, t6, %lo(L3); lui t5, 0x80000; add t6, t6, t5
  CHECK_REG(4, a2, t6)
L4: auipc a2, 0xfffff                             // -0x1000, wraps below 0
  lui t6, %hi(L4); addi t6, t6, %lo(L4); lui t5, 0xfffff; add t6, t6, t5
  CHECK_REG(5, a2, t6)
L5: auipc a2, 0x7ffff                             // largest positive
  lui t6, %hi(L5); addi t6, t6, %lo(L5); lui t5, 0x7ffff; add t6, t6, t5
  CHECK_REG(6, a2, t6)
  auipc x0, 0x12345;   CHECK(7, x0, 0)
  // AUIPC uses its own PC even when issued back-to-back
L8: auipc a2, 0
L9: auipc a3, 0
  sub a4, a3, a2;      CHECK(8, a4, 4)
TEST_END
