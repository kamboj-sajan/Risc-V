// sltu.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RR( 2, sltu, 1, 0x00000000, 0x00000001)
  TEST_RR( 3, sltu, 0, 0x00000001, 0x00000000)
  TEST_RR( 4, sltu, 0, 0xffffffff, 0x00000000)           // unsigned: 0xffffffff is max
  TEST_RR( 5, sltu, 1, 0x00000000, 0xffffffff)
  TEST_RR( 6, sltu, 0, 0x80000000, 0x7fffffff)
  TEST_RR( 7, sltu, 1, 0x7fffffff, 0x80000000)
  TEST_RR( 8, sltu, 0, 0x00000005, 0x00000005)
  TEST_RR( 9, sltu, 1, 0xfffffffe, 0xffffffff)
TEST_END
