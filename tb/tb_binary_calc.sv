module tb_BinaryCalc;

  reg [7:0] InA, InB, In0, SEL;
  reg InputKey, Clk, ValidCmd, Reset, RW;
  reg [7:0] Addr;
  reg [3:0] Din;
  reg ConfigDiv;

  wire CalcBusy, DoutValid, DataOut, ClkTx;

  BinaryCalc dut (
    .InA(InA), .InB(InB), .In0(In0), .SEL(SEL),
    .InputKey(InputKey), .Clk(Clk), .ValidCmd(ValidCmd),
    .Reset(Reset), .RW(RW), .Addr(Addr),
    .Din(Din), .ConfigDiv(ConfigDiv),
    .CalcBusy(CalcBusy), .DoutValid(DoutValid),
    .DataOut(DataOut), .ClkTx(ClkTx)
  );


  always #5 Clk = ~Clk;

  task unlock_device;
    begin
      ValidCmd = 1;
      #10 InputKey = 1; #10 InputKey = 0;
      #10 InputKey = 1; #10 InputKey = 0;
      #10 ValidCmd = 0;
    end
  endtask

  initial begin
    $monitor("T=%0t | Clk=%b Rst=%b A=%h B=%h SEL=%h RW=%b Addr=%h InKey=%b VCmd=%b Din=%b CfgDiv=%b Busy=%b DoutValid=%b DataOut=%b ClkTx=%b",
             $time, Clk, Reset, InA, InB, SEL, RW, Addr, InputKey, ValidCmd, Din, ConfigDiv,
             CalcBusy, DoutValid, DataOut, ClkTx);

    $dumpfile("dump.vcd");
    $dumpvars;

    // Inițializare
    Clk = 0; Reset = 1;
    InA = 0; InB = 0; In0 = 0; SEL = 0;
    InputKey = 0; ValidCmd = 0; RW = 0;
    Addr = 0; Din = 0; ConfigDiv = 0;

    // Reset
    #20 Reset = 0;

    // Configurare divizor de frecvență
    Din = 4'd4; ConfigDiv = 1; #10;
    ConfigDiv = 0; #20;

    // Deblocare dispozitiv
    unlock_device();

    // Scriere în memorie
    InA = 8'h12; InB = 8'h34; SEL = 8'h02;
    RW = 1; Addr = 8'h01; ValidCmd = 1; #20;
    ValidCmd = 0; #50;

    // Citire din memorie
    unlock_device();
    RW = 0; Addr = 8'h01; ValidCmd = 1; #20;
    ValidCmd = 0; #100;

    // Final
    #200 $finish;
  end

endmodule
