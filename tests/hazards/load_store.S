// load_store.S - hazard test: load followed by a store of the loaded value / to the loaded address
#include "test.h"
TEST_BEGIN
  la s0, src
  la s1, dst
  lw a0, 0(s0)
  sw a0, 0(s1)            // store data = just-loaded value (load-use on rs2)
  lw a1, 0(s1)
  CHECK(2, a1, 0xdeadbeef)
  lw a2, 4(s0)            // a2 = &dst[1]
  sw a0, 0(a2)            // store address = just-loaded value (rs1)
  lw a3, 4(s1)
  CHECK(3, a3, 0xdeadbeef)
  lbu a4, 0(s0)
  sb a4, 8(s1)            // byte copy
  lh a5, 2(s0)
  sh a5, 10(s1)
  lw a6, 8(s1)
  CHECK(4, a6, 0xdead00ef)
  // store immediately followed by a load of the same address (memory RAW:
  // the store writes dmem at the end of MEM, the load reads it one cycle later)
  li t0, 0x13579bdf
  sw t0, 12(s1)
  lw t1, 12(s1)
  CHECK(5, t1, 0x13579bdf)
  sb t0, 12(s1)
  lw t2, 12(s1)
  CHECK(6, t2, 0x13579bdf)
  // load -> store -> load chain through memory
  lw t3, 0(s0)
  sw t3, 12(s1)
  lw t4, 12(s1)
  addi t5, t4, 1
  CHECK(7, t5, 0xdeadbef0)
  j pass
  .data
  .align 4
src: .word 0xdeadbeef, dst+4
dst: .space 16
  .text
TEST_END
