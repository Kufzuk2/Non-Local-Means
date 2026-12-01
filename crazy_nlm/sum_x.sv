module sum_x
#(
    parameter PATCH_SIZE     = 3,
    parameter IN_WINDOW_H    = 2,
    parameter IN_WINDOW_W    = 3,
    parameter DATA_WIDTH_IN  = 16,
    parameter SUM_X_WIDTH    = DATA_WIDTH_IN + $clog2(PATCH_SIZE)
)
(
    input  logic                                                                       clk,
    input  logic                                                                       rst,

    input  logic [PATCH_SIZE-1:0][IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][DATA_WIDTH_IN-1:0] data_i,
    input  logic                                                                       valid_i,

    output logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][SUM_X_WIDTH-1:0]                   data_o,
    output logic                                                                       valid_o
);


localparam SUM_LATENCY = $clog2(PATCH_SIZE) + 1;

logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][(DATA_WIDTH_IN+1)*PATCH_SIZE-1:0] data_i_concat;

genvar a, b, c;
generate for (a = 0; a < IN_WINDOW_H; a++)       begin: sum_x_out
            for (b = 0; b < IN_WINDOW_W; b++)    begin: sum_x_in
                for (c = 0; c < PATCH_SIZE; c++) begin: concat_for_sum_x

                    assign data_i_concat[a][b][(c+1)*(DATA_WIDTH_IN+1) - 1 -: (DATA_WIDTH_IN+1)] = 
                        {1'b0, data_i[c][a][b]};
                    end
                                
                fixedpoint_tree_add #(
                    .ELEMENT_NUM     ( PATCH_SIZE      ),
                    .ELEMENT_W       ( DATA_WIDTH_IN+1 ),
                    .ELEMENT_F       ( 0               ),
                    .OUT_W           ( SUM_X_WIDTH+1   ),
                    .OUT_F           ( 0               ),
                    .ENABLE_ROUNDING ( 1               )
                )
                add_sum_x
                (
                    .clk      ( clk                 ),
                    .rst      ( rst                 ),
                    .valid_i  ( valid_i             ),
                    .elements ( data_i_concat[a][b] ),
                    .product  ( data_o[a][b]       )
                );        
                
            end
        end
endgenerate




delay_fp #(
    .DATA_WIDTH ( 1               ),
    .LATENCY    ( SUM_LATENCY     )
)
delay_sum_valid
(
    .clk        ( clk             ),
    .rst        ( rst             ),
    .inp        ( valid_i ),
    .out        ( valid_o         )
);



endmodule