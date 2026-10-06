// perf_counters.sv - cycle / retire / stall / flush counters (32-bit, wrap).
module perf_counters (
    input  logic        clk,
    input  logic        rst,
    input  logic        retire,      // an instruction committed this cycle
    input  logic        stall,       // front end held by a load-use stall
    input  logic        flush,       // control-transfer redirect (pipeline flush)
    output logic [31:0] cycles,
    output logic [31:0] instret,
    output logic [31:0] stall_cycles,
    output logic [31:0] flush_count
);
  always_ff @(posedge clk) begin
    if (rst) begin
      cycles <= '0; instret <= '0; stall_cycles <= '0; flush_count <= '0;
    end else begin
      cycles <= cycles + 32'd1;
      if (retire) instret      <= instret + 32'd1;
      if (stall)  stall_cycles <= stall_cycles + 32'd1;
      if (flush)  flush_count  <= flush_count + 32'd1;
    end
  end
endmodule
