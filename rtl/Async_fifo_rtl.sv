// ============================================================
// 1. Top-Level Module: async_fifo
// ============================================================
module async_fifo #(
    parameter DATA_WIDTH = 8,
    parameter ADDR_WIDTH = 7
)(
    input  fw_clk, fr_clk, w_res, r_res,
    input  w_en, r_en,
    input  [DATA_WIDTH-1:0] din,
    output full, empty,
    output reg overflow, underflow,
    output reg [DATA_WIDTH-1:0] dout
);

localparam DEPTH     = (1 << ADDR_WIDTH);
localparam PTR_WIDTH = ADDR_WIDTH + 1;

wire [PTR_WIDTH-1:0] g_rptr, b_wptr, g_wptr, b_rptr;

w_ptr_handler #(.PTR_WIDTH(PTR_WIDTH)) n1 (
    .w_clk     (fw_clk),
    .w_en      (w_en),
    .w_presetn (w_res),
    .g_rptr    (g_rptr),
    .b_wptr    (b_wptr),
    .g_wptr    (g_wptr),
    .full      (full)
);

r_ptr_handler #(.PTR_WIDTH(PTR_WIDTH)) n2 (
    .r_clk     (fr_clk),
    .r_en      (r_en),
    .r_presetn (r_res),
    .g_wptr    (g_wptr),
    .b_rptr    (b_rptr),
    .g_rptr    (g_rptr),
    .empty     (empty)
);

reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];

always @(posedge fw_clk or negedge w_res)
begin
    if (!w_res)
    begin : b1
        integer i;
        for (i = 0; i < DEPTH; i = i + 1)
            mem[i] <= 0;
    end
    else if (w_en && !full)
    begin
        mem[b_wptr[ADDR_WIDTH-1:0]] <= din;
    end
end

always @(posedge fr_clk or negedge r_res)
begin
    if (!r_res)
    begin
        dout <= 0;
    end
    else if (r_en && !empty)
    begin
        dout <= mem[b_rptr[ADDR_WIDTH-1:0]];
    end
end
// 1-cycle registered overflow pulse in write clock domain
always @(posedge fw_clk or negedge w_res)
begin
    if (!w_res)
        overflow <= 1'b0;
    else
        overflow <= (w_en && full);
end

// 1-cycle registered underflow pulse in read clock domain
always @(posedge fr_clk or negedge r_res)
begin
    if (!r_res)
        underflow <= 1'b0;
    else
        underflow <= (r_en && empty);
end

endmodule


// ============================================================
// 2. Write Pointer & Full Handler: w_ptr_handler
// ============================================================
module w_ptr_handler #(
    parameter PTR_WIDTH = 8
)(
    input  w_clk, w_en, w_presetn,
    input  [PTR_WIDTH-1:0] g_rptr,
    output reg [PTR_WIDTH-1:0] b_wptr, g_wptr,
    output reg full
);

reg  [PTR_WIDTH-1:0] q0, sync_g_rptr;
wire [PTR_WIDTH-1:0] b_wptr_next, g_wptr_next;
wire full_val;

always @(posedge w_clk or negedge w_presetn)
begin
    if (!w_presetn)
    begin
        q0          <= 0;
        sync_g_rptr <= 0;
    end
    else
    begin
        q0          <= g_rptr;
        sync_g_rptr <= q0;
    end
end

assign b_wptr_next = b_wptr + (w_en && !full);
assign g_wptr_next = (b_wptr_next >> 1) ^ b_wptr_next;
assign full_val    = (g_wptr_next == {~sync_g_rptr[PTR_WIDTH-1:PTR_WIDTH-2], sync_g_rptr[PTR_WIDTH-3:0]});

always @(posedge w_clk or negedge w_presetn)
begin
    if (!w_presetn)
    begin
        b_wptr <= 0;
        g_wptr <= 0;
        full   <= 0;
    end
    else
    begin
        b_wptr <= b_wptr_next;
        g_wptr <= g_wptr_next;
        full   <= full_val;
    end
end

endmodule


// ============================================================
// 3. Read Pointer & Empty Handler: r_ptr_handler
// ============================================================
module r_ptr_handler #(
    parameter PTR_WIDTH = 8
)(
    input  r_clk, r_en, r_presetn,
    input  [PTR_WIDTH-1:0] g_wptr,
    output reg [PTR_WIDTH-1:0] b_rptr, g_rptr,
    output reg empty
);

reg  [PTR_WIDTH-1:0] q0, sync_g_wptr;
wire [PTR_WIDTH-1:0] b_rptr_next, g_rptr_next;
wire empty_val;

always @(posedge r_clk or negedge r_presetn)
begin
    if (!r_presetn)
    begin
        q0          <= 0;
        sync_g_wptr <= 0;
    end
    else
    begin
        q0          <= g_wptr;
        sync_g_wptr <= q0;
    end
end

assign b_rptr_next = b_rptr + (r_en && !empty);
assign g_rptr_next = (b_rptr_next >> 1) ^ b_rptr_next;
assign empty_val   = (g_rptr_next == sync_g_wptr);

always @(posedge r_clk or negedge r_presetn)
begin
    if (!r_presetn)
    begin
        b_rptr <= 0;
        g_rptr <= 0;
        empty  <= 1;
    end
    else
    begin
        b_rptr <= b_rptr_next;
        g_rptr <= g_rptr_next;
        empty  <= empty_val;
    end
end

endmodule