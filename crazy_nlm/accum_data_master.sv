module accum_data_master
#(
    parameter                         SEARCH_SIZE = 5,
    parameter                         PATCH_SIZE  = 3,
    
    parameter                         COLOR_WIDTH = 8,
    parameter                         MULT_WIDTH  = 16,

    parameter                         SUM_X_WIDTH = MULT_WIDTH + $clog2(PATCH_SIZE),

    parameter                         IN_WINDOW_H  = (SEARCH_SIZE>>1) - (PATCH_SIZE>>1) + 1,
    parameter                         IN_WINDOW_W  = SEARCH_SIZE - PATCH_SIZE + 1,

    parameter                         FRAME_HEIGHT = 1080,
    parameter                         FRAME_WIDTH  = 1920
)
(
    input  logic clk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 RST RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_HIGH" *)
    input  logic rst,
    
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TDATA" *)
    input  logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][COLOR_WIDTH-1:0] s_axis_data,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TVALID" *)
    
    input  logic                              s_axis_valid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TREADY" *)
    
    output logic                              s_axis_ready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TLAST" *)
    
    input  logic                              s_axis_last,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TUSER" *)
    
    input  logic                              s_axis_user,

    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TDATA" *)
    output logic [PATCH_SIZE-1:0][IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][SUM_X_WIDTH-1:0] m_axis_data,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TVALID" *)
    output logic                              m_axis_valid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TREADY" *)
    input  logic                              m_axis_ready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TLAST" *)
    output  logic                             m_axis_last,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TUSER" *)
    output  logic                             m_axis_user

);


/// general parameters
localparam                            FRAME_V_WIDTH             = $clog2(FRAME_HEIGHT + 1);
localparam                            FRAME_H_WIDTH             = $clog2(FRAME_WIDTH  + 1);


/// block matching parameters
localparam                            SEARCH_RADIUS             = SEARCH_SIZE >> 1;
localparam                            PATCH_RADIUS              = PATCH_SIZE  >> 1;



localparam                            IN_ANCHOR_Y               = IN_WINDOW_H - 1 ;
localparam                            IN_ANCHOR_X               = IN_WINDOW_H - 1 ; 


localparam                            IN_WINDOW_MIRR_NO_B_MASK  = 3;
localparam                            IN_WINDOW_ZERO_PAD_MASK   = 0;

localparam                            IN_WIND_M_DATA_WIDTH      = COLOR_WIDTH * IN_WINDOW_H     * IN_WINDOW_W;



localparam                            MULT_M_WIDTH               = IN_WINDOW_H * IN_WINDOW_W * MULT_WIDTH;
localparam                            SUM_X_S_DATA_WIDTH         = IN_WINDOW_H * IN_WINDOW_W * MULT_WIDTH * PATCH_SIZE;
localparam                            SUM_X_M_DATA_WIDTH         = IN_WINDOW_H * IN_WINDOW_W * SUM_X_WIDTH;


localparam                            DIFF_LATENCY               = 1;
localparam                            MULT_LATENCY               = 3;
localparam                            FULL_MULT_LATENCY          = DIFF_LATENCY + MULT_LATENCY;

localparam                            SUM_LATENCY                = $clog2(PATCH_SIZE) + 1;

localparam                            MULT_P_DEPTH               = FULL_MULT_LATENCY + 100;
localparam                            MULT_P_CREDIT              = FULL_MULT_LATENCY + 100;
localparam                            SUM_X_DEPTH                = SUM_LATENCY + 100;
localparam                            SUM_X_CREDIT               = SUM_LATENCY + 100;


/// setting for in window
logic [FRAME_V_WIDTH - 1 : 0]                                             frame_height;
logic [FRAME_H_WIDTH - 1 : 0]                                             frame_width;
logic [FRAME_V_WIDTH - 1 : 0]                                             scaled_height;
logic [FRAME_H_WIDTH - 1 : 0]                                             scaled_width;


/// input of 1st pipline credit wrapper. same as in_wind_m. 
logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][COLOR_WIDTH-1:0]                 mult_s_axis_data;
logic                                                                     mult_s_axis_valid;
logic                                                                     mult_s_axis_ready;
logic                                                                     mult_s_axis_last;
logic                                                                     mult_s_axis_user;


/// output of 1st pipline credit wrapper. 1d summed values 
logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][MULT_WIDTH-1:0]                  mult_m_axis_data ;
logic                                                                     mult_m_axis_valid;
logic                                                                     mult_m_axis_ready;
logic                                                                     mult_m_axis_last ;
logic                                                                     mult_m_axis_user ;




/// input of 2nd window for just before horizontal summing. same as mult_m. 
logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][MULT_WIDTH-1:0]                  x_wind_s_axis_data ;
logic                                                                     x_wind_s_axis_valid;
logic                                                                     x_wind_s_axis_ready;
logic                                                                     x_wind_s_axis_last ;
logic                                                                     x_wind_s_axis_user ;


/// output of 2nd window just before horizontal summing. next step i sum x 
logic [PATCH_SIZE-1:0][IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][MULT_WIDTH-1:0]  x_wind_m_axis_data ;
logic                                                                     x_wind_m_axis_valid;
logic                                                                     x_wind_m_axis_ready;
logic                                                                     x_wind_m_axis_last ;
logic                                                                     x_wind_m_axis_user ;


/// input of summ x. same as x_wind_m
logic [PATCH_SIZE-1:0][IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][MULT_WIDTH-1:0]  sum_x_s_axis_data ;
logic                                                                     sum_x_s_axis_valid;
logic                                                                     sum_x_s_axis_ready;
logic                                                                     sum_x_s_axis_last ;
logic                                                                     sum_x_s_axis_user ;

/// output of sum x; 
logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][SUM_X_WIDTH-1:0]                 sum_x_m_axis_data ;
logic                                                                     sum_x_m_axis_valid;
logic                                                                     sum_x_m_axis_ready;
logic                                                                     sum_x_m_axis_last ;
logic                                                                     sum_x_m_axis_user ;


/// input of 3d window for sum y. same as sum_x_m
logic [IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][SUM_X_WIDTH-1:0]                 y_wind_s_axis_data ;
logic                                                                     y_wind_s_axis_valid;
logic                                                                     y_wind_s_axis_ready;
logic                                                                     y_wind_s_axis_last ;
logic                                                                     y_wind_s_axis_user ;


/// output of 3d window for sum y. next step is sum y
logic [PATCH_SIZE-1:0][IN_WINDOW_H-1:0][IN_WINDOW_W-1:0][SUM_X_WIDTH-1:0] y_wind_m_axis_data ;
logic                                                                     y_wind_m_axis_valid;
logic                                                                     y_wind_m_axis_ready;
logic                                                                     y_wind_m_axis_last ;
logic                                                                     y_wind_m_axis_user ;


//////////////////////////////////

/// for axis wrapping
logic [IN_WIND_M_DATA_WIDTH-1:0]                                          mult_pipeline_idata ;
logic [MULT_M_WIDTH-1:0]                                                  mult_pipeline_odata ;
logic                                                                     mult_pipeline_ivalid;
logic                                                                     mult_pipeline_ovalid;

logic [SUM_X_S_DATA_WIDTH-1:0]                                            sum_x_pipeline_idata ;
logic                                                                     sum_x_pipeline_ivalid;
logic [SUM_X_M_DATA_WIDTH-1:0]                                            sum_x_pipeline_odata ;
logic                                                                     sum_x_pipeline_ovalid;


assign frame_height  = FRAME_HEIGHT;
assign frame_width   = FRAME_WIDTH;

assign scaled_height = FRAME_HEIGHT;
assign scaled_width  = FRAME_WIDTH;


/////////////////////////////////////////////////////////////////////////////////////////////////////////
/////  1 pipiline. getting mults
/////////////////////////////////////////////////////////////////////////////////////////////////////////

assign mult_s_axis_data  = s_axis_data      ;
assign mult_s_axis_valid = s_axis_valid     ;
assign mult_s_axis_last  = s_axis_last      ;
assign mult_s_axis_user  = s_axis_user      ;
assign s_axis_ready      = mult_s_axis_ready;


credit_based_wrapper #(
    .WIDTH_IN           ( IN_WIND_M_DATA_WIDTH ),
    .WIDTH_OUT          ( MULT_M_WIDTH         ),
    .DEPTH              ( MULT_P_DEPTH         ),
    .CREDIT             ( MULT_P_CREDIT        )

) first_cr_wrapper
(
    .CLK                ( clk                  ),
    .RST                ( rst                  ),

    .s_axis_data        ( mult_s_axis_data     ),
    .s_axis_valid       ( mult_s_axis_valid    ),
    .s_axis_ready       ( mult_s_axis_ready    ),
    .s_axis_last        ( mult_s_axis_last     ),
    .s_axis_user        ( mult_s_axis_user     ),

    .m_axis_data        ( mult_m_axis_data     ),
    .m_axis_valid       ( mult_m_axis_valid    ),
    .m_axis_ready       ( mult_m_axis_ready    ),
    .m_axis_last        ( mult_m_axis_last     ),
    .m_axis_user        ( mult_m_axis_user     ),    

    .pipeline_idata     ( mult_pipeline_idata  ),
    .pipeline_ivalid    ( mult_pipeline_ivalid ),
    .pipeline_odata     ( mult_pipeline_odata  ),
    .pipeline_ovalid    ( mult_pipeline_ovalid )
);

/// latency = 
window_multiplier #(
    .DATA_WIDTH         ( COLOR_WIDTH          ),
    .MULT_WIDTH         ( MULT_WIDTH           ),
    .IN_WINDOW_H        ( IN_WINDOW_H          ),
    .IN_WINDOW_W        ( IN_WINDOW_W          ),
    .IN_ANCHOR_Y        ( IN_ANCHOR_Y          ),
    .IN_ANCHOR_X        ( IN_ANCHOR_X          )
)
window_multiplier 
(
    .clk                ( clk                  ),
    .rst                ( rst                  ),
    .valid_i            ( mult_pipeline_ivalid ),
    .data_i             ( mult_pipeline_idata  ),
    .valid_o            ( mult_pipeline_ovalid ),
    .data_o             ( mult_pipeline_odata  )
);

/////////////////////////////////////////////////////////////////////////////////////////////////////////
/////  horizontal window
/////////////////////////////////////////////////////////////////////////////////////////////////////////

assign x_wind_s_axis_data  = mult_m_axis_data    ;
assign x_wind_s_axis_valid = mult_m_axis_valid   ;
assign x_wind_s_axis_last  = mult_m_axis_last    ;
assign x_wind_s_axis_user  = mult_m_axis_user    ;
assign mult_m_axis_ready   = x_wind_s_axis_ready ;



//// check vertical o horizontal
window
#(
    .DATA_WIDTH      ( MULT_M_WIDTH             ), 
    .N               ( 1                        ),
    .M               ( PATCH_SIZE               ), 
    .ANCHOR_I        ( 0                        ), 
    .ANCHOR_J        ( PATCH_RADIUS             ),
    // .MASK_MODE       ( IN_WINDOW_MIRR_NO_B_MASK ),
    .MASK_MODE       ( IN_WINDOW_ZERO_PAD_MASK  ),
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

window_for_sum_x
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

    .s_axis_data     ( x_wind_s_axis_data       ),
    .s_axis_valid    ( x_wind_s_axis_valid      ),
    .s_axis_ready    ( x_wind_s_axis_ready      ),
    .s_axis_last     ( x_wind_s_axis_last       ),
    .s_axis_user     ( x_wind_s_axis_user       ),

    .m_axis_data     ( x_wind_m_axis_data       ),
    .m_axis_valid    ( x_wind_m_axis_valid      ),
    .m_axis_ready    ( x_wind_m_axis_ready      ),
    .m_axis_last     ( x_wind_m_axis_last       ),
    .m_axis_user     ( x_wind_m_axis_user       )
);
/////////////////////////////////////////////////////////////////////////////////////////////////////////
/////  sum_x
/////////////////////////////////////////////////////////////////////////////////////////////////////////

assign sum_x_s_axis_data   = x_wind_m_axis_data ;
assign sum_x_s_axis_valid  = x_wind_m_axis_valid;
assign sum_x_s_axis_last   = x_wind_m_axis_last ;
assign sum_x_s_axis_user   = x_wind_m_axis_user ;
assign x_wind_m_axis_ready = sum_x_s_axis_ready;

credit_based_wrapper #(
    .WIDTH_IN           ( SUM_X_S_DATA_WIDTH   ),
    .WIDTH_OUT          ( SUM_X_M_DATA_WIDTH   ),
    .DEPTH              ( SUM_X_DEPTH          ),
    .CREDIT             ( SUM_X_CREDIT         )

) sum_x_cr_wrapper
(
    .CLK                ( clk                   ),
    .RST                ( rst                   ),

    .s_axis_data        ( sum_x_s_axis_data     ),
    .s_axis_valid       ( sum_x_s_axis_valid    ),
    .s_axis_ready       ( sum_x_s_axis_ready    ),
    .s_axis_last        ( sum_x_s_axis_last     ),
    .s_axis_user        ( sum_x_s_axis_user     ),

    .m_axis_data        ( sum_x_m_axis_data     ),
    .m_axis_valid       ( sum_x_m_axis_valid    ),
    .m_axis_ready       ( sum_x_m_axis_ready    ),
    .m_axis_last        ( sum_x_m_axis_last     ),
    .m_axis_user        ( sum_x_m_axis_user     ),    

    .pipeline_idata     ( sum_x_pipeline_idata  ),
    .pipeline_ivalid    ( sum_x_pipeline_ivalid ),
    .pipeline_odata     ( sum_x_pipeline_odata  ),
    .pipeline_ovalid    ( sum_x_pipeline_ovalid )
);


sum_x #(
    .PATCH_SIZE         ( PATCH_SIZE            ),
    .IN_WINDOW_H        ( IN_WINDOW_H           ),
    .IN_WINDOW_W        ( IN_WINDOW_W           ),
    .DATA_WIDTH_IN      ( MULT_WIDTH            ),
    .SUM_X_WIDTH        ( SUM_X_WIDTH           )
)
sum_x
(
    .clk                ( clk                   ),
    .rst                ( rst                   ),
    .data_i             ( sum_x_pipeline_idata  ),
    .valid_i            ( sum_x_pipeline_ivalid ),
    .data_o             ( sum_x_pipeline_odata  ),
    .valid_o            ( sum_x_pipeline_ovalid )
);




/////////////////////////////////////////////////////////////////////////////////////////////////////////
/////  3 window for getting distances (for sum_y)
/////////////////////////////////////////////////////////////////////////////////////////////////////////

assign y_wind_s_axis_data  = sum_x_m_axis_data   ;
assign y_wind_s_axis_valid = sum_x_m_axis_valid  ;
assign y_wind_s_axis_last  = sum_x_m_axis_last   ;
assign y_wind_s_axis_user  = sum_x_m_axis_user   ;
assign sum_x_m_axis_ready  = y_wind_s_axis_ready ;


window
#(
    .DATA_WIDTH      ( SUM_X_M_DATA_WIDTH       ), 
    .N               ( PATCH_SIZE               ),
    .M               ( 1                        ), 
    .ANCHOR_I        ( PATCH_RADIUS             ), 
    .ANCHOR_J        ( 0                        ),
    // .MASK_MODE       ( IN_WINDOW_MIRR_NO_B_MASK ),
    .MASK_MODE    ( IN_WINDOW_ZERO_PAD_MASK ),
    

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

window_for_2d_sum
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

    .s_axis_data     ( y_wind_s_axis_data       ),
    .s_axis_valid    ( y_wind_s_axis_valid      ),
    .s_axis_ready    ( y_wind_s_axis_ready      ),
    .s_axis_last     ( y_wind_s_axis_last       ),
    .s_axis_user     ( y_wind_s_axis_user       ),

    .m_axis_data     ( y_wind_m_axis_data       ),
    .m_axis_valid    ( y_wind_m_axis_valid      ),
    .m_axis_ready    ( y_wind_m_axis_ready      ),
    .m_axis_last     ( y_wind_m_axis_last       ),
    .m_axis_user     ( y_wind_m_axis_user       )
);

assign m_axis_data         = y_wind_m_axis_data ;
assign m_axis_valid        = y_wind_m_axis_valid;
assign m_axis_last         = y_wind_m_axis_last ;
assign m_axis_user         = y_wind_m_axis_user ;
assign y_wind_m_axis_ready = m_axis_ready       ;



endmodule
