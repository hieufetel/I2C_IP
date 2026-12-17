class apb_configuration extends uvm_object;
    `uvm_object_utils(apb_configuration)

    uvm_active_passive_enum is_active = UVM_ACTIVE;

    function new(string name = "apb_configuration");
        super.new(name);
    endfunction
endclass
