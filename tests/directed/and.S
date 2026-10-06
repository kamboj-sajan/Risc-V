// and.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RR( 2, and, 0x0f000f00, 0xff00ff00, 0x0ff00ff0)
  TEST_RR( 3, and, 0x12345678, 0xffffffff, 0x12345678)
  TEST_RR( 4, and, 0x00000000, 0xaaaaaaaa, 0x55555555)
  TEST_RR( 5, and, 0x00000000, 0x00000000, 0xffffffff)
TEST_END
