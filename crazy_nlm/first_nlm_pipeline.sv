module first_nlm_pipeline
#(
    parameter DATA_WIDTH        = 8, 
    parameter MULT_WIDTH        = DATA_WIDTH * 2,
    parameter PATCH_SIZE        = 3,    
    // parameter SUM_WIDTH         = MULT_WIDTH + $clog2(PATCH_SIZE),

    parameter IN_WINDOW_H       = 5,
    parameter IN_WINDOW_W       = 9,
    parameter IN_ANCHOR_Y       = IN_WINDOW_H - 1,
    parameter IN_ANCHOR_X       = IN_WINDOW_H - 1
   
)
(
    input  wire                                                     clk,
    input  wire                                                     rst,

    input  wire [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][DATA_WIDTH-1:0]  data_i,
    input  wire                                                     valid_i,
    
    output wire [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][MULT_WIDTH-1:0]  data_o,
    output wire                                                     valid_o
);
/// in data is window of
localparam DIFF_LATECNY = 1;
localparam MULT_LATECNY = 1;
localparam FULL_LATENCY = DIFF_LATECNY + MULT_LATECNY;


// localparam ACCUM_LATENCY   = PATCH_SIZE;
// localparam SUM_LATENCY     = $clog2(PATCH_SIZE) + 1;
// localparam SUM_1D_LATENCY  = ACCUM_LATENCY + SUM_LATENCY;
// localparam FULL_LATENCY    = DIFF_LATECNY + MULT_LATECNY + ACCUM_LATENCY +
//                              SUM_LATENCY + SUM_1D_LATENCY;




logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][MULT_WIDTH-1:0] mult_arr ;
logic                                                    mult_valid;
 

// logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][SUM_WIDTH-1:0] sum_arr;
// logic                                                   sum_valid;

window_multiplier #(
    .DATA_WIDTH        (    DATA_WIDTH        ),
    .MULT_WIDTH        (    MULT_WIDTH        ),
    .IN_WINDOW_H       (    IN_WINDOW_H       ),
    .IN_WINDOW_W       (    IN_WINDOW_W       ),
    .IN_ANCHOR_Y       (    IN_ANCHOR_Y       ),
    .IN_ANCHOR_X       (    IN_ANCHOR_X       )
)
window_multiplier 
(
    .clk           ( clk         ),
    .rst           ( rst         ),
    .valid_i       ( valid_i     ),
    .data_i        ( data_i      ),
    .valid_o       ( mult_valid  ),
    .data_o        ( mult_arr    )
);



// multi_patch_1d_sum #(
//     .IN_WINDOW_H ( IN_WINDOW_H ),
//     .IN_WINDOW_W ( IN_WINDOW_W ),
//     .PATCH_SIZE  ( PATCH_SIZE  ),  /// less parameters possible (2 instead of 3)
//     .DATA_WIDTH  ( MULT_WIDTH  ),
//     .SUM_WIDTH   ( SUM_WIDTH   )
// )
// multi_patch_1d_sum
// (
//     .clk     ( clk        ),
//     .rst     ( rst        ),
//     .data_i  ( mult_arr   ),
//     .valid_i ( mult_valid ),
//     .data_o  ( sum_arr    ),
//     .valid_o ( sum_valid  )
// );



assign valid_o = mult_valid;
assign data_o  = mult_arr  ;


endmodule