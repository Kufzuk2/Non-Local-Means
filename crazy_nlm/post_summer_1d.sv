module post_summer_1d
#(
    parameter SUM_NUM_1D     = 3,
    parameter ADD_DATA_WIDTH = 8,
    parameter SUM_WIDTH      = 12

)
( /// here valid of sum and add data are suiting

    input  logic                                      clk,
    input  logic                                      rst,

    input  logic                                      fifo_out_en,

    input  logic                                      hold_o_valid,

    input  logic [SUM_NUM_1D*ADD_DATA_WIDTH-1:0]      add_data_valid_mask,
    input  logic [SUM_NUM_1D-1:0][ADD_DATA_WIDTH-1:0] add_data_i,
    input  logic                                      add_data_i_valid,

    input  logic [SUM_WIDTH-1:0]                      sum_i,
    output logic [SUM_WIDTH-1:0]                      sum_o,
    output logic                                      valid_o
);

localparam FF_NUM    = SUM_NUM_1D - 1; 
localparam MASK_SIZE = SUM_NUM_1D*ADD_DATA_WIDTH;
localparam CNT_WIDTH = $clog2(SUM_NUM_1D);


/// considering of fifo active status
logic [SUM_NUM_1D-1:0][ADD_DATA_WIDTH-1:0] real_add_data;
logic [MASK_SIZE-1:0]                      fifo_out_mask;

/// main logic
logic [FF_NUM-1:0][SUM_WIDTH-1:0]          reg_station;
logic [FF_NUM-1:0][SUM_WIDTH-1:0]          cur_sum;

(*MARK_DEBUG = "TRUE" *)
logic [CNT_WIDTH-1:0]                      valid_cnt;
(*MARK_DEBUG = "TRUE" *)
logic                                      valid_accumulated;
logic                                      move_enable;

assign fifo_out_mask = {MASK_SIZE {fifo_out_en}};
assign real_add_data = add_data_i & add_data_valid_mask & fifo_out_mask; 

assign move_enable = add_data_i_valid || (!fifo_out_en && !hold_o_valid);


genvar i;
generate for (i = 0; i < FF_NUM; i++) begin : post_sum_loop
        if (i == 0)  begin : post_sum_loop_input
            assign cur_sum[i] = sum_i + real_add_data[FF_NUM - i];

        end else begin : post_sum_body
            assign cur_sum[i] = reg_station[i - 1] + real_add_data[FF_NUM - i];
                
        end

        always_ff @(posedge clk)
        if (rst)
            reg_station[i] <= 0;
        else
            reg_station[i] <= move_enable ? cur_sum[i] : reg_station[i];

end 
endgenerate

//// better to do it in one block for more adecvate code     
always_ff @(posedge clk)
    sum_o <= move_enable ? reg_station[FF_NUM-1] + real_add_data[0] : sum_o; /// WHY -1???????/




assign valid_accumulated = (valid_cnt == SUM_NUM_1D);
assign valid_o           = !fifo_out_en ? valid_cnt != 0 : 
                                       valid_accumulated ;



logic valid_cnt_up_en;
logic valid_cnt_down_en;

assign valid_cnt_up_en   = add_data_i_valid && !valid_accumulated && fifo_out_en;

assign valid_cnt_down_en = (!(add_data_i_valid && fifo_out_en) && valid_accumulated && !hold_o_valid) ||
                           (!fifo_out_en && (valid_cnt != 0) && !hold_o_valid);


/// out valid logic
/// it is hold until ready comes. ready = !hold_valid
always_ff @(posedge clk) 
if (rst)
    valid_cnt <= 0;

else if (add_data_i_valid && !valid_accumulated && fifo_out_en)
    valid_cnt <= valid_cnt + 1;


else if (!(add_data_i_valid && fifo_out_en) && valid_accumulated && !hold_o_valid)
    valid_cnt <= valid_cnt - 1;

else if (!fifo_out_en && (valid_cnt != 0) && !hold_o_valid)
    valid_cnt <= valid_cnt - 1;

else
    valid_cnt <= valid_cnt;


///***********///
/// FOR DEBUG ///
///***********///

// logic [SUM_WIDTH-1:0]                      cur_sum_0;
// logic [SUM_WIDTH-1:0]                      cur_sum_1;
// logic [SUM_WIDTH-1:0]                      cur_add_0;
// logic [SUM_WIDTH-1:0]                      cur_add_1;
// logic [SUM_WIDTH-1:0]                      cur_add_2;
// logic [SUM_WIDTH-1:0]                      cur_add_3;
// logic [SUM_WIDTH-1:0]                      cur_add_4;


// assign cur_add_0 = real_add_data[0];
// assign cur_add_1 = real_add_data[1];
// assign cur_add_2 = real_add_data[2];
// // assign cur_add_3 = real_add_data[3];
// // assign cur_add_4 = real_add_data[4];

// assign cur_sum_0 = cur_sum[0];
// // assign cur_sum_1 = cur_sum[1];



endmodule 