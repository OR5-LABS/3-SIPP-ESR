// arty_top.sv - Digilent Arty A7-100T. 100 MHz oscillator -> MMCM -> core clock.
// LEDs: 0 = clock locked, 1 = running, 2 = finished OK, 3 = finished with error.
module arty_top #(
  parameter int CLK_MHZ = 25,
  parameter     MEMFILE = "firmware.mem"
)(
  input  wire       CLK100,
  input  wire       ck_rst,        // red RESET button, active low
  output wire [3:0] led,
  output wire       uart_rxd_out   // FPGA -> PC
);
  wire fb, clk_mmcm, clk, locked, done;
  wire [31:0] result;

  MMCME2_BASE #(
    .CLKIN1_PERIOD(10.0), .CLKFBOUT_MULT_F(10.0), .DIVCLK_DIVIDE(1),
    .CLKOUT0_DIVIDE_F(1000.0 / CLK_MHZ)
  ) u_mmcm (
    .CLKIN1(CLK100), .CLKFBIN(fb), .CLKFBOUT(fb), .CLKOUT0(clk_mmcm),
    .LOCKED(locked), .PWRDWN(1'b0), .RST(1'b0));
  BUFG u_bufg (.I(clk_mmcm), .O(clk));

  (* ASYNC_REG = "TRUE" *) logic [3:0] rst_sync;
  wire arst = !ck_rst || !locked;
  always_ff @(posedge clk or posedge arst)
    if (arst) rst_sync <= '1; else rst_sync <= {rst_sync[2:0], 1'b0};

  arty_soc #(.CLK_HZ(CLK_MHZ * 1_000_000), .MEMFILE(MEMFILE)) u_soc (
    .clk, .rst(rst_sync[3]), .serial_tx(uart_rxd_out), .result, .done);

  assign led = {done && result != 0, done && result == 0, !done, locked};
endmodule
