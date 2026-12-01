module mixed_delayer
#(
    parameter DATA_WIDTH         = 8,
    parameter MIN_AXIS_LATENCY   = 10, /// patch_size * frame_width
    parameter FIXED_POST_LATENCY = 10  /// >= 1

)
(
    input  wire clk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 RST RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_HIGH" *)
    input  wire rst,


    /// main input stream
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TDATA" *)
    input  wire [DATA_WIDTH - 1 : 0]           s_axis_data,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TVALID" *)
    input  wire                                s_axis_valid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TREADY" *)
    input wire                                 s_axis_ready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TLAST"  *)
    (* X_INTERFACE_MODE = "MONITOR" *)
    input wire                                 s_axis_last,


    /// target place stream
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TVALID" *)
    input  wire                                s_axis_mon_valid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TREADY" *)
    input wire                                 s_axis_mon_ready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TLAST"  *)
    (* X_INTERFACE_MODE = "MONITOR" *)
    input wire                                 s_axis_mon_last,

    // output logic                               data_o_valid,
    output logic [DATA_WIDTH - 1 : 0]          data_o,
    output logic                               valid_o

);
// /// dbg
// logic [2-1:0][3-1:0][8-1:0] data_out      ;
// logic                       data_out_valid;
// /// dbg

// assign data_out       = data_o;
// assign data_out_valid = valid_o;


localparam STATE_NUM = 5;
localparam STATE_WIDTH = $clog2(STATE_NUM);

localparam [STATE_WIDTH-1:0] NO_ST             = 0;
localparam [STATE_WIDTH-1:0] WAIT_OUT_VALID_ST = 1;
localparam [STATE_WIDTH-1:0] VALID_ST          = 2;
localparam [STATE_WIDTH-1:0] NO_IN_VALID_ST    = 3;
localparam [STATE_WIDTH-1:0] FRAME_BOARDER_ST  = 4;

/// better think what to do better
localparam FIFO_DEPTH = MIN_AXIS_LATENCY + 2000;

///(*MARK_DEBUG = "TRUE" *)
logic fifo_pop;
///(*MARK_DEBUG = "TRUE" *)
logic handshake_in;
///(*MARK_DEBUG = "TRUE" *)
logic handshake_out;
///(*MARK_DEBUG = "TRUE" *)
logic last_handshake_in;
///(*MARK_DEBUG = "TRUE" *)
logic last_handshake_out;

///(*MARK_DEBUG = "TRUE" *)
logic [STATE_WIDTH-1:0] state;
logic [STATE_WIDTH-1:0] next_state;

///(*MARK_DEBUG = "TRUE" *)
logic                      fifo_valid;
///(*MARK_DEBUG = "TRUE" *)
logic                      fifo_empty;
logic [DATA_WIDTH - 1 : 0] fifo_data;

assign handshake_in       = s_axis_valid     && s_axis_ready;
assign handshake_out      = s_axis_mon_valid && s_axis_mon_ready;

assign last_handshake_in  = handshake_in     && s_axis_last;

assign last_handshake_out = handshake_out    && s_axis_mon_last;


/// case when new frame comes earlier then previous goes away is considered
/// and may be deleted probably for hdmi case
always_comb begin
    next_state = state;

    if (state == NO_ST)
        next_state = handshake_in ? WAIT_OUT_VALID_ST : state;

    else if (state == WAIT_OUT_VALID_ST)
        next_state = handshake_out ? VALID_ST : state;

    else if (state == VALID_ST)
        next_state = last_handshake_in ? NO_IN_VALID_ST : state;

    else if (state == NO_IN_VALID_ST)
        next_state = last_handshake_out ? NO_ST            :
                     handshake_in       ? FRAME_BOARDER_ST :
                                                     state ;

    else if (state == FRAME_BOARDER_ST)
        next_state = last_handshake_out ? WAIT_OUT_VALID_ST : state ;

    else 
        next_state = state;
end


always_ff @(posedge clk)
if (rst)
    state <= 0;
else 
    state <= next_state;


logic pre_valid;
assign pre_valid = handshake_out ; 

delay_fp #(
    .DATA_WIDTH ( 1                      ),
    .LATENCY    ( FIXED_POST_LATENCY - 1 )
)
delay_fp
(
    .clk        ( clk        ),
    .rst        ( rst        ),
    .inp        ( pre_valid  ),
    .out        ( fifo_pop   )
);


logic fifo_full;

logic in_last_col;
logic in_last_pix;


logic out_last_col;
logic out_last_pix;

///(*MARK_DEBUG = "TRUE" *)
logic [10:0] in_cnt_y;
///(*MARK_DEBUG = "TRUE" *)
logic [10:0] in_cnt_x;


///(*MARK_DEBUG = "TRUE" *)
logic [10:0] out_cnt_y;
///(*MARK_DEBUG = "TRUE" *)
logic [10:0] out_cnt_x;

logic in_end_of;
logic out_end_of;

assign in_end_of   = (in_cnt_y == 1080 - 1);
assign in_last_col = handshake_in && (in_cnt_x == 1920  - 1);
assign in_last_pix = in_last_col         && in_end_of;


assign out_end_of   = (out_cnt_y == 1080 - 1);
assign out_last_col = handshake_out && (out_cnt_x == 1920  - 1);
assign out_last_pix = out_last_col         && out_end_of;


always @(posedge clk)
if (rst)
    in_cnt_x <= 0;
else
    in_cnt_x <= !handshake_in ? in_cnt_x     :
                 in_last_col  ? 0         :
                                 in_cnt_x + 1 ;


always @(posedge clk)
if (rst)
    in_cnt_y <= 0;
else
    in_cnt_y <= !in_last_col ? in_cnt_y     :
                 in_last_pix ? 0         :
                          in_cnt_y + 1 ;

always @(posedge clk)
if (rst)
    out_cnt_x <= 0;
else
    out_cnt_x <= !handshake_out ? out_cnt_x     :
                 out_last_col   ? 0         :
                                  out_cnt_x + 1 ;


always @(posedge clk)
if (rst)
    out_cnt_y <= 0;
else
    out_cnt_y <= !out_last_col ? out_cnt_y     :
                 out_last_pix ? 0         :
                          out_cnt_y + 1 ;


/////////////////////////////////////////
/////                               /////




// assign fifo_valid = !fifo_empty;

custom_fifo_noram
#(
    .DEPTH   ( FIFO_DEPTH  ),
    .WIDTH   ( DATA_WIDTH  )
)
custom_fifo_noram
(
    .CLK     ( clk         ),
    .RST     ( rst         ),
    .EN      ( 1'b1        ),
    .i_peek  ( 1'b0        ),

    .i_rd_en ( fifo_pop    ),
    .i_wr_en ( handshake_in),
    .i_data  ( s_axis_data ),
    
    .o_data  ( fifo_data   ),
    .o_full  ( fifo_full   ),
    .o_empty ( fifo_empty  )
);

// assign valid_o = fifo_valid;
// assign data_o_valid = fifo_pop;
// assign data_o  = fifo_data;
// assign valid_o = fifo_pop;


always_ff @(posedge clk)
    data_o <= fifo_data;


always_ff @(posedge clk)
    valid_o <= fifo_pop;


endmodule