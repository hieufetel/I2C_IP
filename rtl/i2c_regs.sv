// APB3 register file and interrupt/status logic.
module i2c_regs #(
    parameter integer FIFO_DEPTH = 8
) (
    input  logic pclk,
    input  logic presetn,
    input  logic psel,
    input  logic penable,
    input  logic pwrite,
    input  logic [7:0] paddr,
    input  logic [31:0] pwdata,
    output logic [31:0] prdata,
    output logic pready,
    output logic pslverr,
    output logic intr_o,

    output logic en_o,
    output logic disable_o,
    output logic abort_req_o,
    output logic abort_locked_o,
    output logic tx_flush_o,
    output logic rx_flush_o,
    output logic [6:0] tar_o,
    output logic [15:0] hcnt_o,
    output logic [15:0] lcnt_o,
    output logic [15:0] sda_hold_o,
    output logic [7:0] spklen_o,
    output logic tx_push_o,
    output logic [10:0] tx_data_o,
    output logic rx_pop_o,

    input  logic tx_empty_i,
    input  logic tx_full_i,
    input  logic rx_empty_i,
    input  logic rx_full_i,
    input  logic [$clog2(FIFO_DEPTH):0] tx_level_i,
    input  logic [$clog2(FIFO_DEPTH):0] rx_level_i,
    input  logic [7:0] rx_data_i,
    input  logic tx_overflow_i,
    input  logic rx_overflow_i,
    input  logic rx_underflow_i,
    input  logic activity_i,
    input  logic hold_i,
    input  logic user_abort_i,
    input  logic abort_busy_i,
    input  logic [3:0] abort_evt_i,
    input  logic stop_evt_i
);
    localparam integer FAW = $clog2(FIFO_DEPTH);
    localparam logic [5:0] ENABLE   = 6'h00;
    localparam logic [5:0] TAR      = 6'h01;
    localparam logic [5:0] SCLH     = 6'h02;
    localparam logic [5:0] SCLL     = 6'h03;
    localparam logic [5:0] SDAH     = 6'h04;
    localparam logic [5:0] SPKLEN   = 6'h05;
    localparam logic [5:0] FTL      = 6'h06;
    localparam logic [5:0] FLR      = 6'h07;
    localparam logic [5:0] STATUS   = 6'h08;
    localparam logic [5:0] IMR      = 6'h09;
    localparam logic [5:0] ISR      = 6'h0a;
    localparam logic [5:0] RISR     = 6'h0b;
    localparam logic [5:0] ICR      = 6'h0c;
    localparam logic [5:0] ABRT_SRC = 6'h0d;
    localparam logic [5:0] DATA_CMD = 6'h0e;

    logic [5:0] word_addr;
    logic access_phase, rd_access, wr_access;
    logic enable_write, icr_write, abort_event;
    logic [FAW-1:0] tx_threshold, rx_threshold;
    logic [6:0] irq_mask, raw_irq, masked_irq;
    logic [6:2] sticky_irq, irq_set, irq_clear;
    logic [3:0] abort_source;

    assign word_addr = paddr[7:2];
    assign access_phase = psel && penable;
    assign rd_access = access_phase && !pwrite;
    assign wr_access = access_phase && pwrite;
    assign pready = 1'b1;
    assign pslverr = access_phase && (word_addr > DATA_CMD);

    assign enable_write = wr_access && (word_addr == ENABLE);
    assign disable_o = enable_write && !pwdata[0];
    assign abort_req_o = enable_write && en_o && pwdata[0] && pwdata[1];
    assign abort_event = |abort_evt_i;
    // The event flushes this edge. Registered ABRT and cleanup block later writes.
    assign abort_locked_o = sticky_irq[5] || abort_busy_i;
    assign tx_flush_o = disable_o || abort_event;
    assign rx_flush_o = disable_o;
    assign tx_push_o = wr_access && (word_addr == DATA_CMD) && !abort_locked_o;
    assign tx_data_o = pwdata[10:0];
    assign rx_pop_o = rd_access && (word_addr == DATA_CMD);

    assign icr_write = wr_access && (word_addr == ICR);
    assign irq_set = {stop_evt_i, abort_event, rx_underflow_i,
                      rx_overflow_i, tx_overflow_i};
    assign irq_clear = {5{icr_write}} & pwdata[6:2] &
                       {1'b1, !abort_busy_i, 3'b111};
    assign raw_irq = {sticky_irq, (rx_level_i > {1'b0, rx_threshold}),
                      (en_o && (tx_level_i <= {1'b0, tx_threshold}))};
    assign masked_irq = raw_irq & irq_mask;
    assign intr_o = |masked_irq;

    always_comb begin
        prdata = '0;
        if (rd_access) begin
            case (word_addr)
                ENABLE:   prdata[1:0] = {user_abort_i, en_o};
                TAR:      prdata[6:0] = tar_o;
                SCLH:     prdata[15:0] = hcnt_o;
                SCLL:     prdata[15:0] = lcnt_o;
                SDAH:     prdata[15:0] = sda_hold_o;
                SPKLEN:   prdata[7:0] = spklen_o;
                FTL: begin
                    prdata[0 +: FAW] = tx_threshold;
                    prdata[16 +: FAW] = rx_threshold;
                end
                FLR: begin
                    prdata[0 +: (FAW+1)] = tx_level_i;
                    prdata[16 +: (FAW+1)] = rx_level_i;
                end
                STATUS:   prdata[5:0] = {hold_i, rx_full_i, !rx_empty_i,
                                          tx_empty_i, !tx_full_i, activity_i};
                IMR:      prdata[6:0] = irq_mask;
                ISR:      prdata[6:0] = masked_irq;
                RISR:     prdata[6:0] = raw_irq;
                ABRT_SRC: prdata[3:0] = abort_source;
                DATA_CMD: prdata[7:0] = rx_empty_i ? 8'h00 : rx_data_i;
                default: ;
            endcase
        end
    end

    always_ff @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            en_o         <= 1'b0;
            tar_o        <= '0;
            hcnt_o       <= 16'd499;
            lcnt_o       <= 16'd499;
            sda_hold_o   <= 16'd30;
            spklen_o     <= 8'd5;
            tx_threshold <= '0;
            rx_threshold <= '0;
            irq_mask     <= '0;
            sticky_irq   <= '0;
            abort_source <= '0;
        end else begin
            if (wr_access) begin
                case (word_addr)
                    ENABLE: en_o <= pwdata[0];
                    TAR:    if (!activity_i) tar_o <= pwdata[6:0];
                    SCLH:   if (!en_o) hcnt_o <= pwdata[15:0];
                    SCLL:   if (!en_o) lcnt_o <= pwdata[15:0];
                    SDAH:   if (!en_o) sda_hold_o <= pwdata[15:0];
                    SPKLEN: if (!en_o) spklen_o <= pwdata[7:0];
                    FTL: begin
                        tx_threshold <= pwdata[0 +: FAW];
                        rx_threshold <= pwdata[16 +: FAW];
                    end
                    IMR:    irq_mask <= pwdata[6:0];
                    default: ;
                endcase
            end

            sticky_irq <= (sticky_irq & ~irq_clear) | irq_set;

            // Preserve the first cause until software clears ABRT.
            if (abort_event) begin
                if (!sticky_irq[5]) begin
                    if (abort_evt_i[2])      abort_source <= 4'b0100;
                    else if (abort_evt_i[0]) abort_source <= 4'b0001;
                    else if (abort_evt_i[1]) abort_source <= 4'b0010;
                    else                    abort_source <= 4'b1000;
                end
            end else if (irq_clear[5]) begin
                abort_source <= '0;
            end
        end
    end
endmodule
