// APB3 completer pins plus the DUT interrupt (sampled by tests, as in the
// UART testbench). Signals only: the driver and monitor own all behavior.
interface apb_if(input logic pclk, input logic presetn);
    logic        psel;
    logic        penable;
    logic        pwrite;
    logic [7:0]  paddr;
    logic [31:0] pwdata;
    logic [31:0] prdata;
    logic        pready;
    logic        pslverr;
    logic        intr;
endinterface
