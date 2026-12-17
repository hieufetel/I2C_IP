// The VIP answers one transfer (START..STOP) as the addressed target.
// The item completes at STOP, so start this sequence in the background.
class i2c_target_seq extends uvm_sequence #(i2c_seq_item);
    `uvm_object_utils(i2c_target_seq)

    bit          address_ack = 1;
    bit          data_ack[$];          // per written byte; missing entries ACK
    bit [7:0]    read_data[$];         // per read byte
    int unsigned stretch_cycles = 0;   // hold SCL on the first read bit
    int          arb_bit = -1;         // address bit where another master wins

    function new(string name = "i2c_target_seq");
        super.new(name);
    endfunction

    virtual task body();
        req = i2c_seq_item::type_id::create("req");
        start_item(req);
        req.role           = I2C_TARGET;
        req.address_ack    = address_ack;
        req.data_ack       = data_ack;
        req.read_data      = read_data;
        req.stretch_cycles = stretch_cycles;
        req.arb_bit        = arb_bit;
        finish_item(req);
    endtask
endclass
