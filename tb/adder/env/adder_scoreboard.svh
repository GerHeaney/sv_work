  `uvm_analysis_imp_decl(_in)
  `uvm_analysis_imp_decl(_out)

  class adder_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(adder_scoreboard)
    uvm_analysis_imp_in  #(adder_item, adder_scoreboard) in_imp;
    uvm_analysis_imp_out #(adder_item, adder_scoreboard) out_imp;
    bit [8:0] expected_q[$];
    int pass_cnt, fail_cnt;

    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    function void build_phase(uvm_phase phase);
      in_imp  = new("in_imp", this);
      out_imp = new("out_imp", this);
    endfunction

    function void write_in(adder_item t);
      expected_q.push_back(t.a + t.b);   // reference model
    endfunction

    function void write_out(adder_item t);
      bit [8:0] exp;
      if (expected_q.size() == 0) begin
        `uvm_error("SB", $sformatf("unexpected output sum=%0d", t.sum))
        fail_cnt++;
        return;
      end
      exp = expected_q.pop_front();
      if (exp === t.sum) pass_cnt++;
      else begin
        fail_cnt++;
        `uvm_error("SB", $sformatf("mismatch exp=%0d got=%0d", exp, t.sum))
      end
    endfunction

    function void check_phase(uvm_phase phase);
      if (expected_q.size() != 0)
        `uvm_error("SB", $sformatf("%0d expected results never seen", expected_q.size()))
    endfunction

    function void report_phase(uvm_phase phase);
      `uvm_info("SB", $sformatf("PASS=%0d FAIL=%0d", pass_cnt, fail_cnt), UVM_NONE)
    endfunction
  endclass
