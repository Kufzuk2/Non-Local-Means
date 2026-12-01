`default_nettype none

module stripe_process_nlm #(
    parameter PIXEL_W        = 8,
    parameter OUTPUT_PIXEL_W = 3 * PIXEL_W,
    parameter STRIPE_WIDTH   = 128,
    parameter FRAME_HEIGHT   = 720,
    parameter ENABLE_NLM     = 0
) (
    input wire                       clk,
    input wire                       rst,

    input wire [PIXEL_W-1:0]         s_axis_data,
    input wire                       s_axis_valid,
    output wire                      s_axis_ready,
    input wire                       s_axis_user,
    input wire                       s_axis_last,

    output wire [OUTPUT_PIXEL_W-1:0] m_axis_data,
    output wire                      m_axis_valid,
    input wire                       m_axis_ready,
    output wire                      m_axis_user,
    output wire                      m_axis_last
);

/////////////////////////////////////////////////////////
//////  optional single-channel denoising
/////////////////////////////////////////////////////////

    wire [PIXEL_W-1:0]         pixel_data;
    wire                       pixel_valid;
    wire                       pixel_ready;
    wire                       pixel_user;
    wire                       pixel_last;

    generate if (ENABLE_NLM == 0) begin : stage1_passthrough
        assign pixel_data   = s_axis_data;
        assign pixel_valid  = s_axis_valid;
        assign s_axis_ready = pixel_ready;
        assign pixel_user   = s_axis_user;
        assign pixel_last   = s_axis_last;
    end else if (ENABLE_NLM == 1) begin : stage2_denoise
        wrapped_crazy_nlm_1ch #(
            .SEARCH_SIZE  (11          ),
            .PATCH_SIZE   (5           ),
            .COLOR_WIDTH  (PIXEL_W     ),
            .FRAME_WIDTH  (STRIPE_WIDTH),
            .FRAME_HEIGHT (FRAME_HEIGHT),
            .INPUT_MASK_MODE (3)
        ) denoise (
            .clk          (clk         ),
            .rst          (rst         ),
            .s_axis_data  (s_axis_data ),
            .s_axis_valid (s_axis_valid),
            .s_axis_ready (s_axis_ready),
            .s_axis_user  (s_axis_user ),
            .s_axis_last  (s_axis_last ),
            .m_axis_data  (pixel_data  ),
            .m_axis_valid (pixel_valid ),
            .m_axis_ready (pixel_ready ),
            .m_axis_user  (pixel_user  ),
            .m_axis_last  (pixel_last  )
        );
    end else begin : invalid_nlm_mode
        initial $fatal(1, "stripe_process_nlm: invalid ENABLE_NLM");
    end endgenerate

/////////////////////////////////////////////////////////
//////  grayscale expansion
/////////////////////////////////////////////////////////

    wire [OUTPUT_PIXEL_W-1:0] expanded_data;
    wire                      expanded_valid;
    wire                      expanded_ready;
    wire                      expanded_user;
    wire                      expanded_last;

    bw_pic #(
        .DATA_WIDTH (PIXEL_W)
    ) expand_pixel (
        .CLK          (clk           ),
        .RST          (rst           ),
        .s_axis_data  (pixel_data    ),
        .s_axis_valid (pixel_valid   ),
        .s_axis_ready (pixel_ready   ),
        .s_axis_user  (pixel_user    ),
        .s_axis_last  (pixel_last    ),
        .m_axis_data  (expanded_data ),
        .m_axis_valid (expanded_valid),
        .m_axis_ready (expanded_ready),
        .m_axis_user  (expanded_user ),
        .m_axis_last  (expanded_last )
    );

    skid_buffer_2st #(
        .DATA_WIDTH (OUTPUT_PIXEL_W)
    ) output_skid (
        .CLK          (clk           ),
        .RST          (rst           ),
        .s_axis_data  (expanded_data ),
        .s_axis_valid (expanded_valid),
        .s_axis_ready (expanded_ready),
        .s_axis_user  (expanded_user ),
        .s_axis_last  (expanded_last ),
        .m_axis_data  (m_axis_data   ),
        .m_axis_valid (m_axis_valid  ),
        .m_axis_ready (m_axis_ready  ),
        .m_axis_user  (m_axis_user   ),
        .m_axis_last  (m_axis_last   )
    );

/////////////////////////////////////////////////////////
//////  configuration contract
/////////////////////////////////////////////////////////

    initial begin
        if (PIXEL_W < 1 || OUTPUT_PIXEL_W != 3 * PIXEL_W)
            $fatal(1, "stripe_process_nlm: OUTPUT_PIXEL_W must equal 3*PIXEL_W");
        if (STRIPE_WIDTH < 1 || FRAME_HEIGHT < 1)
            $fatal(1, "stripe_process_nlm: invalid stripe dimensions");
        if (ENABLE_NLM == 1 && PIXEL_W != 8)
            $fatal(1, "stripe_process_nlm: NLM requires PIXEL_W=8");
    end

endmodule

`default_nettype wire
