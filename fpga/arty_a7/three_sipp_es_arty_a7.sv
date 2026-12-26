// ============================================================================
// three_sipp_es_arty_a7.sv — Digilent Arty A7-100T top for the 3-SIPP-ESR SoC.
// Device: xc7a100tcsg324-1.  The core clock (CLK_MHZ) comes from an MMCM.
//
//   CLK100        E3    ck_rst  C2 (active-low)
//   led[3:0]      H5 J5 T9 T10   (firmware walking-1 pattern)
//   uart_txd_in   A9 (RX)        uart_rxd_out D10 (TX), 115200-8N1
//
// Provide sw/firmware.mem to the Vivado project as "firmware.mem".
// ============================================================================


module three_sipp_es_arty_a7 #(
  parameter int CLK_MHZ = 50
)(
  input  wire       CLK100,
  input  wire       ck_rst,        // active-low
  output wire [3:0] led,
  input  wire       uart_txd_in,   // RX
  output wire       uart_rxd_out   // TX
);
  wire fb, clk_mmcm, clk, locked;
  // Exact clocks in 5 MHz steps from 40 to 120 MHz (VCO kept at 800..1200 MHz).
  localparam real ODIV = (CLK_MHZ >= 80) ? 10.0 : (CLK_MHZ >= 60) ? 15.0 : 20.0;
  MMCME2_BASE #(
    .CLKIN1_PERIOD(10.0), .CLKFBOUT_MULT_F(CLK_MHZ * ODIV / 100.0), .DIVCLK_DIVIDE(1),
    .CLKOUT0_DIVIDE_F(ODIV)
  ) u_mmcm (
    .CLKIN1(CLK100), .CLKFBIN(fb), .CLKFBOUT(fb), .CLKOUT0(clk_mmcm),
    .LOCKED(locked), .PWRDWN(1'b0), .RST(1'b0));
  BUFG u_bufg (.I(clk_mmcm), .O(clk));

  wire sys_rst;
  three_sipp_es_reset_sync #(.DEPTH(3), .ACTIVE_HIGH(1'b1)) u_rst (
      .clk(clk), .async_rst_in(~ck_rst | ~locked), .sync_rst_out(sys_rst));

  wire [7:0] soc_leds;
  three_sipp_es_fpga #(.CLK_HZ(CLK_MHZ * 1_000_000), .UART_BAUD(115_200),
                  .MEM_WORDS(8192), .MEMFILE("firmware.mem")) u_soc (
      .clk(clk), .rst(sys_rst),
      .leds(soc_leds), .serial_tx(uart_rxd_out), .serial_rx(uart_txd_in),
      .tohost(), .tohost_we()
  );

  assign led = soc_leds[3:0];
endmodule

`default_nettype wire
