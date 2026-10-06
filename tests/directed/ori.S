// ori.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RI( 2, ori, 0x00ff0ff0, 0x00ff0f00, 0x0f0)
  TEST_RI( 3, ori, 0xffffffff, 0x12345678, -1)
  TEST_RI( 4, ori, 0x800007ff, 0x80000000, 0x7ff)
  TEST_RI( 5, ori, 0xfffff800, 0x00000000, -2048)
TEST_END
