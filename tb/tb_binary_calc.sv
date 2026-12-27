module tb_BinaryCalc;

  reg [7:0] InA, InB, In0, SEL, Addr;
  reg [3:0] Din;
  reg       InputKey, Clk, ValidCmd, Reset, RW, ConfigDiv;

  wire      CalcBusy, DoutValid, DataOut, ClkTx;

  integer    pass_count = 0;
  integer    fail_count = 0;
  reg [31:0] rx_data;

  BinaryCalc dut (
    .InA(InA), .InB(InB), .In0(In0), .SEL(SEL),
    .InputKey(InputKey), .Clk(Clk), .ValidCmd(ValidCmd),
    .Reset(Reset), .RW(RW), .Addr(Addr),
    .Din(Din), .ConfigDiv(ConfigDiv),
    .CalcBusy(CalcBusy), .DoutValid(DoutValid),
    .DataOut(DataOut), .ClkTx(ClkTx)
  );

  always #5 Clk = ~Clk;

  initial begin
    #50000;
    $display("[TIMEOUT] Simulation hung - check Controller_1 / DoutValid / CalcBusy.");
    $display("SUMMARY: %0d PASSED, %0d FAILED", pass_count, fail_count);
    $finish;
  end

  task reset_and_cfg(input [3:0] div_val);
    begin
      Reset = 1'b1; ValidCmd = 1'b0; InputKey = 1'b0; RW = 1'b0; ConfigDiv = 1'b0;
      InA = 8'd0; InB = 8'd0; In0 = 8'd0; SEL = 8'd0; Addr = 8'd0; Din = 4'd0;
      repeat (2) @(negedge Clk);
      Reset = 1'b0;
      Din = div_val; ConfigDiv = 1'b1;
      @(negedge Clk);
      ConfigDiv = 1'b0;
      @(negedge Clk);
    end
  endtask

  task unlock_device(input mode_bit);
    begin
      @(negedge Clk);
      ValidCmd = 1'b1; InputKey = 1'b0;
      @(negedge Clk); // IDLE -> S1
      InputKey = 1'b1;
      @(negedge Clk); // S1 -> S2
      InputKey = 1'b0;
      @(negedge Clk); // S2 -> S3
      InputKey = 1'b1;
      @(negedge Clk); // S3 -> S4
      InputKey = 1'b0;
      @(negedge Clk); // S4 -> S5
      ValidCmd = 1'b0; InputKey = mode_bit;
      @(negedge Clk); // S5 -> IDLE (Active <= 1, Mode <= mode_bit)
      InputKey = 1'b0;
    end
  endtask

  task receive_packet(output [31:0] rx_word);
    integer i;
    begin
      rx_word = 32'd0;
      @(posedge DoutValid);
      for (i = 0; i < 32; i = i + 1) begin
        @(negedge ClkTx);
        rx_word = {rx_word[30:0], DataOut};
      end
      wait (!CalcBusy);
      @(negedge Clk);
    end
  endtask

  task check_packet(
    input [31:0]     got,
    input [31:0]     expected,
    input [8*24-1:0] test_name
  );
    begin
      if (got === expected) begin
        pass_count = pass_count + 1;
        $display("[PASS] %0s | got=%h", test_name, got);
      end else begin
        fail_count = fail_count + 1;
        $display("[FAIL] %0s | got=%h exp=%h", test_name, got, expected);
      end
    end
  endtask

  task run_direct_test(
    input [7:0]      a,
    input [7:0]      b,
    input [7:0]      sel,
    input [31:0]     expected,
    input [8*24-1:0] test_name
  );
    begin
      InA = a; InB = b; SEL = sel; RW = 1'b0;
      ValidCmd = 1'b1;
      @(negedge Clk);
      ValidCmd = 1'b0;
      receive_packet(rx_data);
      check_packet(rx_data, expected, test_name);
    end
  endtask

  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_BinaryCalc);
    Clk = 1'b0;


    reset_and_cfg(4'd4);
    unlock_device(1'b0);

    run_direct_test(8'h12, 8'h34, 8'h02, 32'h22a83412, "Direct MUL overflow");
    run_direct_test(8'hFF, 8'h02, 8'h00, 32'h100102ff, "Direct ADD overflow");
    run_direct_test(8'h05, 8'h0A, 8'h01, 32'h31fb0a05, "Direct SUB underflow");
    run_direct_test(8'h0A, 8'h00, 8'h03, 32'h4300000a, "Direct DIV by zero");

    // --- GROUP B: Memory Mode (Mode = 1) ---
    reset_and_cfg(4'd4);
    unlock_device(1'b1);

    // Write 100 * 3 = 300 (overflow -> 32'h222c0364) to Addr 8'h05
    InA = 8'h64; InB = 8'h03; SEL = 8'h02; Addr = 8'h05; RW = 1'b1;
    ValidCmd = 1'b1;
    @(negedge Clk);
    ValidCmd = 1'b0;
    repeat (2) @(negedge Clk);

    InA = 8'hAA; InB = 8'hBB; SEL = 8'h07; Addr = 8'h05; RW = 1'b0;
    ValidCmd = 1'b1;
    @(negedge Clk);
    ValidCmd = 1'b0;
    receive_packet(rx_data);
    check_packet(rx_data, 32'h222c0364, "Memory READ back");

    $display("====================================");
    $display("SUMMARY: %0d PASSED, %0d FAILED", pass_count, fail_count);
    $display("====================================");
    #20 $finish;
  end

endmodule
