module BinaryCalc(InA,InB,In0,SEL,InputKey,Clk,ValidCmd,Reset,RW,TxDone,CalcBusy,Addr,Din,ConfigDiv,
ClkTx,DoutValid,DataOut);
  input wire [7:0]InA;
  input wire[7:0]InB;
  input wire [7:0]In0;
  input wire [7:0]SEL;
  
  input wire TxDone;
  input wire InputKey;
  input wire Clk;
  input wire ValidCmd;
  input wire Reset;
  input wire RW;
  
  input wire[7:0]Addr;
  
  input wire [3:0]Din;
  input wire ConfigDiv;
  
  output reg CalcBusy;
  output reg DoutValid;
  output reg DataOut;
  output reg ClkTx;
  
  wire Active_wire;
  wire Mode_wire;
  wire CtrlRWMemTmp;
  wire CtrlAccessMemTmp;
  wire [31:0]Dout_wire;
  wire SampleData_wire;
  wire CtrlTransferDataTmp;
  wire TxDone_wire;
  //////Control////////
  electronic_lock myEL (
        .InputKey(InputKey),
        .Clk(Clk),
        .Reset(Reset),
        .ValidCmd(ValidCmd),
        .Active(Active_wire),
        .Mode(Mode_wire)
    );


    Controller_1 myCTRL (
        .ValidCmd(ValidCmd), 
        .Reset(Reset),
        .Clk(Clk),
        .RW(RW),
        .TxDone(TxDone_wire),
        .Active(Active_wire), 
        .Mode(Mode_wire),     
        .AccesMem(CtrlAccessMemTmp),
        .RWMem(CtrlRWMemTmp),
        .SampleData(SampleData_wire),
        .TransferData(CtrlTransferDataTmp),
        .Busy(CalcBusy)
    );
  
  
  wire [7:0] MuxInATmp;
  wire [7:0] MuxInBTmp;
  wire [3:0] MuxSelTmp;
  wire [7:0]AluOutTmp;
  wire [3:0]AluFlagTmp;
  wire N_Active=~Active_wire;
  wire [31:0]ConcatOutTmp;
  wire [31:0]TxDinTmp;
  
  m1 myM1(.InA(InA),.In0(In0),.sel(N_Active),.out(MuxInATmp));
  m2 myM2(.InB(InB),.In0(In0),.sel(N_Active),.out(MuxInBTmp));
  m3 myM3(.SEL(SEL),.In0(In0),.sel(N_Active),.out(MuxSelTmp));
  
  ALU myALU(.a(MuxInATmp), .b(MuxInBTmp),.sel(MuxSelTmp) ,.out(AluOutTmp), .flag(AluFlagTmp));
  
  concatenator myCON( .InA(MuxInATmp), .InB(MuxInBTmp), .InC(AluOutTmp), .InD(MuxSelTmp), .InE(AluFlagTmp),.Out(ConcatOutTmp));
  
  memory myMEM(.Din(ConcatOutTmp), .Addr(Addr), .R_W(CtrlRWMemTmp), .Valid(CtrlAccessMemTmp),.Reset(Reset), .Clk(Clk), .Dout(Dout_wire));
  
  m4 myM4(.In0(ConcatOutTmp), .In1(Dout_wire), .sel(Mode_wire), .out(TxDinTmp));
  
  frequency_divider myFD(.Din(Din), .ConfigDiv(ConfigDiv), .Reset(Reset), .Clk(Clk), .Enable(Active_wire), .ClkOut(ClkTx));
  
  
  serial_transceiver myST(.DataIn(TxDinTmp), .Sample(SampleData_wire), .StartTx(CtrlTransferDataTmp), .TxDone(TxDone_wire), .Clk(Clk), .Reset(Reset), .ClkTx(ClkTx), .Dout(DataOut), .TxBusy(DoutValid));
  
endmodule

module m1(InA,In0,sel,out);
  input [7:0]InA;
  input [7:0]In0;
  input sel;
  output reg [7:0]out;
  always @(*) begin
    case(sel) 
      1'b1: out = InA;
      1'b0: out = In0;
      default: out = 8'd0;
    endcase
  end
endmodule

module m2(InB,In0,sel,out);
  input [7:0]InB;
  input [7:0]In0;
  input sel;
  output reg [7:0]out;
  always @(*) begin
    case(sel) 
      1'b1: out = InB;
      1'b0: out = In0;
      default: out = 8'd0;
    endcase
  end
endmodule

module m3(SEL,In0,sel,out);
  input [7:0]SEL;
  input [7:0]In0;
  input sel;
  output reg [3:0]out;
  always @(*) begin
    case(sel) 
      1'b1: out = SEL[3:0];
      1'b0: out = In0[3:0];
      default: out = 4'd0;
    endcase
  end
endmodule

module ALU(a,b,sel,out,flag,carry);
  input [7:0]a;
  input [7:0]b;
  input [3:0]sel;
  output reg [7:0]out;
  output reg [3:0]flag;
  output  reg carry;
  reg[8:0] temp;
  
  always @(*) begin
    flag = 0;
    if(sel==4'd0) begin
    	temp = a+b;
    	out = temp[7:0]; 
    	carry = temp[8];
      if(temp > 8'd255) begin
        flag = 4'd1;
      end
    end
    else if(sel==4'd1) begin
      out = a-b;
      if(a<b) begin
        flag=4'd3;
      end
    end
    else if(sel==4'd2) begin
      out = a*b;
      if(a>4'd15 && b>4'd15) begin
        flag=4'd2;
      end
    end
    else if(sel==4'd3) begin
      out = a/b;
      if(a<b) begin
        flag=4'd3;
      end
    end
    else if(sel==4'd4) begin
      temp={1'b0,a} << b;
      out = temp[7:0]; 
      carry = temp[8]; 
    end
    else if(sel==4'd5) begin
      temp={a,1'b0}>>b;
      out = temp[8:1];
      carry = temp[0];  
    end
    else if(sel==4'd6) begin
      out = a & b;
    end
    else if(sel==4'd7) begin
      out = a | b;
    end
    else if(sel==4'd8) begin
	  out = a ^ b;
    end
    else if(sel==4'd9) begin
      out=  ~(a ^ b);
    end
    else if(sel==4'd10) begin
      out = ~(a & b);
    end
    else if(sel==4'd11) begin
      if(a>b) begin
        out=8'd1;
      end
       else
        out=8'd0;
    end
    else if(sel==4'd12) begin
      if(a==b) begin
        out=8'd1;
      end
      else
        out=8'd0;
    end
    else begin
    	out=8'd0;
    	flag=4'd0;
    end
  end
endmodule
  
  module electronic_lock(
  input wire InputKey,               
  input wire Clk,       
  input wire Reset,
  input wire ValidCmd,
  output reg Active,
  output reg Mode    
);

  
  typedef enum logic [2:0] {
    IDLE = 3'b000,
    S1   = 3'b001,
    S2   = 3'b010,
    S3   = 3'b011,
    S4   = 3'b100,
    S5   = 3'b101
  } state_t;

  reg[2:0] current_state, next_state;


  always @(posedge Clk or posedge Reset) begin
    if (Reset) begin
     current_state <= IDLE;
     Active <= 1'b0;
     Mode   <= 1'b0;
    end
    else begin 
      current_state <= next_state;
  end
  end

  
  always @(*) begin
    next_state = current_state;

    case (current_state)
      IDLE: begin
        if (ValidCmd) next_state = S1;
      end
      S1: begin
        if (InputKey==1) next_state = S2;
        else next_state = IDLE;  
      end
      S2: begin
        if (InputKey==0) next_state = S3;
        else next_state = IDLE;
      end
      S3: begin
        if (InputKey==1) next_state = S4;
        else next_state = IDLE;
      end
      S4: begin
        if(InputKey==0) next_state = S5;
        else next_state=IDLE;
      end
      S5: begin
			next_state=IDLE;
      end
      default: next_state = IDLE;
    endcase
  end
  always @(posedge Clk or posedge Reset) begin
    if(Reset) begin
      Active <= 1'b0;
      Mode   <= 1'b0;
    end else begin
      case(current_state)
        S5: begin
          Mode <= InputKey;
           Active <=1'b1;
        end
        default: begin
            Active <= Active; 
            Mode   <= Mode;
            end
      endcase
    end    
  end
endmodule


module Controller_1( input wire ValidCmd,Reset,Clk,RW,TxDone,Active,Mode,
output reg AccesMem, RWMem, SampleData,TransferData,Busy);
  
  typedef enum logic [2:0] {
        IDLE          = 3'b000,
        WRITE_MEMORY  = 3'b001,
    	SAMPLE_SERIAL = 3'b010,
    	START_TRANSFER = 3'b011,
    	WAIT_TX_DONE   = 3'b100,
    	READMEMORY = 3'b101
    } state_t;
  
  state_t current_state, next_state;
  
  always @(posedge Clk or posedge Reset) begin
    if(Reset) begin
      current_state <= IDLE;
    end
    else current_state <= next_state;
  end
  always @(*) begin
    case(current_state)
      IDLE: begin
        if (ValidCmd && Active && Mode && RW) begin
            next_state = WRITE_MEMORY;
        end else if(ValidCmd && Active && Mode && !RW) begin
            next_state = READMEMORY;
        end else if (ValidCmd && Active && !Mode) begin
            next_state = SAMPLE_SERIAL;
        end
        else begin
            next_state = IDLE;
        end
      end
      WRITE_MEMORY: begin
        if (ValidCmd && Active && Mode && RW) begin
            next_state = WRITE_MEMORY;
        end
        else begin
            next_state = IDLE;
        end
      end
      READMEMORY: begin
    	if(ValidCmd && Active && Mode && !RW) begin
        next_state = SAMPLE_SERIAL;
       end else begin
        next_state = IDLE;
    	end
	   end
       SAMPLE_SERIAL: begin
         if (Active && !TxDone) begin
          next_state = START_TRANSFER;
         end else begin
           next_state=IDLE;
         end
      end
       START_TRANSFER: begin
         if (!TxDone && Active && !Mode) begin
          next_state = WAIT_TX_DONE;
         end else begin
           next_state=IDLE;
         end
      end
       WAIT_TX_DONE: begin
         if (!TxDone && Active) begin
          next_state = WAIT_TX_DONE;
         end else begin
           next_state=IDLE;
         end
      end
      default: next_state = IDLE;
    endcase
  end       
   always @(*) begin
        AccesMem = 0;
        RWMem    = 0;
        Busy     = 0;
        SampleData = 0;
        TransferData = 0;

        case (current_state)
            WRITE_MEMORY: begin
                AccesMem = 1;
                RWMem    = 1; 
                Busy     = 1;
            end
          
           READMEMORY: begin
              AccesMem=1;
              RWMem=0;
              Busy=1;
           end
          
          SAMPLE_SERIAL: begin
            SampleData = 1;
            Busy=1;
          end
             
          START_TRANSFER: begin
            TransferData = 1;
            Busy=1;
          end
          
          WAIT_TX_DONE: begin
        	Busy = 1;
      	end
          
     endcase
  end     
endmodule
  
  module concatenator(InA,InB,InC,InD,InE,Out);
  input [7:0]InA;
  input [7:0]InB;
  input [7:0]InC;
  input [3:0]InD;
  input [3:0]InE;
  output [31:0]Out;
  
  assign Out={InE, InD, InC, InB, InA};
  
endmodule
  
module memory #(parameter WIDTH=8, parameter DATA_WIDTH=32 )(
  input [DATA_WIDTH-1:0] Din,
  input [WIDTH-1:0] Addr,
  input  wire R_W, Valid,
  input wire Reset,Clk,
  output reg [DATA_WIDTH-1:0]Dout);
   
  reg [DATA_WIDTH-1:0] mem [0:(1<<WIDTH)-1];
  integer i;
  
  
  always @(posedge Clk or posedge Reset) begin
    if(Reset) begin
      for (i = 0; i < (1<<WIDTH); i = i + 1)
           mem[i] <= {DATA_WIDTH{1'b0}};
      Dout<={DATA_WIDTH{1'b0}};
    end
    else begin
      if(!Valid) begin
        Dout <= 0;
      end
      else begin
        if(!R_W) begin
          Dout <= mem[Addr];
        end
        else begin
          mem[Addr] <= Din;
        end
      end
    end
  end
endmodule
  
  module m4(In1,In0,sel,out);
  input [31:0]In1;
  input [31:0]In0;
  input sel;
    output reg [31:0]out;
  always @(*) begin
    case(sel) 
      1'b1: out = In1;
      1'b0: out = In0;
      default: out = 32'd0;
    endcase
  end
endmodule
  
    module frequency_divider(Din, ConfigDiv, Reset, Clk, Enable, ClkOut);
  input [3:0]Din;
  input ConfigDiv, Reset, Clk, Enable;
  output reg ClkOut;
  
  reg [3:0]T;
  reg [3:0] counter = 0;
  
  always @(posedge Clk or posedge Reset) begin 
    if(Reset) begin
      ClkOut <=1'b0;
      T <=4'd2;
      counter <= 0;
    end
    else begin
      if(ConfigDiv) begin
        T <=  Din;
        ClkOut <= 1'b0; 
        counter <= 0;
      end 
    	else if (!Enable || T == 0) begin
            ClkOut <= 1'b0;
            counter <= 0;
        end
        else begin
          if(counter==T-1)begin
           ClkOut <= ~ClkOut;
          counter <= 0;
        end
          else begin 
            counter <= counter + 1;
        end
      end
    end
  end
endmodule                      
                          
                          
                          
  module serial_transceiver #(parameter DATA_WIDTH=32)(
  input wire[DATA_WIDTH-1:0] DataIn,
  input wire Sample, StartTx, Reset, Clk, ClkTx,
  output reg Dout, TxBusy, TxDone);
  
  reg [DATA_WIDTH-1:0] shift_reg;
  reg [$clog2(DATA_WIDTH+1)-1:0] bit_count;
   
  localparam idle=2'b00;
  localparam load=2'b10;
  localparam send=2'b01;
  localparam done=2'b11;
  
  reg [1:0]current_state, next_state;
  
  always @(posedge Clk or posedge Reset) begin
    if(Reset) begin
      current_state <= idle;
      TxDone <= 0;
   end
     else begin
       current_state<= next_state;
     end
  end
  always @(*) begin
    case(current_state) 
      idle: begin
          if (Sample && StartTx) begin
        		next_state = idle;
        end else if (Sample && !StartTx) begin
                  next_state = idle;
           end else if(StartTx && !Sample)
                    next_state = load;
            end
       
      
    load: begin
      next_state = send;
      end
      
    send: begin
       
      if (bit_count == DATA_WIDTH) begin
          next_state = done;
        end else begin
          next_state = send;                   
       end
    end
    done: begin
        next_state = idle;
      end
    default : next_state=idle;
    endcase
  end
  
      always @(posedge Clk or posedge Reset) begin
    if(Reset) begin
      shift_reg <= 0;
      TxDone    <= 0;
    end else begin
            TxDone <= 0;
    case (current_state)
      idle: begin
         if (Sample && !StartTx) begin
          shift_reg <= DataIn;
          $display("Sample activ - DataIn stocat: %h", DataIn);
        end
        else if (Sample && StartTx) begin
          $display("Eroare: Sample si StartTx active simultan");
        end
      end

      load: begin
        shift_reg <= DataIn;
      end

      done: begin
        TxDone <= 1;
      end
    endcase
    end
  end
  always @(posedge ClkTx or posedge Reset) begin
    if (Reset) begin
    Dout <= 0;
    bit_count <= 0;
    TxBusy <= 0;
  end else begin
    case (current_state)
       load: begin
         bit_count <= 0;
    end
      send: begin
        if (bit_count == 0) 
        TxBusy <= 1;
         else if (bit_count == DATA_WIDTH) 
          TxBusy <= 0;
        
    	Dout <= shift_reg[DATA_WIDTH-1];
    	shift_reg <= shift_reg << 1;
    	bit_count <= bit_count + 1;
      end
    endcase
  end
  end
      endmodule
