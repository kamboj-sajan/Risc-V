// andi.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RI( 2, andi, 0x00000078, 0x12345678, 0x0ff)
  TEST_RI( 3, andi, 0x12345678, 0x12345678, -1)
  TEST_RI( 4, andi, 0x12345000, 0x12345678, -2048)
  TEST_RI( 5, andi, 0x000007ff, 0xffffffff, 0x7ff)
  TEST_RI( 6, andi, 0x00000000, 0xffffffff, 0)
TEST_END
