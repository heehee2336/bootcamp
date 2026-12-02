`include "uvm_macros.svh"
import uvm_pkg::*;

interface ram_if (
    input logic clk
);
    logic       we;
    logic [3:0] addr;
    logic [7:0] rdata;
    logic [7:0] wdata;

endinterface

class ram_item extends uvm_sequence_item;
    `uvm_object_utils(ram_item)

    rand bit we;
    rand bit [3:0] addr;
    rand bit [7:0] wdata;
    bit [7:0] rdata;

    function void new(string name = "ram_item");
        super.new(name);
    endfunction

    function string convert2string();
        if (we) begin
            return $sformatf("WRITE addr = %02d, wdata = %03d", addr, wdata);

        end else begin
            return $sformatf("READ addr = %02d, rdata = %03d", addr, rdata);
            
        end
    endfunction

endclass

class ram_seq extends uvm_sequence;
    `uvm_object_utils(ram_sequence)

    function void new(string name = "ram_sequence");
        super.new(name);
    endfunction

    task body();

    endtask


endclass

class ram_driver extends uvm_driver #(ram_item);
    `uvm_component_utils(ram_driver)
    
    virtual ram_if vif;

    function void new(string name = "ram_driver", uvm_component parent = null);
    endfunction

    function virtual build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_confing_db #(virtual ram_if)::get(this, "", "r_if", vif))
            `uvm_fatal("DRV", "Virtual interface config db get fail!")
    endfunction

    task run_phase(uvm_phase phase);

    endtask

endclass

class ram_monitor extends uvm_monitor;
    `uvm_component_utils(ram_monitor)
    
    virtual ram_if vif;
    uvm_analysis_port #(ram_item) ap;

    function void new(string name = "ram_monitor", uvm_component parent = null);
    endfunction

    function virtual build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap = new("ap", this);
        if (!uvm_confing_db #(virtual ram_if)::get(this, "", "r_if", vif))
            `uvm_fatal("MON", "Virtual interface config db get fail!")
    endfunction

    task run_phase(uvm_phase phase);

    endtask

endclass

class ram_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(ram_scoreboard)
    
    uvm_analysis_imp #(ram_item, ram_scoreboard) imp;

    function void new(string name = "ram_scoreboard", uvm_component parent = null);
    endfunction

    function virtual build_phase(uvm_phase phase);
        super.build_phase(phase);
        imp = new("imp", this); // TLM 통신 포트라서 new() 로 생성함.
    endfunction

    function void write(ram_item item);

    endfunction

    function virtual connect_phase(uvm_phase phase);
        super.connect_phase(phase);

    endfunction

    task run_phase(uvm_phase phase);
    endtask

    function virtual report_phase(uvm_phase phase);
        
    endfunction
endclass

class ram_agent extends uvm_agent;
    `uvm_component_utils(ram_agent)
    
    uvm_sequencer #(ram_item) sqr;
    ram_driver drv;
    ram_monitor mon;

    function void new(string name = "ram_agent", uvm_component parent = null);
    endfunction

    function virtual build_phase(uvm_phase phase);
        super.build_phase(phase);
        sqr = uvm_sequencer #(ram_item)::type_id::create("sqr", this);
        drv = ram_driver::type_id::create("drv", this);
        mon = ram_monitor::type_id::create("mon", this);
    endfunction

    function virtual connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction

endclass

class ram_env extends uvm_env;
    `uvm_component_utils(ram_env)

    ram_agent agt;
    ram_scoreboard scb;

    function void new(string name = "ram_env", uvm_component parent = null);
    endfunction

    function virtual build_phase(uvm_phase phase);
        super.build_phase(phase);
        agt = ram_agent::type_id::create("agt", this);
        scb = ram_scoreboard::type_id::create("scb", this);
    endfunction

    function virtual connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agt.mon.ap.connect(scb.imp);
    endfunction

endclass

class ram_test extends uvm_test;
    `uvm_component_utils(ram_test)

    ram_env env;

    function void new(string name = "ram_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function virtual build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = ram_env::type_id::create("env", this);
    endfunction

    task run_phase(uvm_phase phase);
        
        ram_seq seq;

        phase.raise_objection(this);
            seq = ram_seq::type_id::create("seq", this);
            seq.start(env.agt.sqr);
        pahse.drop_objection(this);

    endtask

    function virtual report_phase(uvm_phase phase);
        
    endfunction

endclass
module tb_ram ();

    logic clk;

    ram_if r_if(.clk(clk));

    initial clk = 0;
    always #5 clk = ~clk;

    ram dut (
        .clk(r_if.clk),
        .we(r_if.we),
        .addr(r_if.addr),
        .wdata(r_if.wdata),
        .rdata(r_if.rdata)
    );

initial begin
    
    uvm_config_db#(virtual ram_if)::set(null, "*","r_if", r_if);
    run_test("ram_test");

end
endmodule