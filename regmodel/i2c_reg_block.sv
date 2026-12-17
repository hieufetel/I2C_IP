class i2c_reg_block extends uvm_reg_block;
    `uvm_object_utils(i2c_reg_block)

    int unsigned fifo_depth = 8;   // set before build(); sizes FTL and FLR

    rand i2c_ENABLE_reg   ENABLE;
    rand i2c_TAR_reg      TAR;
    rand i2c_SCLH_reg     SCLH;
    rand i2c_SCLL_reg     SCLL;
    rand i2c_SDAH_reg     SDAH;
    rand i2c_SPKLEN_reg   SPKLEN;
    rand i2c_FTL_reg      FTL;
         i2c_FLR_reg      FLR;
         i2c_STATUS_reg   STATUS;
    rand i2c_IMR_reg      IMR;
         i2c_ISR_reg      ISR;
         i2c_RISR_reg     RISR;
         i2c_ICR_reg      ICR;
         i2c_ABRT_SRC_reg ABRT_SRC;
         i2c_DATA_CMD_reg DATA_CMD;

    uvm_reg_map apb_map;

    function new(string name = "i2c_reg_block");
        super.new(name, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        int unsigned faw;
        if (fifo_depth < 2 || fifo_depth > 256 || !$onehot(fifo_depth))
            `uvm_fatal(get_type_name(), "FIFO depth must be a power of two from 2 to 256")
        faw = $clog2(fifo_depth);

        ENABLE   = i2c_ENABLE_reg::type_id::create("ENABLE");
        TAR      = i2c_TAR_reg::type_id::create("TAR");
        SCLH     = i2c_SCLH_reg::type_id::create("SCLH");
        SCLL     = i2c_SCLL_reg::type_id::create("SCLL");
        SDAH     = i2c_SDAH_reg::type_id::create("SDAH");
        SPKLEN   = i2c_SPKLEN_reg::type_id::create("SPKLEN");
        FTL      = i2c_FTL_reg::type_id::create("FTL");
        FLR      = i2c_FLR_reg::type_id::create("FLR");
        STATUS   = i2c_STATUS_reg::type_id::create("STATUS");
        IMR      = i2c_IMR_reg::type_id::create("IMR");
        ISR      = i2c_ISR_reg::type_id::create("ISR");
        RISR     = i2c_RISR_reg::type_id::create("RISR");
        ICR      = i2c_ICR_reg::type_id::create("ICR");
        ABRT_SRC = i2c_ABRT_SRC_reg::type_id::create("ABRT_SRC");
        DATA_CMD = i2c_DATA_CMD_reg::type_id::create("DATA_CMD");
        FTL.faw  = faw;
        FLR.faw  = faw;

        apb_map = create_map("apb_map", 0, 4, UVM_LITTLE_ENDIAN, 1);
        apb_map.set_auto_predict(0);   // the explicit predictor follows the APB monitor

        // Each register class has its own build(); uvm_reg does not.
        `define I2C_ADD_REG(R, OFS, RIGHTS) R.configure(this); R.build(); apb_map.add_reg(R, OFS, RIGHTS);
        `I2C_ADD_REG(ENABLE, ENABLE_OFS, "RW")
        `I2C_ADD_REG(TAR, TAR_OFS, "RW")
        `I2C_ADD_REG(SCLH, SCLH_OFS, "RW")
        `I2C_ADD_REG(SCLL, SCLL_OFS, "RW")
        `I2C_ADD_REG(SDAH, SDAH_OFS, "RW")
        `I2C_ADD_REG(SPKLEN, SPKLEN_OFS, "RW")
        `I2C_ADD_REG(FTL, FTL_OFS, "RW")
        `I2C_ADD_REG(FLR, FLR_OFS, "RO")
        `I2C_ADD_REG(STATUS, STATUS_OFS, "RO")
        `I2C_ADD_REG(IMR, IMR_OFS, "RW")
        `I2C_ADD_REG(ISR, ISR_OFS, "RO")
        `I2C_ADD_REG(RISR, RISR_OFS, "RO")
        `I2C_ADD_REG(ICR, ICR_OFS, "WO")
        `I2C_ADD_REG(ABRT_SRC, ABRT_SRC_OFS, "RO")
        `I2C_ADD_REG(DATA_CMD, DATA_CMD_OFS, "RW")
        `undef I2C_ADD_REG
        lock_model();
        reset();
    endfunction
endclass
