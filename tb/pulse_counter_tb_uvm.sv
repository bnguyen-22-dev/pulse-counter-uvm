// Code your testbench here
// or browse Examples
`include "uvm_macros.svh"
import uvm_pkg::*;


//============================================================
// Shared constants
//============================================================

`define ADDR_CR                 10'h000
`define ADDR_SR                 10'h004

`define PULSE_WDATA             32'h0000_0001
`define COUNT_CLR_WDATA         32'h0000_0002
`define CLEAR_CLR_WDATA         32'h0000_0000
`define CLEAR_OVF_WDATA         32'h0000_0000


//============================================================
// Agent configuration
//============================================================

class agent_config extends uvm_object;
    `uvm_object_utils(agent_config)

    function new(string name = "agent_config");
        super.new(name);
    endfunction

    uvm_active_passive_enum agent_type = UVM_ACTIVE;

endclass


//============================================================
// Transaction
//============================================================

typedef enum bit [1:0] {
    reset_mode = 0,
    read_mode  = 1,
    write_mode = 2,
    idle_mode  = 3
} operation_mode;


class transaction extends uvm_sequence_item;
    `uvm_object_utils_begin(transaction)
        `uvm_field_enum(operation_mode, op_mode, UVM_ALL_ON)
        `uvm_field_int(addr,        UVM_ALL_ON)
        `uvm_field_int(wdata,       UVM_ALL_ON)
        `uvm_field_int(rdata,       UVM_ALL_ON)
        `uvm_field_int(idle_cycles, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "transaction");
        super.new(name);
    endfunction

    rand operation_mode op_mode;
    rand bit [9:0]      addr;
    rand bit [31:0]     wdata;
    rand int unsigned   idle_cycles;

    logic [31:0] rdata;

    constraint valid_addr_c {
        addr inside {`ADDR_CR, `ADDR_SR};
    }

    constraint idle_cycles_c {
        idle_cycles inside {[1:10]};
    }

endclass


//============================================================
// Base sequence
//============================================================

class base_test_seq extends uvm_sequence #(transaction);
    `uvm_object_utils(base_test_seq)

    function new(string name = "base_test_seq");
        super.new(name);
    endfunction


    //--------------------------------------------------------
    // Reset transaction
    //--------------------------------------------------------

    task apply_reset();
        transaction tr;

        tr = transaction::type_id::create("reset_tr");

        start_item(tr);

        tr.op_mode    = reset_mode;
        tr.addr       = '0;
        tr.wdata      = '0;
        tr.idle_cycles = 0;

        finish_item(tr);
    endtask


    //--------------------------------------------------------
    // Register write transaction
    //--------------------------------------------------------

    task write_reg(
        input bit [9:0]  addr,
        input bit [31:0] data
    );
        transaction tr;

        tr = transaction::type_id::create("write_tr");

        start_item(tr);

        tr.op_mode    = write_mode;
        tr.addr       = addr;
        tr.wdata      = data;
        tr.idle_cycles = 0;

        finish_item(tr);
    endtask


    //--------------------------------------------------------
    // Register read transaction
    //--------------------------------------------------------

    task read_reg(input bit [9:0] addr);
        transaction tr;

        tr = transaction::type_id::create("read_tr");

        start_item(tr);

        tr.op_mode    = read_mode;
        tr.addr       = addr;
        tr.wdata      = '0;
        tr.idle_cycles = 0;

        finish_item(tr);
    endtask


    //--------------------------------------------------------
    // Idle transaction
    //--------------------------------------------------------

    task idle(input int unsigned cycles);
        transaction tr;

        tr = transaction::type_id::create("idle_tr");

        start_item(tr);

        tr.op_mode     = idle_mode;
        tr.addr        = '0;
        tr.wdata       = '0;
        tr.idle_cycles = cycles;

        finish_item(tr);
    endtask


    //--------------------------------------------------------
    // Generate one pulse
    //--------------------------------------------------------

    task generate_pulse();
        write_reg(`ADDR_CR, `PULSE_WDATA);
    endtask


    //--------------------------------------------------------
    // Generate multiple pulses
    //--------------------------------------------------------

    task generate_mul_pulses(
        input int unsigned pulse_number
    );
        repeat (pulse_number) begin
            generate_pulse();
        end
    endtask


    //--------------------------------------------------------
    // Required sequence body
    //--------------------------------------------------------

    virtual task body();
    endtask

endclass


//============================================================
// 1. Reset test
//============================================================

class reset_test_seq extends base_test_seq;
    `uvm_object_utils(reset_test_seq)

    function new(string name = "reset_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        // Initial reset.
        apply_reset();

        // Create a nonzero state.
        generate_mul_pulses(3);

        // Confirm the pre-reset state.
        read_reg(`ADDR_SR);

        // Apply reset again.
        apply_reset();

        // Verify both registers return reset values.
        read_reg(`ADDR_CR);
        read_reg(`ADDR_SR);

    endtask

endclass


//============================================================
// 2. Single pulse test
//============================================================

class single_pulse_test_seq extends base_test_seq;
    `uvm_object_utils(single_pulse_test_seq)

    function new(string name = "single_pulse_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        apply_reset();

        generate_pulse();

        read_reg(`ADDR_SR);

    endtask

endclass


//============================================================
// 3. Multiple pulse test
//============================================================

class multiple_pulse_test_seq extends base_test_seq;
    `uvm_object_utils(multiple_pulse_test_seq)

    function new(string name = "multiple_pulse_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        for (int pulse_number = 1;
             pulse_number <= 7;
             pulse_number++) begin

            apply_reset();

            generate_mul_pulses(pulse_number);

            read_reg(`ADDR_SR);
        end

    endtask

endclass


//============================================================
// 4. Counter hold test
//============================================================

class counter_hold_test_seq extends base_test_seq;
    `uvm_object_utils(counter_hold_test_seq)

    function new(string name = "counter_hold_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        apply_reset();

        generate_mul_pulses(4);

        read_reg(`ADDR_SR);

        idle(5);

        read_reg(`ADDR_SR);

    endtask

endclass


//============================================================
// 5. Count clear test
//============================================================

class count_clear_test_seq extends base_test_seq;
    `uvm_object_utils(count_clear_test_seq)

    function new(string name = "count_clear_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        apply_reset();

        generate_mul_pulses(5);

        read_reg(`ADDR_SR);

        write_reg(`ADDR_CR, `COUNT_CLR_WDATA);

        // Allow the counter module to observe count_clr.
        idle(1);

        read_reg(`ADDR_CR);
        read_reg(`ADDR_SR);

    endtask

endclass


//============================================================
// 6. Count clear hold test
//============================================================

class count_clear_hold_test_seq extends base_test_seq;
    `uvm_object_utils(count_clear_hold_test_seq)

    function new(string name = "count_clear_hold_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        apply_reset();

        generate_mul_pulses(4);

        write_reg(`ADDR_CR, `COUNT_CLR_WDATA);

        idle(1);

        read_reg(`ADDR_CR);
        read_reg(`ADDR_SR);

        // count_clr remains stored as 1.
        idle(5);

        read_reg(`ADDR_CR);
        read_reg(`ADDR_SR);

    endtask

endclass


//============================================================
// 7. Count clear release test
//============================================================

class count_clear_release_test_seq extends base_test_seq;
    `uvm_object_utils(count_clear_release_test_seq)

    function new(string name = "count_clear_release_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        apply_reset();

        generate_mul_pulses(4);

        // Assert count clear.
        write_reg(`ADDR_CR, `COUNT_CLR_WDATA);

        idle(1);

        read_reg(`ADDR_CR);
        read_reg(`ADDR_SR);

        // Release count clear.
        write_reg(`ADDR_CR, `CLEAR_CLR_WDATA);

        read_reg(`ADDR_CR);

        // Verify counting resumes.
        generate_pulse();

        read_reg(`ADDR_SR);

    endtask

endclass


//============================================================
// 8. Overflow test
//============================================================

class overflow_test_seq extends base_test_seq;
    `uvm_object_utils(overflow_test_seq)

    function new(string name = "overflow_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        apply_reset();

        // Count should become 7.
        generate_mul_pulses(7);

        read_reg(`ADDR_SR);

        // Eighth pulse should cause rollover and overflow.
        generate_pulse();

        read_reg(`ADDR_SR);

    endtask

endclass


//============================================================
// 9. Overflow sticky test
//============================================================

class overflow_sticky_test_seq extends base_test_seq;
    `uvm_object_utils(overflow_sticky_test_seq)

    function new(string name = "overflow_sticky_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        apply_reset();

        // Cause overflow.
        generate_mul_pulses(8);

        read_reg(`ADDR_SR);

        // Overflow should stay set while idle.
        idle(5);

        read_reg(`ADDR_SR);

        // Generate more pulses.
        generate_mul_pulses(3);

        // Expected count = 3 and overflow = 1.
        read_reg(`ADDR_SR);

    endtask

endclass


//============================================================
// 10. Overflow clear test
//============================================================

class overflow_clear_test_seq extends base_test_seq;
    `uvm_object_utils(overflow_clear_test_seq)

    function new(string name = "overflow_clear_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        apply_reset();

        generate_mul_pulses(8);

        read_reg(`ADDR_SR);

        // Current RTL uses write-zero-to-clear.
        write_reg(`ADDR_SR, `CLEAR_OVF_WDATA);

        read_reg(`ADDR_SR);

    endtask

endclass


//============================================================
// 11. Overflow reassert test
//============================================================

class overflow_reassert_test_seq extends base_test_seq;
    `uvm_object_utils(overflow_reassert_test_seq)

    function new(string name = "overflow_reassert_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        apply_reset();

        // First overflow.
        generate_mul_pulses(8);

        read_reg(`ADDR_SR);

        // Clear first overflow.
        write_reg(`ADDR_SR, `CLEAR_OVF_WDATA);

        read_reg(`ADDR_SR);

        // Cause second overflow.
        generate_mul_pulses(8);

        read_reg(`ADDR_SR);

    endtask

endclass


//============================================================
// 12. Control register read test
//============================================================

class control_register_read_test_seq extends base_test_seq;
    `uvm_object_utils(control_register_read_test_seq)

    function new(string name = "control_register_read_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        apply_reset();

        // CR should initially be zero.
        read_reg(`ADDR_CR);

        // Assert count clear.
        write_reg(`ADDR_CR, `COUNT_CLR_WDATA);

        read_reg(`ADDR_CR);

        // Release count clear.
        write_reg(`ADDR_CR, `CLEAR_CLR_WDATA);

        read_reg(`ADDR_CR);

        // pulse_en is not stored.
        generate_pulse();

        read_reg(`ADDR_CR);

    endtask

endclass


//============================================================
// 13. Status register read test
//============================================================

class status_register_read_test_seq extends base_test_seq;
    `uvm_object_utils(status_register_read_test_seq)

    function new(string name = "status_register_read_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        apply_reset();

        // Count = 0.
        read_reg(`ADDR_SR);

        // Count = 1.
        generate_mul_pulses(1);
        read_reg(`ADDR_SR);

        // Count = 3.
        generate_mul_pulses(2);
        read_reg(`ADDR_SR);

        // Count = 7.
        generate_mul_pulses(4);
        read_reg(`ADDR_SR);

        // Count = 0 and overflow = 1.
        generate_pulse();
        read_reg(`ADDR_SR);

    endtask

endclass


//============================================================
// 14. Reserved control bits test
//============================================================

class reserved_control_bits_test_seq extends base_test_seq;
    `uvm_object_utils(reserved_control_bits_test_seq)

    function new(string name = "reserved_control_bits_test_seq");
        super.new(name);
    endfunction

    virtual task body();
        bit [31:0] reserved_data;

        apply_reset();

        generate_mul_pulses(3);

        read_reg(`ADDR_SR);

        repeat (10) begin

            reserved_data = $urandom();

            // Disable pulse_en and count_clr.
            reserved_data[1:0] = 2'b00;

            write_reg(`ADDR_CR, reserved_data);

            read_reg(`ADDR_CR);
        end

    endtask

endclass


//============================================================
// 15. Reserved status bits test
//============================================================

class reserved_status_bits_test_seq extends base_test_seq;
    `uvm_object_utils(reserved_status_bits_test_seq)

    function new(string name = "reserved_status_bits_test_seq");
        super.new(name);
    endfunction

    virtual task body();
        bit [31:0] reserved_data;

        apply_reset();

        generate_mul_pulses(3);

        read_reg(`ADDR_SR);

        repeat (10) begin

            reserved_data = $urandom();

            // Prevent write-zero-to-clear from being activated.
            reserved_data[3] = 1'b1;

            write_reg(`ADDR_SR, reserved_data);

            read_reg(`ADDR_SR);

        end

    endtask

endclass


//============================================================
// 16. Invalid write test  (outside ADDR_CR and ADDR_SR)
//============================================================

class invalid_write_test_seq extends base_test_seq;
    `uvm_object_utils(invalid_write_test_seq)

    function new(string name = "invalid_write_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        bit [9:0] invalid_addresses[$] = '{
            10'h001,
            10'h002,
            10'h003,
            10'h008,
            10'h07F,
            10'h080,
            10'h3FF
        };

        apply_reset();

        generate_mul_pulses(3);

        read_reg(`ADDR_CR);
        read_reg(`ADDR_SR);

        foreach (invalid_addresses[i]) begin

            write_reg(
                invalid_addresses[i],
                $urandom()
            );

            // Confirm the valid register state is unchanged.
            read_reg(`ADDR_CR);
            read_reg(`ADDR_SR);

        end

    endtask

endclass


//============================================================
// 17. Invalid read test - Outside ADDR_CR and ADDR_SR
//============================================================

class invalid_read_test_seq extends base_test_seq;
    `uvm_object_utils(invalid_read_test_seq)

    function new(string name = "invalid_read_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        bit [9:0] invalid_addresses[$] = '{
            10'h001,
            10'h002,
            10'h003,
            10'h008,
            10'h07F,
            10'h080,
            10'h3FF
        };

        apply_reset();

        foreach (invalid_addresses[i]) begin
            read_reg(invalid_addresses[i]);
        end

    endtask

endclass


//============================================================
// 18. Corner address test - Register should remain unchanged
//============================================================

class corner_address_test_seq extends base_test_seq;
    `uvm_object_utils(corner_address_test_seq)

    function new(string name = "corner_address_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        apply_reset();

        // Lowest valid address.
        write_reg(`ADDR_CR, `PULSE_WDATA);

        read_reg(`ADDR_CR);
        read_reg(`ADDR_SR);

        // Highest valid register address.
        read_reg(`ADDR_SR);

        // Maximum 10-bit address.
        write_reg(10'h3FF, 32'hFFFF_FFFF);

        read_reg(10'h3FF);

        // Confirm valid state was not changed.
        read_reg(`ADDR_SR);

    endtask

endclass


//============================================================
// 19. Corner data test
//============================================================

class corner_data_test_seq extends base_test_seq;
    `uvm_object_utils(corner_data_test_seq)

    function new(string name = "corner_data_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        bit [31:0] data_values[$] = '{
            32'h0000_0000,
            32'h0000_0001,
            32'h0000_0002,
            32'h0000_0003,
            32'hFFFF_FFFF
        };

        foreach (data_values[i]) begin

            apply_reset();

            write_reg(`ADDR_CR, data_values[i]);

            idle(1);

            read_reg(`ADDR_CR);
            read_reg(`ADDR_SR);

        end

    endtask

endclass


//============================================================
// 20. Back-to-back test (write - write/ write - read/ read - write/ read - read)
//============================================================

class back_to_back_test_seq extends base_test_seq;
    `uvm_object_utils(back_to_back_test_seq)

    function new(string name = "back_to_back_test_seq");
        super.new(name);
    endfunction

    virtual task body();

        apply_reset();

        // Write followed by write.
        generate_pulse();
        generate_pulse();

        // Write followed by read.
        generate_pulse();
        read_reg(`ADDR_SR);

        // Read followed by write.
        read_reg(`ADDR_CR);
        generate_pulse();

        // Read followed by read.
        read_reg(`ADDR_CR);
        read_reg(`ADDR_SR);

    endtask

endclass


//============================================================
// 21. Random regression
//============================================================

class random_regression_seq extends base_test_seq;
    `uvm_object_utils(random_regression_seq)

    function new(string name = "random_regression_seq");
        super.new(name);
    endfunction

    virtual task body();

        transaction tr;

        int unsigned transaction_number = 100;

        apply_reset();

        repeat (transaction_number) begin

            tr = transaction::type_id::create("random_tr");

            // Allow both valid and invalid addresses.
            tr.valid_addr_c.constraint_mode(0);

            start_item(tr);

            assert(
                tr.randomize() with {

                    op_mode dist {
                        read_mode  := 50,
                        write_mode := 50
                    };

                    addr dist {
                        `ADDR_CR            := 40,
                        `ADDR_SR            := 40,
                        [10'h001:10'h003]   := 5,
                        [10'h005:10'h3FF]   := 15
                    };
                }
            )
            else begin
                `uvm_fatal(
                    "RAND_FAIL",
                    "Random transaction failed to randomize"
                )
            end

            finish_item(tr);

        end

        // Expose final DUT state.
        read_reg(`ADDR_CR);
        read_reg(`ADDR_SR);

    endtask

endclass

class driver extends uvm_driver #(transaction);
    `uvm_component_utils(driver)

    function new(string path = "driver", uvm_component parent = null);
        super.new(path, parent);
    endfunction

    transaction tr_drv;
    virtual pulse_counter_if vif;
    
    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        tr_drv = transaction::type_id::create("tr_drv");

        if (!uvm_config_db #(virtual pulse_counter_if)::get(this, "", "vif", vif))
            `uvm_error("DRV", "Unable to access the interface")
    endfunction

virtual task run_phase(uvm_phase phase);

        drive_idle();

        forever begin

            seq_item_port.get_next_item(tr_drv);

            case (tr_drv.op_mode)

                reset_mode: begin
                    drive_reset();
                end

                write_mode: begin
                    drive_write(tr_drv);
                end

                read_mode: begin
                    drive_read(tr_drv);
                end

                idle_mode: begin
                    drive_idle_cycles(tr_drv.idle_cycles);
                end

                default: begin
                    `uvm_error("DRV", $sformatf("Unsupported operation mode: %0d", tr_drv.op_mode))
                end

            endcase

            seq_item_port.item_done();

        end

    endtask


    //========================================================
    // Drive interface to idle state
    //========================================================

    virtual task drive_idle();
        vif.rst_n <= 1'b1;
        vif.wr_en <= 1'b0;
        vif.rd_en <= 1'b0;
        vif.addr  <= '0;
        vif.wdata <= '0;
    endtask

    // Strategy - Drive the signal at the negedge before so DUT (and monitor) can sample the signals at the next posedge

    //========================================================
    // Reset
    //========================================================

    virtual task drive_reset();

        // Drive before the next active edge.
        @(negedge vif.clk);
        vif.rst_n <= 1'b0;
        vif.wr_en <= 1'b0;
        vif.rd_en <= 1'b0;
        vif.addr  <= '0;
        vif.wdata <= '0;
        `uvm_info( "DRV", "DUT reset asserted", UVM_MEDIUM)

        // Hold reset through two rising edges.
        repeat (2) begin
            @(posedge vif.clk);
        end

        // Release reset away from the active sampling edge.
        @(negedge vif.clk);
        vif.rst_n <= 1'b1;

        `uvm_info("DRV", "DUT reset released", UVM_MEDIUM)

        // Allow one active edge after reset release.
        @(posedge vif.clk);
    endtask


    //========================================================
    // Write_mode
    //========================================================

    virtual task drive_write(transaction tr);

        // Prepare write before the DUT's rising edge.
        @(negedge vif.clk);
        vif.rst_n <= 1'b1;
        vif.wr_en <= 1'b1;
        vif.rd_en <= 1'b0;
        vif.addr  <= tr.addr;
        vif.wdata <= tr.wdata;

      `uvm_info("DRV", $sformatf("WRITE: addr = %0h | wdata = %08h", tr.addr,tr.wdata), UVM_MEDIUM)

        // DUT samples the write here.
        @(posedge vif.clk);

        // Remove the request after one clock.
        @(negedge vif.clk);
        vif.wr_en <= 1'b0;
        vif.addr  <= '0;
        vif.wdata <= '0;
    endtask


    //========================================================
    // Read_mode
    //========================================================

    virtual task drive_read(transaction tr);

        // Prepare read request.
        @(negedge vif.clk);
        vif.rst_n <= 1'b1;
        vif.wr_en <= 1'b0;
        vif.rd_en <= 1'b1;
        vif.addr  <= tr.addr;
        vif.wdata <= '0;

        `uvm_info("DRV", $sformatf("READ: addr = %0h", tr.addr), UVM_MEDIUM)

        // Keep read active through one rising edge.
        @(posedge vif.clk);

        // The monitor should sample rdata while rd_en is active.

        @(negedge vif.clk);
        vif.rd_en <= 1'b0;
        vif.addr  <= '0;
        vif.wdata <= '0;
    endtask


    //========================================================
    // Idle cycles
    //========================================================

    virtual task drive_idle_cycles(input int unsigned cycles);
        @(negedge vif.clk);
        vif.rst_n <= 1'b1;
        vif.wr_en <= 1'b0;
        vif.rd_en <= 1'b0;
        vif.addr  <= '0;
        vif.wdata <= '0;

        `uvm_info("DRV", $sformatf( "IDLE for %0d clock cycles", cycles), UVM_MEDIUM)
        repeat (cycles) begin
            @(posedge vif.clk);
        end
    endtask

endclass

class monitor extends uvm_monitor;
    `uvm_component_utils(monitor)

    function new(string path = "monitor", uvm_component parent = null);
        super.new(path, parent);
    endfunction

    transaction tr_mon;
    virtual pulse_counter_if vif;
    uvm_analysis_port #(transaction) port;

    bit reset_seen = 0;

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        tr_mon = transaction::type_id::create("tr_mon");
        port = new("port", this);

        if (!uvm_config_db #(virtual pulse_counter_if)::get(this, "", "vif", vif))
            `uvm_error("DRV", "Unable to access the interface")
    endfunction

    virtual task run_phase(uvm_phase phase);
        forever begin
            @(posedge vif.clk);
            if (!vif.rst_n && !reset_seen) begin
                tr_mon.op_mode = reset_mode;
                tr_mon.addr = vif.addr;
                tr_mon.wdata = vif.wdata;
                tr_mon.rdata = vif.rdata;
                reset_seen = 1'b1;
                `uvm_info("MON", "DUT RESET DETECTED", UVM_MEDIUM)
                port.write(tr_mon);
            end else if (vif.rst_n) begin
                reset_seen = 1'b0;
                if (vif.wr_en) begin
                    tr_mon.op_mode = write_mode;
                    tr_mon.addr = vif.addr;
                    tr_mon.wdata = vif.wdata;
                    tr_mon.rdata = vif.rdata;
                  `uvm_info("MON", $sformatf("Write_mode. addr = %0h | wdata = 0x%08h",tr_mon.addr, tr_mon.wdata), UVM_MEDIUM)
                    port.write(tr_mon);
                end else if (vif.rd_en) begin
                    tr_mon.op_mode = read_mode;
                    tr_mon.addr = vif.addr;
                    tr_mon.wdata = vif.wdata;
                    tr_mon.rdata = vif.rdata;
                  `uvm_info("MON", $sformatf("Read_mode. addr = %0h | rdata = 0x%08h", tr_mon.addr, tr_mon.rdata), UVM_MEDIUM)
                    port.write(tr_mon);
                end
            end 
        end
    endtask
endclass

class scoreboard extends uvm_scoreboard;
    `uvm_component_utils(scoreboard)

    function new(string path = "scoreboard", uvm_component parent = null);
        super.new(path, parent);
    endfunction

    transaction tr_sco;
    uvm_analysis_imp #(transaction, scoreboard) imp;


    // golden model fields
    bit [2:0] exp_count;
    bit exp_count_clr;
    bit exp_overflow;
    bit [31:0] exp_rdata;


    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        tr_sco = transaction::type_id::create("tr_sco");
        imp = new("imp", this);
    endfunction

    virtual function void write(transaction data);
        tr_sco = data;

        case (tr_sco.op_mode)
            reset_mode: begin
                reset_model();
              	
            end
            write_mode: begin
                model_write(tr_sco);
            end

            read_mode: begin
                check_read(tr_sco);
            end

            default: begin
                `uvm_warning("SCO", "Unsupported mode of operation")
            end
        endcase
      $display("------------------------------------------------------------------");
    endfunction


    function void reset_model();
        exp_count = 3'b000;
        exp_count_clr = 1'b0;
        exp_overflow = 1'b0;
        exp_rdata = 0;
        `uvm_info("SCO", "Golden Model reset", UVM_MEDIUM)
    endfunction

    function void model_write(transaction tr);
        case (tr.addr)
            //1. ADDR_CR
            `ADDR_CR: begin
                /*
                 * The counter uses the previously stored
                 * count_clr value at the current clock edge.
                 *
                 * Therefore, first update the expected counter
                 * using the old exp_count_clr value.
                 */

                if (exp_count_clr) begin
                    exp_count = 3'b000;
                end else if (tr.wdata[0]) begin
                    if (exp_count == 3'b111) begin
                        exp_count = 3'b000;
                        exp_overflow = 1'b1;
                    end else begin
                        exp_count++;
                    end
                end

                exp_count_clr = tr.wdata[1];
                `uvm_info(
                    "SCO",
                    $sformatf(
                      {"CR WRITE: addr = %0h wdata = 0x%08h | ",
                         "exp_count= %0d exp_count_clr = %0b ",
                         "exp_overflow = %0b"},
                        tr.addr,
                        tr.wdata,
                        exp_count,
                        exp_count_clr,
                        exp_overflow
                    ),
                    UVM_MEDIUM
                )
            end

            `ADDR_SR: begin
                if (exp_count_clr) begin
                    exp_count = 3'b000;
                end 
                // W0C for overflow bit
                if (tr.wdata[3] == 1'b0) begin
                        exp_overflow = 1'b0;
                end 

                `uvm_info(
                    "SCO",
                    $sformatf(
                      {"SR WRITE: addr = %0h wdata = 0x%08h | ",
                         "exp_count = %0d exp_count_clr = %0b ",
                         "exp_overflow = %0b"},
                        tr.addr,
                        tr.wdata,
                        exp_count,
                        exp_count_clr,
                        exp_overflow
                    ),
                    UVM_MEDIUM
                )
            end
            
            // invalid write address - state of register stay the same
            default: begin
                /*
                 * The write does not update either register.
                 * However, the counter is still clocked.
                 */
                if (exp_count_clr) begin
                    exp_count = 3'b000;
                end

                `uvm_info(
                    "SCO",
                    $sformatf(
                        "Invalid write ignored: addr = %0h wdata = 0x%08h",
                        tr.addr,
                        tr.wdata
                    ),
                    UVM_MEDIUM
                )
            end
        endcase
    endfunction

    function void check_read(transaction tr);
        /*
         * A read transaction also occurs on a clock edge.
         * If count clear was already asserted, the counter
         * becomes or remains zero before rdata is sampled.
         */
        if (exp_count_clr) begin
            exp_count = 3'b000;
        end

        case (tr.addr)

            //================================================
            // Control-register read
            //================================================

            `ADDR_CR: begin
                exp_rdata = {30'b0, exp_count_clr, 1'b0};
            end
            //================================================
            // Status-register read
            //================================================

            `ADDR_SR: begin
                exp_rdata = {28'b0, exp_overflow, exp_count};
            end

            //================================================
            // Invalid-address read
            //================================================

            default: begin
                exp_rdata = 32'h0000_0000;
            end

        endcase

        //====================================================
        // Comparison
        //====================================================

      if (tr.rdata !== exp_rdata) begin
            `uvm_error(
                "SCO",
                $sformatf(
                    {"READ MISMATCH | addr= %0h ",
                     "expected = 0x%08h actual= 0x%08h | ",
                     "exp_count = %0d exp_count_clr = %0b ",
                     "exp_overflow = %0b"},
                    tr.addr,
                    exp_rdata,
                    tr.rdata,
                    exp_count,
                    exp_count_clr,
                    exp_overflow
                )
            )
        end else begin
            `uvm_info(
                "SCO",
                $sformatf(
                  {"READ MATCH | addr = %0h rdata = 0x%08h | ",
                     "exp_count = %0d exp_count_clr = %0b ",
                     "exp_overflow = %0b"},
                    tr.addr,
                    tr.rdata,
                    exp_count,
                    exp_count_clr,
                    exp_overflow
                ),
                UVM_MEDIUM
            )
        end
    endfunction
endclass

class agent extends uvm_agent;
    `uvm_component_utils(agent)

    function new(string path = "agent", uvm_component parent = null);
        super.new(path, parent);
    endfunction

    driver drv;
    monitor mon;
    uvm_sequencer #(transaction) seqr;
    agent_config cfg;

    virtual function void build_phase(uvm_phase phase); 
        super.build_phase(phase);
        mon = monitor::type_id::create("mon", this);
        cfg = agent_config::type_id::create("cfg");

        if (!uvm_config_db #(agent_config)::get(this, "", "cfg", cfg))
            `uvm_error("AGENT", "Unable to access agent config")

        if (cfg.agent_type == UVM_ACTIVE) begin
            drv = driver::type_id::create("drv", this);
            seqr = uvm_sequencer #(transaction)::type_id::create("seqr", this);
        end
    endfunction  

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        if (cfg.agent_type == UVM_ACTIVE) begin
            drv.seq_item_port.connect(seqr.seq_item_export);
        end
    endfunction
endclass

class env extends uvm_env;
    `uvm_component_utils(env)

    function new(string path = "env", uvm_component parent = null);
        super.new(path, parent);
    endfunction

    agent a;
    scoreboard sco;
    agent_config cfg;

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        a = agent::type_id::create("a", this);
        sco = scoreboard::type_id::create("sco", this);
        cfg = agent_config::type_id::create("cfg");

        uvm_config_db #(agent_config)::set(this, "a", "cfg", cfg);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        a.mon.port.connect(sco.imp);
    endfunction
endclass

class test extends uvm_test;
    `uvm_component_utils(test)

    function new(
        string path = "test",
        uvm_component parent = null
    );
        super.new(path, parent);
    endfunction


    //========================================================
    // Environment
    //========================================================

    env e;


    //========================================================
    // Sequence declarations
    //========================================================

    reset_test_seq                  reset_seq;
    single_pulse_test_seq           single_pulse_seq;
    multiple_pulse_test_seq         multiple_pulse_seq;
    counter_hold_test_seq           counter_hold_seq;
    count_clear_test_seq            count_clear_seq;
    count_clear_hold_test_seq       count_clear_hold_seq;
    count_clear_release_test_seq    count_clear_release_seq;
    overflow_test_seq               overflow_seq;
    overflow_sticky_test_seq        overflow_sticky_seq;
    overflow_clear_test_seq         overflow_clear_seq;
    overflow_reassert_test_seq      overflow_reassert_seq;
    control_register_read_test_seq  control_register_read_seq;
    status_register_read_test_seq   status_register_read_seq;
    reserved_control_bits_test_seq  reserved_control_bits_seq;
    reserved_status_bits_test_seq   reserved_status_bits_seq;
    invalid_write_test_seq          invalid_write_seq;
    invalid_read_test_seq           invalid_read_seq;
    corner_address_test_seq         corner_address_seq;
    corner_data_test_seq            corner_data_seq;
    back_to_back_test_seq           back_to_back_seq;
    random_regression_seq           random_regression;


    //========================================================
    // Build phase
    //========================================================

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        e = env::type_id::create("e", this);

        reset_seq =
            reset_test_seq::type_id::create("reset_seq");

        single_pulse_seq =
            single_pulse_test_seq::type_id::create(
                "single_pulse_seq"
            );

        multiple_pulse_seq =
            multiple_pulse_test_seq::type_id::create(
                "multiple_pulse_seq"
            );

        counter_hold_seq =
            counter_hold_test_seq::type_id::create(
                "counter_hold_seq"
            );

        count_clear_seq =
            count_clear_test_seq::type_id::create(
                "count_clear_seq"
            );

        count_clear_hold_seq =
            count_clear_hold_test_seq::type_id::create(
                "count_clear_hold_seq"
            );

        count_clear_release_seq =
            count_clear_release_test_seq::type_id::create(
                "count_clear_release_seq"
            );

        overflow_seq =
            overflow_test_seq::type_id::create(
                "overflow_seq"
            );

        overflow_sticky_seq =
            overflow_sticky_test_seq::type_id::create(
                "overflow_sticky_seq"
            );

        overflow_clear_seq =
            overflow_clear_test_seq::type_id::create(
                "overflow_clear_seq"
            );

        overflow_reassert_seq =
            overflow_reassert_test_seq::type_id::create(
                "overflow_reassert_seq"
            );

        control_register_read_seq =
            control_register_read_test_seq::type_id::create(
                "control_register_read_seq"
            );

        status_register_read_seq =
            status_register_read_test_seq::type_id::create(
                "status_register_read_seq"
            );

        reserved_control_bits_seq =
            reserved_control_bits_test_seq::type_id::create(
                "reserved_control_bits_seq"
            );

        reserved_status_bits_seq =
            reserved_status_bits_test_seq::type_id::create(
                "reserved_status_bits_seq"
            );

        invalid_write_seq =
            invalid_write_test_seq::type_id::create(
                "invalid_write_seq"
            );

        invalid_read_seq =
            invalid_read_test_seq::type_id::create(
                "invalid_read_seq"
            );

        corner_address_seq =
            corner_address_test_seq::type_id::create(
                "corner_address_seq"
            );

        corner_data_seq =
            corner_data_test_seq::type_id::create(
                "corner_data_seq"
            );

        back_to_back_seq =
            back_to_back_test_seq::type_id::create(
                "back_to_back_seq"
            );

        random_regression =
            random_regression_seq::type_id::create(
                "random_regression"
            );

    endfunction


    //========================================================
    // Run phase
    //========================================================

    virtual task run_phase(uvm_phase phase);
        phase.raise_objection(this);
		/*
        `uvm_info(
            "TEST",
            "---------------- RESET TEST ----------------",
            UVM_NONE
        )
        reset_seq.start(e.a.seqr);

       
        `uvm_info(
            "TEST",
            "---------------- SINGLE PULSE TEST ----------------",
            UVM_NONE
        )
        single_pulse_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- MULTIPLE PULSE TEST ----------------",
            UVM_NONE
        )
        multiple_pulse_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- COUNTER HOLD TEST ----------------",
            UVM_NONE
        )
        counter_hold_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- COUNT CLEAR TEST ----------------",
            UVM_NONE
        )
        count_clear_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- COUNT CLEAR HOLD TEST ----------------",
            UVM_NONE
        )
        count_clear_hold_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- COUNT CLEAR RELEASE TEST ----------------",
            UVM_NONE
        )
        count_clear_release_seq.start(e.a.seqr);

 */
        `uvm_info(
            "TEST",
            "---------------- OVERFLOW TEST ----------------",
            UVM_NONE
        )
        overflow_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- OVERFLOW STICKY TEST ----------------",
            UVM_NONE
        )
        overflow_sticky_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- OVERFLOW CLEAR TEST ----------------",
            UVM_NONE
        )
        overflow_clear_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- OVERFLOW REASSERT TEST ----------------",
            UVM_NONE
        )
        overflow_reassert_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- CONTROL REGISTER READ TEST ----------------",
            UVM_NONE
        )
        control_register_read_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- STATUS REGISTER READ TEST ----------------",
            UVM_NONE
        )
        status_register_read_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- RESERVED CONTROL BITS TEST ----------------",
            UVM_NONE
        )
        reserved_control_bits_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- RESERVED STATUS BITS TEST ----------------",
            UVM_NONE
        )
        reserved_status_bits_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- INVALID WRITE TEST ----------------",
            UVM_NONE
        )
        invalid_write_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- INVALID READ TEST ----------------",
            UVM_NONE
        )
        invalid_read_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- CORNER ADDRESS TEST ----------------",
            UVM_NONE
        )
        corner_address_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- CORNER DATA TEST ----------------",
            UVM_NONE
        )
        corner_data_seq.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- BACK-TO-BACK TEST ----------------",
            UVM_NONE
        )
        back_to_back_seq.start(e.a.seqr);

		
        `uvm_info(
            "TEST",
            "---------------- RANDOM REGRESSION ----------------",
            UVM_NONE
        )
        random_regression.start(e.a.seqr);


        `uvm_info(
            "TEST",
            "---------------- ALL TESTS COMPLETED ----------------",
            UVM_NONE
        )
 

        phase.drop_objection(this);
    endtask

endclass


module tb;
    	
    pulse_counter_if vif();
    
    pulse_counter dut(
        .clk(vif.clk),
        .rst_n(vif.rst_n),
        .wr_en(vif.wr_en),
        .rd_en(vif.rd_en),
        .addr(vif.addr),
        .wdata(vif.wdata),
        .rdata(vif.rdata)
    );
    
    initial begin
        vif.clk   = 1'b0;
        vif.rst_n = 1'b1;
        vif.wr_en = 1'b0;
        vif.rd_en = 1'b0;
        vif.addr  = '0;
        vif.wdata = '0;
    end

    always #10 vif.clk = ~vif.clk;

    initial begin
        uvm_config_db #(virtual pulse_counter_if)::set(null, "*", "vif", vif);
        run_test("test");
    end

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars;
    end

endmodule