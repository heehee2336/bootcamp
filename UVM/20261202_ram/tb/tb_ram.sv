`timescale 1ns / 1ps
`include "uvm_macros.svh"
import uvm_pkg::*;

interface ram_if (input logic clk);
    logic       valid;
    logic       we;
    logic [3:0] addr;
    logic [7:0] rdata;
    logic [7:0] wdata;

    clocking  drv_cb @(posedge clk); // clk의 posedge 을 기준으로 내부가 동작한다 라는 의미.
        default output #1;  // drv가 1ns 이후에 output으로 내보내겠다. 
        output valid;
        output we;
        output addr;
        output wdata;
    endclocking

    clocking  mon_cb @(posedge clk);
        default input #1step; // 1step 전의 의미.
        input valid;
        input we;
        input addr;
        input wdata;
        input rdata;
    endclocking

endinterface

class ram_item extends uvm_sequence_item;
    `uvm_object_utils(ram_item)

    rand bit       we;
    rand bit [3:0] addr;
    rand bit [7:0] wdata;
         bit [7:0] rdata;

    function new(string name = "ram_item");
        super.new(name);
    endfunction

    function string convert2string();
        if (we)
            return $sformatf("WRITE addr = %02d, wdata = %03d", addr, wdata);
        else
            return $sformatf("READ  addr = %02d, rdata = %03d", addr, rdata);
    endfunction
endclass

class ram_base_seq extends uvm_sequence #(ram_item); 
    `uvm_object_utils#(ram_base_seq)

    function new(string name = "ram_base_seq");
        super.new(name);
    endfunction

    task do_write(bit[3:0] addr, bit [7:0] data);
        ram_item item;
        item = ram_item::type_id::create("item");
        start_item(item);
            item.we = 1;
            item.addr = addr;
            item.wdata = data;
        finish_item(item);
    endtask

    task do_read(bit[3:0] addr)
        ram_item item;
        item = ram_item::type_id::create("item");
        start_item(item);
        item.we = 0;
        item.addr = addr;
        finish(item);
    endtask

endclass

class ram_seq extends uvm_sequence #(ram_item);
    `uvm_object_utils(ram_seq)

    function new(string name = "ram_seq");
        super.new(name);
    endfunction

    task body();
        ram_item item;
        for (int i = 0; i < 16; i++) begin
            item = ram_item::type_id::create("item");
            start_item(item);
            if (!item.randomize() with { we == 1; addr == i; })
                `uvm_error("SEQ", "Randomize fail!")
            finish_item(item);
        end
        for (int i = 0; i < 16; i++) begin
            item = ram_item::type_id::create("item");
            start_item(item);
            if (!item.randomize() with { we == 0; addr == i; })
                `uvm_error("SEQ", "Randomize fail!")
            finish_item(item);
        end
    endtask
endclass

class ram_write_read_pair_seq extends uvm_sequence ram_base_seq;
    `uvm_object_utils(ram_write_read_pair_seq);

    function new(string name = "ram_write_read_pair_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info("SEQ", "==== scenario 2 : Write -> Read (back to back) ====", UVM_LOW);
        for (int i=0; i<16; i++) begin
            do_write(i,$urandom);
            do_read(i);
        end
    endtask
endclass

class ram_overwrite_seq extends uvm_sequence ram_base_seq;
    `uvm_object_utils(ram_overwrite_seq);

    function new(string name = "ram_overwrite_seq");
        super.new(name);
    endfunction

    task body();
        bit [3:0] addr;
        `uvm_info("SEQ", "======== scenario 3 : Over Write ========", UVM_LOW);
        repeat (4) begin
            addr = $urandom;
            do_write(addr,$urandom);
            do_write(addr,$urandom);
            do_read(addr);
        end
    endtask
endclass

class ram_random_seq extends uvm_sequence ram_base_seq;
    `uvm_object_utils(ram_random_seq);

    function new(string name = "ram_random_seq");
        super.new(name);
    endfunction

    task body();
        ram_item item;
        `uvm_info("SEQ", "======== scenario 4 : random write / read ========", UVM_LOW);
        repeat (30) begin
            item = ram_item::type_id::create("item");
            start_item(item);
            if (!item.randomize()) 
                `uvm_error("SEQ", "Randomize() fail")
            finish_item(item);
        end
    endtask
endclass

class ram_driver extends uvm_driver #(ram_item);
    `uvm_component_utils(ram_driver)
    
    virtual ram_if vif;

    function new(string name = "ram_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual ram_if)::get(this, "", "r_if", vif))
            `uvm_fatal("DRV", "Virtual interface config db get fail!")
    endfunction

    task run_phase(uvm_phase phase);
        ram_item item;

        vif.valid <= 0;
        vif.we    <= 0;
        vif.addr  <= 0;
        vif.wdata <= 0;

        forever begin
            //seq_item_port.get_next_item(req);     // blocking code
            @(vir.drv_cb);
            //@(negedge vif.clk);
            seq_item_port.try_next_item(item);     // non blocking code
            if(item != null) begin
                vif.drv_cb.valid <= 1;
                vif.drv_cb.we    <= item.we;
                vif.drv_cb.addr  <= item.addr;
                vif.drv_cb.wdata <= item.wdata;
                seq_item_port.item_done();
            end else begin 
                vif.drv_cb.valid <= 0;
                vif.drv_cb.we    <= 0;
            end
        end
    endtask
endclass

class ram_monitor extends uvm_monitor;
    `uvm_component_utils(ram_monitor)
    
    virtual ram_if vif;
    uvm_analysis_port #(ram_item) ap;

    function new(string name = "ram_monitor", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap = new("ap", this);
        if (!uvm_config_db #(virtual ram_if)::get(this, "", "r_if", vif))
            `uvm_fatal("MON", "Virtual interface config db get fail!")
    endfunction

    task run_phase(uvm_phase phase);
        ram_item item;
        ram_item pending_rd; // mon가 관찰하여 대기 시키는 값, 이전 값

        forever begin
            @(vit.mon_cb);
            if (pending_rd != null) begin
                pending_rd.rdata = vit.mon_cb.rdata;
                ap.write(pending_rd);
                pending_rd = null;
            end

            if (vif.valid == 1'b1) begin
                item       = ram_item::type_id::create("item");
                item.we    = vif.mon_cb.we;
                item.addr  = vif.mon_cb.addr;
                item.wdata = vif.mon_cb.wdata;
                if (item.we) ap.write(item);
                else pending_rd = item;
            end

            // @(posedge vif.clk)
            // if (vif.valid == 1'b1) begin
            //     item       = ram_item::type_id::create("item");
            //     item.we    = vif.we;
            //     item.addr  = vif.addr;
            //     item.wdata = vif.wdata;
            //     @(negedge vif.clk);
            //     item.rdata = vif.rdata;
            //     ap.write(item);
            // end
        end
    endtask
endclass

class ram_coverage extends uvm_subscriber #(ram_item);
    `uvm_component_utils(ram_coverage)

    ram_item tr;

    covergroup ram_cg;
        cp_we: coverpoint tr.we {
            bins read  = {0};
            bins write = {1};
        }
        cp_addr: coverpoint tr.addr {
            bins addr[] = {[0 : 15]};
        }
        cp_wdata: coverpoint tr.wdata {
            bins zero     = {8'h00};
            bins max      = {8'hff};
            bins pat_55   = {8'h55};
            bins pat_aa   = {8'haa};
            bins mid_low  = {[8'h01 : 8'hf0]};
            bins mid_high = {[8'hf1 : 8'hfe]};
        }
    endgroup

    function new(string name = "ram_coverage", uvm_component parent = null);
        super.new(name, parent);
        ram_cg = new();
    endfunction

    function void write(ram_item item);
        tr = item;
        ram_cg.sample();
    endfunction

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("COV", "=====================", UVM_LOW)
        `uvm_info("COV", $sformatf("= cp_we     : %7.2f  = ", ram_cg.cp_we.get_inst_coverage()), UVM_LOW)
        `uvm_info("COV", $sformatf("= cp_addr   : %7.2f  = ", ram_cg.cp_addr.get_inst_coverage()), UVM_LOW)
        `uvm_info("COV", $sformatf("= cp_wdata  : %7.2f  = ", ram_cg.cp_wdata.get_inst_coverage()), UVM_LOW)
        `uvm_info("COV", "=====================", UVM_LOW)
        `uvm_info("COV", $sformatf("= total     : %7.2f  = ", ram_cg.get_inst_coverage()), UVM_LOW)
    endfunction
endclass

class ram_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(ram_scoreboard)
    
    uvm_analysis_imp #(ram_item, ram_scoreboard) imp;
    
    bit [7:0] ref_mem[bit [3:0]];
    int pass_cnt, fail_cnt;

    function new(string name = "ram_scoreboard", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        imp = new("imp", this);
    endfunction

    function void write(ram_item item);
        if (item.we) begin
            ref_mem[item.addr] = item.wdata;
        end
        else if (!ref_mem.exists(item.addr)) begin
            `uvm_info("SCB", "ref_mem no used", UVM_LOW)
        end
        else if (item.rdata === ref_mem[item.addr]) begin
            pass_cnt++;
            `uvm_info("SCB", $sformatf("PASS : %s", item.convert2string()), UVM_LOW)
        end
        else begin
            fail_cnt++;
            `uvm_info("SCB", $sformatf("FAIL : %s (expected = %0d)", item.convert2string(), ref_mem[item.addr]), UVM_LOW)
        end
    endfunction

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("SCB", "================= Scoreboard report ==================", UVM_LOW)
        `uvm_info("SCB", $sformatf("         PASS = %0d", pass_cnt), UVM_LOW)
        `uvm_info("SCB", $sformatf("         FAIL = %0d", fail_cnt), UVM_LOW)
        `uvm_info("SCB", $sformatf("total count = %0d", pass_cnt + fail_cnt), UVM_LOW)
        `uvm_info("SCB", "======================================================", UVM_LOW)
    endfunction
endclass

class ram_agent extends uvm_agent;
    `uvm_component_utils(ram_agent)
    
    uvm_sequencer #(ram_item) sqr;
    ram_driver drv;
    ram_monitor mon;

    function new(string name = "ram_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        sqr = uvm_sequencer #(ram_item)::type_id::create("sqr", this);
        drv = ram_driver::type_id::create("drv", this);
        mon = ram_monitor::type_id::create("mon", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
endclass

class ram_env extends uvm_env;
    `uvm_component_utils(ram_env)

    ram_agent agt;
    ram_scoreboard scb;
    ram_coverage cov;

    function new(string name = "ram_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agt = ram_agent::type_id::create("agt", this);
        scb = ram_scoreboard::type_id::create("scb", this);
        cov = ram_coverage::type_id::create("cov", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agt.mon.ap.connect(scb.imp);
        agt.mon.ap.connect(cov.analysis_export);
    endfunction
endclass

class ram_base_test extends uvm_test;
    `uvm_component_utils(ram_base_test);

    ram_env env;

    function new(string neme = "ram_base_test", uvm_component parent = null);
        super.new(name,parent);
        env = ram_env::type_id::create("env", this);
    endfunction

    virtual task run_scenario();
    endtask

    task run_phase(uvm_phase phase)
        phase.raise_objection(this);
            run_scenario();
        phase.drop_objection(this);
    endtask

endclass

class ram_test extends ram_base_test;
    `uvm_component_utils(ram_test)

    // ram_env env;

    function new(string name = "ram_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // virtual function void build_phase(uvm_phase phase);
    //     super.build_phase(phase);
    //     env = ram_env::type_id::create("env", this);
    // endfunction

    // task run_phase(uvm_phase phase);
    //     ram_seq seq;

    //     phase.raise_objection(this);
    //     seq = ram_seq::type_id::create("seq");
    //     seq.start(env.agt.sqr);
    //     phase.drop_objection(this);
    // endtask

    task run_scenario();
        ram_seq seq;

        phase.raise_objection(this);
        seq = ram_seq::type_id::create("seq");
        seq.start(env.agt.sqr);
    endtask

endclass

class ram_write_read_pair_test extends ram_base_test;
    `uvm_component_utils(ram_write_read_pair_test)

    function new(string name = "ram_write_read_pair_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_scenario();
        ram_write_read_seq seq;
        
        phase.raise_objection(this);
        seq = ram_write_read_pair_test::type_id::create("seq");
        seq.start(env.agt.sqr);
    endtask
    
endclass

class ram_overwrite_test extends ram_base_test;
    `uvm_component_utils(ram_overwrite_test)

    function new(string name = "ram_overwrite_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_scenario();
        ram_overwrite_seq seq;
        
        phase.raise_objection(this);
        seq = ram_overwrite_seq::type_id::create("seq");
        seq.start(env.agt.sqr);
    endtask

endclass

class ram_random_test extends ram_base_test;
    `uvm_component_utils(ram_random_test)

    function new(string name = "ram_random_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_scenario();
        ram_random_seq seq;
        
        phase.raise_objection(this);
        seq = ram_random_seq::type_id::create("seq");
        seq.start(env.agt.sqr);
    endtask

endclass

class ram_all_test extends ram_base_test;
    `uvm_component_utils(ram_all_test)

    function new(string name = "ram_all_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_scenario();
        ram_seq seq1;
        ram_write_read_pair_seq seq2;
        ram_overwrite_seq seq3;
        ram_random_seq seq4;
        
        phase.raise_objection(this);
        seq1 = ram_seq::type_id::create("seqq");
        seq2 = ram_write_read_pair_seq::type_id::create("seq2");
        seq3 = ram_overwrite_seq::type_id::create("seq3");
        seq4 = ram_random_seq::type_id::create("seq4");
        
        seq1.start(env.agt.sqr);
        seq2.start(env.agt.sqr);
        seq3.start(env.agt.sqr);
        seq4.start(env.agt.sqr);
    endtask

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
        uvm_config_db #(virtual ram_if)::set(null, "*", "r_if", r_if);
        // Makefile simv option +UVM_TESTNAME = <test class name>
        run_test("ram_all_test");
    end
endmodule