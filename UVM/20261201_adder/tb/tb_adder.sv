`include "uvm_macros.svh"
import uvm_pkg::*;

interface adder_if (
  input logic clk
);

  logic       rst_n;
  logic [7:0] a;
  logic [7:0] b;
  logic [7:0] result;

endinterface // adder_if 

class adder_item extends uvm_sequence_item;
  `uvm_object_utils(adder_item)

  rand logic [7:0] a;
  rand logic [7:0] b;
  logic [7:0] result;

  function new(string name = "adder_item");
    super.new(name);
  endfunction

  function string convert2string();
    return $sformatf("a=%0d, b=%0d, result=%0d", a, b, result);
  endfunction

endclass

class adder_seq extends uvm_sequence #(adder_item);
  `uvm_object_utils(adder_seq)

  int num_item = 10;

  function new(string name = "adder_seq");
    super.new(name);
  endfunction

  task body();
    adder_item item;
    repeat(num_item) begin
      item = adder_item::type_id::create("item");
      start_item(item);
      if (!item.randomize()) 
        `uvm_error("SEQ", "Randomize fail!")
      finish_item(item);
    end
  endtask //automatic

endclass

class adder_driver extends uvm_driver #(adder_item); 
  `uvm_component_utils(adder_driver) 
    
  virtual adder_if a_if;

  function new(string name = "adder_driver", uvm_component parent = null); 
    super.new(name, parent); 
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
     if (!uvm_config_db#(virtual adder_if)::get(this,"","a_if",a_if)) // if 문으로 에러 검사와 a_if handle에 대입을 동시에 하는 가성비 코드
      `uvm_fatal("DRV", "Virtual interface comfig db get error")
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
  endfunction
  
  task run_phase(uvm_phase phase);
      a_if.rst_n <= 0;
      a_if.a <= 0;
      a_if.b <= 0;
      repeat(2) @(posedge a_if.clk);
      a_if.rst_n <= 1;

      forever begin
        seq_item_port.get_next_item(req); // sequencer와 연결된 item, get_next_item(req)의 req는 이미 uvm이 가지고 있는 이름임.
        @(negedge a_if.clk);
        a_if.a <= req.a;
        a_if.b <= req.b;
        seq_item_port.item_done();
      end
  endtask

  function void report_phase(uvm_phase phase);
  endfunction

endclass

class adder_monitor extends uvm_monitor; 
  `uvm_component_utils(adder_monitor) 
  
  virtual adder_if a_if;
  uvm_analysis_port #(adder_item) ap; // uvm_analysis_port 도 uvm 기본 제공 class임. 
  
  function new(string name = "adder_monitor", uvm_component parent = null); 
    super.new(name, parent); 
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ap = new("ap", this);
    if (!uvm_config_db#(virtual adder_if)::get(this,"","a_if",a_if)) // if 문으로 에러 검사와 a_if handle에 대입을 동시에 하는 가성비 코드
      `uvm_fatal("MON", "Virtual interface comfig db get error")
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
  endfunction
  
  task run_phase(uvm_phase phase);
    adder_item item;
    wait(a_if.rst_n == 1'b1); //rst_n이 풀릴 때까지 기다리겠다는 뜻.
    forever begin
        @(posedge a_if.clk);
        item = adder_item::type_id::create("item");
        item.a = a_if.a;
        item.b = a_if.b;
        @(negedge a_if.clk);
        item.result = a_if.result;
        ap.write(item);
    end
  endtask

  function void report_phase(uvm_phase phase);
  endfunction

endclass

class adder_subscriber extends uvm_subscriber #(adder_item);
    `uvm_component_utils(adder_subscriber) 

    function new(string name = "adder_subscriber", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    function void write(adder_item item);
      `uvm_info("SUBS", $sformatf(" adder_subscriber : %s", item.convert2string()), UVM_LOW)
    endfunction

endclass

class adder_scoreboard extends uvm_scoreboard; 
  `uvm_component_utils(adder_scoreboard) 
  
  uvm_analysis_imp #(adder_item, adder_scoreboard) imp; //imp 는 handle, uvm_analysis_imp는 uvm제공 class임.
  int pass_cnt, fail_cnt;

  function new(string name = "adder_scoreboard", uvm_component parent = null); 
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    imp = new("imp", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
  endfunction
  
  task run_phase(uvm_phase phase);
  endtask

  function void write(adder_item item);
    logic [7:0] expected;
    expected = item.a + item.b;
    if (item.result == expected) begin
        pass_cnt ++;
        `uvm_info("SCB",$sformatf("PASS : %s", convert2string()), UVM_LOW);
    end else begin
        fail_cnt ++;
        `uvm_error("SCB", $sformatf("FAIL : %s (expected = %0d)", convert2string(), expected));
    end
  endfunction 
  function void report_phase(uvm_phase phase);
    `uvm_info("SCB", "===========================================", UVM_LOW);
    `uvm_info("SCB", "======== Scoreboard Report ================", UVM_LOW);
    `uvm_info("SCB", $sformatf("PASS = %0d", pass_cnt), UVM_LOW);
    `uvm_info("SCB", $sformatf("FAIL = %0d", fail_cnt), UVM_LOW);
    `uvm_info("SCB", $sformatf("TOTAL = %0d", pass_cnt + fail_cnt), UVM_LOW);
    `uvm_info("SCB", "======== Scoreboard Report ================", UVM_LOW);
    `uvm_info("SCB", "===========================================", UVM_LOW);
  endfunction



endclass


class adder_agent extends uvm_agent; 
  `uvm_component_utils(adder_agent) 

  uvm_sequencer #(adder_item) sqr;
  adder_driver drv;
  adder_monitor mon;

  function new(string name = "adder_agent", uvm_component parent = null); 
    super.new(name, parent); 
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    sqr = uvm_sequencer#(adder_item)::type_id::create("sqr", this);
    drv = adder_driver::type_id::create("drv", this);
    mon = adder_monitor::type_id::create("mon", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction
  
  task run_phase(uvm_phase phase);
  endtask

  function void report_phase(uvm_phase phase);
  endfunction

endclass

class adder_env extends uvm_env; 
  `uvm_component_utils(adder_env) 

  adder_agent agt;
  adder_scoreboard scb;
  adder_subscriber subs;

  function new(string name = "adder_env", uvm_component parent = null);
    super.new(name, parent); 
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    agt = adder_agent::type_id::create("agt", this);
    scb = adder_scoreboard::type_id::create("scb", this);
    subs = adder_subscriber::type_id::create("subs", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    agt.mon.ap.connect(scb.imp); //agent 에 있는 monitor를 ap(analsys port)를 사용하여 scoreboard와 연결. 
    agt.mon.ap.connect(subs.analysis_export);
  endfunction
  
  task run_phase(uvm_phase phase);
  endtask

  function void report_phase(uvm_phase phase);
  endfunction

endclass

class adder_test extends uvm_test; // uvm_test를 adder_test가 상속하다. 
  `uvm_component_utils(adder_test) // factory 에 등록하다.

  adder_env env; // adder_env 라는 걸 env 이름으로 instance화 함.
  
  function new(string name = "adder_test", uvm_component parent = null); // 함수 new가 adder_test를 상속하기 위한 과정
    super.new(name, parent); // 부모 class 생성
  endfunction

  function void build_phase(uvm_phase phase); // 무언가를 생성하는 phase. 생성 시 다 여기에 작성.
    super.build_phase(phase);
    env = adder_env::type_id::create("env", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
  endfunction
  
  task run_phase(uvm_phase phase);
    adder_seq seq;
    phase.raise_objection(this);
      seq = adder_seq::type_id::create("seq", this);
      seq.start(env.agt.sqr); //seq에 있는 uvm 고유 기능, 연결 기능 및 동작 기능(sqr의 body의 내용이)도 있음. 
      #30;
    phase.drop_objection(this);
  endtask

  function void report_phase(uvm_phase phase);
    uvm_top.print_topology();
  endfunction

endclass

module tb_adder();
  
  logic clk;

  adder_if a_if (clk);
  
  initial clk = 0;
  always #5 clk = ~clk;

  adder dut (
    .clk    (a_if.clk),
    .rst_n  (a_if.rst_n),
    .a      (a_if.a),
    .b      (a_if.b),
    .result (a_if.result)
  );

  initial begin
    uvm_config_db#(virtual adder_if)::set(null,"*", "a_if", a_if); // db에 a_if라는 이름으로 a_if(interface)를 저장하다.
    run_test("adder_test");
  end
endmodule
