// system.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  // FENCE, ECALL, EBREAK and CSR instructions retire as no-ops: no trap,
  // no register write (rd keeps its old value).
  li a0, 0x111
  li a1, 0x222
  li a3, 0x333
  fence
  fence rw, rw
  ecall
  ebreak
  .insn i SYSTEM, 1, a0, a1, 0x340      // csrrw a0, mscratch, a1
  .insn i SYSTEM, 2, a3, x0, -1024      // csrrs a3, cycle(0xc00), x0 = rdcycle
  .insn i SYSTEM, 5, a1, x7, 0x300      // csrrwi a1, mstatus, 7
  CHECK(2, a0, 0x111)
  CHECK(3, a1, 0x222)
  CHECK(4, a3, 0x333)
TEST_END
