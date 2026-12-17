// Bus timing against spec table 3.1, sampled on falling pclk edges.
// Shadows SCLH, SCLL, ENABLE and IMR from completed APB writes.
//   - DUT-driven SCL low  >= LCNT+1 cycles (not stretched by the VIP)
//   - DUT-released SCL high >= HCNT+1 cycles
//   - With only STOP unmasked, intr_o rises no earlier than STOP + LCNT+1
// Also records min/max tLOW and tHD;DAT so timing tests can check exact values.
class i2c_timing_checker extends uvm_component;
    `uvm_component_utils(i2c_timing_checker)

    uvm_analysis_imp_apb #(apb_transaction, i2c_timing_checker) apb_export;
    virtual i2c_if i2c_vif;
    virtual apb_if apb_vif;
    bit enable = 1;

    // Statistics in pclk cycles, DUT-driven phases only. Clear with reset_stats().
    int unsigned min_low, max_low, min_high, min_hold, max_hold, n_low, n_hold;
    int unsigned n_errors;

    protected bit          en;
    protected int unsigned hcnt = 499, lcnt = 499;
    protected bit [6:0]    imr;

    function new(string name = "i2c_timing_checker", uvm_component parent);
        super.new(name, parent);
        apb_export = new("apb_export", this);
        reset_stats();
    endfunction

    function void reset_stats();
        min_low  = '1;
        max_low  = 0;
        min_high = '1;
        min_hold = '1;
        max_hold = 0;
        n_low    = 0;
        n_hold   = 0;
    endfunction

    function void write_apb(apb_transaction tr);
        if (!tr.write || tr.slverr) return;
        case (tr.addr)
            ENABLE_OFS: en = tr.data[0];
            SCLH_OFS:   if (!en) hcnt = tr.data[15:0];
            SCLL_OFS:   if (!en) lcnt = tr.data[15:0];
            IMR_OFS:    imr = tr.data[6:0];
            default: ;
        endcase
    endfunction

    virtual task run_phase(uvm_phase phase);
        int unsigned low_cnt, high_cnt, since_stop;
        bit scl, sda, prev_scl = 1, prev_sda = 1, prev_intr;
        bit dut_low, vip_low, hold_open, sda_ref, stop_seen;
        forever begin
            @(negedge i2c_vif.pclk);
            if (i2c_vif.presetn !== 1'b1) begin
                stop_seen = 0;
                continue;
            end
            scl = (i2c_vif.scl === 1'b1);
            sda = (i2c_vif.sda === 1'b1);
            if (!scl) begin
                if (prev_scl) begin   // SCL fall: close the high phase
                    if (i2c_vif.dut_scl_oe && high_cnt != 0) begin
                        if (high_cnt < min_high) min_high = high_cnt;
                        if (enable && en && high_cnt < hcnt + 1)
                            error($sformatf("SCL high %0d cycles < HCNT+1 = %0d", high_cnt, hcnt + 1));
                    end
                    low_cnt   = 0;
                    vip_low   = 0;
                    dut_low   = i2c_vif.dut_scl_oe;
                    hold_open = dut_low;
                    sda_ref   = i2c_vif.dut_sda_oe;
                end
                low_cnt++;
                if (i2c_vif.vip_scl_oe) vip_low = 1;
                if (hold_open && i2c_vif.dut_sda_oe !== sda_ref) begin
                    record_hold(low_cnt - 1);   // this sample is the first after the change
                    hold_open = 0;
                end
            end else begin
                if (!prev_scl) begin   // SCL rise: close the low phase
                    if (dut_low && !vip_low) begin
                        record_low(low_cnt);
                        if (enable && en && low_cnt < lcnt + 1)
                            error($sformatf("SCL low %0d cycles < LCNT+1 = %0d", low_cnt, lcnt + 1));
                    end
                    high_cnt = 0;
                end
                high_cnt++;
                if (prev_scl && !prev_sda && sda) begin   // STOP
                    stop_seen  = 1;
                    since_stop = 0;
                end
            end
            since_stop++;
            if (enable && imr == 7'h40 && apb_vif.intr === 1'b1 && !prev_intr &&
                (!stop_seen || since_stop < lcnt + 1))
                error("STOP interrupt before STOP + tBUF");
            prev_intr = (apb_vif.intr === 1'b1);
            prev_scl  = scl;
            prev_sda  = sda;
        end
    endtask

    protected function void record_low(int unsigned cycles);
        n_low++;
        if (cycles < min_low) min_low = cycles;
        if (cycles > max_low) max_low = cycles;
    endfunction

    protected function void record_hold(int unsigned cycles);
        n_hold++;
        if (cycles < min_hold) min_hold = cycles;
        if (cycles > max_hold) max_hold = cycles;
    endfunction

    protected function void error(string msg);
        n_errors++;
        `uvm_error(get_type_name(), msg)
    endfunction

    function string summary();
        return $sformatf("tLOW %0d..%0d (n=%0d) tHIGH>=%0d tHD;DAT %0d..%0d (n=%0d) cycles",
                         min_low, max_low, n_low, min_high, min_hold, max_hold, n_hold);
    endfunction
endclass
