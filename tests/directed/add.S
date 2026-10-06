// add.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RR( 2, add, 0x00000000, 0x00000000, 0x00000000)
  TEST_RR( 3, add, 0x00000002, 0x00000001, 0x00000001)
  TEST_RR( 4, add, 0x0000000a, 0x00000003, 0x00000007)
  TEST_RR( 5, add, 0x80000000, 0x7fffffff, 0x00000001)   // signed overflow wraps
  TEST_RR( 6, add, 0x00000000, 0xffffffff, 0x00000001)   // carry out discarded
  TEST_RR( 7, add, 0x00000000, 0x80000000, 0x80000000)
  TEST_RR( 8, add, 0xfffffffe, 0xfffffffb, 0x00000003)   // -5 + 3 = -2
  TEST_RR( 9, add, 0x99999999, 0x12345678, 0x87654321)
TEST_END
