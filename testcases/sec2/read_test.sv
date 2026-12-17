// T06: read 2 x FIFO_DEPTH bytes, refilling commands and draining RX while
// the transfer runs (spec 5.3). The master ACKs every byte but the last.
class read_test extends i2c_base_test;
    `uvm_component_utils(read_test)

    function new(string name = "read_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        bit [7:0]      data[$];
        int unsigned   n = 2 * fifo_depth;
        int unsigned   pushed, popped;
        uvm_reg_data_t status;
        repeat (n) data.push_back($urandom);

        configure_i2c();
        start_target(1, {}, data);
        for (; pushed < fifo_depth; pushed++)
            push_cmd(.read(1));
        enable_i2c();
        while (popped < n) begin
            reg_read(regmodel.STATUS, status);
            if (status & ST_RFNE) begin
                check_rx(data[popped]);
                popped++;
            end
            if (pushed < n && (status & ST_TFNF)) begin
                push_cmd(.read(1), .stop(pushed == n - 1));
                pushed++;
            end
            if (!(status & (ST_RFNE | ST_TFNF)))
                wait_cycles(20);
        end
        wait_stop();
        wait_target_done();
        reg_check(regmodel.ABRT_SRC, 0);
        clear_irq(IRQ_STOP);
    endtask
endclass
