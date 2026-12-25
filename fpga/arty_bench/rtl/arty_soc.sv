// arty_soc.sv - minimal benchmark SoC for 3-SIPP-ESR on the Arty A7-100T.
// Block RAM reads are clocked on the FALLING edge: an address presented after a rising edge
// returns data before the next one, so the core sees the same zero-wait-state memory
// timing as in RTL simulation.
//   0x0000_0000 IMEM 64 KB (code, rodata, .data image; data port read-only)
//   0x8000_0000 DRAM 32 KB
//   0x1000_0000 W: UART TX byte      0x1000_0004 R: bit0 = TX busy
//   0x2000_0000 W: done/result (LEDs)  0x2000_0008 R: free-running cycle counter
module arty_soc #(
  parameter int    CLK_HZ     = 25_000_000,
  parameter int    BAUD       = 115_200,
  parameter int    IMEM_WORDS = 16384,
  parameter int    DRAM_WORDS = 8192,
  parameter        MEMFILE    = "firmware.mem"
)(
  input  wire         clk,
  input  wire         rst,
  output wire         serial_tx,
  output logic [31:0] result,
  output logic        done
);
  localparam int IAW = $clog2(IMEM_WORDS), DAW = $clog2(DRAM_WORDS);

  wire [31:0] imem_addr, dmem_addr, dmem_wdata;
  wire        dmem_re, dmem_we;
  wire [3:0]  dmem_be;
  logic [31:0] imem_rdata, dmem_rdata;

  three_sipp_es_core u_core (
    .clk, .rst, .imem_addr, .imem_rdata, .dmem_addr, .dmem_re, .dmem_we, .dmem_be,
    .dmem_wdata, .dmem_rdata, .irq_timer(1'b0), .irq_soft(1'b0), .irq_ext(1'b0),
    .retire_valid(), .retire_pc(), .retire_instr(), .retire_rd_we(), .retire_rd(), .retire_rd_val(),
    .dbg_haltreq(1'b0), .dbg_resumereq(1'b0), .dbg_halted(), .dbg_ar_valid(1'b0),
    .dbg_ar_write(1'b0), .dbg_ar_csr(1'b0), .dbg_ar_regno(12'd0), .dbg_ar_wdata(32'd0),
    .dbg_ar_rdata(), .dbg_ar_done());

  // ---- memories ----------------------------------------------------------
  (* ram_style = "block" *) logic [31:0] imem [0:IMEM_WORDS-1];
  (* ram_style = "block" *) logic [7:0]  d0 [0:DRAM_WORDS-1], d1 [0:DRAM_WORDS-1],
                                         d2 [0:DRAM_WORDS-1], d3 [0:DRAM_WORDS-1];
  initial $readmemh(MEMFILE, imem);

  wire in_imem = dmem_addr[31:16] == 16'h0000;
  wire in_dram = dmem_addr[31:16] == 16'h8000;
  wire [DAW-1:0] didx = dmem_addr[DAW+1:2];
  logic [31:0] imem_q, dram_q;

  always_ff @(negedge clk) imem_rdata <= imem[imem_addr[IAW+1:2]];
  always_ff @(negedge clk) imem_q     <= imem[dmem_addr[IAW+1:2]];
  // Writes commit on the RISING edge that ends the store cycle, so the store path
  // (address + bounds check -> write enable) has a full period. A following load
  // reads on the next falling edge and sees the new data.
  always_ff @(posedge clk) begin
    if (dmem_we && in_dram) begin
      if (dmem_be[0]) d0[didx] <= dmem_wdata[7:0];
      if (dmem_be[1]) d1[didx] <= dmem_wdata[15:8];
      if (dmem_be[2]) d2[didx] <= dmem_wdata[23:16];
      if (dmem_be[3]) d3[didx] <= dmem_wdata[31:24];
    end
  end
  always_ff @(negedge clk) dram_q <= {d3[didx], d2[didx], d1[didx], d0[didx]};

  // ---- peripherals -------------------------------------------------------
  logic [31:0] cycles;
  always_ff @(posedge clk) cycles <= rst ? 32'd0 : cycles + 32'd1;

  localparam int DIV = CLK_HZ / BAUD;
  logic [9:0] tx_shift;
  logic [3:0] tx_bits;
  logic [15:0] tx_cnt;
  wire tx_busy  = tx_bits != 0;
  wire tx_write = dmem_we && dmem_addr == 32'h1000_0000 && !tx_busy;
  assign serial_tx = tx_busy ? tx_shift[0] : 1'b1;

  always_ff @(posedge clk) begin
    if (rst) begin
      tx_bits <= 0; tx_cnt <= 0; tx_shift <= '1;
    end else if (tx_write) begin
      tx_shift <= {1'b1, dmem_wdata[7:0], 1'b0}; tx_bits <= 4'd10; tx_cnt <= 16'(DIV-1);
    end else if (tx_busy) begin
      if (tx_cnt == 0) begin
        tx_shift <= {1'b1, tx_shift[9:1]}; tx_bits <= tx_bits - 4'd1; tx_cnt <= 16'(DIV-1);
      end else tx_cnt <= tx_cnt - 16'd1;
    end
  end

  always_ff @(posedge clk) begin
    if (rst) begin done <= 1'b0; result <= '0; end
    else if (dmem_we && dmem_addr == 32'h2000_0000) begin done <= 1'b1; result <= dmem_wdata; end
  end

  always_comb begin
    if      (in_dram)                     dmem_rdata = dram_q;
    else if (in_imem)                     dmem_rdata = imem_q;
    else if (dmem_addr == 32'h1000_0004)  dmem_rdata = {31'd0, tx_busy};
    else if (dmem_addr == 32'h2000_0008)  dmem_rdata = cycles;
    else                                  dmem_rdata = 32'd0;
  end

  // synthesis translate_off
  always @(posedge clk) if (!rst && tx_write) $write("%c", dmem_wdata[7:0]);
  // synthesis translate_on
endmodule
