// One request to the I2C driver.
// I2C_TARGET: respond to one transfer, START through STOP, repeated STARTs
//   included. data_ack and read_data indices run across the whole transfer.
// I2C_BUS_MASTER: drive START, master_bits '1' bits and STOP as another master.
class i2c_seq_item extends uvm_sequence_item;
    rand i2c_role_e   role = I2C_TARGET;

    // Target response
    rand bit          address_ack = 1;
    rand bit          data_ack[];        // per written byte; missing entries ACK
    rand bit [7:0]    read_data[];       // per read byte; missing entries read 0xFF
    rand int unsigned stretch_cycles;    // hold SCL on the first read bit; 0 = off
    int               arb_bit = -1;      // address bit 7..0 where another master wins
    int unsigned      arb_hold_cycles = 1000;

    // Second master
    int unsigned      master_bits = 4;
    int unsigned      half_period_cycles = 100;

    constraint c_limits {
        data_ack.size()  <= 256;
        read_data.size() <= 256;
        stretch_cycles   <= 65535;
    }

    `uvm_object_utils_begin(i2c_seq_item)
        `uvm_field_enum(i2c_role_e, role, UVM_DEFAULT)
        `uvm_field_int(address_ack, UVM_DEFAULT)
        `uvm_field_array_int(data_ack, UVM_DEFAULT)
        `uvm_field_array_int(read_data, UVM_DEFAULT | UVM_HEX)
        `uvm_field_int(stretch_cycles, UVM_DEFAULT | UVM_DEC)
        `uvm_field_int(arb_bit, UVM_DEFAULT | UVM_DEC)
        `uvm_field_int(arb_hold_cycles, UVM_DEFAULT | UVM_DEC)
        `uvm_field_int(master_bits, UVM_DEFAULT | UVM_DEC)
        `uvm_field_int(half_period_cycles, UVM_DEFAULT | UVM_DEC)
    `uvm_object_utils_end

    function new(string name = "i2c_seq_item");
        super.new(name);
    endfunction
endclass
