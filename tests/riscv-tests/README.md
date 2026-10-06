# Vendored riscv-tests (rv32ui)

Sources copied from https://github.com/riscv-software-src/riscv-tests at
commit `bcffa2b3188b040c611f90dc0b6e422f54775a09` (BSD license, see LICENSE.riscv-tests):

* `isa/rv32ui/*.S` and the `isa/rv64ui/*.S` files they `#include`
* `isa/macros/scalar/test_macros.h`

`env/riscv_test.h` is **ours** (the upstream `env` submodule is not used): it
skips all CSR/trap setup and reports through the tohost MMIO address 0x0001_0000.

Skipped tests (see docs/DESIGN_DECISIONS.md):

| test | reason |
|------|--------|
| `fence_i` | requires self-modifying code (stores into the instruction stream + FENCE.I); this core is Harvard with a read-only imem copy and Zifencei is not implemented |
| `ma_data` | misaligned loads/stores; misaligned accesses are not supported by this core |
