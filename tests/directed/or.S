// or.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RR( 2, or, 0xfff0fff0, 0xff00ff00, 0x0ff00ff0)
  TEST_RR( 3, or, 0x00000000, 0x00000000, 0x00000000)
  TEST_RR( 4, or, 0x12345678, 0x12340000, 0x00005678)
  TEST_RR( 5, or, 0xffffffff, 0xaaaaaaaa, 0x55555555)
TEST_END
