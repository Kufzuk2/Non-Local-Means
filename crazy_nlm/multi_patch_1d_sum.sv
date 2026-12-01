module multi_patch_1d_sum
#(
    parameter                             IN_WINDOW_H    = 5,
    parameter                             IN_WINDOW_W    = 9,
    parameter                             PATCH_SIZE     = 3,

    parameter                             DATA_WIDTH     = 2*8,
    parameter                             SUM_WIDTH      = DATA_WIDTH + $clog2(PATCH_SIZE) 
)
(
    input  wire                                                      clk,
    input  wire                                                      rst,

    input  wire [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][DATA_WIDTH-1:0]   data_i,
    input  wire                                                      valid_i,
    
    output wire [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][SUM_WIDTH-1:0]    data_o,
    output wire                                                      valid_o
);

/// accumulating
/// tree adder

/// or

/// kind of systol array

localparam PATCH_RADIUS  = PATCH_SIZE >> 1;

localparam ACCUM_LATENCY = PATCH_SIZE;
localparam SUM_LATENCY   = $clog2(PATCH_SIZE) + 1;
localparam FULL_LATECNY  = ACCUM_LATENCY + SUM_LATENCY;

/// change for accumulating sum
logic [PATCH_SIZE-1:0][IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][DATA_WIDTH-1:0] shifting_arr;
logic [PATCH_SIZE-1:0]                                                   shifting_valid;
logic                                                                    shift_buf_valid; 

logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][PATCH_SIZE*(DATA_WIDTH+1)-1:0]  concat_shifting_arr;

genvar i;

// logic [PATCH_SIZE-1:0] shift_valid_mask;
logic pad_mode;


generate for (i = 0; i < PATCH_SIZE; i++) begin : shift_arr_logic
            if (i == 0) begin : input_of_shift_reg
                always_ff @(posedge clk)
                if (rst)
                    shifting_valid[i] <= 1'b1;
                else 
                    // shifting_valid[i] <= valid_i ? 1'b1 : shifting_valid[i]; 
                    shifting_valid[i] <= valid_i; 

                always_ff @(posedge clk)
                if (rst)
                    shifting_arr[i] <= 0;
                else
                    shifting_arr[i] <= valid_i ? data_i : shifting_arr[i];
            
            end else begin : logic_of_shift_reg

                always_ff @(posedge clk)
                if (rst)
                    shifting_valid[i] <= (i < PATCH_RADIUS );
                else
                    shifting_valid[i] <= valid_i ? shifting_valid[i - 1] : shifting_valid[i]; 

                always_ff @(posedge clk)
                if (rst)
                    shifting_arr[i] <= 0;
                else
                    shifting_arr[i] <= valid_i ? shifting_arr[i - 1] : shifting_arr[i]; 
                
            end
        end
endgenerate
assign shift_buf_valid = shifting_valid[PATCH_SIZE - 1];



genvar a, b, c;
generate for (a = 0; a < IN_WINDOW_H; a++)       begin: concat_x_out2
            for (b = 0; b < IN_WINDOW_W; b++)    begin: concat_x_out1
                for (c = 0; c < PATCH_SIZE; c++) begin: concat_x_in


                assign concat_shifting_arr[a][b][(c+1)*(DATA_WIDTH+1) - 1 -: (DATA_WIDTH+1)] = 
                       {1'b0, shifting_arr[c][a][b]};

                end end end
endgenerate


generate for (a = 0; a < IN_WINDOW_H; a++) begin: sum_x_out
            for (b = 0; b < IN_WINDOW_W; b++) begin: sum_x_in

            fixedpoint_tree_add #(
                .ELEMENT_NUM     ( PATCH_SIZE    ),
                .ELEMENT_W       ( DATA_WIDTH + 1),
                .ELEMENT_F       ( 0             ),
                .OUT_W           ( SUM_WIDTH     ),
                .OUT_F           ( 0             ),
                .ENABLE_ROUNDING ( 1             )
            )
            tree_add_x
            (
                .clk      ( clk                       ),
                .rst      ( rst                       ),
                .valid_i  ( shift_buf_valid           ),
                .elements ( concat_shifting_arr[a][b] ),
                // .valid_o  ( valid_o                   ),
                .product  ( data_o[a][b]              )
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
    .inp        ( shift_buf_valid ),
    .out        ( valid_o         )
);


endmodule