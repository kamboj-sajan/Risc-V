// fwd_store_data.S - hazard test: forwarding into store data (rs2) and store address (rs1)
#include "test.h"
TEST_BEGIN
  la s0, buf              // auipc -> addi forwarding
  li a0, 0x11223344
  sw a0, 0(s0)            // store data from EX/MEM
  lw a1, 0(s0)
  CHECK(2, a1, 0x11223344)
  li a2, 0x55
  nop
  sb a2, 4(s0)            // store data from MEM/WB
  lbu a3, 4(s0)
  CHECK(3, a3, 0x55)
  addi s1, s0, 8
  sw a0, 0(s1)            // store address (rs1) from EX/MEM
  lw a4, 8(s0)
  CHECK(4, a4, 0x11223344)
  add a5, a0, a0
  sh a5, 12(s0)           // halfword store data from EX/MEM
  lhu a6, 12(s0)
  CHECK(5, a6, 0x6688)
  addi s2, s0, 16
  addi a7, x0, 77
  sw a7, 0(s2)            // rs1 from MEM/WB and rs2 from EX/MEM
  lw t0, 16(s0)
  CHECK(6, t0, 77)
  li t1, 0x0a0b0c0d
  sw t1, 20(s0)
  sw t1, 24(s0)           // same data reused (now MEM/WB), back-to-back stores
  lw t2, 20(s0)
  lw t3, 24(s0)
  CHECK(7, t2, 0x0a0b0c0d)
  CHECK(8, t3, 0x0a0b0c0d)
  j pass
  .data
  .align 4
buf: .space 32
  .text
TEST_END
