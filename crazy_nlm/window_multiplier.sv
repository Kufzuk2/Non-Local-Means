module window_multiplier
#(
    parameter                             DATA_WIDTH        = 8,
    parameter                             MULT_WIDTH        = 2*DATA_WIDTH,
    

    parameter                             IN_WINDOW_H       = 2,
    parameter                             IN_WINDOW_W       = 3,
    parameter                             IN_ANCHOR_Y       = IN_WINDOW_H - 1,
    parameter                             IN_ANCHOR_X       = IN_WINDOW_H - 1
    
)
(
    input  wire                           clk,
    input  wire                           rst,

    input  wire [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][DATA_WIDTH-1:0]   data_i,
    input  wire                                                      valid_i,
    
    output wire [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][MULT_WIDTH-1:0]   data_o,
    output wire                                                      valid_o

);

localparam                                DIFF_LATENCY = 1;
localparam                                MULT_LATENCY = 3;
localparam                                FULL_LATENCY = DIFF_LATENCY + MULT_LATENCY;


logic [DATA_WIDTH - 1 : 0]         cur_inp;   

logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][DATA_WIDTH-1:0] diff_arr ;
logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][MULT_WIDTH-1:0] cur_mult_arr ;



assign cur_inp = data_i[IN_ANCHOR_Y][IN_ANCHOR_X];


genvar a, b;
generate for (a = 0; a < IN_WINDOW_H; a++) begin : diff_out
            for (b = 0; b < IN_WINDOW_W; b++) begin : diff_in

                always_ff @(posedge clk)
                    diff_arr[a][b] <= (data_i[a][b] > cur_inp) ? data_i[a][b] - cur_inp : cur_inp - data_i[a][b];


            end /// inner for
        end /// outer for

endgenerate
generate for (a = 0; a < IN_WINDOW_H; a++) begin : mult_out
            for (b = 0; b < IN_WINDOW_W; b++) begin : mult_in

                fixedpoint_mult #(
                .A_WIDTH          ( DATA_WIDTH         ),
                .A_F              ( 0                  ),
                .B_WIDTH          ( DATA_WIDTH         ),
                .B_F              ( 0                  ),
                .C_WIDTH          ( MULT_WIDTH         ),
                .C_F              ( 0                  ),
                .ENABLE_ROUNDING  ( 1                  ),
                .ENABLE_SIGN      ( 0                  )
                ) 
                diff_square
                (
                .clk              ( clk                ),
                .rst              ( rst                ),
                .a                ( diff_arr[a][b]     ),
                .b                ( diff_arr[a][b]     ),
                .c                ( cur_mult_arr[a][b] )
            );

            end /// inner for
        end /// outer for
endgenerate

assign data_o  = cur_mult_arr;

delay_fp #(
    .DATA_WIDTH (  1                 ),
    .LATENCY    (  FULL_LATENCY      )
)
delay_diff_valid
(
    .clk        ( clk                ),
    .rst        ( rst                ),
    .inp        ( valid_i            ),
    .out        ( valid_o            )
);






endmodule