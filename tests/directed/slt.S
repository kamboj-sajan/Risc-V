// slt.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RR( 2, slt, 0, 0x00000000, 0x00000000)
  TEST_RR( 3, slt, 1, 0x00000000, 0x00000001)
  TEST_RR( 4, slt, 0, 0x00000001, 0x00000000)
  TEST_RR( 5, slt, 1, 0xffffffff, 0x00000000)            // -1 < 0
  TEST_RR( 6, slt, 0, 0x00000000, 0xffffffff)
  TEST_RR( 7, slt, 1, 0x80000000, 0x7fffffff)            // INT_MIN < INT_MAX
  TEST_RR( 8, slt, 0, 0x7fffffff, 0x80000000)
  TEST_RR( 9, slt, 1, 0xfffffffe, 0xffffffff)            // -2 < -1
  TEST_RR(10, slt, 0, 0xffffffff, 0xfffffffe)
  TEST_RR(11, slt, 0, 0x80000000, 0x80000000)
TEST_END
