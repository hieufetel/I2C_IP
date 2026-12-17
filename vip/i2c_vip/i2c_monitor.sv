// Passive decoder of the resolved bus. Publishes one i2c_transaction per event
// and checks SDA ownership on every SCL rise: an ACK level alone cannot show
// who pulled SDA low, so each bit's owner is derived from the frame position.
class i2c_monitor extends uvm_monitor;
    `uvm_component_utils(i2c_monitor)

    virtual i2c_if    vif;
    i2c_configuration cfg;
    uvm_analysis_port #(i2c_transaction) mon_port;

    int unsigned checked_slots;
    int unsigned ownership_errors;
    bit          stretch_observed;  // VIP held SCL low while the DUT released it

    protected bit          in_frame, addr_slot, read_slot, seg_read;
    protected int unsigned bit_count, data_index;
    protected logic [7:0]  shift;

    function new(string name = "i2c_monitor", uvm_component parent);
        super.new(name, parent);
        mon_port = new("mon_port", this);
    endfunction

    virtual task run_phase(uvm_phase phase);
        fork
            decode_bus();
            watch_stretch();
        join
    endtask

    protected task decode_bus();
        logic prev_scl = 1'b1, prev_sda = 1'b1, prev_rstn = 1'b0;
        forever begin
            @(vif.scl or vif.sda or vif.presetn);
            if (vif.presetn !== 1'b1 || prev_rstn !== 1'b1) begin
                in_frame  = 0;
                bit_count = 0;
            end else if (vif.scl && prev_scl && prev_sda && !vif.sda) begin
                publish(in_frame ? EV_RESTART : EV_START, 8'h00);
                in_frame   = 1;
                addr_slot  = 1;
                read_slot  = 0;
                seg_read   = 0;
                bit_count  = 0;
                data_index = 0;
            end else if (in_frame && vif.scl && prev_scl && !prev_sda && vif.sda) begin
                in_frame = 0;
                publish(EV_STOP, 8'h00);
            end else if (in_frame && vif.scl && !prev_scl) begin
                sample_bit();
            end
            prev_scl  = vif.scl;
            prev_sda  = vif.sda;
            prev_rstn = vif.presetn;
        end
    endtask

    protected function void sample_bit();
        bit ack_slot = (bit_count == 8);
        // The DUT releases SDA for the ACK of its own bytes and for read data.
        bit dut_releases = ack_slot ? (addr_slot || !seg_read) : read_slot;
        check_ownership(ack_slot, dut_releases);
        if (ack_slot) begin
            publish(vif.sda === 1'b0 ? EV_ACK : EV_NACK, 8'h00);
            read_slot = seg_read && (vif.sda === 1'b0);  // a NACK ends the read
            addr_slot = 0;
            bit_count = 0;
        end else begin
            shift = {shift[6:0], vif.sda};
            bit_count++;
            if (bit_count == 8) begin
                if (addr_slot) begin
                    seg_read = shift[0];
                    publish(EV_ADDRESS, shift);
                end else begin
                    publish(seg_read ? EV_READ : EV_WRITE, shift);
                    data_index++;
                end
            end
        end
    endfunction

    protected function void check_ownership(bit ack_slot, bit dut_releases);
        if (!cfg.protocol_check_en) return;
        checked_slots++;
        if ((vif.sda !== 1'b0 && vif.sda !== 1'b1) ||
            ( dut_releases && vif.dut_sda_oe !== 1'b0) ||
            (!dut_releases && vif.vip_sda_oe !== 1'b0)) begin
            ownership_errors++;
            `uvm_error("I2C_OWNER", $sformatf(
                "ack_slot=%b SDA=%b DUT_OE=%b VIP_OE=%b, expected owner %s",
                ack_slot, vif.sda, vif.dut_sda_oe, vif.vip_sda_oe,
                dut_releases ? "VIP" : "DUT"))
        end
    endfunction

    protected function void publish(i2c_event_e kind, logic [7:0] data);
        i2c_transaction tr = i2c_transaction::type_id::create("tr");
        tr.kind       = kind;
        tr.data       = data;
        tr.rw         = seg_read;
        tr.byte_index = data_index;
        tr.timestamp  = $time;
        `uvm_info("I2C_MON", tr.convert2string(), UVM_HIGH)
        mon_port.write(tr);
    endfunction

    protected task watch_stretch();
        forever begin
            @(posedge vif.pclk);
            if (vif.presetn !== 1'b1)
                stretch_observed = 0;
            else if (vif.vip_scl_oe && !vif.dut_scl_oe && vif.scl === 1'b0)
                stretch_observed = 1;
        end
    endtask
endclass
