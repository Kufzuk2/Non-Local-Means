/// latency = 0

module axis_rgb_state_definer
#(
    parameter COLOR_WIDTH = 8
)
(
    input  wire                       clk,
    input  wire                       rst,

    input  wire                       i_valid,
    input  wire                       i_user,

    output wire                       o_even_col,
    output wire                       o_even_row,

    output wire [2 - 1 : 0]           o_rgb_pos, 
    output wire                       o_valid

);

localparam                            R_POS  = 0;
localparam                            GR_POS = 1;
localparam                            GB_POS = 2;
localparam                            B_POS  = 3;


//////////////////////////////////////////////////////////////////////////

reg                                   even_col;
reg                                   even_row;

//////////////////////////////////////////////////////////////////////////


assign o_even_col = even_col;
assign o_even_row = even_row;

always @(posedge CLK)
    if (rst)
        even_col <= 1'b1;

    else if (i_valid)
        even_col <= i_user ? 1'b1 : ~even_col;
    else    
        even_col <= even_col;


always @(posedge CLK)
    if (rst)
        even_row <= 1'b1;

    else if (i_valid)
        even_row <= i_user ? ~even_row : even_row ;

    else
        even_row <= even_row ;



//////////////////////////////////////////////////////////////////////////


assign o_rgb_pos = {!even_row, !even_col};


endmodule