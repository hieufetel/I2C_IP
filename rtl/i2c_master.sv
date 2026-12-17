module i2c_master (
    input  logic        pclk, presetn,
    input  logic        en_i, disable_i, abort_req_i, abort_locked_i,
    input  logic        lines_valid_i, scl_i, sda_i,
    input  logic [6:0]  tar_i,
    input  logic [15:0] hcnt_i, lcnt_i, sda_hold_i,
    input  logic        tx_empty_i,
    input  logic [10:0] tx_data_i,
    output logic        tx_pop_o, rx_push_o,
    output logic [7:0]  rx_data_o,
    output logic        activity_o, hold_o, user_abort_o, abort_busy_o,
    output logic [3:0]  abort_evt_o,
    output logic        stop_evt_o, scl_oe_o, sda_oe_o
);
    typedef enum logic [3:0] {
        IDLE, START_EDGE, START_HOLD, LOW_EDGE, LOW_TIME, HIGH_EDGE, HIGH_TIME,
        NEXT_CMD, STOP_EDGE, BUS_FREE
    } state_t;
    typedef enum logic [2:0] {
        ADDRESS, WRITE_DATA, READ_DATA, ADDRESS_ACK, WRITE_ACK, READ_ACK,
        RESTART_SETUP, STOP_SETUP
    } slot_t;

    state_t state;
    slot_t slot;
    logic [15:0] timer;
    logic [2:0] bit_index;
    logic [7:0] command_data, shift;
    logic read_cmd, stop_cmd, discard_read, sampled_nack, committed_ack;
    logic user_pending, cleaning, free_seen;
    logic free_lines, idle_ready, sample_now, arb_loss, nack, accept_user;
    logic stopping, want_low, need_lookahead, can_dispatch, next_is_read;
    logic scl_q, sda_q, bus_busy;
    logic [15:0] hold_pt;

    assign activity_o = state != IDLE;
    assign abort_busy_o = cleaning;
    assign user_abort_o = user_pending;
    assign free_lines = lines_valid_i && scl_i && sda_i;
    assign idle_ready = free_lines && !bus_busy && free_seen && timer == lcnt_i;
    // HOLD >= LCNT is illegal (spec 4.6). Clamp it so the low phase still ends.
    assign hold_pt = (sda_hold_i < lcnt_i) ? sda_hold_i : (lcnt_i >> 1);

    // Bus busy from START until STOP on the filtered lines (spec 3.9 IDLE).
    // Runs while disabled so enabling mid-transfer still waits for the STOP.
    always_ff @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            scl_q <= 1'b1;
            sda_q <= 1'b1;
            bus_busy <= 1'b0;
        end else begin
            if (lines_valid_i) begin
                scl_q <= scl_i;
                sda_q <= sda_i;
                if (scl_i && scl_q && sda_q && !sda_i)
                    bus_busy <= 1'b1;
                else if (scl_i && scl_q && !sda_q && sda_i)
                    bus_busy <= 1'b0;
            end
            // EN=0 cuts our own transfer off without STOP; do not lock ourselves out.
            if (disable_i && activity_o)
                bus_busy <= 1'b0;
        end
    end
    assign stop_evt_o = en_i && !disable_i && state == BUS_FREE
                        && free_lines && timer == lcnt_i;
    assign sample_now = state == HIGH_TIME && timer == (hcnt_i >> 1);
    assign arb_loss = sample_now && (slot == ADDRESS || slot == WRITE_DATA)
                      && shift[bit_index] && !sda_i;
    assign nack = sample_now && (slot == ADDRESS_ACK || slot == WRITE_ACK) && sda_i;
    assign stopping = state == STOP_EDGE || state == BUS_FREE || slot == STOP_SETUP;
    assign accept_user = en_i && !disable_i && abort_req_i && activity_o
                         && !stopping && !cleaning && !abort_locked_i;
    wire aborting = user_pending || accept_user;
    assign can_dispatch = en_i && !disable_i && !tx_empty_i && !abort_locked_i && !aborting;
    assign tx_pop_o = can_dispatch && ((state == IDLE && idle_ready) || state == NEXT_CMD);
    assign need_lookahead = slot == READ_ACK && !stop_cmd && !aborting && !discard_read
                            && tx_empty_i;
    assign next_is_read = tx_data_i[8] && !tx_data_i[10];
    assign hold_o = (state == NEXT_CMD && tx_empty_i && !aborting)
                    || ((state == LOW_EDGE || state == LOW_TIME) && need_lookahead);

    always_comb begin
        abort_evt_o = '0;
        if (en_i && !disable_i) begin
            if (arb_loss)         abort_evt_o[2] = 1'b1;
            else if (nack)        abort_evt_o[slot == WRITE_ACK ? 1 : 0] = 1'b1;
            else if (accept_user) abort_evt_o[3] = 1'b1;
        end
        case (slot)
            ADDRESS, WRITE_DATA: want_low = !shift[bit_index];
            READ_ACK: want_low = !aborting && !discard_read && !stop_cmd
                                 && !tx_empty_i && next_is_read;
            STOP_SETUP: want_low = 1'b1;
            default: want_low = 1'b0;
        endcase
    end

    always_ff @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            state <= IDLE;
            slot <= ADDRESS;
            timer <= '0;
            bit_index <= '0;
            command_data <= '0;
            shift <= '0;
            read_cmd <= 1'b0;
            stop_cmd <= 1'b0;
            discard_read <= 1'b0;
            sampled_nack <= 1'b0;
            committed_ack <= 1'b0;
            cleaning <= 1'b0;
            user_pending <= 1'b0;
            free_seen <= 1'b0;
            scl_oe_o <= 1'b0;
            sda_oe_o <= 1'b0;
            rx_push_o <= 1'b0;
            rx_data_o <= '0;
        end else if (!en_i || disable_i || arb_loss) begin
            state <= IDLE;
            slot <= ADDRESS;
            timer <= '0;
            cleaning <= 1'b0;
            user_pending <= 1'b0;
            free_seen <= 1'b0;
            scl_oe_o <= 1'b0;
            sda_oe_o <= 1'b0;
            rx_push_o <= 1'b0;
        end else begin
            rx_push_o <= 1'b0;
            if (abort_evt_o != 0)
                cleaning <= 1'b1;
            if (abort_evt_o[3])
                user_pending <= 1'b1;

            if (tx_pop_o) begin
                command_data <= tx_data_i[7:0];
                read_cmd <= tx_data_i[8];
                stop_cmd <= tx_data_i[9];
                discard_read <= 1'b0;
                bit_index <= 3'd7;
            end

            case (state)
                IDLE: begin
                    if (!free_lines || bus_busy) begin
                        timer <= '0;
                        free_seen <= 1'b0;
                    end else if (!free_seen) begin
                        free_seen <= 1'b1;
                    end else if (timer != lcnt_i) begin
                        timer <= timer + 1'b1;
                    end
                    if (tx_pop_o) begin
                        sda_oe_o <= 1'b1;
                        slot <= ADDRESS;
                        state <= START_EDGE;
                    end
                end

                START_EDGE: if (scl_i && !sda_i) begin
                    timer <= '0;
                    state <= START_HOLD;
                end

                START_HOLD: if (timer == hcnt_i) begin
                    scl_oe_o <= 1'b1;
                    timer <= '0;
                    shift <= {tar_i, read_cmd};
                    bit_index <= 3'd7;
                    slot <= ADDRESS;
                    state <= LOW_EDGE;
                end else timer <= timer + 1'b1;

                LOW_EDGE: begin
                    // We pull SCL low ourselves, so tLOW and tHD;DAT count from the
                    // scl_oe_o edge (timer reset there), not the filtered fall (table 3.1).
                    if (timer != lcnt_i)
                        timer <= timer + 1'b1;
                    if (hold_pt <= 16'd1 && timer == 0)
                        sda_oe_o <= want_low;
                    state <= LOW_TIME;
                end

                LOW_TIME: begin
                    if ((timer >= hold_pt || timer + 16'd1 == hold_pt) &&
                        sda_oe_o != want_low) begin
                        // A late read command or abort can change SDA after the normal hold point.
                        // Count the full programmed setup budget from that last change.
                        sda_oe_o <= want_low;
                        timer <= (timer == lcnt_i || timer > hold_pt + 16'd1) ? hold_pt
                                                                              : timer + 1'b1;
                    end else if (timer != lcnt_i)
                        timer <= timer + 1'b1;
                    // !scl_i: never release before the filter has seen this fall, or
                    // HIGH_EDGE could take a stale high when LCNT < filter latency.
                    else if (!scl_i && !need_lookahead && sda_oe_o == want_low &&
                             (slot != RESTART_SETUP || sda_i) &&
                             (slot != STOP_SETUP || !sda_i)) begin
                        // A read ACK is irrevocable once SCL is released, including stretching.
                        if (slot == READ_ACK)
                            committed_ack <= want_low;
                        scl_oe_o <= 1'b0;
                        state <= HIGH_EDGE;
                    end
                end

                HIGH_EDGE: if (scl_i) begin
                    timer <= '0;
                    state <= HIGH_TIME;
                end

                HIGH_TIME: begin
                    if (sample_now) begin
                        if (slot == READ_DATA)
                            shift[bit_index] <= sda_i;
                        if (slot == ADDRESS_ACK || slot == WRITE_ACK)
                            sampled_nack <= sda_i;
                    end
                    if (timer != hcnt_i) begin
                        timer <= timer + 1'b1;
                    end else if (slot == RESTART_SETUP) begin
                        sda_oe_o <= 1'b1;
                        state <= START_EDGE;
                    end else if (slot == STOP_SETUP) begin
                        sda_oe_o <= 1'b0;
                        state <= STOP_EDGE;
                    end else begin
                        scl_oe_o <= 1'b1;
                        timer <= '0;
                        state <= LOW_EDGE;
                        case (slot)
                            ADDRESS, WRITE_DATA, READ_DATA: begin
                                if (bit_index != 0)
                                    bit_index <= bit_index - 1'b1;
                                else begin
                                    case (slot)
                                        ADDRESS: slot <= ADDRESS_ACK;
                                        WRITE_DATA: slot <= WRITE_ACK;
                                        default: begin
                                            slot <= READ_ACK;
                                            if (!discard_read) begin
                                                rx_push_o <= 1'b1;
                                                rx_data_o <= {shift[7:1], sample_now ? sda_i : shift[0]};
                                            end
                                        end
                                    endcase
                                end
                            end
                            ADDRESS_ACK, WRITE_ACK: begin
                                if (sample_now ? sda_i : sampled_nack)
                                    slot <= STOP_SETUP;
                                else if (slot == ADDRESS_ACK && read_cmd) begin
                                    bit_index <= 3'd7;
                                    slot <= READ_DATA;
                                    discard_read <= aborting;
                                end else if (aborting || (slot == WRITE_ACK && stop_cmd))
                                    slot <= STOP_SETUP;
                                else if (slot == ADDRESS_ACK) begin
                                    bit_index <= 3'd7;
                                    shift <= command_data;
                                    slot <= WRITE_DATA;
                                end else state <= NEXT_CMD;
                            end
                            READ_ACK: begin
                                if (aborting && committed_ack) begin
                                    // The target has started its next byte after our ACK.
                                    bit_index <= 3'd7;
                                    discard_read <= 1'b1;
                                    slot <= READ_DATA;
                                end else if (aborting || stop_cmd || discard_read)
                                    slot <= STOP_SETUP;
                                else state <= NEXT_CMD;
                            end
                            default: slot <= STOP_SETUP;
                        endcase
                    end
                end

                NEXT_CMD: begin
                    if (timer != lcnt_i)
                        timer <= timer + 1'b1;
                    if (aborting) begin
                        if (slot == READ_ACK && committed_ack) begin
                            bit_index <= 3'd7;
                            discard_read <= 1'b1;
                            slot <= READ_DATA;
                        end else slot <= STOP_SETUP;
                        state <= LOW_EDGE;
                    end else if (tx_pop_o) begin
                        if (tx_data_i[10] || tx_data_i[8] != read_cmd)
                            slot <= RESTART_SETUP;
                        else if (tx_data_i[8])
                            slot <= READ_DATA;
                        else begin
                            shift <= tx_data_i[7:0];
                            slot <= WRITE_DATA;
                        end
                        state <= LOW_EDGE;
                    end
                end

                STOP_EDGE: if (free_lines) begin
                    timer <= '0;
                    state <= BUS_FREE;
                end

                BUS_FREE: begin
                    if (!free_lines) begin
                        timer <= '0;
                        state <= STOP_EDGE;
                    end else if (timer == lcnt_i) begin
                        cleaning <= 1'b0;
                        user_pending <= 1'b0;
                        free_seen <= 1'b1;
                        slot <= ADDRESS;
                        state <= IDLE;
                    end else timer <= timer + 1'b1;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
