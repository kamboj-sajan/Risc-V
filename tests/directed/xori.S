// xori.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RI( 2, xori, 0x00ff0ff0, 0x00ff0f00, 0x0f0)
  TEST_RI( 3, xori, 0xedcba987, 0x12345678, -1)          // not
  TEST_RI( 4, xori, 0xfffff800, 0xffffffff, 0x7ff)
  TEST_RI( 5, xori, 0xfffff800, 0x00000000, -2048)
TEST_END
