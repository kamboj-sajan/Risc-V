// test.h - macros for self-checking directed / hazard tests.
//
// Register conventions: TESTNUM (gp/x3) holds the current check number,
// t6 (x31) holds expected values.  On the first failing check the test
// writes (TESTNUM<<1)|1 to tohost; on success it writes 1.
#ifndef TEST_H
#define TEST_H

#ifndef TOHOST
#define TOHOST  0x10000          // overridden for the relocated Spike cross-check build
#endif
#define TESTNUM gp

#define TEST_BEGIN            \
        .section .text.init;  \
        .globl _start;        \
_start:                       \
        li TESTNUM, 0;

// Compare reg against an immediate; long-range jump to fail so tests can be big.
#define CHECK(num, reg, val)  \
        li TESTNUM, num;      \
        li t6, val;           \
        beq reg, t6, 10001f;  \
        j fail;               \
10001:

// Compare two registers.
#define CHECK_REG(num, reg, ref) \
        li TESTNUM, num;      \
        beq reg, ref, 10002f; \
        j fail;               \
10002:

#define TEST_RR(num, inst, res, v1, v2) \
        li a0, v1; li a1, v2; inst a2, a0, a1; CHECK(num, a2, res)

#define TEST_RI(num, inst, res, v1, imm) \
        li a0, v1; inst a2, a0, imm; CHECK(num, a2, res)

#define TEST_BR_TAKEN(num, inst, v1, v2) \
        li TESTNUM, num; li a0, v1; li a1, v2; \
        inst a0, a1, 10003f; j fail; 10003:

#define TEST_BR_NOTTAKEN(num, inst, v1, v2) \
        li TESTNUM, num; li a0, v1; li a1, v2; \
        inst a0, a1, 10004f; j 10005f; 10004: j fail; 10005:

#define TEST_END                         \
pass:                                    \
        li t0, 1;                        \
        li t1, TOHOST;                   \
        sw t0, 0(t1);                    \
10006:  j 10006b;                        \
fail:                                    \
        bnez TESTNUM, 10007f;            \
        li TESTNUM, 0x7ff;               \
10007:  slli TESTNUM, TESTNUM, 1;        \
        ori TESTNUM, TESTNUM, 1;         \
        li t1, TOHOST;                   \
        sw TESTNUM, 0(t1);               \
10008:  j 10008b;

#endif
