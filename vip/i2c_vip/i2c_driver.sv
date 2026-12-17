// I2C VIP driver. Plays a target (or another master) on the open-drain bus.
// SDA only changes while SCL is low: on SCL falling edges, or while holding SCL.
class i2c_driver extends uvm_driver #(i2c_seq_item);
    `uvm_component_utils(i2c_driver)

    virtual i2c_if    vif;
    i2c_configuration cfg;
    uvm_analysis_port #(i2c_seq_item) plan_port;  // target plan, sent before arming

    bit busy;       // an item is being served: the target is armed
    bit underrun;   // the last target transfer read past read_data
    bit stretched;  // the last target transfer stretched SCL

    function new(string name = "i2c_driver", uvm_component parent);
        super.new(name, parent);
        plan_port = new("plan_port", this);
    endfunction

    virtual task run_phase(uvm_phase phase);
        release_bus();
        forever begin
            seq_item_port.get_next_item(req);
            busy = 1;
            case (req.role)
                I2C_TARGET: begin
                    plan_port.write(req);
                    serve_target(req);
                    if (underrun)
                        `uvm_error(get_type_name(), "Controller read beyond the target read_data")
                end
                I2C_BUS_MASTER: drive_bus_master(req);
            endcase
            release_bus();
            busy = 0;
            seq_item_port.item_done();
        end
    endtask

    protected function void release_bus();
        vif.vip_scl_oe = 1'b0;
        vif.vip_sda_oe = 1'b0;
    endfunction

    protected task wait_cycles(int unsigned n);
        repeat (n) @(posedge vif.pclk);
    endtask

    // Respond to one START..STOP. A repeated START begins a new address phase.
    protected task serve_target(i2c_seq_item item);
        logic        last_scl, last_sda;
        logic [7:0]  incoming, outgoing;
        bit          started, done, address_phase, selected, reading, contended;
        int unsigned n, wi, ri;

        underrun  = 0;
        stretched = 0;
        wait (vif.presetn === 1'b1);
        last_scl = vif.scl;
        last_sda = vif.sda;
        while (!done && vif.presetn === 1'b1) begin
            @(vif.scl or vif.sda or negedge vif.presetn);
            if (vif.presetn !== 1'b1) break;

            if (vif.scl && last_scl && last_sda && !vif.sda) begin
                started       = 1;   // START or repeated START
                address_phase = 1;
                selected      = 0;
                reading       = 0;
                n             = 0;
            end else if (started && vif.scl && last_scl && !last_sda && vif.sda) begin
                done = 1;            // STOP
            end else if (started && vif.scl && !last_scl) begin
                // SCL rise: sample a data bit, or the ACK on clock nine.
                if (contended) begin
                    finish_arbitration(item);
                    done = 1;
                end else if (n < 8) begin
                    incoming = {incoming[6:0], vif.sda};
                    n++;
                end else begin
                    if (address_phase) begin
                        selected      = vif.vip_sda_oe;
                        reading       = selected && incoming[0];
                        address_phase = 0;
                    end else if (vif.sda !== 1'b0) begin
                        selected = 0;   // a NACK ends this segment
                        reading  = 0;
                    end
                    n = 0;
                end
            end else if (started && !vif.scl && last_scl) begin
                // SCL fall: release SDA, then drive this target's next bit.
                vif.vip_sda_oe = 1'b0;
                if (n == 8) begin
                    if (address_phase)
                        vif.vip_sda_oe = item.address_ack && (incoming[7:1] == cfg.slave_addr);
                    else if (selected && !reading) begin
                        vif.vip_sda_oe = (wi < item.data_ack.size()) ? item.data_ack[wi] : 1'b1;
                        wi++;
                    end
                end else if (reading) begin
                    if (n == 0) begin
                        if (ri < item.read_data.size())
                            outgoing = item.read_data[ri];
                        else begin
                            outgoing = 8'hff;
                            underrun = 1;
                        end
                        ri++;
                    end
                    vif.vip_sda_oe = ~outgoing[7-n];
                    if (!stretched && item.stretch_cycles != 0) begin
                        stretched = 1;
                        vif.vip_scl_oe <= 1'b1;
                        wait_cycles(item.stretch_cycles);
                        // Release with NBA so this loop is waiting before SCL can rise.
                        vif.vip_scl_oe <= 1'b0;
                    end
                end
                // Another master sends 0 where the DUT sends this address bit.
                if (address_phase && item.arb_bit >= 0 && n == 7 - item.arb_bit) begin
                    vif.vip_sda_oe = 1'b1;
                    contended = 1;
                end
            end
            last_scl = vif.scl;
            last_sda = vif.sda;
        end
    endtask

    // Hold SDA low through the contested bit, then finish as the winning master.
    protected task finish_arbitration(i2c_seq_item item);
        wait_cycles(item.arb_hold_cycles);
        vif.vip_scl_oe = 1'b1;              // SCL low, SDA still low
        wait_cycles(item.half_period_cycles);
        vif.vip_scl_oe = 1'b0;              // SCL high
        wait_cycles(item.half_period_cycles);
        vif.vip_sda_oe = 1'b0;              // SDA rises while SCL is high: STOP
        wait_cycles(item.half_period_cycles);
    endtask

    // START, master_bits '1' bits with SDA released, then STOP.
    protected task drive_bus_master(i2c_seq_item item);
        int unsigned h = item.half_period_cycles;
        wait (vif.presetn === 1'b1 && vif.scl === 1'b1 && vif.sda === 1'b1);
        vif.vip_sda_oe = 1'b1;              // START
        wait_cycles(h);
        vif.vip_scl_oe = 1'b1;
        wait_cycles(h);
        repeat (item.master_bits) begin
            vif.vip_sda_oe = 1'b0;          // data '1' while SCL is low
            wait_cycles(h);
            vif.vip_scl_oe = 1'b0;          // SCL high for h cycles
            wait_cycles(h);
            vif.vip_scl_oe = 1'b1;
        end
        vif.vip_sda_oe = 1'b1;              // SDA low while SCL is low
        wait_cycles(h);
        vif.vip_scl_oe = 1'b0;
        wait_cycles(h);
        vif.vip_sda_oe = 1'b0;              // STOP
        wait_cycles(h);
    endtask
endclass
