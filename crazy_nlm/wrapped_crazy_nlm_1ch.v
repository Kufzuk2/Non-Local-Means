
module wrapped_crazy_nlm_1ch
#(
    /// this parameters shouldbe small as a defualt,
    /// because otherwise vivado feels bad
    parameter                         SEARCH_SIZE = 3,
    parameter                         PATCH_SIZE  = 3,
    
    parameter                         COLOR_WIDTH = 8,

    parameter                         FRAME_HEIGHT = 1080,
    parameter                         FRAME_WIDTH  = 1920,
    parameter                         INPUT_MASK_MODE = 0
)

(
    input  wire clk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 RST RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_HIGH" *)
    input  wire rst,
    
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TDATA" *)
    input  wire [COLOR_WIDTH - 1 : 0]        s_axis_data,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TVALID" *)
    
    input  wire                              s_axis_valid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TREADY" *)
    
    output wire                              s_axis_ready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TLAST" *)
    
    input  wire                              s_axis_last,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TUSER" *)
    
    input  wire                              s_axis_user,

    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TDATA" *)
    output wire [COLOR_WIDTH - 1 : 0]        m_axis_data,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TVALID" *)
    output wire                              m_axis_valid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TREADY" *)
    input  wire                              m_axis_ready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TLAST" *)
    output  wire                             m_axis_last,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TUSER" *)
    output  wire                             m_axis_user

);



crazy_nlm #(
// naive_nlm #(
    .SEARCH_SIZE  ( SEARCH_SIZE  ),
    .PATCH_SIZE   ( PATCH_SIZE   ),
    .COLOR_WIDTH  ( COLOR_WIDTH  ),
    .FRAME_HEIGHT ( FRAME_HEIGHT ),
    .FRAME_WIDTH  ( FRAME_WIDTH  ),
    .INPUT_MASK_MODE ( INPUT_MASK_MODE )
)
crazy_nlm_r
(
    .clk          ( clk          ),
    .rst          ( rst          ),
    .s_axis_data  ( s_axis_data  ),
    .s_axis_valid ( s_axis_valid ),
    .s_axis_ready ( s_axis_ready ),
    .s_axis_last  ( s_axis_last  ),
    .s_axis_user  ( s_axis_user  ),
    .m_axis_data  ( m_axis_data  ),
    .m_axis_valid ( m_axis_valid ),
    .m_axis_ready ( m_axis_ready ),
    .m_axis_last  ( m_axis_last  ),
    .m_axis_user  ( m_axis_user  )
);




endmodule
