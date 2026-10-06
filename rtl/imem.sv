// imem.sv - instruction memory: WORDS x 32-bit, combinational read,
// word-addressed with addr[AW-1:2].  Loaded from +hex=<file> in simulation.
module imem #(
    parameter int WORDS = 16384               // 64 KiB
) (
    /* verilator lint_off UNUSEDSIGNAL */
    // Only addr[AW-1:2] selects a word: fetches are word aligned and the
    // upper bits alias (imem is only ever addressed inside RAM).
    input  logic [31:0] addr,
    /* verilator lint_on UNUSEDSIGNAL */
    output logic [31:0] instr
);
  localparam int AW = $clog2(WORDS) + 2;      // byte-address width

  logic [31:0] mem [0:WORDS-1];

`ifdef MEM_INIT_FILE
  // Synthesis (scripts/synth.py): fixed image so the memory is not empty.
  initial $readmemh(`MEM_INIT_FILE, mem);
`elsif SYNTHESIS
`else
  initial begin : load_image
    string hexfile;
    if ($value$plusargs("hex=%s", hexfile)) $readmemh(hexfile, mem);
  end
`endif

  assign instr = mem[addr[AW-1:2]];
endmodule
