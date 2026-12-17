module i2c_fifo #(
    parameter integer DATA_WIDTH = 8,
    parameter integer FIFO_DEPTH = 8
) (
    input  logic                         pclk,
    input  logic                         presetn,
    input  logic                         flush_i,
    input  logic                         push_i,
    input  logic [DATA_WIDTH-1:0]        push_data_i,
    input  logic                         pop_i,
    output logic [DATA_WIDTH-1:0]        pop_data_o,
    output logic                         empty_o,
    output logic                         full_o,
    output logic [$clog2(FIFO_DEPTH):0]  level_o,
    output logic                         overflow_o,
    output logic                         underflow_o
);
    localparam integer PTR_WIDTH = $clog2(FIFO_DEPTH);
    localparam logic [PTR_WIDTH:0] CAPACITY = (PTR_WIDTH+1)'(FIFO_DEPTH);

    logic [DATA_WIDTH-1:0] storage [0:FIFO_DEPTH-1];
    logic [PTR_WIDTH-1:0] read_ptr, write_ptr;
    logic push_accept, pop_accept;

    assign empty_o = (level_o == '0);
    assign full_o = (level_o == CAPACITY);
    assign pop_data_o = empty_o ? '0 : storage[read_ptr];

    // Both requests see the occupancy before the clock edge.
    assign push_accept = push_i && !full_o && !flush_i;
    assign pop_accept = pop_i && !empty_o && !flush_i;
    assign overflow_o = push_i && full_o && !flush_i;
    assign underflow_o = pop_i && empty_o && !flush_i;

    always_ff @(posedge pclk) begin
        if (push_accept && presetn)
            storage[write_ptr] <= push_data_i;
    end

    // Power-of-two depth makes pointer wrap implicit. Occupancy hides stale data.
    always_ff @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            read_ptr <= '0;
            write_ptr <= '0;
            level_o <= '0;
        end else if (flush_i) begin
            read_ptr <= '0;
            write_ptr <= '0;
            level_o <= '0;
        end else begin
            if (push_accept)
                write_ptr <= write_ptr + 1'b1;
            if (pop_accept)
                read_ptr <= read_ptr + 1'b1;

            case ({push_accept, pop_accept})
                2'b10: level_o <= level_o + 1'b1;
                2'b01: level_o <= level_o - 1'b1;
                default: ;
            endcase
        end
    end
endmodule
