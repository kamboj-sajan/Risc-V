/* Shared linker script: one 64 KiB RAM image at 0x0, entry at 0x0.
   tohost is an MMIO address (0x0001_0000), not a section. */
OUTPUT_ARCH("riscv")
ENTRY(_start)

MEMORY
{
  RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 0x10000
}

SECTIONS
{
  .text : {
    *(.text.init)
    *(.text .text.*)
  } > RAM
  .rodata : ALIGN(4) { *(.rodata .rodata.* .srodata .srodata.*) } > RAM
  .data   : ALIGN(4) { *(.data .data.* .sdata .sdata.* .tohost) } > RAM
  .bss (NOLOAD) : ALIGN(4) {
    __bss_start = .;
    *(.sbss .sbss.* .bss .bss.* COMMON)
    . = ALIGN(4);
    __bss_end = .;
  } > RAM
  _end = .;
  __stack_top = 0xFFF0;
  ASSERT(_end <= 0xC000, "image too large: leave at least 16 KiB for the stack")
  /DISCARD/ : { *(.note.* .comment .eh_frame) }
}
