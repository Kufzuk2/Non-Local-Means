
//// add external reset/clear ????

module xy_counter
#(
    parameter FRAME_WIDTH  = 1920,
    parameter FRAME_HEIGHT = 1080,
    parameter X_CNT_WIDTH  = $clog2(FRAME_WIDTH + 1),
    parameter Y_CNT_WIDTH  = $clog2(FRAME_HEIGHT + 1)

)
(
   
    input  wire                   clk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 RST RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_HIGH" *)
    input  wire                   rst,
    input  wire                   cnt_en,
(*MARK_DEBUG = "TRUE" *)
    output reg  [X_CNT_WIDTH-1:0] cnt_x,
    (*MARK_DEBUG = "TRUE" *)
    output reg  [Y_CNT_WIDTH-1:0] cnt_y,
    output wire                   last_col,
    output wire                   last_pix
 
);
    wire last_line;

    assign last_line = (cnt_y == FRAME_HEIGHT - 1);
    
    assign last_col  = cnt_en && (cnt_x == FRAME_WIDTH - 1);
    assign last_pix  = last_col && last_line;


    always @(posedge clk)
    if (rst)
        cnt_x <= 0;
    
    else
        cnt_x <= !cnt_en  ? cnt_x     : 
                 last_col ?         0 :
                            cnt_x + 1 ;


    always @(posedge clk)
    if (rst)
        cnt_y <= 0;
    else
        cnt_y <= !last_col ? cnt_y     :
                  last_pix ? 0         :
                             cnt_y + 1 ;



endmodule
