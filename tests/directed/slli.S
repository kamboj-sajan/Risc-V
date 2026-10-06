// slli.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RI( 2, slli, 0x00000001, 0x00000001, 0)
  TEST_RI( 3, slli, 0x00000002, 0x00000001, 1)
  TEST_RI( 4, slli, 0x80000000, 0x00000001, 31)
  TEST_RI( 5, slli, 0xfffffff0, 0xffffffff, 4)
  TEST_RI( 6, slli, 0x34567800, 0x12345678, 8)
  TEST_RI( 7, slli, 0x48484000, 0x21212121, 14)
TEST_END
