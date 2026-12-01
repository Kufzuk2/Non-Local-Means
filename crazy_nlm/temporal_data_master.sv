//// TODO : add logic of mixed state
//// TODO : add credit fifo sized by number of add (sum_num_1d) after post_summer_1d
//// TODO : add packages 



module temporal_data_master
#(
    parameter DATA_IN_WIDTH      = 60,
    parameter COLOR_WIDTH        = 8, 
    parameter SEARCH_SIZE        = 5,
    parameter PATCH_SIZE         = 3, 
    parameter SUM_NUM_1D         = SEARCH_SIZE - PATCH_SIZE + 1,
    parameter LINES_NUM          = (SEARCH_SIZE>>1) - (PATCH_SIZE>>1),
    parameter FRAME_WIDTH        = 1920,
    parameter FRAME_HEIGHT       = 225,
    parameter WEIGHT_SUM_WIDTH   = 12,
    parameter WEIGHTED_SUM_WIDTH = 16,
    parameter SUM_WIDTH          = 12,
    parameter DATA_OUT_WIDTH     = WEIGHT_SUM_WIDTH + WEIGHTED_SUM_WIDTH, 

    parameter WEIGHT_TO_PAST_WIDTH   = 24,
    parameter WEIGHTED_TO_PAST_WIDTH = 36,

    parameter WEIGHT_WIDTH       = 8,
    parameter WEIGHTED_WIDTH_F   = 4,
    parameter WEIGHTED_WIDTH     = COLOR_WIDTH + WEIGHTED_WIDTH_F
    

)
(
    input  logic clk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 RST RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_HIGH" *)
    input  logic rst,
    
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TDATA" *)
    input  logic [DATA_IN_WIDTH - 1 : 0]        s_axis_data,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TVALID" *)


    
///    
    input  logic                              s_axis_valid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TREADY" *)
    ///
    output logic                              s_axis_ready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TLAST" *)
    ///
    input  logic                              s_axis_last,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis TUSER" *)
    ///
    input  logic                              s_axis_user,

    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TDATA" *)
    output logic [DATA_OUT_WIDTH - 1 : 0]     m_axis_data,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TVALID" *)
    ///
    output logic                              m_axis_valid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TREADY" *)
    ///
    input  logic                              m_axis_ready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TLAST" *)
    ///
    output logic                              m_axis_last,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TUSER" *)
    ///
    output logic                              m_axis_user,



    input  logic [WEIGHT_SUM_WIDTH-1:0]       pre_weight_sum_i,
    input  logic [WEIGHTED_SUM_WIDTH-1:0]     pre_weighted_sum_i,
    input  logic                              pre_weight_sum_valid_i,
    input  logic                              pre_weighted_sum_valid_i

);

///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////
/////////////////////              LOCAL PARAMETERS               ///////////////////// 
///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////


    localparam                   CNT_X_WIDTH          = $clog2(FRAME_WIDTH + 1);
    localparam                   CNT_Y_WIDTH          = $clog2(FRAME_HEIGHT + 1);

    localparam                   SEARCH_RADIUS        = SEARCH_SIZE >> 1; 
    localparam                   PATCH_RADIUS         = PATCH_SIZE >> 1;


    localparam                   STATE_NUM            = 6;
    localparam                   STATE_WIDTH          = $clog2(STATE_NUM);

    localparam [STATE_WIDTH-1:0] NO_ST                = 0;
    localparam [STATE_WIDTH-1:0] WAIT_ACTIVE_ST       = 1;
    localparam [STATE_WIDTH-1:0] ACTIVE_ST            = 2;
    localparam [STATE_WIDTH-1:0] LINE_END_ST          = 3;
    localparam [STATE_WIDTH-1:0] POST_ACTIVE_ST       = 4;
    localparam [STATE_WIDTH-1:0] MIXED_ST             = 5;
    
    // localparam                   FIFO_DEPTH = FRAME_WIDTH - SEARCH_RADIUS + PATCH_RADIUS;
    localparam                   FIFO_DEPTH           = FRAME_WIDTH + 100;




    localparam                   POST_ST_LATENCY      = LINES_NUM*FRAME_WIDTH + SUM_NUM_1D - 1;

    localparam                   ADD_WIDTH_WEIGHT     = WEIGHT_WIDTH   ;    
    localparam                   ADD_WIDTH_WEIGHTED   = WEIGHTED_WIDTH ;

    localparam                   WEIGHT_MASK_SIZE     = SUM_NUM_1D*WEIGHT_WIDTH  ;        
    localparam                   WEIGHTED_MASK_SIZE   = SUM_NUM_1D*WEIGHTED_WIDTH;        


    localparam                   WEIGHT_SHIFT_VAL     = SUM_NUM_1D*ADD_WIDTH_WEIGHT;
    localparam                   WEIGHTED_SHIFT_VAL   = SUM_NUM_1D*ADD_WIDTH_WEIGHTED;

    localparam                   WEIGHT_SHIFT_WIDTH   = $clog2(WEIGHT_SHIFT_VAL  ); 
    localparam                   WEIGHTED_SHIFT_WIDTH = $clog2(WEIGHTED_SHIFT_VAL); 



///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////
/////////////////////                    NETS                     ///////////////////// 
///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////


////////////////////////////////////
/////     general signals      /////
////////////////////////////////////

    logic                                                     explicit_enable;
    logic                                                     global_enable;

    logic                                                     s_handshake;
    logic                                                     m_handshake;


////////////////////////////////////
/////   masks for 1d summers   /////
////////////////////////////////////


/// actual masks
    logic [WEIGHT_MASK_SIZE  -1:0]                            weight_valid_mask;
    logic [WEIGHTED_MASK_SIZE-1:0]                            weighted_valid_mask;

    logic [WEIGHT_MASK_SIZE  -1:0]                            next_weight_valid_mask;
    logic [WEIGHTED_MASK_SIZE-1:0]                            next_weighted_valid_mask;


/// helpful masks
    logic [WEIGHT_SHIFT_WIDTH  -1:0]                          min_shift_val_weight;
    logic [WEIGHTED_SHIFT_WIDTH-1:0]                          min_shift_val_weighted;

    logic [WEIGHT_MASK_SIZE  -1:0]                            weight_ref_mask;
    logic [WEIGHTED_MASK_SIZE-1:0]                            weighted_ref_mask;
        
    logic [WEIGHT_MASK_SIZE  -1:0]                            weight_high_data_mask;
    logic [WEIGHTED_MASK_SIZE-1:0]                            weighted_high_data_mask;
    
/// masks ctrl signals
    logic                                                     mask_to_left;
    logic                                                     mask_to_right;
    logic                                                     mask_new_line;
    logic                                                     mask_post_zero;



////////////////////////////////////
/////       controll fsm       /////
////////////////////////////////////
(*MARK_DEBUG = "TRUE" *)    
    logic [STATE_WIDTH-1:0]                                   state;
    (*MARK_DEBUG = "TRUE" *)    
    logic [STATE_WIDTH-1:0]                                   next_state;
  
    /// counters of global_en
    (*MARK_DEBUG = "TRUE" *)
    logic [CNT_X_WIDTH-1:0]                                   cnt_x;
    (*MARK_DEBUG = "TRUE" *)
    logic [CNT_Y_WIDTH-1:0]                                   cnt_y;

    logic                                                     last_in_line;
    logic                                                     last_col;
    logic                                                     last_pix;

    /// end of line when we start loading
    /// into summators data of the next line
    (*MARK_DEBUG = "TRUE" *)
    logic                                                     start_next_load;
    (*MARK_DEBUG = "TRUE" *)
    logic                                                     final_m_hshake;



////////////////////////////////////
/////   controll summ core     /////
////////////////////////////////////

(*MARK_DEBUG = "TRUE" *)
    logic [LINES_NUM-1:0][1-1:0]                              fifo_active;
    logic [LINES_NUM-1:0][1-1:0]                              fifo_empty; /// dbg only

    logic [LINES_NUM-1:0][SUM_NUM_1D-1:0][WEIGHTED_WIDTH-1:0] weighted_add_data; 
    logic [LINES_NUM-1:0][SUM_NUM_1D-1:0][WEIGHT_WIDTH-1:0]   weight_add_data; 

    /// needed for replacement post active state
    logic [LINES_NUM-1:0][SUM_NUM_1D-1:0][WEIGHT_WIDTH-1:0]   real_data_weight;
    logic [LINES_NUM-1:0][SUM_NUM_1D-1:0][WEIGHTED_WIDTH-1:0] real_data_weighted;

    /// data is taken simulteniously from all fifos    
    (*MARK_DEBUG = "TRUE" *)
    logic                                                     fifo_read_en;
 
    /// signal to wait ready inside of summers
    (*MARK_DEBUG = "TRUE" *)
    logic                                                     hold_o_valid;
    

    logic [WEIGHT_SUM_WIDTH-1:0]                              weight_sum;
    logic [WEIGHTED_SUM_WIDTH-1:0]                            weighted_sum;

    logic                                                     weight_sum_valid;


////////////////////////////////////
/////  post state controll     /////
////////////////////////////////////
    (*MARK_DEBUG = "TRUE" *)
    logic [CNT_X_WIDTH-1:0]                                   summer_valid_cnt;
    (*MARK_DEBUG = "TRUE" *)
    logic                                                     summer_in_user;
    

///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////
/////////////////////                   LOGIC                     ///////////////////// 
///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////


    assign s_axis_ready    = (state != POST_ACTIVE_ST) && m_axis_ready ;
    assign s_handshake     = s_axis_ready && s_axis_valid;


    assign explicit_enable = m_axis_ready && s_handshake;
    assign global_enable   = m_axis_ready && (s_handshake || (state == POST_ACTIVE_ST));


    assign {weight_add_data, weighted_add_data} = s_axis_data;


    assign real_data_weighted = (state == POST_ACTIVE_ST) ? '0 : weighted_add_data ;
    assign real_data_weight   = (state == POST_ACTIVE_ST) ? '0 : weight_add_data ; 


    /////////////////////////////////////////
    /////      enable counters          /////
    /////////////////////////////////////////



    assign last_in_line   = (cnt_y == FRAME_HEIGHT - 1);
    assign last_col = explicit_enable && (cnt_x == FRAME_WIDTH  - 1);
    assign last_pix = last_col         && last_in_line;


    always @(posedge clk)
    if (rst)
        cnt_x <= 0;
    else
        cnt_x <= !explicit_enable ? cnt_x     :
                last_col         ? 0         :
                                    cnt_x + 1 ;


    always @(posedge clk)
    if (rst)
        cnt_y <= 0;
    else
        cnt_y <= !last_col ? cnt_y     :
                last_pix ? 0         :
                            cnt_y + 1 ;





    /////////////////////////////////////////
    /////  CONTROLL STATE MACHINE       /////
    /////////////////////////////////////////


    assign start_next_load  = global_enable && (cnt_x == (FRAME_WIDTH - (SEARCH_RADIUS - PATCH_RADIUS) - 1));

    //// MIXED STATE NOT USED NOW. 
    always_comb begin
        next_state = state;

    if (state == NO_ST)
        next_state = global_enable ?  WAIT_ACTIVE_ST : state ;

    else if (state == WAIT_ACTIVE_ST)
        next_state = start_next_load ? LINE_END_ST : state ;

    else if (state == ACTIVE_ST)
        next_state = start_next_load ? LINE_END_ST :
                                        state ;

    else if (state == LINE_END_ST)
        next_state = last_pix ? POST_ACTIVE_ST :
                    last_col ? ACTIVE_ST      :
                                        state ;

    else if (state == POST_ACTIVE_ST)
        next_state = s_handshake  ? MIXED_ST : 
                     /*final_m_hshake*/ m_axis_last  ? NO_ST    :
                                       state ;

    // else if (state == MIXED_ST)
    //     next_state = m_axis_last ? WAIT_ACTIVE_ST : state ; ///must not interfere
        
    /// no mixed state definition    
    /// forbiden            
    end



    always_ff @(posedge clk)
    if (rst)
        state <= 0;
    else 
        state <= next_state;


///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////
/////////////////////        DATA MASKS FOR LINE CHANGE           ///////////////////// 
///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////



    assign weight_ref_mask         = '1;
    assign weighted_ref_mask       = '1;

    assign weight_high_data_mask   = {{ADD_WIDTH_WEIGHT   {1'b1}}, {ADD_WIDTH_WEIGHT  *(SUM_NUM_1D-1) {1'b0}}};
    assign weighted_high_data_mask = {{ADD_WIDTH_WEIGHTED {1'b1}}, {ADD_WIDTH_WEIGHTED*(SUM_NUM_1D-1) {1'b0}}};

    assign min_shift_val_weight    = ADD_WIDTH_WEIGHT;
    assign min_shift_val_weighted  = ADD_WIDTH_WEIGHTED;


    assign mask_to_left   = (start_next_load || (state == LINE_END_ST)) && !last_col  && global_enable;
    assign mask_new_line  = last_col && !last_pix; /// global_enable included

    assign mask_to_right  = (state == ACTIVE_ST) && (cnt_x < (SEARCH_RADIUS - PATCH_RADIUS))  && global_enable;
    assign mask_post_zero = (state == POST_ACTIVE_ST) || last_pix;  /// MUST bE NO NEEDED


always_comb begin 
    next_weight_valid_mask   = weight_valid_mask  ;
    next_weighted_valid_mask = weighted_valid_mask;

if (mask_to_left) begin
    next_weight_valid_mask   = (weight_valid_mask   >> min_shift_val_weight  );
    next_weighted_valid_mask = (weighted_valid_mask >> min_shift_val_weighted);

end else if (mask_new_line) begin
    next_weight_valid_mask   = weight_ref_mask   << (SEARCH_RADIUS - PATCH_RADIUS)*ADD_WIDTH_WEIGHT  ;
    next_weighted_valid_mask = weighted_ref_mask << (SEARCH_RADIUS - PATCH_RADIUS)*ADD_WIDTH_WEIGHTED;

end else if (mask_to_right) begin
    next_weight_valid_mask   = (weight_valid_mask   >> min_shift_val_weight  ) | weight_high_data_mask  ;    
    next_weighted_valid_mask = (weighted_valid_mask >> min_shift_val_weighted) | weighted_high_data_mask;

end else if (mask_post_zero) begin
    next_weight_valid_mask   = weight_ref_mask  ;
    next_weighted_valid_mask = weighted_ref_mask;
end
end

always_ff @(posedge clk)
if (rst) begin
    weight_valid_mask   <= weight_ref_mask  ;
    weighted_valid_mask <= weighted_ref_mask;

end else if (global_enable) begin
    weight_valid_mask   <= next_weight_valid_mask  ;
    weighted_valid_mask <= next_weighted_valid_mask;
end

///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////
/////////////////////              FIFO CTRL SIGNALS              ///////////////////// 
///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////



    assign fifo_read_en = (global_enable && ((state == ACTIVE_ST) || (state == LINE_END_ST))) ||
                           m_axis_ready && (state == POST_ACTIVE_ST);

    genvar a;
    generate for (a = 0; a < LINES_NUM; a++) begin : post_data_collect
            
            if (a == 0) begin: fifo_choose_0
                always_ff @(posedge clk)
                if (rst)
                    fifo_active[a] <= 0;
                
                else if ((state == WAIT_ACTIVE_ST) && start_next_load)
                    fifo_active[a] <= 1;

                else if (summer_in_user)
                    fifo_active[a] <= 0;

            end else begin : fifo_choose_main

                always_ff @(posedge clk)
                if (rst)
                    fifo_active[a] <= 0;
                
                else if ( fifo_active[a-1] && !fifo_active[a])
                    fifo_active[a] <= start_next_load ? 1 : fifo_active[a];


                else if (!fifo_active[a-1] && fifo_active[a] && (state == POST_ACTIVE_ST))
                    fifo_active[a] <= summer_in_user ? 0 : fifo_active[a];

                else
                    fifo_active[a] <= fifo_active[a];
            end
    end

    endgenerate


///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////
/////////////////////           POST_ACTIVE STATE CTRL            ///////////////////// 
///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////


    assign summer_in_user = (summer_valid_cnt == FRAME_WIDTH - 1) && (m_axis_ready); 


    generate
    if (LINES_NUM < 2) begin : fifo_control_case_min
        assign final_m_hshake = fifo_active[LINES_NUM-1] && summer_in_user;

    end else begin : fifo_control_standart
        assign final_m_hshake = fifo_active[LINES_NUM-1] && !fifo_active[LINES_NUM-2] && summer_in_user;

    end
    endgenerate



    always_ff @(posedge clk)
    if (rst)
        summer_valid_cnt <= 0;

    /// extra ++ deleted by  next condition
    else if (((state == POST_ACTIVE_ST) && (m_axis_ready)) || (global_enable && (state == LINE_END_ST)))
        summer_valid_cnt <=  summer_in_user ? 0 : summer_valid_cnt + 1;


    else if (s_handshake) 
        summer_valid_cnt <= 0;

    else 
        summer_valid_cnt <= summer_valid_cnt;


///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////
/////////////////////             FIFOs AND SUMMERS               ///////////////////// 
///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////

assign hold_o_valid = !m_axis_ready;

summer_core #(
    .LINES_NUM        ( LINES_NUM                ),
    .FIFO_DEPTH       ( FIFO_DEPTH               ),
    .MASK_WIDTH       ( WEIGHT_MASK_SIZE         ),
    .SUM_WIDTH        ( WEIGHT_SUM_WIDTH         ),
    .SUM_NUM_1D       ( SUM_NUM_1D               ),
    .ADD_DATA_WIDTH   ( WEIGHT_WIDTH             )
)
weight_summer_core
(
    .clk              ( clk                      ),
    .rst              ( rst                      ),
    .sum_i            ( pre_weight_sum_i         ),
    .sum_i_valid      ( pre_weight_sum_valid_i   ),
    .hold_o_valid     ( hold_o_valid             ),
    .add_data_i       ( real_data_weight         ),
    .add_data_i_valid ( global_enable            ),
    .valid_mask       ( weight_valid_mask        ),
    .fifo_active      ( fifo_active              ),
    .fifo_read_en     ( fifo_read_en             ),
    .sum_o            ( weight_sum               ),
    .valid_o          ( weight_sum_valid         ) 
);



summer_core #(
    .LINES_NUM        ( LINES_NUM                ),
    .FIFO_DEPTH       ( FIFO_DEPTH               ),
    .MASK_WIDTH       ( WEIGHTED_MASK_SIZE       ),
    .SUM_WIDTH        ( WEIGHTED_SUM_WIDTH       ),
    .SUM_NUM_1D       ( SUM_NUM_1D               ),
    .ADD_DATA_WIDTH   ( WEIGHTED_WIDTH           )
) 
weighted_summer_core
(
    .clk              ( clk                      ),
    .rst              ( rst                      ),
    .sum_i            ( pre_weighted_sum_i       ),
    .sum_i_valid      ( pre_weighted_sum_valid_i ),
    .hold_o_valid     ( hold_o_valid             ),
    .add_data_i       ( real_data_weighted       ),
    .add_data_i_valid ( global_enable            ),
    .valid_mask       ( weighted_valid_mask      ),
    .fifo_active      ( fifo_active              ),
    .fifo_read_en     ( fifo_read_en             ),
    .sum_o            ( weighted_sum             )
    // .valid_o          ( weighted_sum_valid       ) 
);

///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////
/////////////////////               OUT AXIS STREAM               ///////////////////// 
///////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////


assign m_axis_valid = weight_sum_valid;
assign m_axis_data  = {weight_sum, weighted_sum};

assign m_handshake  = m_axis_ready && m_axis_valid;

xy_counter #(
    .FRAME_WIDTH ( FRAME_WIDTH  ),
    .FRAME_HEIGHT( FRAME_HEIGHT )
)
xy_counter
(
    .clk         ( clk          ),
    .rst         ( rst          ),
    .cnt_en      ( m_handshake  ),
    .last_col    ( m_axis_user  ),
    .last_pix    ( m_axis_last  )
);


endmodule
