/// unique multiplication strategy
/// bayer format

// `include "axis_if.svh"



/// TODO ///
/// MIRROR PADDING IN HORIZONTAL SUMMING
//// TODO : add packages

module crazy_nlm
#(
    parameter SEARCH_SIZE  = 5,
    parameter PATCH_SIZE   = 3,
    parameter COLOR_WIDTH  = 8,
    parameter FRAME_HEIGHT = 1080,
    parameter FRAME_WIDTH  = 1920,
    parameter INPUT_MASK_MODE = 0
)
(
    input  logic clk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 RST RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_HIGH" *)
    input  logic rst,
    
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TDATA" *)
    input  logic [COLOR_WIDTH - 1 : 0]        s_axis_data,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TVALID" *)

///(*MARK_DEBUG = "TRUE" *)    
    input  logic                              s_axis_valid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TREADY" *)
    ///(*MARK_DEBUG = "TRUE" *)
    output logic                              s_axis_ready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TLAST" *)
    ///(*MARK_DEBUG = "TRUE" *)
    input  logic                              s_axis_last,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TUSER" *)
    ///(*MARK_DEBUG = "TRUE" *)
    input  logic                              s_axis_user,

    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TDATA" *)
    output logic [COLOR_WIDTH - 1 : 0]        m_axis_data,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TVALID" *)
    ///(*MARK_DEBUG = "TRUE" *)
    output logic                              m_axis_valid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TREADY" *)
    ///(*MARK_DEBUG = "TRUE" *)
    input  logic                              m_axis_ready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TLAST" *)
    ///(*MARK_DEBUG = "TRUE" *)
    output  logic                             m_axis_last,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TUSER" *)
    ///(*MARK_DEBUG = "TRUE" *)
    output  logic                             m_axis_user

);




/// general parameters
localparam FRAME_V_WIDTH    = $clog2(FRAME_HEIGHT + 1);
localparam FRAME_H_WIDTH    = $clog2(FRAME_WIDTH  + 1);


/// block matching parameters
localparam SEARCH_RADIUS    = SEARCH_SIZE >> 1;
localparam PATCH_RADIUS     = PATCH_SIZE  >> 1;
localparam EFF_W_SIZE       = SEARCH_SIZE - PATCH_SIZE + 1; 


/// rgb positions
/// not being realized in 1st version 
localparam R_POS  = 0;
localparam GR_POS = 0;
localparam GB_POS = 0;
localparam B_POS  = 0;


/// rgb bayer patterns
/// not being realized in 1st version
localparam RGGB   = 0;
localparam GRBG   = 1;
localparam GBRG   = 2;
localparam BGGR   = 3;


/// 4 possible patterns
/// not being realized in 1st version
localparam RGB_POS_SIZE              = 2;


/// input window parameters

localparam IN_WINDOW_H               = SEARCH_RADIUS - PATCH_RADIUS + 1; 
localparam IN_WINDOW_W               = EFF_W_SIZE; 
localparam IN_ANCHOR_Y               = IN_WINDOW_H - 1 ;
localparam IN_ANCHOR_X               = IN_WINDOW_H - 1 ; 


localparam IN_WINDOW_MIRR_NO_B_MASK  = 3;
localparam IN_WINDOW_ZERO_PAD_MASK   = 0;
localparam IN_WIND_M_DATA_WIDTH      = COLOR_WIDTH * IN_WINDOW_H     * IN_WINDOW_W;



localparam WEIGHT_WIDTH_F            = 8;
localparam WEIGHT_WIDTH              = 8;
localparam WEIGHTED_WIDTH_F          = 4;
localparam WEIGHTED_WIDTH            = COLOR_WIDTH + WEIGHTED_WIDTH_F;
localparam WEIGHT_SUM_WIDTH          = WEIGHT_WIDTH   + $clog2(IN_WINDOW_W * IN_WINDOW_W); // both W because need eff size
localparam WEIGHTED_SUM_WIDTH        = WEIGHTED_WIDTH + $clog2(IN_WINDOW_W * IN_WINDOW_W); //
localparam WEIGHT_SUM_WIDTH_F        = WEIGHT_WIDTH;  
localparam WEIGHTED_SUM_WIDTH_F      = WEIGHTED_WIDTH_F;
   
localparam POST_SUM_LINE_NUM         = (SEARCH_SIZE>>1) - (PATCH_SIZE>>1);
localparam WEIGHT_TO_PAST_WIDTH      = POST_SUM_LINE_NUM * IN_WINDOW_W * WEIGHT_WIDTH;
localparam WEIGHTED_TO_PAST_WIDTH    = POST_SUM_LINE_NUM * IN_WINDOW_W * WEIGHTED_WIDTH;
localparam DATA_TO_PAST_WIDTH        = WEIGHT_TO_PAST_WIDTH  + WEIGHTED_TO_PAST_WIDTH;


localparam MULT_WIDTH                = 2*COLOR_WIDTH;
localparam SUM_X_WIDTH               = MULT_WIDTH + $clog2(PATCH_SIZE);
localparam SUM_WIDTH                 = SUM_X_WIDTH + $clog2(PATCH_SIZE);
localparam ACCUM_M_WIDTH             = PATCH_SIZE * IN_WINDOW_H * IN_WINDOW_W * SUM_X_WIDTH;
localparam MAIN_S_WIDTH              = PATCH_SIZE * IN_WINDOW_H * IN_WINDOW_W * SUM_X_WIDTH;
localparam MAIN_M_WIDTH              = DATA_TO_PAST_WIDTH;
localparam POST_S_WIDTH              = DATA_TO_PAST_WIDTH;
localparam POST_M_WIDTH              = WEIGHT_SUM_WIDTH + WEIGHTED_SUM_WIDTH;

localparam DIV_S_WIDTH               = WEIGHT_SUM_WIDTH + WEIGHTED_SUM_WIDTH;
localparam DIV_M_WIDTH               = COLOR_WIDTH;

localparam NORM_COEF_WIDTH           = $clog2(PATCH_SIZE * PATCH_SIZE);



localparam ACCUM_DIFF_LATECNY        = 1;
localparam ACCUM_MULT_LATECNY        = 3;
localparam ACCUM_FULL_LATENCY        = ACCUM_DIFF_LATECNY  + ACCUM_MULT_LATECNY;
// localparam ACCUM_ACCUM_LATENCY    = PATCH_SIZE;
// localparam ACCUM_SUM_LATENCY      = $clog2(PATCH_SIZE) + 1;
// localparam ACCUM_SUM_1D_LATENCY   = ACCUM_ACCUM_LATENCY + ACCUM_SUM_LATENCY;
// localparam ACCUM_FULL_LATENCY     = ACCUM_DIFF_LATECNY  + ACCUM_MULT_LATECNY + ACCUM_ACCUM_LATENCY +
                                                            //    ACCUM_SUM_LATENCY   + ACCUM_SUM_1D_LATENCY;

localparam MAIN_NORM_LATENCY         = 2*SUM_WIDTH + NORM_COEF_WIDTH + 2; 
localparam MAIN_SUM_LATENCY          = $clog2(PATCH_SIZE) + 1;
localparam MAIN_EXP_LATENCY          = 1; 
localparam MAIN_MULT_LATENCY         = 3;
localparam MAIN_DIV_LATENCY          = 2 * SUM_X_WIDTH;
localparam MAIN_LATENCY              = MAIN_SUM_LATENCY + MAIN_NORM_LATENCY + MAIN_EXP_LATENCY + MAIN_MULT_LATENCY;  
localparam MAIN_FULL_WEIGHT_LATENCY  = MAIN_SUM_LATENCY + MAIN_NORM_LATENCY + MAIN_EXP_LATENCY;  

// localparam MAIN_APPROX_LATENCY       = MAIN_FULL_WEIGHT_LATENCY;  
// localparam MAIN_APPROX_LATENCY       = MAIN_FULL_WEIGHT_LATENCY + (SEARCH_RADIUS - PATCH_RADIUS + 1)*FRAME_WIDTH;
// localparam MAIN_APPROX_LATENCY       = 10;

localparam FINAL_DIV_LATENCY         = WEIGHTED_SUM_WIDTH + WEIGHT_SUM_WIDTH;

localparam FIRST_P_DEPTH             = ACCUM_FULL_LATENCY  + 300; 
localparam FIRST_P_CREDIT            = ACCUM_FULL_LATENCY  + 300; 
localparam SECOND_P_DEPTH            = MAIN_LATENCY        + 10 ; 
localparam SECOND_P_CREDIT           = MAIN_LATENCY        + 10 ; 
localparam DIV_P_DEPTH               = FINAL_DIV_LATENCY   + 10 ;
localparam DIV_P_CREDIT              = FINAL_DIV_LATENCY   + 10 ;




/// *****************************************************************************************************

/// for pattern configuration consideration
logic [RGB_POS_SIZE - 1 : 0]                                              rgb_pos; 
logic                                                                     even_col;
logic                                                                     even_row;


/// setting for in window
logic [FRAME_V_WIDTH - 1 : 0]                                             frame_height;
logic [FRAME_H_WIDTH - 1 : 0]                                             frame_width;
logic [FRAME_V_WIDTH - 1 : 0]                                             scaled_height;
logic [FRAME_H_WIDTH - 1 : 0]                                             scaled_width;



logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][COLOR_WIDTH-1:0]                 in_wind_m_axis_data;
///(*MARK_DEBUG = "TRUE" *)
logic                                                                     in_wind_m_axis_valid;
///(*MARK_DEBUG = "TRUE" *)
logic                                                                     in_wind_m_axis_ready;
logic                                                                     in_wind_m_axis_last;
logic                                                                     in_wind_m_axis_user;


/// input of accum data master. same as in_wind_m. 
logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][COLOR_WIDTH-1:0]                 accum_s_axis_data;
logic                                                                     accum_s_axis_valid;
logic                                                                     accum_s_axis_ready;
logic                                                                     accum_s_axis_last;
logic                                                                     accum_s_axis_user;


/// output of accum data master. data ready for sum_y 
logic [PATCH_SIZE-1:0][IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][SUM_X_WIDTH-1:0] accum_m_axis_data;
///(*MARK_DEBUG = "TRUE" *)
logic                                                                     accum_m_axis_valid;
///(*MARK_DEBUG = "TRUE" *)
logic                                                                     accum_m_axis_ready;
logic                                                                     accum_m_axis_last;
logic                                                                     accum_m_axis_user;


/// input of main pipiline. sum y will be calculated. same as accum_m
logic [PATCH_SIZE-1:0][IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][SUM_X_WIDTH-1:0] main_s_axis_data ;
logic                                                                     main_s_axis_valid;
logic                                                                     main_s_axis_ready;
logic                                                                     main_s_axis_last ;
logic                                                                     main_s_axis_user ;



/// output of 2nd window 
logic [MAIN_M_WIDTH-1:0]                                                  main_m_axis_data ;
logic                                                                     main_m_axis_valid;
logic                                                                     main_m_axis_ready;
logic                                                                     main_m_axis_last ;
logic                                                                     main_m_axis_user ;


logic [POST_S_WIDTH-1:0]                                                  post_s_axis_data ;
(*MARK_DEBUG = "TRUE" *)
logic                                                                     post_s_axis_valid;
(*MARK_DEBUG = "TRUE" *)
logic                                                                     post_s_axis_ready;
logic                                                                     post_s_axis_last ;
logic                                                                     post_s_axis_user ;


logic [POST_M_WIDTH-1:0]                                                  post_m_axis_data ;
(*MARK_DEBUG = "TRUE" *)
logic                                                                     post_m_axis_valid;
(*MARK_DEBUG = "TRUE" *)
logic                                                                     post_m_axis_ready;
logic                                                                     post_m_axis_last ;
logic                                                                     post_m_axis_user ;


logic [DIV_S_WIDTH-1:0]                                                   div_s_axis_data ;
logic                                                                     div_s_axis_valid;
logic                                                                     div_s_axis_ready;
logic                                                                     div_s_axis_last ;
logic                                                                     div_s_axis_user ;

logic [DIV_M_WIDTH-1:0]                                                   div_m_axis_data ;
logic                                                                     div_m_axis_valid;
logic                                                                     div_m_axis_ready;
logic                                                                     div_m_axis_last ;
logic                                                                     div_m_axis_user ;



logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][COLOR_WIDTH-1:0]                 del_in_window;
logic                                                                     del_in_window_valid;


///
logic [MAIN_S_WIDTH - 1 : 0]                                              main_pipeline_idata ;
logic [MAIN_M_WIDTH - 1 : 0]                                              main_pipeline_odata ;
logic                                                                     main_pipeline_ivalid;
logic                                                                     main_pipeline_ovalid;

logic [DIV_S_WIDTH - 1 : 0]                                               div_pipeline_idata ;
logic [DIV_M_WIDTH - 1 : 0]                                               div_pipeline_odata ;
logic                                                                     div_pipeline_ivalid;
logic                                                                     div_pipeline_ovalid;



logic [WEIGHT_SUM_WIDTH-1:0]                                              pre_weight_sum        ;
logic [WEIGHTED_SUM_WIDTH-1:0]                                            pre_weighted_sum      ;
logic                                                                     pre_weight_sum_valid  ;
logic                                                                     pre_weighted_sum_valid;


/// *****************************************************************************************************


/////////////////////////////////////////////////////////////////////////////////////////////////////////
///// rgb position definition
/////////////////////////////////////////////////////////////////////////////////////////////////////////
/// not being realized in 1st version


/// averaging only within same patterns ->
/// defining current rgb position
/// not being realized in 1st version

// rgb_state_definer
// #(
//     // .PATTERN ( RGGB ), /// to be added later
//     .COLOR_WIDTH ( COLOR_WIDTH )
// ) 
// rgb_state_definer
// (
//     .clk         ( clk         ),
//     .rst         ( rst         ),

//     .i_valid     ( i_valid     ),
//     .i_user      ( i_user      ),

//     .o_rgb_pos   ( rgb_pos     ),
//     .o_even_col  ( even_col    ),
//     .o_even_row  ( even_row    )
// );



assign frame_height  = FRAME_HEIGHT;
assign frame_width   = FRAME_WIDTH;

assign scaled_height = FRAME_HEIGHT;
assign scaled_width  = FRAME_WIDTH;


window
#(
    .DATA_WIDTH      ( COLOR_WIDTH              ), 
    .N               ( IN_WINDOW_H              ), 
    .M               ( IN_WINDOW_W              ), 
    .ANCHOR_I        ( IN_ANCHOR_Y              ), 
    .ANCHOR_J        ( IN_ANCHOR_X              ),
    .MASK_MODE       ( INPUT_MASK_MODE          ),
    .MAX_HEIGHT      ( FRAME_HEIGHT             ),  
    .MAX_WIDTH       ( FRAME_WIDTH              ),  
    .FRAME_H_WIDTH   ( FRAME_H_WIDTH            ),  
    .FRAME_V_WIDTH   ( FRAME_V_WIDTH            ),  
    .SCALED_H_WIDTH  ( FRAME_H_WIDTH            ), 
    .SCALED_V_WIDTH  ( FRAME_V_WIDTH            ), 
    .INPUT_BUF_DEPTH ( 2                        ),  
    .USE_ITER        ( 0                        ),  
    .ITER_WIDTH      ( 1                        )  


)
window_in
(
    .clk             ( clk                      ),
    .rst             ( rst                      ),
    .enable          ( 1'b1                     ),

    .iterations_y_i  ( 1'b1                     ),
    .iterations_x_i  ( 1'b1                     ),

    .frame_height_i  ( frame_height             ), 
    .frame_width_i   ( frame_width              ), 
    .scaled_height_i ( scaled_height            ), 
    .scaled_width_i  ( scaled_width             ), 

    .s_axis_data     ( s_axis_data              ),
    .s_axis_valid    ( s_axis_valid             ),
    .s_axis_ready    ( s_axis_ready             ),
    .s_axis_last     ( s_axis_last              ),
    .s_axis_user     ( s_axis_user              ),

    .m_axis_data     ( in_wind_m_axis_data      ),
    .m_axis_valid    ( in_wind_m_axis_valid     ),
    .m_axis_ready    ( in_wind_m_axis_ready     ),
    .m_axis_last     ( in_wind_m_axis_last      ),
    .m_axis_user     ( in_wind_m_axis_user      )
);


/////////////////////////////////////////////////////////////////////////////////////////////////////////
/////  1 pipline, preparing data for dist calculations
/////////////////////////////////////////////////////////////////////////////////////////////////////////

skid_buffer_2st
#(
    .DATA_WIDTH      ( IN_WIND_M_DATA_WIDTH )
)
skid_in_window
(
    .CLK             ( clk                  ),
    .RST             ( rst                  ),

    .s_axis_data     ( in_wind_m_axis_data  ),
    .s_axis_valid    ( in_wind_m_axis_valid ),
    .s_axis_ready    ( in_wind_m_axis_ready ),
    .s_axis_last     ( in_wind_m_axis_last  ),
    .s_axis_user     ( in_wind_m_axis_user  ),

    .m_axis_data     ( accum_s_axis_data    ),
    .m_axis_valid    ( accum_s_axis_valid   ),
    .m_axis_ready    ( accum_s_axis_ready   ),
    .m_axis_last     ( accum_s_axis_last    ),
    .m_axis_user     ( accum_s_axis_user    )
);


// assign accum_s_axis_data    = in_wind_m_axis_data ;
// assign accum_s_axis_valid   = in_wind_m_axis_valid;
// assign accum_s_axis_last    = in_wind_m_axis_last ;
// assign accum_s_axis_user    = in_wind_m_axis_user ;
// assign in_wind_m_axis_ready = accum_s_axis_ready  ;


accum_data_master #(
    .SEARCH_SIZE  ( SEARCH_SIZE         ),
    .PATCH_SIZE   ( PATCH_SIZE          ),
    .COLOR_WIDTH  ( COLOR_WIDTH         ),
    .MULT_WIDTH   ( MULT_WIDTH          ),
    .SUM_X_WIDTH  ( SUM_X_WIDTH         ),
    .IN_WINDOW_H  ( IN_WINDOW_H         ),
    .IN_WINDOW_W  ( IN_WINDOW_W         ),
    .FRAME_HEIGHT ( FRAME_HEIGHT        ),
    .FRAME_WIDTH  ( FRAME_WIDTH         )
) 
accum_data_master
(
    .clk          ( clk                 ),
    .rst          ( rst                 ),
    .s_axis_data  ( accum_s_axis_data   ),
    .s_axis_valid ( accum_s_axis_valid  ),
    .s_axis_ready ( accum_s_axis_ready  ),
    .s_axis_last  ( accum_s_axis_last   ),
    .s_axis_user  ( accum_s_axis_user   ),
    .m_axis_data  ( accum_m_axis_data   ),
    .m_axis_valid ( accum_m_axis_valid  ),
    .m_axis_ready ( accum_m_axis_ready  ),
    .m_axis_last  ( accum_m_axis_last   ),
    .m_axis_user  ( accum_m_axis_user   )
);

/////////////////////////////////////////////////////////////////////////////////////////////////////////
/////  main pipline, final calculations
/////////////////////////////////////////////////////////////////////////////////////////////////////////


skid_buffer_2st
#(
    .DATA_WIDTH      ( ACCUM_M_WIDTH        )
)
skid_after_accum
(
    .CLK             ( clk                  ),
    .RST             ( rst                  ),

    .s_axis_data     ( accum_m_axis_data    ),
    .s_axis_valid    ( accum_m_axis_valid   ),
    .s_axis_ready    ( accum_m_axis_ready   ),
    .s_axis_last     ( accum_m_axis_last    ),
    .s_axis_user     ( accum_m_axis_user    ),

    .m_axis_data     ( main_s_axis_data     ),
    .m_axis_valid    ( main_s_axis_valid    ),
    .m_axis_ready    ( main_s_axis_ready    ),
    .m_axis_last     ( main_s_axis_last     ),
    .m_axis_user     ( main_s_axis_user     )
);


// assign main_s_axis_data   = accum_m_axis_data ;
// assign main_s_axis_valid  = accum_m_axis_valid;
// assign main_s_axis_last   = accum_m_axis_last ;
// assign main_s_axis_user   = accum_m_axis_user ;
// assign accum_m_axis_ready = main_s_axis_ready ;



mixed_delayer #(
    .DATA_WIDTH         ( IN_WIND_M_DATA_WIDTH     ),
    .MIN_AXIS_LATENCY   ( PATCH_SIZE*FRAME_WIDTH   ),
    .FIXED_POST_LATENCY ( MAIN_FULL_WEIGHT_LATENCY )
)
mixed_delayer
(
    .clk                ( clk                      ),
    .rst                ( rst                      ),
    .s_axis_data        ( in_wind_m_axis_data      ),
    .s_axis_valid       ( in_wind_m_axis_valid     ),
    .s_axis_ready       ( in_wind_m_axis_ready     ),
    .s_axis_last        ( in_wind_m_axis_last      ),
    .s_axis_mon_valid   ( main_s_axis_valid        ),
    .s_axis_mon_ready   ( main_s_axis_ready        ),
    .s_axis_mon_last    ( main_s_axis_last         ),
    .data_o             ( del_in_window            ),
    .valid_o            ( del_in_window_valid      )
);


credit_based_wrapper #(
    .WIDTH_IN           ( MAIN_S_WIDTH             ), // size of data from windowwith big data
    .WIDTH_OUT          ( MAIN_M_WIDTH             ),
    .DEPTH              ( SECOND_P_DEPTH           ),
    .CREDIT             ( SECOND_P_CREDIT          )

) main_cr_wrapper
(
    .CLK                ( clk                      ),
    .RST                ( rst                      ),

    .s_axis_data        ( main_s_axis_data         ),
    .s_axis_valid       ( main_s_axis_valid        ),
    .s_axis_ready       ( main_s_axis_ready        ),
    .s_axis_last        ( main_s_axis_last         ),
    .s_axis_user        ( main_s_axis_user         ),

    .m_axis_data        ( main_m_axis_data         ),
    .m_axis_valid       ( main_m_axis_valid        ),
    .m_axis_ready       ( main_m_axis_ready        ),
    .m_axis_last        ( main_m_axis_last         ),
    .m_axis_user        ( main_m_axis_user         ),    

    .pipeline_idata     ( main_pipeline_idata      ),
    .pipeline_ivalid    ( main_pipeline_ivalid     ),
    .pipeline_odata     ( main_pipeline_odata      ),
    .pipeline_ovalid    ( main_pipeline_ovalid     )
);


main_nlm_pipeline #(
    .SEARCH_SIZE        ( SEARCH_SIZE              ),
    .PATCH_SIZE         ( PATCH_SIZE               ),
    .IN_WINDOW_H        ( IN_WINDOW_H              ),
    .IN_WINDOW_W        ( IN_WINDOW_W              ),
    .DATA_WIDTH_IN      ( SUM_X_WIDTH              ),
    .COLOR_WIDTH        ( COLOR_WIDTH              ),
    .DATA_DEL_WIDTH     ( COLOR_WIDTH              ),
    .FRAME_HEIGHT       ( FRAME_HEIGHT             ),
    .FRAME_WIDTH        ( FRAME_WIDTH              ),
    .DIST_WIDTH         ( MULT_WIDTH               )
) 
main_nlm_pipeline
(
    .clk                      ( clk                      ),
    .rst                      ( rst                      ),
    .del_data                 ( del_in_window            ),
    .del_valid                ( del_in_window_valid      ),
    .data_i                   ( main_pipeline_idata      ),
    .valid_i                  ( main_pipeline_ivalid     ),
    .pre_weight_sum_o         ( pre_weight_sum           ),
    .pre_weighted_sum_o       ( pre_weighted_sum         ),
    .pre_weight_sum_valid_o   ( pre_weight_sum_valid     ),
    .pre_weighted_sum_valid_o ( pre_weighted_sum_valid   ),

    .data_to_past_o           ( main_pipeline_odata      ),
    .data_to_past_valid_o     ( main_pipeline_ovalid     )
);


assign post_s_axis_data  = main_m_axis_data ;
assign post_s_axis_valid = main_m_axis_valid;
assign post_s_axis_last  = main_m_axis_last ;
assign post_s_axis_user  = main_m_axis_user ;
assign main_m_axis_ready = post_s_axis_ready;



temporal_data_master #(
    .DATA_IN_WIDTH            ( MAIN_M_WIDTH           ),
    .COLOR_WIDTH              ( COLOR_WIDTH            ),
    .PATCH_SIZE               ( PATCH_SIZE             ),
    .SEARCH_SIZE              ( SEARCH_SIZE            ),
    .FRAME_WIDTH              ( FRAME_WIDTH            ),
    .FRAME_HEIGHT             ( FRAME_HEIGHT           ),
    .WEIGHT_SUM_WIDTH         ( WEIGHT_SUM_WIDTH       ),
    .WEIGHTED_SUM_WIDTH       ( WEIGHTED_SUM_WIDTH     ),
    .WEIGHT_TO_PAST_WIDTH     ( WEIGHT_TO_PAST_WIDTH   ),
    .WEIGHTED_TO_PAST_WIDTH   ( WEIGHTED_TO_PAST_WIDTH ),
    .WEIGHT_WIDTH             ( WEIGHT_WIDTH           ),
    .WEIGHTED_WIDTH_F         ( WEIGHTED_WIDTH_F       ),
    .WEIGHTED_WIDTH           ( WEIGHTED_WIDTH         )
)
temporal_data_master
(
    .clk                      ( clk                    ),
    .rst                      ( rst                    ),
    .s_axis_data              ( post_s_axis_data       ),
    .s_axis_valid             ( post_s_axis_valid      ),
    .s_axis_ready             ( post_s_axis_ready      ),
    .s_axis_last              ( post_s_axis_last       ),
    .s_axis_user              ( post_s_axis_user       ),

    .m_axis_data              ( post_m_axis_data       ),
    .m_axis_valid             ( post_m_axis_valid      ),
    .m_axis_ready             ( post_m_axis_ready      ),
    .m_axis_last              ( post_m_axis_last       ),
    .m_axis_user              ( post_m_axis_user       ),

    .pre_weight_sum_i         ( pre_weight_sum         ),
    .pre_weighted_sum_i       ( pre_weighted_sum       ),
    .pre_weight_sum_valid_i   ( pre_weight_sum_valid   ),
    .pre_weighted_sum_valid_i ( pre_weighted_sum_valid )
);




///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////
/////////////////////              FINAL_DIVISION                 ///////////////////// 
///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////


// skid_buffer_2st
// #(
//     .DATA_WIDTH      ( DIV_S_WIDTH          )
// )
// skid_final_div
// (
//     .CLK             ( clk                  ),
//     .RST             ( rst                  ),

//     .s_axis_data     ( post_m_axis_data     ),
//     .s_axis_valid    ( post_m_axis_valid    ),
//     .s_axis_ready    ( post_m_axis_ready    ),
//     .s_axis_last     ( post_m_axis_last     ),
//     .s_axis_user     ( post_m_axis_user     ),

//     .m_axis_data     ( div_s_axis_data      ),
//     .m_axis_valid    ( div_s_axis_valid     ),
//     .m_axis_ready    ( div_s_axis_ready     ),
//     .m_axis_last     ( div_s_axis_last      ),
//     .m_axis_user     ( div_s_axis_user      )
// );


assign div_s_axis_data   = post_m_axis_data ;
assign div_s_axis_valid  = post_m_axis_valid;
assign div_s_axis_last   = post_m_axis_last ;
assign div_s_axis_user   = post_m_axis_user ;
assign post_m_axis_ready = div_s_axis_ready ;


credit_based_wrapper #(
    .WIDTH_IN           ( DIV_S_WIDTH              ), 
    .WIDTH_OUT          ( DIV_M_WIDTH              ),
    .DEPTH              ( DIV_P_DEPTH              ),
    .CREDIT             ( DIV_P_CREDIT             )

) div_cr_wrapper
(
    .CLK                ( clk                      ),
    .RST                ( rst                      ),

    .s_axis_data        ( div_s_axis_data         ),
    .s_axis_valid       ( div_s_axis_valid        ),
    .s_axis_ready       ( div_s_axis_ready        ),
    .s_axis_last        ( div_s_axis_last         ),
    .s_axis_user        ( div_s_axis_user         ),

    .m_axis_data        ( div_m_axis_data         ),
    .m_axis_valid       ( div_m_axis_valid        ),
    .m_axis_ready       ( div_m_axis_ready        ),
    .m_axis_last        ( div_m_axis_last         ),
    .m_axis_user        ( div_m_axis_user         ),    

    .pipeline_idata     ( div_pipeline_idata      ),
    .pipeline_ivalid    ( div_pipeline_ivalid     ),
    .pipeline_odata     ( div_pipeline_odata      ),
    .pipeline_ovalid    ( div_pipeline_ovalid     )
);

logic [WEIGHTED_SUM_WIDTH-1:0] weighted_sum;
logic [WEIGHT_SUM_WIDTH-1:0]   weight_sum;

assign {weight_sum, weighted_sum} = div_pipeline_idata;

    fixedpoint_div #(
        .A_WIDTH         ( WEIGHTED_SUM_WIDTH + 1      ),
        .A_F             ( WEIGHTED_SUM_WIDTH_F        ),
        .B_WIDTH         ( WEIGHT_SUM_WIDTH   + 1      ),
        .B_F             ( WEIGHT_SUM_WIDTH_F          ),
        .C_WIDTH         ( DIV_M_WIDTH        + 1      ),
        .C_F             ( 0                           ),
        .LATENCY         ( FINAL_DIV_LATENCY           )
    ) 
    fixedpoint_div
    (
        .clk             ( clk                         ),
        .rst             ( rst                         ),
        .valid_i         ( div_pipeline_ivalid         ),
        .a               ( {1'b0, weighted_sum}        ),
        .b               ( {1'b0,   weight_sum}        ),
        .valid_o         ( div_pipeline_ovalid         ),
        .c               ( div_pipeline_odata          )
    );



assign m_axis_valid      = div_m_axis_valid;
assign m_axis_data       = div_m_axis_data ;
assign m_axis_last       = div_m_axis_last ;
assign m_axis_user       = div_m_axis_user ;
assign div_m_axis_ready  = m_axis_ready    ;

// skid_buffer_2st
// #(
//     .DATA_WIDTH      ( DIV_S_WIDTH          )
// )
// skid_final_div
// (
//     .CLK             ( clk                  ),
//     .RST             ( rst                  ),

//     .s_axis_data     ( post_m_axis_data     ),
//     .s_axis_valid    ( post_m_axis_valid    ),
//     .s_axis_ready    ( post_m_axis_ready    ),
//     .s_axis_last     ( post_m_axis_last     ),
//     .s_axis_user     ( post_m_axis_user     ),

//     .m_axis_data     ( div_s_axis_data      ),
//     .m_axis_valid    ( div_s_axis_valid     ),
//     .m_axis_ready    ( div_s_axis_ready     ),
//     .m_axis_last     ( div_s_axis_last      ),
//     .m_axis_user     ( div_s_axis_user      )
// );



endmodule



