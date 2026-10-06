// sll.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RR( 2, sll, 0x00000001, 0x00000001, 0)
  TEST_RR( 3, sll, 0x00000002, 0x00000001, 1)
  TEST_RR( 4, sll, 0x80000000, 0x00000001, 31)
  TEST_RR( 5, sll, 0xfffffff0, 0xffffffff, 4)
  TEST_RR( 6, sll, 0x34567800, 0x12345678, 8)
  TEST_RR( 7, sll, 0x48484000, 0x21212121, 14)
  TEST_RR( 8, sll, 0x00000002, 0x00000001, 33)           // only rs2[4:0] used
  TEST_RR( 9, sll, 0x21212121, 0x21212121, 0xffffffe0)   // rs2[4:0] = 0
TEST_END
