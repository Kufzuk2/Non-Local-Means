module axis_rgb_state_definer
#(
    parameter PIXEL_SIZE = 8
)
(
    input  wire CLK,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 RST RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_HIGH" *)
    input  wire RST,


    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TDATA" *)
    input  wire [PIXEL_SIZE - 1 : 0]           s_axis_data,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TVALID" *)
    input  wire                                s_axis_valid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TREADY" *)
    output wire                                s_axis_ready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TLAST"  *)
    input wire                                 s_axis_last,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TUSER"  *)
    input wire                                 s_axis_user,


    
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TDATA" *)
    output wire  [PIXEL_SIZE - 1 : 0]          m_axis_data,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TVALID" *)
    output wire                                m_axis_valid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TREADY" *)
    input  wire                                m_axis_ready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TLAST"  *)
    output wire                                m_axis_last,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TUSER"  *)
    output wire                                m_axis_user,

    output wire [2 - 1 : 0]                    color_state

);

////////////////////////////////
//////  counters control  //////
////////////////////////////////

    reg even_col;
    reg even_row;

    always @(posedge CLK) begin 
        if (RST)
            even_col <= 1'b1;
        else if (s_axis_valid)
            even_col <= s_axis_last ? 1'b1 : ~even_col;
        else    
            even_col <= even_col;
    end

    always @(posedge CLK) begin 
        if (RST)
            even_row <= 1'b1;

        else if (s_axis_valid)
            even_row <= s_axis_user  ? ~even_row : even_row ;

        else
            even_row <= even_row ;
    end


////////////////////////////////
//////  states  control   //////
////////////////////////////////

// localparam [COLOR_ST_SIZE - 1 : 0] R  = 0;
// localparam [COLOR_ST_SIZE - 1 : 0] Gr = 1;
// localparam [COLOR_ST_SIZE - 1 : 0] Gb = 2;
// localparam [COLOR_ST_SIZE - 1 : 0] B  = 3;


assign color_state = {!even_row, !even_col};



///

assign m_axis_data  = s_axis_data;
assign m_axis_valid = s_axis_valid;
assign m_axis_last  = s_axis_last;
assign m_axis_user  = s_axis_user;
assign s_axis_ready = m_axis_ready;




endmodule