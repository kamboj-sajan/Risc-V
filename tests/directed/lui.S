// lui.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  lui a2, 0;           CHECK(2, a2, 0x00000000)
  lui a2, 0xfffff;     CHECK(3, a2, 0xfffff000)
  lui a2, 0x80000;     CHECK(4, a2, 0x80000000)
  lui a2, 0x7ffff;     CHECK(5, a2, 0x7ffff000)
  lui a2, 0x12345;     CHECK(6, a2, 0x12345000)
  lui a2, 0x12345; addi a2, a2, -1; CHECK(7, a2, 0x12344fff)   // lui + negative addi
  lui x0, 0x12345;     CHECK(8, x0, 0)                        // write to x0 dropped
TEST_END
