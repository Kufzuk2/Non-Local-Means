
module wrapped_crazy_nlm
#(
    /// this parameters shouldbe small as a defualt,
    /// because otherwise vivado feels bad
    parameter                         SEARCH_SIZE = 3,
    parameter                         PATCH_SIZE  = 3,
    
    parameter                         COLOR_WIDTH = 8,

    parameter                         FRAME_HEIGHT = 1080,
    parameter                         FRAME_WIDTH  = 1920
)

(
    input  wire clk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 RST RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_HIGH" *)
    input  wire rst,
    
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TDATA" *)
    input  wire [3*COLOR_WIDTH - 1 : 0]        s_axis_data,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TVALID" *)
    
    input  wire                              s_axis_valid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TREADY" *)
    
    output wire                              s_axis_ready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TLAST" *)
    
    input  wire                              s_axis_last,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TUSER" *)
    
    input  wire                              s_axis_user,

    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TDATA" *)
    output wire [3*COLOR_WIDTH - 1 : 0]        m_axis_data,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TVALID" *)
    output wire                              m_axis_valid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TREADY" *)
    input  wire                              m_axis_ready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TLAST" *)
    output  wire                             m_axis_last,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TUSER" *)
    output  wire                             m_axis_user,

    output  wire                             ila_dbg_valid_r,
    output  wire                             ila_dbg_valid_b,
    output  wire                             ila_dbg_valid_g,

    output  wire                             ila_dbg_ready_r,
    output  wire                             ila_dbg_ready_b,
    output  wire                             ila_dbg_ready_g

);

wire [COLOR_WIDTH - 1 : 0] r_in;
wire [COLOR_WIDTH - 1 : 0] b_in;
wire [COLOR_WIDTH - 1 : 0] g_in;

wire [COLOR_WIDTH - 1 : 0] r_out;
wire [COLOR_WIDTH - 1 : 0] b_out;
wire [COLOR_WIDTH - 1 : 0] g_out;

wire ready_r;
wire ready_b;
wire ready_g;


wire valid_r;
wire valid_b;
wire valid_g;

assign r_in = s_axis_data[3*COLOR_WIDTH - 1: 2*COLOR_WIDTH];
assign b_in = s_axis_data[2*COLOR_WIDTH - 1: 1*COLOR_WIDTH];
assign g_in = s_axis_data[1*COLOR_WIDTH - 1: 0*COLOR_WIDTH];

assign m_axis_data  = {r_out, b_out, g_out};
assign s_axis_ready = ready_r; 
assign m_axis_valid = valid_r;

assign ila_dbg_ready_r = ready_r;
assign ila_dbg_ready_b = ready_b;
assign ila_dbg_ready_g = ready_g;


assign ila_dbg_valid_r = valid_r;
assign ila_dbg_valid_b = valid_b;
assign ila_dbg_valid_g = valid_g;


crazy_nlm #(
// naive_nlm #(
    .SEARCH_SIZE  ( SEARCH_SIZE  ),
    .PATCH_SIZE   ( PATCH_SIZE   ),
    .COLOR_WIDTH  ( COLOR_WIDTH  ),
    .FRAME_HEIGHT ( FRAME_HEIGHT ),
    .FRAME_WIDTH  ( FRAME_WIDTH  )
)
crazy_nlm_r
(
    .clk          ( clk          ),
    .rst          ( rst          ),
    .s_axis_data  ( r_in         ),
    .s_axis_valid ( s_axis_valid ),
    .s_axis_ready ( ready_r      ),
    .s_axis_last  ( s_axis_last  ),
    .s_axis_user  ( s_axis_user  ),
    .m_axis_data  ( r_out        ),
    .m_axis_valid ( valid_r      ),
    .m_axis_ready ( m_axis_ready ),
    .m_axis_last  ( m_axis_last  ),
    .m_axis_user  ( m_axis_user  )
);



crazy_nlm #(
// naive_nlm #(
    .SEARCH_SIZE  ( SEARCH_SIZE  ),
    .PATCH_SIZE   ( PATCH_SIZE   ),
    .COLOR_WIDTH  ( COLOR_WIDTH  ),
    .FRAME_HEIGHT ( FRAME_HEIGHT ),
    .FRAME_WIDTH  ( FRAME_WIDTH  )
)
crazy_nlm_b
(
    .clk          ( clk          ),
    .rst          ( rst          ),
    .s_axis_data  ( b_in         ),
    .s_axis_valid ( s_axis_valid ),
    .s_axis_ready ( ready_b      ),
    .s_axis_last  ( s_axis_last  ),
    .s_axis_user  ( s_axis_user  ),
    .m_axis_data  ( b_out        ),
    .m_axis_valid ( valid_b      ),
    .m_axis_ready ( m_axis_ready )
    // .m_axis_last  ( m_axis_last  ),
    // .m_axis_user  ( m_axis_user  )
);



crazy_nlm #(
// naive_nlm #(
    .SEARCH_SIZE  ( SEARCH_SIZE  ),
    .PATCH_SIZE   ( PATCH_SIZE   ),
    .COLOR_WIDTH  ( COLOR_WIDTH  ),
    .FRAME_HEIGHT ( FRAME_HEIGHT ),
    .FRAME_WIDTH  ( FRAME_WIDTH  )
)
crazy_nlm_g
(
    .clk          ( clk          ),
    .rst          ( rst          ),
    .s_axis_data  ( g_in         ),
    .s_axis_valid ( s_axis_valid ),
    .s_axis_ready ( ready_g      ),
    .s_axis_last  ( s_axis_last  ),
    .s_axis_user  ( s_axis_user  ),
    .m_axis_data  ( g_out        ),
    .m_axis_valid ( valid_g      ),
    .m_axis_ready ( m_axis_ready )
    // .m_axis_last  ( m_axis_last  ),
    // .m_axis_user  ( m_axis_user  )
);




endmodule