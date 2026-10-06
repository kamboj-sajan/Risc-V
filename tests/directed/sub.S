// sub.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RR( 2, sub, 0x00000000, 0x00000000, 0x00000000)
  TEST_RR( 3, sub, 0x00000002, 0x00000005, 0x00000003)
  TEST_RR( 4, sub, 0xfffffffe, 0x00000003, 0x00000005)   // negative result
  TEST_RR( 5, sub, 0x7fffffff, 0x80000000, 0x00000001)   // signed underflow wraps
  TEST_RR( 6, sub, 0xffffffff, 0x00000000, 0x00000001)
  TEST_RR( 7, sub, 0x00000000, 0x12345678, 0x12345678)
  TEST_RR( 8, sub, 0x00000000, 0xffffffff, 0xffffffff)
  TEST_RR( 9, sub, 0x80000000, 0x7fffffff, 0xffffffff)
TEST_END
