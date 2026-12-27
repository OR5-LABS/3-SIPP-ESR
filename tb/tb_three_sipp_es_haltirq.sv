// ============================================================================
// tb_three_sipp_es_haltirq.sv — interrupts against debug halt and single-step. The timer line
// is always high; every round of a loop enables interrupts for exactly one instruction
// boundary, so every round must take one interrupt, wherever a halt request arrives.
// While single-stepping no interrupt is taken (dcsr.stepie reads 0).
// Reports HALTIRQ: PASS / HALTIRQ: FAIL.
// ============================================================================
`timescale 1ns/1ps

module tb_three_sipp_es_haltirq;
  logic clk = 1'b0; always #5 clk = ~clk;
  logic rst;
  logic tck = 1'b0, tms = 1'b0, tdi = 1'b0, tdo;

  logic [31:0] tohost; logic tohost_we;
  logic        rv; logic [31:0] rpc, rins, rval; logic rwe; logic [4:0] rrd;

  three_sipp_es_soc dut (
    .clk(clk), .rst(rst), .tck(tck), .tms(tms), .tdi(tdi), .tdo(tdo),
    .tohost(tohost), .tohost_we(tohost_we),
    .retire_valid(rv), .retire_pc(rpc), .retire_instr(rins),
    .retire_rd_we(rwe), .retire_rd(rrd), .retire_rd_val(rval)
  );

  integer i, errors = 0;
  reg [63:0] dump, cap;

  task automatic tck_cyc(input bit tms_v, input bit tdi_v);
    begin
      tms = tms_v; tdi = tdi_v; @(posedge clk);
      tck = 1'b1; repeat (3) @(posedge clk);
      tck = 1'b0; repeat (3) @(posedge clk);
    end
  endtask
  task automatic jtag_reset; begin
    for (i=0;i<6;i++) tck_cyc(1,0); tck_cyc(0,0);
  end endtask
  task automatic scan_dr(input int n, input [63:0] din, output [63:0] dout);
    int k; begin
      dout = 0;
      tck_cyc(1,0); tck_cyc(0,0);
      while (dut.u_dbg.tap != 4) tck_cyc(0,0);
      for (k=0;k<n;k++) begin dout[k] = tdo; tck_cyc((k==n-1)?1'b1:1'b0, din[k]); end
      tck_cyc(1,0); tck_cyc(0,0);
    end
  endtask
  task automatic scan_ir(input [4:0] irval);
    int k; begin
      tck_cyc(1,0); tck_cyc(1,0); tck_cyc(0,0);
      while (dut.u_dbg.tap != 11) tck_cyc(0,0);
      for (k=0;k<5;k++) tck_cyc((k==4)?1'b1:1'b0, irval[k]);
      tck_cyc(1,0); tck_cyc(0,0);
    end
  endtask
  task automatic dmi_write(input [6:0] a, input [31:0] d);
    begin scan_dr(41, {23'd0, a, d, 2'd2}, dump); end
  endtask
  task automatic dmi_read(input [6:0] a, output [31:0] d);
    begin
      scan_dr(41, {23'd0, a, 32'd0, 2'd1}, dump);
      scan_dr(41, {23'd0, 7'd0, 32'd0, 2'd0}, cap);
      d = cap[33:2];
    end
  endtask
  function [31:0] arcmd(input bit wr, input [15:0] regno);
    arcmd = (3'd2<<20) | (1<<17) | (wr<<16) | regno;
  endfunction

  localparam [6:0] DATA0=7'h04, DMCONTROL=7'h10, DMSTATUS=7'h11, COMMAND=7'h17;
  reg [31:0] v, idcode, dpc_v, dcsr_v, mem_before;
  integer    halts;

  // ---- helpers --------------------------------------------------------------
  // write a CSR (regno) via abstract command
  task automatic csr_wr(input [15:0] regno, input [31:0] d);
    begin dmi_write(DATA0, d); dmi_write(COMMAND, arcmd(1'b1, regno)); end
  endtask
  task automatic csr_rd(input [15:0] regno, output [31:0] d);
    begin dmi_write(COMMAND, arcmd(1'b0, regno)); dmi_read(DATA0, d); end
  endtask
  // halt the hart and wait for allhalted
  task automatic do_halt(output bit ok);
    begin
      dmi_write(DMCONTROL, 32'h8000_0001);
      halts = 0;
      for (i=0;i<40;i++) begin dmi_read(DMSTATUS, v); if (v[9]) begin halts=1; i=40; end end
      ok = (halts==1);
    end
  endtask
  // resume, then poll dmstatus: returns re-halted? within a bounded window.
  task automatic resume_and_watch(input int cycles, output bit rehalted);
    begin
      dmi_write(DMCONTROL, 32'h4000_0001);   // resumereq
      // let it run for a while, polling for a spontaneous (trigger) halt
      rehalted = 1'b0;
      for (i=0;i<cycles;i++) begin
        dmi_read(DMSTATUS, v);
        if (v[9]) begin rehalted = 1'b1; i=cycles; end
      end
    end
  endtask

  // trigger CSR regnos
  localparam [15:0] TSELECT=16'h07A0, TDATA1=16'h07A1, TDATA2=16'h07A2;
  // mcontrol6 tdata1 fields: type6(31:28) | action(12) | m(6) | execute(2)|store(1)|load(0)
  localparam [31:0] MC6_EXEC_DBG  = 32'h6000_1044; // execute, action=debug, m
  localparam [31:0] MC6_STORE_DBG = 32'h6000_1042; // store,   action=debug, m
  bit ok;

  initial begin
    // program memory
    for (i=0;i<8192;i++) begin dut.imem[i]=32'h00000013; dut.dram[i]=32'h0; end
    // x9 = 0x02004000 (mtimecmp = 0: the timer line stays high), mie.MTIE = 1
    // loop: csrsi mstatus,8 ; csrci mstatus,8 ; addi x21,x21,1 ; j loop
    // handler: addi x20,x20,1 ; return with MIE = 0 to the csrci
    dut.imem[0]  = 32'h04000293;   // li   x5,0x40 (handler)
    dut.imem[1]  = 32'h30529073;   // csrw mtvec,x5
    dut.imem[2]  = 32'h020044b7;   // lui  x9,0x2004
    dut.imem[3]  = 32'h0004a023;   // sw   x0,0(x9)
    dut.imem[4]  = 32'h0004a223;   // sw   x0,4(x9)
    dut.imem[5]  = 32'h08000313;   // li   x6,0x80
    dut.imem[6]  = 32'h30431073;   // csrw mie,x6
    dut.imem[7]  = 32'h00000013;   // nop
    dut.imem[8]  = 32'h30046073;   // 0x20 loop: csrsi mstatus,8
    dut.imem[9]  = 32'h30047073;   // 0x24 csrci mstatus,8
    dut.imem[10] = 32'h001a8a93;   // 0x28 addi x21,x21,1
    dut.imem[11] = 32'hff5ff06f;   // 0x2c j loop
    dut.imem[16] = 32'h001a0a13;   // 0x40 handler: addi x20,x20,1
    dut.imem[17] = 32'h08000393;   // li   x7,0x80
    dut.imem[18] = 32'h3003b073;   // csrc mstatus,x7   (MPIE = 0)
    dut.imem[19] = 32'h30200073;   // mret

    rst = 1'b1; repeat (6) @(posedge clk); rst = 1'b0;
    repeat (40) @(posedge clk);

    jtag_reset;
    scan_dr(32, 64'd0, cap); idcode = cap[31:0];
    if (idcode !== 32'h5349_5031) begin $display("[TRG] FAIL idcode=%08x", idcode); errors++; end
    else $display("[TRG] ok   idcode = %08x", idcode);
    scan_ir(5'h11);
    dmi_write(DMCONTROL, 32'h0000_0001);   // dmactive

    // 1: halts at many points: one interrupt per round of the loop, none lost, none twice
    for (int n = 0; n < 60; n++) begin
      do_halt(ok);
      if (!ok) begin $display("[HI] FAIL: no halt"); errors++; end
      check_counts(0);
      repeat (n) @(posedge clk);
      dmi_write(DMCONTROL, 32'h4000_0001);     // resume
      repeat (5*n + 3) @(posedge clk);
    end
    // 2: single-step: dcsr.stepie = 0, so no step enters the handler
    do_halt(ok);
    csr_rd(16'h07B1, v);
    while (v >= 32'h40) begin                  // leave the handler first
      dmi_write(DMCONTROL, 32'h4000_0001); repeat (7) @(posedge clk); do_halt(ok); csr_rd(16'h07B1, v);
    end
    csr_rd(16'h1014, c20); pc0 = v;
    csr_wr(16'h07B0, 32'h0000_0004);           // dcsr.step
    for (int n = 0; n < 24; n++) begin
      dmi_write(DMCONTROL, 32'h4000_0001);
      repeat (40) @(posedge clk);
      csr_rd(16'h07B1, v);
      pc0 = (pc0 == 32'h2c) ? 32'h20 : pc0 + 4;
      if (v !== pc0) begin $display("[HI] FAIL: step %0d: dpc=%08x expected %08x", n, v, pc0); errors++; n = 24; end
    end
    csr_rd(16'h1014, v);
    if (v !== c20) begin $display("[HI] FAIL: interrupt taken while stepping"); errors++; end
    // 3: running again: interrupts are back, one per round
    csr_rd(16'h1015, c21); csr_rd(16'h1014, c20); base = c21 - c20;
    csr_wr(16'h07B0, 32'h0000_0000);
    for (int n = 0; n < 20; n++) begin
      dmi_write(DMCONTROL, 32'h4000_0001); repeat (200 + n) @(posedge clk); do_halt(ok); check_counts(base);
    end
    csr_rd(16'h1014, v);
    if (v < c20 + 20) begin $display("[HI] FAIL: no interrupts after stepping"); errors++; end
    if (errors == 0) $display("HALTIRQ: PASS"); else $display("HALTIRQ: FAIL (%0d)", errors);
    $finish;
  end
  // rounds (x21) against interrupts (x20): the interrupt of the running round may be counted already
  logic [31:0] c20, c21, pc0, base;
  task automatic check_counts(input logic [31:0] b);
    logic [31:0] x20, x21, d;
    csr_rd(16'h1014, x20); csr_rd(16'h1015, x21); d = x21 - x20 - b;
    if (d !== 32'd0 && d !== 32'hFFFF_FFFF) begin
      $display("[HI] FAIL: %0d rounds, %0d interrupts, offset %0d", x21, x20, $signed(b)); errors++;
    end
  endtask
endmodule
