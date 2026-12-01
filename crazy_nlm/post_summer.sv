    module post_summer
    #(
        parameter SEARCH_SIZE    = 5,
        parameter PATCH_SIZE     = 3, 

        parameter SUM_NUM_1D     = SEARCH_SIZE - PATCH_SIZE + 1,
        parameter LINES_NUM      = (SEARCH_SIZE>>1) - (PATCH_SIZE>>1),


        parameter FRAME_WIDTH    = 1920,
        parameter FRAME_HEIGHT   = 225,
        parameter ADD_DATA_WIDTH = 8,
        parameter SUM_WIDTH      = 12
    )
    (

    //     input  var logic                                                     clk,
    //     input  var logic                                                     rst,

    // 
    //     input  var logic [SUM_WIDTH-1:0]                                     sum_i,
    //     
    //     input  var logic                                                     sum_i_valid,
        
    //     input  var logic [LINES_NUM-1:0][SUM_NUM_1D-1:0][ADD_DATA_WIDTH-1:0] add_data_i,
    //     
    //     input  var logic                                                     add_data_i_valid,


    //     output var logic [SUM_WIDTH-1:0]                                     sum_o,
    //     
    //     output var logic                                                     valid_o


        input  logic                                                     clk,
        input  logic                                                     rst,

        input  logic [SUM_WIDTH-1:0]                                     sum_i,
        input  logic                                                     sum_i_valid,
        
        input  logic [LINES_NUM-1:0][SUM_NUM_1D-1:0][ADD_DATA_WIDTH-1:0] add_data_i,
        input  logic                                                     add_data_i_valid,


        output logic [SUM_WIDTH-1:0]                                     sum_o,
        output logic                                                     valid_o



    );
    /// possible to do variable width dependent on stage


    localparam                   CNT_X_WIDTH = $clog2(FRAME_WIDTH + 1);
    localparam                   CNT_Y_WIDTH = $clog2(FRAME_HEIGHT + 1);

    localparam                   SEARCH_RADIUS = SEARCH_SIZE >> 1; 
    localparam                   PATCH_RADIUS  = PATCH_SIZE >> 1;


    localparam                   STATE_NUM   = 6;
    localparam                   STATE_WIDTH = $clog2(STATE_NUM);

    localparam [STATE_WIDTH-1:0] NO_ST          = 0;
    localparam [STATE_WIDTH-1:0] WAIT_ACTIVE_ST = 1;
    localparam [STATE_WIDTH-1:0] ACTIVE_ST      = 2;
    localparam [STATE_WIDTH-1:0] LINE_END_ST    = 3;
    localparam [STATE_WIDTH-1:0] POST_ACTIVE_ST = 4;
    localparam [STATE_WIDTH-1:0] MIXED_ST       = 5;
    
    localparam                   FIFO_DEPTH = FRAME_WIDTH - SEARCH_RADIUS + PATCH_RADIUS;

    localparam                   MAX_SHIFT_VAL   = SUM_NUM_1D*ADD_DATA_WIDTH;
    localparam                   SHIFT_VAL_WIDTH = $clog2(MAX_SHIFT_VAL); 

    localparam                   POST_ST_LATENCY = LINES_NUM*FRAME_WIDTH + SUM_NUM_1D - 1;



    logic [STATE_WIDTH-1:0]                                   state;
    logic [STATE_WIDTH-1:0]                                   next_state;


    logic [LINES_NUM-1:0][1-1:0]                              fifo_active;
    
    logic [LINES_NUM-1:0][1-1:0]                              fifo_empty;

    logic [LINES_NUM-1:0][SUM_NUM_1D-1:0][ADD_DATA_WIDTH-1:0] real_data_inp;

    
    logic                                                     summer_i_valid;
    logic [LINES_NUM+1-1:0][SUM_WIDTH-1:0]                    sum_arr;

    
    logic [LINES_NUM+1-1:0][1-1:0]                            sum_valid_arr;
    logic                                                     fifo_read_en;
    logic [LINES_NUM-1:0][SUM_WIDTH-1:0]                      fifo_data;

    
    logic [CNT_X_WIDTH-1:0]                                   cnt_x;
    
    logic [CNT_Y_WIDTH-1:0]                                   cnt_y;
    
    logic                                                     last_col;
    
    logic                                                     last_pix;


    
    logic                                                     start_next_load;
    
    logic                                                     final_valid;

    logic [SHIFT_VAL_WIDTH-1:0]                               min_shift_val;
    logic [SUM_NUM_1D*ADD_DATA_WIDTH-1:0]                     full_valid_mask;
    
    logic [SUM_NUM_1D*ADD_DATA_WIDTH-1:0]                     add_data_valid_mask;
    logic [SUM_NUM_1D*ADD_DATA_WIDTH-1:0]                     high_data_mask;
    logic                                                     last_in_line;


    logic [CNT_X_WIDTH-1:0]                                   fifo_cnt_x;
    
    logic [CNT_Y_WIDTH-1:0]                                   fifo_cnt_y;
    logic                                                     fifo_last_col;
    logic                                                     fifo_last_pix;



    logic [CNT_X_WIDTH-1:0] summer_valid_cnt;
    logic                   summer_in_user;

    
    assign full_valid_mask = '1;
    assign high_data_mask  = {{ADD_DATA_WIDTH {1'b1}}, {ADD_DATA_WIDTH*(SUM_NUM_1D-1) {1'b0}}};

    assign min_shift_val   = ADD_DATA_WIDTH;



//// TRY TO SIMPLIFY ////
    always_ff @(posedge clk)
    if (rst)
        add_data_valid_mask <= full_valid_mask;

    else if ((start_next_load || (state == LINE_END_ST)) && !last_col)
        add_data_valid_mask <= add_data_i_valid ? (add_data_valid_mask >> min_shift_val) : add_data_valid_mask;

    else if (last_col && !last_pix)     
        add_data_valid_mask <= full_valid_mask << (SEARCH_RADIUS - PATCH_RADIUS)*ADD_DATA_WIDTH;

    else if ((state == ACTIVE_ST) && (cnt_x < (SEARCH_RADIUS - PATCH_RADIUS)))
        add_data_valid_mask <= add_data_i_valid  ? (add_data_valid_mask >> min_shift_val) | high_data_mask : add_data_valid_mask;

    else  if ((state == POST_ACTIVE_ST) || last_pix) /// wrong condition but must be no matter
        add_data_valid_mask <= '0;

    else 
        add_data_valid_mask <= full_valid_mask;


    assign sum_arr[0]       = sum_i;
    assign sum_valid_arr[0] = sum_i_valid;
    assign summer_i_valid   = (add_data_i_valid && ((state == ACTIVE_ST) || (state == LINE_END_ST))) || (state == POST_ACTIVE_ST);
    assign real_data_inp    = (state == POST_ACTIVE_ST) ? '0 : add_data_i ;


    /////////////////////////////////////////
    /////                               /////
    /////////////////////////////////////////



    assign last_in_line   = (cnt_y == FRAME_HEIGHT - 1);
    assign last_col = add_data_i_valid && (cnt_x == FRAME_WIDTH  - 1);
    assign last_pix = last_col         && last_in_line;


    always @(posedge clk)
    if (rst)
        cnt_x <= 0;
    else
        cnt_x <= !add_data_i_valid ? cnt_x     :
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
    /////                               /////
    /////////////////////////////////////////


    assign start_next_load  = add_data_i_valid && (cnt_x == (FRAME_WIDTH - (SEARCH_RADIUS - PATCH_RADIUS) - 1));

    //// if no blanking need special case for end of  wait active state
    //// if blanking then no need in  mixed
    always_comb begin
        next_state = state;

    if (state == NO_ST)
        next_state = add_data_i_valid ?  WAIT_ACTIVE_ST : state ;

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
        next_state = add_data_i_valid ? MIXED_ST : 
                    final_valid      ? NO_ST    :
                                        state ;
    /// no mixed state definition                
    end



    always_ff @(posedge clk)
    if (rst)
        state <= 0;
    else 
        state <= next_state;



    /////////////////////////////////////////
    /////                               /////
    /////////////////////////////////////////




                       


    assign fifo_read_en = (add_data_i_valid && ((state == ACTIVE_ST) || (state == LINE_END_ST))) || (state == POST_ACTIVE_ST);

    genvar a;
    generate for (a = 0; a < LINES_NUM; a++) begin : post_data_collect
            
            if (a == 0) begin: fifo_choose_0
                always_ff @(posedge clk)
                if (rst)
                    fifo_active[a] <= 0;
                
                else if ((state == WAIT_ACTIVE_ST) && start_next_load)
                    fifo_active[a] <= 1;

                // else if (fifo_empty[a] && (state == POST_ACTIVE_ST))
                else if (summer_in_user)
                    fifo_active[a] <= 0;

            end else begin : fifo_choose_main

                always_ff @(posedge clk)
                if (rst)
                    fifo_active[a] <= 0;
                
                else if ( fifo_active[a-1] && !fifo_active[a])
                    fifo_active[a] <= start_next_load ? 1 : fifo_active[a];



                // else if (!fifo_active[a-1] &&  fifo_active[a])
                else if (!fifo_active[a-1] && fifo_active[a] && (state == POST_ACTIVE_ST))
                    fifo_active[a] <= summer_in_user ? 0 : fifo_active[a];

                else
                    fifo_active[a] <= fifo_active[a];
            end

            custom_fifo_noram
            #(
                .DEPTH   ( FIFO_DEPTH                     ),
                .WIDTH   ( SUM_WIDTH                      )
            )
            custom_fifo_noram
            (
                .CLK     ( clk                            ),
                .RST     ( rst                            ),
                .EN      ( 1'b1                           ),
                .i_peek  ( 1'b0                           ),
                .i_rd_en ( fifo_read_en && fifo_active[a] ), /// replace??
                .i_wr_en ( sum_valid_arr[a]               ),
                .i_data  ( sum_arr[a]                     ),
                .o_empty ( fifo_empty[a]                  ),
                .o_data  ( fifo_data[a]                   )
            );



            post_summer_1d
            #(
                .SUM_NUM_1D          ( SUM_NUM_1D                       ),
                .ADD_DATA_WIDTH      ( ADD_DATA_WIDTH                   ),
                .SUM_WIDTH           ( SUM_WIDTH                        )
            )
            post_summer_1d
            (
                .clk                 ( clk                              ),
                .rst                 ( rst                              ),

                .fifo_out_en         ( fifo_active[a]                   ),
                .add_data_valid_mask (add_data_valid_mask               ),
                .add_data_i          ( real_data_inp[LINES_NUM - a - 1] ),
                .sum_i               ( fifo_data[a]                     ),
                .add_data_i_valid    ( summer_i_valid                   ),
                .valid_o             ( sum_valid_arr[a+1]               ),
                .sum_o               ( sum_arr[a+1]                     )
            );
    end
    endgenerate



    assign summer_in_user = (summer_valid_cnt == FRAME_WIDTH - 1); 


    generate
    if (LINES_NUM < 2) begin : fifo_control_case_min
        assign final_valid = fifo_active[LINES_NUM-1] && summer_in_user;

    end else begin : fifo_control_standart
        assign final_valid = fifo_active[LINES_NUM-1] && !fifo_active[LINES_NUM-2] && summer_in_user;

    end
    endgenerate



    always_ff @(posedge clk)
    if (rst)
        summer_valid_cnt <= 0;

    else if ((state == POST_ACTIVE_ST) || (add_data_i_valid && (state == LINE_END_ST)))
        summer_valid_cnt <=  summer_in_user ? 0 : summer_valid_cnt + 1;

    else 
        summer_valid_cnt <= 0;



    assign valid_o = sum_valid_arr[LINES_NUM];
    assign sum_o   = sum_arr[LINES_NUM];



    ///////////////////////////////////////
    ///              DEBUG            /////
    ///////////////////////////////////////

    /// dbg cnts
    assign fifo_last_col = valid_o && (fifo_cnt_x == FRAME_WIDTH  - 1);
    assign fifo_last_pix = fifo_last_col         && (fifo_cnt_y == FRAME_HEIGHT - 1);


    always @(posedge clk)
    if (rst)
        fifo_cnt_x <= 0;
    else
        fifo_cnt_x <= !valid_o ? fifo_cnt_x     :
                  fifo_last_col         ? 0         :
                                     fifo_cnt_x + 1 ;


    always @(posedge clk)
    if (rst)
        fifo_cnt_y <= 0;
    else
        fifo_cnt_y <= !fifo_last_col ? fifo_cnt_y     :
                  fifo_last_pix ? 0         :
                             fifo_cnt_y + 1 ;

    endmodule
    


