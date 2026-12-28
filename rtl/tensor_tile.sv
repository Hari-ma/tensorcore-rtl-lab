// Original educational RTL: streamed outer-product matrix multiply tile.
`timescale 1ns/1ps
module tensor_tile #(
    parameter integer TILE = 4,
    parameter integer DATA_W = 8,
    parameter integer ACC_W = 32,
    parameter integer K_W = 8,
    parameter integer IDX_W = (TILE > 1) ? $clog2(TILE) : 1
) (
    input  wire clk, rst_n,
    input  wire cmd_valid,
    output wire cmd_ready,
    input  wire [K_W-1:0] cmd_k,
    input  wire in_valid,
    output wire in_ready,
    input  wire [TILE*DATA_W-1:0] in_a,
    input  wire [TILE*DATA_W-1:0] in_b,
    output wire out_valid,
    input  wire out_ready,
    output wire [IDX_W-1:0] out_row, out_col,
    output wire signed [ACC_W-1:0] out_data,
    output wire out_last,
    output reg done,
    output reg [31:0] active_cycles, input_wait_cycles, output_wait_cycles
);
    localparam integer PE_COUNT = TILE*TILE;
    localparam [IDX_W-1:0] LAST_IDX = IDX_W'(TILE-1);
    localparam [1:0] IDLE=2'd0, COMPUTE=2'd1, DRAIN=2'd2;
    reg [1:0] state;
    reg [K_W-1:0] k_target, accepted, retired;
    reg [IDX_W-1:0] r_idx, c_idx;
    reg prod_valid;
    wire accept = in_valid && in_ready;
    wire emit = out_valid && out_ready;
    wire clear = cmd_valid && cmd_ready;
    wire signed [ACC_W-1:0] acc_read [0:PE_COUNT-1];

    assign cmd_ready = (state == IDLE);
    assign in_ready = (state == COMPUTE) && (accepted < k_target);
    assign out_valid = (state == DRAIN);
    assign out_row = r_idx;
    assign out_col = c_idx;
    assign out_data = acc_read[int'(r_idx)*TILE+int'(c_idx)];
    assign out_last = out_valid && (r_idx == LAST_IDX) && (c_idx == LAST_IDX);

    // Each PE has a registered signed product and modular ACC_W-bit accumulator.
    // Two-stage datapath: multiply on accept, accumulate on prod_valid.
    genvar r,c;
    generate for (r=0;r<TILE;r=r+1) begin : rows
        for (c=0;c<TILE;c=c+1) begin : cols
            wire signed [DATA_W-1:0] a = in_a[r*DATA_W+:DATA_W];
            wire signed [DATA_W-1:0] b = in_b[c*DATA_W+:DATA_W];
            reg signed [2*DATA_W-1:0] product;
            reg signed [ACC_W-1:0] accumulator;
            wire signed [ACC_W-1:0] extended_product = ACC_W'(product);
            assign acc_read[r*TILE+c] = accumulator;
            always @(posedge clk) begin
                if (!rst_n) begin
                    product <= '0;
                    accumulator <= '0;
                end else begin
                    if (clear) accumulator <= '0;
                    else if (prod_valid) accumulator <= accumulator + extended_product;
                    if (accept) product <= a*b;
                end
            end
        end
    end endgenerate

    always @(posedge clk) begin
        if (!rst_n) begin
            state <= IDLE;
            k_target <= '0;
            accepted <= '0;
            retired <= '0;
            r_idx <= '0;
            c_idx <= '0;
            prod_valid <= 1'b0;
            done <= 1'b0;
            active_cycles <= '0;
            input_wait_cycles <= '0;
            output_wait_cycles <= '0;
        end else begin
            done <= 1'b0;
            prod_valid <= accept;
            if (state != IDLE) active_cycles <= active_cycles + 1'b1;
            if (in_ready && !in_valid) input_wait_cycles <= input_wait_cycles + 1'b1;
            if (out_valid && !out_ready) output_wait_cycles <= output_wait_cycles + 1'b1;
            case (state)
                IDLE: if (clear) begin
                    k_target <= cmd_k;
                    accepted <= '0;
                    retired <= '0;
                    r_idx <= '0;
                    c_idx <= '0;
                    active_cycles <= '0;
                    input_wait_cycles <= '0;
                    output_wait_cycles <= '0;
                    // K=0 means a valid all-zero tile with no input beats.
                    state <= (cmd_k == 0) ? DRAIN : COMPUTE;
                end
                COMPUTE: begin
                    if (accept) accepted <= accepted + 1'b1;
                    if (prod_valid) begin
                        retired <= retired + 1'b1;
                        // Transition only after the FINAL registered product retires.
                        if (retired == k_target-1'b1) state <= DRAIN;
                    end
                end
                DRAIN: if (emit) begin
                    if (out_last) begin
                        state <= IDLE;
                        done <= 1'b1;
                    end else if (c_idx == LAST_IDX) begin
                        c_idx <= '0;
                        r_idx <= r_idx + 1'b1;
                    end else c_idx <= c_idx + 1'b1;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
