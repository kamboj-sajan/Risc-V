// load_use_rs1.S - hazard test: load-use stall on rs1 (ALU, address, pointer chasing)
#include "test.h"
TEST_BEGIN
  la s0, tbl
  lw a1, 0(s0)            // a1 = 41
  addi a2, a1, 1          // load-use on rs1 -> 1 stall, MEM/WB forward
  CHECK(2, a2, 42)
  lw a3, 4(s0)            // a3 = &tbl[2] (pointer)
  lw a4, 0(a3)            // load-use on the address register
  CHECK(3, a4, 0xcafe)
  lw a5, 12(s0)           // a5 = &tbl[0]
  lw a6, 0(a5)            // pointer chase 2 levels
  lw a7, 4(a5)
  lw t0, 0(a7)
  CHECK(4, a6, 41)
  CHECK(5, t0, 0xcafe)
  lb t1, 16(s0)           // sub-word load feeding the next instruction
  srai t2, t1, 4
  CHECK(6, t2, 0xfffffff8)
  lhu t3, 16(s0)
  andi t4, t3, 0xff
  CHECK(7, t4, 0x80)
  // load followed by an independent instruction then a use: no stall needed
  lw t5, 0(s0)
  addi s1, x0, 1
  add t6, t5, s1          // load data forwarded from MEM/WB, no stall
  li TESTNUM, 8
  li s2, 42
  beq t6, s2, 1f
  j fail
1:
  j pass
  .data
  .align 4
tbl: .word 41, tbl+8, 0xcafe, tbl, 0x0000ff80
  .text
TEST_END
