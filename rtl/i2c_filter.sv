module i2c_filter (
    input  logic       pclk,
    input  logic       presetn,
    input  logic       sig_i,
    input  logic [7:0] len_i,
    output logic       sig_o,
    output logic       valid_o
);
    (* ASYNC_REG = "TRUE" *) logic sync_meta, sync_sample;
    logic [1:0] sync_ready;
    logic [7:0] configured_len, sample_count;
    logic candidate;

    always_ff @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            sync_meta <= 1'b1;
            sync_sample <= 1'b1;
            sync_ready <= '0;
        end else begin
            sync_meta <= sig_i;
            sync_sample <= sync_meta;
            sync_ready <= {sync_ready[0], 1'b1};
        end
    end

    always_ff @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            configured_len <= '0;
            sample_count <= '0;
            candidate <= 1'b1;
            sig_o <= 1'b1;
            valid_o <= 1'b0;
        end else if (configured_len != len_i) begin
            configured_len <= len_i;
            sample_count <= '0;
            valid_o <= 1'b0;
        end else if (sync_ready[1]) begin
            if (valid_o && (sync_sample == sig_o)) begin
                sample_count <= '0;
            end else if (len_i == 8'd0) begin
                sig_o <= sync_sample;
                valid_o <= 1'b1;
            end else if ((sample_count == 8'd0) || (sync_sample != candidate)) begin
                candidate <= sync_sample;
                sample_count <= 8'd1;
            end else if (sample_count == len_i) begin
                // The current sample is the (LEN+1)th, so the count never wraps.
                sig_o <= sync_sample;
                valid_o <= 1'b1;
                sample_count <= '0;
            end else begin
                sample_count <= sample_count + 1'b1;
            end
        end
    end
endmodule
