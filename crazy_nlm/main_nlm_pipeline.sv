module main_nlm_pipeline
#(
    parameter DATA_WIDTH_IN          = 18,
    parameter DATA_DEL_WIDTH         = 8,
    parameter COLOR_WIDTH            = 8,

    parameter SEARCH_SIZE            = 5,
    parameter PATCH_SIZE             = 3,
    parameter IN_WINDOW_H            = (SEARCH_SIZE>>1) - (PATCH_SIZE>>1) + 1,
    parameter IN_WINDOW_W            = SEARCH_SIZE - PATCH_SIZE + 1,

    parameter FRAME_WIDTH            = 1920,
    parameter FRAME_HEIGHT           = 1080,

    ///////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////
    /////////////////////           CHANGE ONLY FOR ACCURACY          ///////////////////// 
    ///////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////

    parameter WEIGHT_WIDTH_F         = 8,
    parameter WEIGHT_WIDTH           = 8,
    parameter WEIGHTED_WIDTH_F       = 4,
    parameter WEIGHTED_WIDTH         = COLOR_WIDTH + WEIGHTED_WIDTH_F,
    parameter DIST_WIDTH             = 16, /// mult width

    ///////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////
    /////////////////////     BETTER DO NOT TOUCH NEXT PARAMETERS     /////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////

    parameter WEIGHT_SUM_WIDTH       = WEIGHT_WIDTH   + $clog2(IN_WINDOW_W * IN_WINDOW_W), // both W because need eff size
    parameter WEIGHTED_SUM_WIDTH     = WEIGHTED_WIDTH + $clog2(IN_WINDOW_W * IN_WINDOW_W), //
    parameter WEIGHT_SUM_WIDTH_F     = WEIGHT_WIDTH,  
    parameter WEIGHTED_SUM_WIDTH_F   = WEIGHTED_WIDTH_F,



    parameter POST_SUM_LINE_NUM      = (SEARCH_SIZE>>1) - (PATCH_SIZE>>1),
    parameter WEIGHT_TO_PAST_WIDTH   = POST_SUM_LINE_NUM * IN_WINDOW_W * WEIGHT_WIDTH,
    parameter WEIGHTED_TO_PAST_WIDTH = POST_SUM_LINE_NUM * IN_WINDOW_W * WEIGHTED_WIDTH,
    parameter DATA_WIDTH_OUT         = WEIGHT_TO_PAST_WIDTH + WEIGHTED_TO_PAST_WIDTH
)
(


    input  logic                                                                       clk,
    input  logic                                                                       rst,

    input  logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][DATA_DEL_WIDTH-1:0]                del_data,
    input  logic                                                                       del_valid,

    input  logic [PATCH_SIZE-1:0][IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][DATA_WIDTH_IN-1:0] data_i,
    input  logic                                                                       valid_i,

    output logic [WEIGHT_SUM_WIDTH-1:0]                                                pre_weight_sum_o,
    output logic [WEIGHTED_SUM_WIDTH-1:0]                                              pre_weighted_sum_o,
    output logic                                                                       pre_weight_sum_valid_o,
    output logic                                                                       pre_weighted_sum_valid_o,

    output logic [DATA_WIDTH_OUT - 1 : 0]                                              data_to_past_o,
    output logic                                                                       data_to_past_valid_o
);

localparam                                        ANCHOR_Y             = IN_WINDOW_H - 1 ;
localparam                                        ANCHOR_X             = IN_WINDOW_H - 1 ; 

// localparam                                        SEARCH_RADIUS        = SEARCH_SIZE >> 1;
// localparam                                        PATCH_RADIUS         = PATCH_SIZE >> 1;
// localparam                                        POST_SUM_LINE_NUM    = SEARCH_RADIUS - PATCH_RADIUS;

localparam                                        SUM_WIDTH            = DATA_WIDTH_IN + $clog2(PATCH_SIZE);
localparam                                        NORM_COEF_WIDTH      = $clog2(PATCH_SIZE * PATCH_SIZE);




localparam                                        NORM_LATENCY         = 2*SUM_WIDTH + NORM_COEF_WIDTH + 2; 
localparam                                        SUM_LATENCY          = $clog2(PATCH_SIZE) + 1;
localparam                                        EXP_LATENCY          = 1; 
localparam                                        MULT_LATENCY         = 3;
localparam                                        DIV_LATENCY          = 2 * WEIGHTED_WIDTH;
localparam                                        FULL_WEIGHT_LATENCY  = SUM_LATENCY + NORM_LATENCY + EXP_LATENCY;  


// localparam                                        WEIGHT_TO_PAST_WIDTH   = POST_SUM_LINE_NUM * IN_WINDOW_W * WEIGHT_WIDTH;
// localparam                                        WEIGHTED_TO_PAST_WIDTH = POST_SUM_LINE_NUM * IN_WINDOW_W * WEIGHTED_WIDTH;






logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][(DATA_WIDTH_IN+1)*PATCH_SIZE-1:0] data_i_concat;
logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][SUM_WIDTH-1:0]                    cur_sum;
logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][DIST_WIDTH-1:0]                   cur_dist;
logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][DIST_WIDTH-1:0]                   cur_dist_tmp;
logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][WEIGHT_WIDTH-1:0]                 weight_arr;

logic [NORM_COEF_WIDTH - 1: 0]                                             norm_coef;
logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][NORM_COEF_WIDTH-1:0]              dist_remainder;
logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][WEIGHTED_WIDTH-1:0]               weighted_arr;

logic [IN_WINDOW_H*IN_WINDOW_W*(WEIGHT_WIDTH+1)-1:0]                       concat_weight_arr_tmp;
logic [IN_WINDOW_H*IN_WINDOW_W*(WEIGHTED_WIDTH+1)-1:0]                     concat_w_window_tmp;

logic [WEIGHT_SUM_WIDTH - 1 : 0]                                           weight_sum;
logic [WEIGHT_SUM_WIDTH - 1 : 0]                                           weight_sum_del;
logic [WEIGHTED_SUM_WIDTH - 1 : 0]                                         weighted_sum;


logic [POST_SUM_LINE_NUM-1:0][IN_WINDOW_W-1:0][WEIGHTED_WIDTH-1:0]         weighted_to_past; 
logic [POST_SUM_LINE_NUM-1:0][IN_WINDOW_W-1:0][WEIGHT_WIDTH-1:0]           weight_to_past; 
logic [POST_SUM_LINE_NUM-1:0][IN_WINDOW_W-1:0][WEIGHT_WIDTH-1:0]           weight_to_past_del;


logic [WEIGHTED_SUM_WIDTH-1:0]                                             final_weighted_sum;
logic [WEIGHT_SUM_WIDTH-1:0]                                               pre_final_weight_sum;
logic [WEIGHT_SUM_WIDTH-1:0]                                               final_weight_sum;

logic [DATA_DEL_WIDTH-1:0]                                                 del_anchor_pixel;

///(*MARK_DEBUG = "TRUE" *)
logic                                                                      cur_sum_valid;
///(*MARK_DEBUG = "TRUE" *)
logic                                                                      cur_dist_valid;
///(*MARK_DEBUG = "TRUE" *)
logic                                                                      weight_arr_valid;
///(*MARK_DEBUG = "TRUE" *)
logic                                                                      weighted_arr_valid;
///(*MARK_DEBUG = "TRUE" *)
logic                                                                      weight_sum_valid;
///(*MARK_DEBUG = "TRUE" *)
logic                                                                      weighted_sum_valid;
///(*MARK_DEBUG = "TRUE" *)
logic                                                                      final_weighted_sum_valid;
///(*MARK_DEBUG = "TRUE" *)
logic                                                                      final_weight_sum_valid;




assign norm_coef = PATCH_SIZE * PATCH_SIZE;
////////////////////////////////////////////////////////////
////// 
////////////////////////////////////////////////////////////


genvar a, b, c;
generate for (a = 0; a < IN_WINDOW_H; a++)       begin: concat_x_out2
            for (b = 0; b < IN_WINDOW_W; b++)    begin: concat_x_out1
                for (c = 0; c < PATCH_SIZE; c++) begin: concat_x_in


                assign data_i_concat[a][b][(c+1)*(DATA_WIDTH_IN+1) - 1 -: (DATA_WIDTH_IN+1)] = 
                       {1'b0, data_i[c][a][b]};

                end 
                        
            fixedpoint_tree_add #(
                .ELEMENT_NUM     ( PATCH_SIZE           ),
                .ELEMENT_W       ( DATA_WIDTH_IN+1      ),
                .ELEMENT_F       ( 0                    ),
                .OUT_W           ( SUM_WIDTH            ),
                .OUT_F           ( 0                    ),
                .ENABLE_ROUNDING ( 1                    )
            )
            get_final_dist
            (
                .clk             ( clk                  ),
                .rst             ( rst                  ),
                .valid_i         ( valid_i              ),
                .elements        ( data_i_concat[a][b]  ),
                .product         ( cur_sum[a][b]        )
            );        


            ////change for mult
            uint_divmod #(
                .A_WIDTH         ( SUM_WIDTH            ),
                .B_WIDTH         ( NORM_COEF_WIDTH      ),
                .LATENCY         ( NORM_LATENCY         )
            )
            uint_divmod
            (
                .clk             ( clk                  ),
                .rst             ( rst                  ),
                .a               ( cur_sum[a][b]        ),
                .b               ( norm_coef            ),
                .quotient        ( cur_dist_tmp[a][b]   ),  /// seems it must be okay
                .remainder       ( dist_remainder[a][b] )
            );                

            assign cur_dist[a][b] = (dist_remainder[a][b] > (norm_coef >> 1)) ? cur_dist_tmp[a][b] + 1 : cur_dist_tmp[a][b];

            exp_lut #(
                .IN_WIDTH        ( DIST_WIDTH           ),
                .OUT_WIDTH       ( WEIGHT_WIDTH         )
            )
            exp_lut
            (
                .clk             ( clk                  ),
                .rst             ( rst                  ),
                .x               ( cur_dist[a][b]       ),
                .y               ( weight_arr[a][b]     )
            );



            fixedpoint_mult #(
                .ENABLE_SIGN     ( 1'b0                 ),
                .A_WIDTH         ( DATA_DEL_WIDTH       ),
                .A_F             ( 0                    ),
                .B_WIDTH         ( WEIGHT_WIDTH         ),
                .B_F             ( WEIGHT_WIDTH_F       ),
                .C_WIDTH         ( WEIGHTED_WIDTH       ),
                .C_F             ( WEIGHTED_WIDTH_F     )
            )
            weitghed_wind_calc
            (
                .clk             ( clk                  ),
                .rst             ( rst                  ),
                .a               ( del_data[a][b]       ),
                .b               ( weight_arr[a][b]     ),
                .c               ( weighted_arr[a][b]   )
            );

            
            
            assign concat_w_window_tmp  [(a*IN_WINDOW_W+b+1)*(WEIGHTED_WIDTH+1) - 1 -: (WEIGHTED_WIDTH+1)] = {1'b0, weighted_arr[a][b]};
            assign concat_weight_arr_tmp[(a*IN_WINDOW_W+b+1)*(WEIGHT_WIDTH+1)   - 1 -: (WEIGHT_WIDTH+1)]   = {1'b0, weight_arr[a][b]};


            end end
endgenerate


    
    fixedpoint_tree_add #(
        .ELEMENT_NUM     ( IN_WINDOW_H * IN_WINDOW_W   ),
        .ELEMENT_W       ( WEIGHT_WIDTH + 1            ),
        .ELEMENT_F       ( WEIGHT_WIDTH_F              ),
        .OUT_W           ( WEIGHT_SUM_WIDTH + 1        ),
        .OUT_F           ( WEIGHT_SUM_WIDTH_F          ),
        .ENABLE_ROUNDING ( 1                           )
    )
    get_weight_sum
    (
        .clk             ( clk                         ),
        .rst             ( rst                         ),
        .valid_i         ( weight_arr_valid            ),
        .elements        ( concat_weight_arr_tmp       ),
        .product         ( weight_sum                  ),
        .valid_o         ( weight_sum_valid            ) 
    );



    delay_fp #(
        .DATA_WIDTH      ( WEIGHT_SUM_WIDTH            ),
        .LATENCY         ( MULT_LATENCY                )
    )
    delay_weight_sum
    (
        .clk             ( clk                         ),
        .rst             ( rst                         ),
        .inp             ( weight_sum                  ),
        .out             ( weight_sum_del              )
    );


    fixedpoint_tree_add #(
        .ELEMENT_NUM     ( IN_WINDOW_H * IN_WINDOW_W   ),
        .ELEMENT_W       ( WEIGHTED_WIDTH + 1          ),
        .ELEMENT_F       ( WEIGHTED_WIDTH_F            ),
        .OUT_W           ( WEIGHTED_SUM_WIDTH + 1      ),
        .OUT_F           ( WEIGHTED_SUM_WIDTH_F        ),
        .ENABLE_ROUNDING ( 1                           )
    )
    get_weighted_sum
    (
        .clk             ( clk                         ),
        .rst             ( rst                         ),
        .valid_i         ( weighted_arr_valid          ),
        .elements        ( concat_w_window_tmp         ),
        .product         ( weighted_sum                ),
        .valid_o         ( weighted_sum_valid          ) 
    );




delay_fp #(
    .DATA_WIDTH(1),
    .LATENCY   (SUM_LATENCY)
) delay_in2sum_valid (
    .clk(clk),
    .rst(rst),
    .inp(valid_i),
    .out(cur_sum_valid)
);

delay_fp #(
    .DATA_WIDTH(1),
    .LATENCY   (NORM_LATENCY)
) delay_sum2cur_dist_valid (
    .clk ( clk       ),
    .rst ( rst       ),
    .inp ( cur_sum_valid ),
    .out ( cur_dist_valid)
);
    
delay_fp #(
    .DATA_WIDTH(1),
    .LATENCY   (EXP_LATENCY)
) delay_dist2weight_arr_valid (
    .clk ( clk       ),
    .rst ( rst       ),
    .inp ( cur_dist_valid ),
    .out ( weight_arr_valid)
);
    
delay_fp #(
    .DATA_WIDTH(1),
    .LATENCY   (MULT_LATENCY)
)
delay_weight2weighted_arr_valid
(
    .clk ( clk           ),
    .rst ( rst           ),
    .inp ( weight_arr_valid  ),
    .out ( weighted_arr_valid)
);
    




////////////////////////////////////////////////////////////
////// getting post weighted sum
////////////////////////////////////////////////////////////


assign del_anchor_pixel = del_data[ANCHOR_Y][ANCHOR_X];



genvar i;
generate for (i = 0; i < POST_SUM_LINE_NUM; i++) begin : data_to_past
        assign weight_to_past[i]   = weight_arr[i];
        // assign weighted_to_past[i] = weighted_arr[i];
    end
endgenerate


generate for (a = 0; a < POST_SUM_LINE_NUM; a++) begin : post_weighted_mult_outer
            for (b = 0; b < IN_WINDOW_W; b++) begin : post_weighted_mult_inner

            fixedpoint_mult #(
                .A_WIDTH          ( DATA_DEL_WIDTH   ),
                .A_F              ( 0                ),
                .B_WIDTH          ( WEIGHT_WIDTH     ),
                .B_F              ( WEIGHT_WIDTH_F   ),
                .C_WIDTH          ( WEIGHTED_WIDTH   ),
                .C_F              ( WEIGHTED_WIDTH_F ),
                .ENABLE_ROUNDING  ( 1                ),
                .ENABLE_SIGN      ( 0                )
            ) post_mult (
                .clk    (clk),
                .rst    (rst),
                // .valid_i(valid_i),
                .a      (del_anchor_pixel),
                .b      (weight_arr[a][b]),
                // .valid_o(valid_o),
                .c      (weighted_to_past[a][b])
            );

            end
        end
endgenerate


delay_fp #(
    .DATA_WIDTH ( WEIGHT_TO_PAST_WIDTH ),
    .LATENCY    ( MULT_LATENCY         )
)
delay_weight_to_past
(
    .clk ( clk                ),
    .rst ( rst                ),
    .inp ( weight_to_past     ),
    .out ( weight_to_past_del )
);


assign data_to_past_o           = {weight_to_past_del, weighted_to_past};
assign data_to_past_valid_o     = weighted_arr_valid;


assign pre_weight_sum_o         = weight_sum; 
assign pre_weighted_sum_o       = weighted_sum;
assign pre_weight_sum_valid_o   = weight_sum_valid;
assign pre_weighted_sum_valid_o = weighted_sum_valid;


////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////
/////////////////   OLD VERSION    /////////////////////////
////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////


/// add data must be reversed
/// it is done inside

/// NOT CLEAR, BETTER CHECK
// post_summer #(
//     .SEARCH_SIZE    (SEARCH_SIZE     ),
//     .PATCH_SIZE     (PATCH_SIZE      ),
//     .FRAME_WIDTH    (FRAME_WIDTH     ),
//     .FRAME_HEIGHT   ( FRAME_HEIGHT   ),
//     .ADD_DATA_WIDTH (WEIGHT_WIDTH    ),
//     .SUM_WIDTH      (WEIGHT_SUM_WIDTH)
// )
// post_weight_summer
// (
//     .clk              ( clk                    ),
//     .rst              ( rst                    ),
//     .sum_i            ( weight_sum             ),
//     .sum_i_valid      ( weight_sum_valid       ),
//     .add_data_i       ( weight_to_past         ),  /// its ok, just expanded to sum size. better redo
//     .add_data_i_valid ( weight_arr_valid       ),
//     .sum_o            ( pre_final_weight_sum   ),
//     .valid_o          ( final_weight_sum_valid )
// );



// /// add data must be reversed
// /// it is done inside

// /// NOT CLEAR, BETTER CHECK
// post_summer #(
//     .SEARCH_SIZE    ( SEARCH_SIZE        ),
//     .PATCH_SIZE     ( PATCH_SIZE         ),
//     .FRAME_WIDTH    ( FRAME_WIDTH        ),
//     .FRAME_HEIGHT   ( FRAME_HEIGHT       ),
//     .ADD_DATA_WIDTH ( WEIGHTED_WIDTH     ),
//     .SUM_WIDTH      ( WEIGHTED_SUM_WIDTH )
// )
// post_weighted_summer
// (
//     .clk              ( clk                      ),
//     .rst              ( rst                      ),
//     .sum_i            ( weighted_sum             ),
//     .sum_i_valid      ( weighted_sum_valid       ),
//     .add_data_i       ( weighted_to_past         ),
//     .add_data_i_valid ( weighted_arr_valid       ),
//     .sum_o            ( final_weighted_sum       ),
//     .valid_o          ( final_weighted_sum_valid )
// );


// delay_fp #(
//     .DATA_WIDTH ( WEIGHT_SUM_WIDTH ),
//     .LATENCY    ( MULT_LATENCY     )
// )
// delay_fp
// (
//     .clk ( clk ),
//     .rst ( rst ),
//     .inp ( pre_final_weight_sum ),
//     .out ( final_weight_sum )
// );

// // assign final_weight_sum = pre_final_weight_sum;

// fixedpoint_div #(
//     .A_WIDTH        ( WEIGHTED_SUM_WIDTH+1     ),
//     .A_F            ( WEIGHTED_SUM_WIDTH_F     ),
//     .B_WIDTH        ( WEIGHT_SUM_WIDTH+1       ),
//     .B_F            ( WEIGHT_SUM_WIDTH_F       ),
//     .C_WIDTH        ( DATA_WIDTH_OUT+1         ),
//     .C_F            ( 0                        ),
//     .ENABLE_ROUNDING( 1                        ),
//     .LATENCY        ( DIV_LATENCY              )
// )
// fixedpoint_div
// (
//     .clk     ( clk                        ),
//     .rst     ( rst                        ),
//     .valid_i ( final_weighted_sum_valid       ),
//     .a       ( {1'b0, final_weighted_sum} ),
//     .b       ( {1'b0, final_weight_sum}   ),
//     .valid_o ( valid_o                    ),
//     .c       ( data_o                     )
// );
    


// ///(*MARK_DEBUG = "TRUE" *)
// logic [10:0] main_y_cnt_in;
// ///(*MARK_DEBUG = "TRUE" *)
// logic [10:0] main_x_cnt_in;


// ///(*MARK_DEBUG = "TRUE" *)
// logic [10:0] main_y_cnt_out;
// ///(*MARK_DEBUG = "TRUE" *)
// logic [10:0] main_x_cnt_out;

// logic in_end_of;
// logic out_end_of;

// logic in_last_col;
// logic out_last_col;

// logic in_last_pix;
// logic out_last_pix;


// assign in_end_of   = (main_y_cnt_in == 1080 - 1);
// assign in_last_col = valid_i && (main_x_cnt_in == 1920  - 1);
// assign in_last_pix = in_last_col         && in_end_of;


// assign out_end_of   = (main_y_cnt_out == 1080 - 1);
// assign out_last_col = valid_o && (main_x_cnt_out == 1920  - 1);
// assign out_last_pix = out_last_col         && out_end_of;


// always @(posedge clk)
// if (rst)
//     main_x_cnt_in <= 0;
// else
//     main_x_cnt_in <= !valid_i ? main_x_cnt_in     :
//                  in_last_col  ? 0         :
//                                  main_x_cnt_in + 1 ;


// always @(posedge clk)
// if (rst)
//     main_y_cnt_in <= 0;
// else
//     main_y_cnt_in <= !in_last_col ? main_y_cnt_in     :
//                  in_last_pix ? 0         :
//                           main_y_cnt_in + 1 ;

// always @(posedge clk)
// if (rst)
//     main_x_cnt_out <= 0;
// else
//     main_x_cnt_out <= !valid_o ? main_x_cnt_out     :
//                  out_last_col   ? 0         :
//                                   main_x_cnt_out + 1 ;


// always @(posedge clk)
// if (rst)
//     main_y_cnt_out <= 0;
// else
//     main_y_cnt_out <= !out_last_col ? main_y_cnt_out     :
//                  out_last_pix ? 0         :
//                           main_y_cnt_out + 1 ;

endmodule