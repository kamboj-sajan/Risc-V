// slti.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RI( 2, slti, 0, 0x00000000, 0)
  TEST_RI( 3, slti, 1, 0x00000000, 1)
  TEST_RI( 4, slti, 1, 0xffffffff, 0)
  TEST_RI( 5, slti, 0, 0x00000000, -1)
  TEST_RI( 6, slti, 1, 0x80000000, -2048)
  TEST_RI( 7, slti, 0, 0x7fffffff, 2047)
  TEST_RI( 8, slti, 1, 0xfffff7ff, -2048)                // -2049 < -2048
  TEST_RI( 9, slti, 0, 0xfffff800, -2048)
TEST_END
