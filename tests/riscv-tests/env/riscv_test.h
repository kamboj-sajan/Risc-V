// riscv_test.h - minimal bare-metal environment for running the upstream
// riscv-tests rv32ui "-p-" tests on the rv32i-pipelined-core platform.
//
// * No CSR / trap / privilege setup: the core has no CSRs, so
//   RVTEST_CODE_BEGIN just defines _start and clears TESTNUM.
// * RVTEST_PASS writes 1 to the tohost MMIO address 0x0001_0000.
// * RVTEST_FAIL writes (TESTNUM << 1) | 1 (the standard riscv-tests failure
//   code, so the failing test number is code >> 1).  TESTNUM == 0 cannot be
//   encoded (it would read as PASS) so, like upstream, it spins forever and
//   the testbench reports TIMEOUT instead.
#ifndef _ENV_RV32I_PIPELINED_CORE_H
#define _ENV_RV32I_PIPELINED_CORE_H

#ifndef TOHOST_ADDR
#define TOHOST_ADDR 0x10000     // overridden for the relocated Spike cross-check build
#endif
#define TESTNUM gp

#define RVTEST_RV64U .macro init; .endm
#define RVTEST_RV32U .macro init; .endm

#define RVTEST_CODE_BEGIN       \
        .section .text.init;    \
        .align  2;              \
        .globl _start;          \
_start:                         \
        li TESTNUM, 0;

#define RVTEST_CODE_END         \
20000:  j 20000b;

#define RVTEST_PASS             \
        fence;                  \
        li TESTNUM, 1;          \
        li t5, TOHOST_ADDR;     \
        sw TESTNUM, 0(t5);      \
20001:  j 20001b;

#define RVTEST_FAIL             \
        fence;                  \
20002:  beqz TESTNUM, 20002b;   \
        sll TESTNUM, TESTNUM, 1; \
        or TESTNUM, TESTNUM, 1; \
        li t5, TOHOST_ADDR;     \
        sw TESTNUM, 0(t5);      \
20003:  j 20003b;

#define RVTEST_DATA_BEGIN       \
        .align 4;               \
        .global begin_signature; \
begin_signature:

#define RVTEST_DATA_END         \
        .align 4;               \
        .global end_signature;  \
end_signature:

#endif
