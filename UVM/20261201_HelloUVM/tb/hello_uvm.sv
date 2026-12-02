`include "uvm_macros.svh"
import uvm_pkg::*;

class hello_test extends uvm_test;
    `uvm_component_utils(hello_test)
    function new(string name = "hello_test", uvm_component parent = null);
        super.new(name,parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        `uvm_info("BUILD", "테스트 벤치를 구성하고 있습니다.", UVM_MEDIUM);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        `uvm_info("CONNECT", "테스트벤치를 연결하고 있습니다.", UVM_MEDIUM);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("RUN", "================================", UVM_LOW);
        `uvm_info("HELLO", "First UVM Program. Hello UVM!", UVM_LOW);
        `uvm_info("RUN", "================================", UVM_LOW);
        phase.drop_objection(this);
    endtask

    function void report_phase(uvm_phase phase);
        `uvm_info("REPORT", "테스트가 성공적으로 완료되었습니다.", UVM_MEDIUM);
    endfunction

endclass

module test_new();
    initial begin
        run_test("hello_test");
    end
endmodule
