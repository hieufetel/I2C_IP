module i2c_top #(
    parameter integer FIFO_DEPTH = 8
) (
    input  logic        pclk,
    input  logic        presetn,
    input  logic        psel,
    input  logic        penable,
    input  logic        pwrite,
    input  logic [7:0]  paddr,
    input  logic [31:0] pwdata,
    output logic [31:0] prdata,
    output logic        pready,
    output logic        pslverr,
    input  logic        scl_i,
    input  logic        sda_i,
    output logic        scl_oe_o,
    output logic        sda_oe_o,
    output logic        intr_o
);
    localparam integer FIFO_AW = $clog2(FIFO_DEPTH);

    logic en, disable_req, abort_req, abort_locked;
    logic activity, hold_bus, user_abort, abort_busy, stop_evt;
    logic [3:0] abort_evt;
    logic [6:0] tar;
    logic [15:0] hcnt, lcnt, sda_hold;
    logic [7:0] spklen;

    logic tx_flush, tx_push, tx_pop, tx_empty, tx_full, tx_overflow;
    logic unused_tx_underflow;
    logic [10:0] tx_push_data, tx_pop_data;
    logic [FIFO_AW:0] tx_level;
    logic rx_flush, rx_push, rx_pop, rx_empty, rx_full, rx_overflow, rx_underflow;
    logic [7:0] rx_push_data, rx_pop_data;
    logic [FIFO_AW:0] rx_level;

    logic scl_f, sda_f, scl_valid, sda_valid;

    i2c_regs #(.FIFO_DEPTH(FIFO_DEPTH)) u_regs (
        .pclk, .presetn, .psel, .penable, .pwrite, .paddr, .pwdata,
        .prdata, .pready, .pslverr, .intr_o,
        .en_o(en), .disable_o(disable_req),
        .abort_req_o(abort_req), .abort_locked_o(abort_locked),
        .tx_flush_o(tx_flush), .rx_flush_o(rx_flush),
        .tar_o(tar), .hcnt_o(hcnt), .lcnt_o(lcnt), .sda_hold_o(sda_hold),
        .spklen_o(spklen),
        .tx_push_o(tx_push), .tx_data_o(tx_push_data), .rx_pop_o(rx_pop),
        .tx_empty_i(tx_empty), .tx_full_i(tx_full), .tx_level_i(tx_level),
        .rx_empty_i(rx_empty), .rx_full_i(rx_full), .rx_level_i(rx_level),
        .rx_data_i(rx_pop_data),
        .tx_overflow_i(tx_overflow), .rx_overflow_i(rx_overflow),
        .rx_underflow_i(rx_underflow),
        .activity_i(activity), .hold_i(hold_bus), .user_abort_i(user_abort),
        .abort_busy_i(abort_busy), .abort_evt_i(abort_evt), .stop_evt_i(stop_evt)
    );

    i2c_fifo #(.DATA_WIDTH(11), .FIFO_DEPTH(FIFO_DEPTH)) u_tx_fifo (
        .pclk, .presetn, .flush_i(tx_flush),
        .push_i(tx_push), .push_data_i(tx_push_data),
        .pop_i(tx_pop), .pop_data_o(tx_pop_data),
        .empty_o(tx_empty), .full_o(tx_full), .level_o(tx_level),
        .overflow_o(tx_overflow), .underflow_o(unused_tx_underflow)
    );

    i2c_fifo #(.DATA_WIDTH(8), .FIFO_DEPTH(FIFO_DEPTH)) u_rx_fifo (
        .pclk, .presetn, .flush_i(rx_flush),
        .push_i(rx_push), .push_data_i(rx_push_data),
        .pop_i(rx_pop), .pop_data_o(rx_pop_data),
        .empty_o(rx_empty), .full_o(rx_full), .level_o(rx_level),
        .overflow_o(rx_overflow), .underflow_o(rx_underflow)
    );

    i2c_filter u_scl_filter (
        .pclk, .presetn, .sig_i(scl_i), .len_i(spklen),
        .sig_o(scl_f), .valid_o(scl_valid)
    );

    i2c_filter u_sda_filter (
        .pclk, .presetn, .sig_i(sda_i), .len_i(spklen),
        .sig_o(sda_f), .valid_o(sda_valid)
    );

    i2c_master u_master (
        .pclk, .presetn, .en_i(en), .disable_i(disable_req),
        .abort_req_i(abort_req), .abort_locked_i(abort_locked),
        .lines_valid_i(scl_valid && sda_valid), .scl_i(scl_f), .sda_i(sda_f),
        .tar_i(tar), .hcnt_i(hcnt), .lcnt_i(lcnt), .sda_hold_i(sda_hold),
        .tx_empty_i(tx_empty), .tx_data_i(tx_pop_data), .tx_pop_o(tx_pop),
        .rx_push_o(rx_push), .rx_data_o(rx_push_data),
        .activity_o(activity), .hold_o(hold_bus), .user_abort_o(user_abort),
        .abort_busy_o(abort_busy), .abort_evt_o(abort_evt), .stop_evt_o(stop_evt),
        .scl_oe_o, .sda_oe_o
    );
endmodule
