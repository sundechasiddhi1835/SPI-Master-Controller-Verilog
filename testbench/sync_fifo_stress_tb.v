
`timescale 1ns/1ps

// ============================================================
// PROJECT: SPI MASTER CONTROLLER WITH FIFO BUFFERING
// MODULE : FIFO STRESS TESTBENCH
// PURPOSE: Boundary and corner-case verification
// ============================================================

module sync_fifo_stress_tb;

    reg clk;
    reg rst_n;

    reg wr_en;
    reg rd_en;
    reg [7:0] din;

    wire [7:0] dout;
    wire full;
    wire empty;
    wire [4:0] count;

    integer errors;
    integer i;

    // Clock generation
    initial clk = 0;
    always #5 clk = ~clk;

    // FIFO instantiation
    sync_fifo #(
        .DATA_WIDTH(8),
        .ADDR_WIDTH(4),
        .DEPTH(16)
    ) DUT (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(wr_en),
        .rd_en(rd_en),
        .din(din),
        .dout(dout),
        .full(full),
        .empty(empty),
        .count(count)
    );

    // Write task
    task write_byte;
        input [7:0] data;
        begin
            @(negedge clk);
            wr_en = 1;
            din = data;

            @(negedge clk);
            wr_en = 0;
            din = 0;
        end
    endtask

    // Read and compare task
    task read_byte_check;
        input [7:0] expected;
        begin
            @(negedge clk);
            rd_en = 1;

            #1;

            if (dout !== expected) begin
                $display(
                    "FAIL: Expected %h, Received %h",
                    expected, dout
                );
                errors = errors + 1;
            end

            @(negedge clk);
            rd_en = 0;
        end
    endtask

    // Main verification
    initial begin

        errors = 0;

        rst_n = 0;
        wr_en = 0;
        rd_en = 0;
        din = 0;

        $dumpfile("simulation/sync_fifo_stress_tb.vcd");
        $dumpvars(0, sync_fifo_stress_tb);

        $display("================================");
        $display("FIFO STRESS VERIFICATION");
        $display("================================");

        // ----------------------------------------------------
        // TEST 1: RESET
        // ----------------------------------------------------

        repeat (2) @(negedge clk);

        rst_n = 1;

        #1;

        if (empty && !full && count == 0)
            $display("PASS: FIFO reset");
        else begin
            $display("FAIL: FIFO reset");
            errors = errors + 1;
        end

        // ----------------------------------------------------
        // TEST 2: UNDERFLOW PROTECTION
        // ----------------------------------------------------

        @(negedge clk);
        rd_en = 1;

        @(negedge clk);
        rd_en = 0;

        #1;

        if (empty && count == 0)
            $display("PASS: Underflow protection");
        else begin
            $display("FAIL: Underflow protection");
            errors = errors + 1;
        end

        // ----------------------------------------------------
        // TEST 3: FILL FIFO COMPLETELY
        // ----------------------------------------------------

        for (i = 0; i < 16; i = i + 1)
            write_byte(8'h40 + i);

        #1;

        if (full && count == 16)
            $display("PASS: FIFO capacity verification");
        else begin
            $display("FAIL: FIFO capacity verification");
            errors = errors + 1;
        end

        // ----------------------------------------------------
        // TEST 4: OVERFLOW PROTECTION
        // ----------------------------------------------------

        write_byte(8'hEE);

        #1;

        if (full && count == 16)
            $display("PASS: Overflow protection");
        else begin
            $display("FAIL: Overflow protection");
            errors = errors + 1;
        end

        // ----------------------------------------------------
        // TEST 5: SIMULTANEOUS READ AND WRITE WHEN FULL
        // ----------------------------------------------------

        @(negedge clk);

        wr_en = 1;
        rd_en = 1;
        din = 8'hAA;

        #1;

        if (dout !== 8'h40) begin
            $display("FAIL: Full FIFO simultaneous read data");
            errors = errors + 1;
        end

        @(negedge clk);

        wr_en = 0;
        rd_en = 0;
        din = 0;

        #1;

        if (count == 16 && full && dout == 8'h41)
            $display("PASS: Full FIFO simultaneous read/write");
        else begin
            $display("FAIL: Full FIFO simultaneous read/write");
            errors = errors + 1;
        end

        // ----------------------------------------------------
        // TEST 6: CHECK FIFO DATA ORDER
        // ----------------------------------------------------

        for (i = 1; i < 16; i = i + 1)
            read_byte_check(8'h40 + i);

        read_byte_check(8'hAA);

        #1;

        if (empty && count == 0)
            $display("PASS: FIFO data ordering");
        else begin
            $display("FAIL: FIFO data ordering");
            errors = errors + 1;
        end

        // ----------------------------------------------------
        // TEST 7: POINTER WRAP-AROUND
        // ----------------------------------------------------

        for (i = 0; i < 16; i = i + 1)
            write_byte(8'hB0 + i);

        if (full && count == 16)
            $display("PASS: Write pointer wrap-around");
        else begin
            $display("FAIL: Write pointer wrap-around");
            errors = errors + 1;
        end

        for (i = 0; i < 16; i = i + 1)
            read_byte_check(8'hB0 + i);

        #1;

        if (empty && count == 0)
            $display("PASS: Read pointer wrap-around");
        else begin
            $display("FAIL: Read pointer wrap-around");
            errors = errors + 1;
        end

        // ----------------------------------------------------
        // TEST 8: RESET DURING STORED DATA
        // ----------------------------------------------------

        write_byte(8'h12);
        write_byte(8'h34);

        @(negedge clk);

        rst_n = 0;

        #1;

        if (empty && count == 0 && !full)
            $display("PASS: Reset during stored data");
        else begin
            $display("FAIL: Reset during stored data");
            errors = errors + 1;
        end

        wr_en = 0;
        rd_en = 0;
        din = 0;

        @(negedge clk);

        rst_n = 1;

        // ----------------------------------------------------
        // FINAL RESULTS
        // ----------------------------------------------------

        $display("================================");

        if (errors == 0)
            $display("ALL FIFO STRESS TESTS PASSED");
        else
            $display("FIFO STRESS TESTS FAILED: %0d", errors);

        $display("================================");

        $finish;

    end

    // Simulation timeout
    initial begin
        #10000;
        $display("ERROR: FIFO STRESS TEST TIMEOUT");
        $finish;
    end

endmodule
