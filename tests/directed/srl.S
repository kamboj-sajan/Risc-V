// srl.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RR( 2, srl, 0x80000000, 0x80000000, 0)
  TEST_RR( 3, srl, 0x40000000, 0x80000000, 1)
  TEST_RR( 4, srl, 0x00000001, 0x80000000, 31)
  TEST_RR( 5, srl, 0x0fffffff, 0xffffffff, 4)            // zero fill
  TEST_RR( 6, srl, 0x00123456, 0x12345678, 8)
  TEST_RR( 7, srl, 0x40000000, 0x80000000, 0x21)         // only rs2[4:0] used
TEST_END
