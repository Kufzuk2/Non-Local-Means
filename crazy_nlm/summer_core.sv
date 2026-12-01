module summer_core
#(
    parameter LINES_NUM      = 1,
    parameter FIFO_DEPTH     = 1920,
    parameter SUM_WIDTH      = 12,
    parameter SUM_NUM_1D     = 3,
    parameter ADD_DATA_WIDTH = 8,
    parameter MASK_WIDTH     = SUM_NUM_1D * ADD_DATA_WIDTH

)
(
    input  logic                                                     clk,
    input  logic                                                     rst,

    input  logic [SUM_WIDTH-1:0]                                     sum_i,
    input  logic                                                     sum_i_valid,
    
    input  logic                                                     hold_o_valid,

    input  logic [LINES_NUM-1:0][SUM_NUM_1D-1:0][ADD_DATA_WIDTH-1:0] add_data_i, /// REAL DATA
    input  logic                                                     add_data_i_valid,
    input  logic [MASK_WIDTH-1:0]                                    valid_mask,
      

    input  logic [LINES_NUM-1:0][1-1:0]                              fifo_active, 
    input  logic                                                     fifo_read_en,

    output logic                                                     valid_o,
    output logic [SUM_WIDTH-1:0]                                     sum_o
    
);

    logic [LINES_NUM+1-1:0][SUM_WIDTH-1:0]  sum_arr;
    (*MARK_DEBUG = "TRUE" *)
    logic [LINES_NUM-1:0][1-1:0]            fifo_empty;
    logic [LINES_NUM-1:0][SUM_WIDTH-1:0]    fifo_data;
    (*MARK_DEBUG = "TRUE" *)
    logic [LINES_NUM+1-1:0][1-1:0]          sum_valid_arr;
    (*MARK_DEBUG = "TRUE" *)
    logic [LINES_NUM+1-1:0][1-1:0]          wr_en_arr;
    (*MARK_DEBUG = "TRUE" *)
    logic [LINES_NUM+1-1:0][1-1:0]          rd_en_arr;



    assign sum_arr[0]       = sum_i;
    assign sum_valid_arr[0] = sum_i_valid;

    genvar a;
    generate for (a = 0; a < LINES_NUM; a++) begin : post_data_collect

        assign wr_en_arr[a] = sum_valid_arr[a] && (!hold_o_valid || (a == 0));
        assign rd_en_arr[a] = fifo_read_en && fifo_active[a];

        custom_fifo_noram
        #(
            .DEPTH               ( FIFO_DEPTH                       ),
            .WIDTH               ( SUM_WIDTH                        )
        )
        custom_fifo_noram
        (
            .CLK                 ( clk                              ),
            .RST                 ( rst                              ),
            .EN                  ( 1'b1                             ),
            .i_peek              ( 1'b0                             ),
            .i_rd_en             ( rd_en_arr[a]                     ), 
            .i_wr_en             ( wr_en_arr[a]                     ),
            .i_data              ( sum_arr[a]                       ),
            .o_empty             ( fifo_empty[a]                    ),
            .o_data              ( fifo_data[a]                     )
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
            .add_data_valid_mask ( valid_mask                       ),
            .hold_o_valid        ( hold_o_valid                     ),
            .add_data_i          ( add_data_i[LINES_NUM - a - 1]    ),
            .sum_i               ( fifo_data[a]                     ),
            .add_data_i_valid    ( add_data_i_valid                 ),
            .valid_o             ( sum_valid_arr[a+1]               ),
            .sum_o               ( sum_arr[a+1]                     )
        );
    end
    endgenerate


    assign valid_o = sum_valid_arr[LINES_NUM];
    assign sum_o   = sum_arr[LINES_NUM];


endmodule