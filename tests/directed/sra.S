// sra.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RR( 2, sra, 0x80000000, 0x80000000, 0)
  TEST_RR( 3, sra, 0xc0000000, 0x80000000, 1)            // sign fill
  TEST_RR( 4, sra, 0xffffffff, 0x80000000, 31)
  TEST_RR( 5, sra, 0x3fffffff, 0x7fffffff, 1)            // positive: zero fill
  TEST_RR( 6, sra, 0xfffffffc, 0xfffffff0, 2)            // -16 >> 2 = -4
  TEST_RR( 7, sra, 0xf8123456, 0x81234567, 4)
  TEST_RR( 8, sra, 0xffffffff, 0x80000000, 0x3f)         // only rs2[4:0] used
  TEST_RR( 9, sra, 0xffffffff, 0xffffffff, 7)
  TEST_RR(10, sra, 0x00000000, 0x7fffffff, 31)
TEST_END
