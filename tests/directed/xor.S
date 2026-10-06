// xor.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RR( 2, xor, 0xf0f0f0f0, 0xff00ff00, 0x0ff00ff0)
  TEST_RR( 3, xor, 0xedcba987, 0xffffffff, 0x12345678)
  TEST_RR( 4, xor, 0x00000000, 0x00000000, 0x00000000)
  TEST_RR( 5, xor, 0xffffffff, 0xaaaaaaaa, 0x55555555)
  TEST_RR( 6, xor, 0x00000000, 0x12345678, 0x12345678)
TEST_END
