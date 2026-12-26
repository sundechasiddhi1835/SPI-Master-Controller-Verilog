
`timescale 1ns/1ps

// ============================================================
// PROJECT : SPI MASTER CONTROLLER WITH FIFO BUFFERING
// MODULE  : FIFO TESTBENCH
// PURPOSE : Functional verification of synchronous FIFO
// ============================================================

module sync_fifo_tb;

    parameter DATA_WIDTH = 8;
    parameter ADDR_WIDTH = 4;
    parameter DEPTH = 16;

    reg clk;
    reg rst_n;
    reg wr_en;
    reg rd_en;
    reg [DATA_WIDTH-1:0] din;

    wire [DATA_WIDTH-1:0] dout;
    wire full;
    wire empty;
    wire [ADDR_WIDTH:0] count;

    integer errors;
    integer i;

    // Clock generation: 10 ns period
    initial clk = 0;
    always #5 clk = ~clk;

    // FIFO instantiation
    sync_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .DEPTH(DEPTH)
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

    // FIFO write task
    task write_byte;
        input [7:0] data;
        begin
            @(negedge clk);
            wr_en = 1'b1;
            din = data;

            @(negedge clk);
            wr_en = 1'b0;
            din = 0;
        end
    endtask

    // FIFO read and data verification task
    task read_byte_check;
        input [7:0] expected;
        begin
            @(negedge clk);
            rd_en = 1'b1;

            #1;

            if (dout !== expected) begin
                $display("ERROR: Expected %h, Got %h",
                         expected, dout);
                errors = errors + 1;
            end

            @(negedge clk);
            rd_en = 1'b0;
        end
    endtask

    // Main verification sequence
    initial begin

        errors = 0;

        rst_n = 0;
        wr_en = 0;
        rd_en = 0;
        din = 0;

        // Generate waveform file
        $dumpfile("simulation/sync_fifo_tb.vcd");
        $dumpvars(0, sync_fifo_tb);

        $display("--------------------------------");
        $display("FIFO FUNCTIONAL VERIFICATION");
        $display("--------------------------------");

        // Reset verification
        repeat (2) @(posedge clk);

        @(negedge clk);
        rst_n = 1;

        #1;

        if (empty && !full && count == 0)
            $display("PASS: Reset verification");
        else begin
            $display("ERROR: Reset verification");
            errors = errors + 1;
        end

        // Write 16 data values
        for (i = 0; i < DEPTH; i = i + 1)
            write_byte(i);

        #1;

        if (full && !empty && count == DEPTH)
            $display("PASS: FIFO full condition");
        else begin
            $display("ERROR: FIFO full condition");
            errors = errors + 1;
        end

        // Attempt writing when FIFO is full
        write_byte(8'hEE);

        #1;

        if (full && count == DEPTH)
            $display("PASS: Overflow protection");
        else begin
            $display("ERROR: Overflow protection");
            errors = errors + 1;
        end

        // Read and verify all 16 data values
        for (i = 0; i < DEPTH; i = i + 1)
            read_byte_check(i);

        #1;

        if (empty && count == 0)
            $display("PASS: FIFO empty condition");
        else begin
            $display("ERROR: FIFO empty condition");
            errors = errors + 1;
        end

        // Test simultaneous read and write
        write_byte(8'h11);
        write_byte(8'h22);

        @(negedge clk);
        wr_en = 1;
        rd_en = 1;
        din = 8'h33;

        #1;

        if (dout !== 8'h11) begin
            $display("ERROR: Simultaneous operation read data");
            errors = errors + 1;
        end

        @(negedge clk);
        wr_en = 0;
        rd_en = 0;
        din = 0;

        #1;

        if (count == 2 && dout == 8'h22)
            $display("PASS: Simultaneous read/write");
        else begin
            $display("ERROR: Simultaneous read/write");
            errors = errors + 1;
        end

        // Verify remaining data
        read_byte_check(8'h22);
        read_byte_check(8'h33);

        #1;

        if (empty && count == 0)
            $display("PASS: Final FIFO empty condition");
        else begin
            $display("ERROR: Final FIFO empty condition");
            errors = errors + 1;
        end

        // Final verification result
        $display("--------------------------------");

        if (errors == 0)
            $display("ALL FIFO TESTS PASSED");
        else
            $display("FIFO TESTS FAILED: %0d errors", errors);

        $display("--------------------------------");

        $finish;

    end

endmodule
