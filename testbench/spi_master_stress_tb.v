
`timescale 1ns/1ps

module spi_master_stress_tb;

    reg clk, rst_n;
    reg tx_wr_en, rx_rd_en;
    reg [7:0] tx_data_in;
    wire [7:0] rx_data_out;
    wire tx_full, tx_empty, rx_full, rx_empty;

    reg start;
    reg [1:0] spi_mode;
    reg [15:0] clk_divider;

    wire mosi, sclk, cs_n;
    reg miso;
    wire busy, done, ready;

    reg [7:0] slave_tx_data;
    reg [7:0] slave_rx_data;
    integer slave_bit_count;
    integer errors;
    integer wait_count;

    initial clk = 0;
    always #5 clk = ~clk;

    spi_master DUT (
        .clk(clk),
        .rst_n(rst_n),
        .tx_wr_en(tx_wr_en),
        .tx_data_in(tx_data_in),
        .tx_full(tx_full),
        .tx_empty(tx_empty),
        .rx_rd_en(rx_rd_en),
        .rx_data_out(rx_data_out),
        .rx_full(rx_full),
        .rx_empty(rx_empty),
        .start(start),
        .spi_mode(spi_mode),
        .clk_divider(clk_divider),
        .miso(miso),
        .mosi(mosi),
        .sclk(sclk),
        .cs_n(cs_n),
        .busy(busy),
        .done(done),
        .ready(ready)
    );

    // Independent SPI Slave model

    initial begin
        miso = 0;
        slave_tx_data = 0;
        slave_rx_data = 0;
        slave_bit_count = 0;
    end

    always @(negedge cs_n) begin
        slave_rx_data = 0;
        slave_bit_count = 0;

        if (spi_mode[0] == 0)
            miso = slave_tx_data[7];
        else
            miso = 0;
    end

    always @(sclk) begin
        #1;

        if ((!cs_n) || done) begin

            // Leading edge
            if (sclk != spi_mode[1]) begin

                if (spi_mode[0] == 0) begin
                    slave_rx_data = {
                        slave_rx_data[6:0], mosi
                    };
                    slave_bit_count = slave_bit_count + 1;
                end
                else begin
                    if (slave_bit_count < 8)
                        miso = slave_tx_data[7-slave_bit_count];
                end

            end

            // Trailing edge
            else begin

                if (spi_mode[0] == 0) begin
                    if (slave_bit_count < 8)
                        miso = slave_tx_data[7-slave_bit_count];
                end
                else begin
                    slave_rx_data = {
                        slave_rx_data[6:0], mosi
                    };
                    slave_bit_count = slave_bit_count + 1;
                end

            end
        end
    end

    // Transfer and verification task

    task run_transfer;
        input [7:0] master_data;
        input [7:0] slave_response;
        input [1:0] mode_value;
        input [15:0] divider_value;

        begin
            $display("--------------------------------");
            $display("Mode=%0d Divider=%0d",
                     mode_value, divider_value);

            @(negedge clk);
            spi_mode = mode_value;
            clk_divider = divider_value;
            slave_tx_data = slave_response;

            tx_data_in = master_data;
            tx_wr_en = 1;

            @(negedge clk);
            tx_wr_en = 0;
            tx_data_in = 0;

            wait_count = 0;
            while ((ready !== 1'b1) && (wait_count < 100)) begin
                @(negedge clk);
                wait_count = wait_count + 1;
            end

            if (ready !== 1'b1) begin
                $display("ERROR: Controller did not become ready");
                errors = errors + 1;
            end
            else begin

                start = 1;
                @(negedge clk);
                start = 0;

                wait_count = 0;
                while ((done !== 1'b1) && (wait_count < 2000)) begin
                    @(negedge clk);
                    wait_count = wait_count + 1;
                end

                if (done !== 1'b1) begin
                    $display("ERROR: Transfer timeout");
                    errors = errors + 1;
                end
                else begin

                    // Allow registered RX FIFO write to complete
                    @(posedge clk);
                    #2;

                    if (busy !== 0 || cs_n !== 1) begin
                        $display("ERROR: Controller completion");
                        errors = errors + 1;
                    end
                    else
                        $display("PASS: Controller completion");

                    if (sclk !== mode_value[1]) begin
                        $display("ERROR: Incorrect idle SCLK");
                        errors = errors + 1;
                    end
                    else
                        $display("PASS: Idle clock polarity");

                    if (slave_bit_count != 8) begin
                        $display("ERROR: Slave received %0d bits",
                                 slave_bit_count);
                        errors = errors + 1;
                    end
                    else if (slave_rx_data !== master_data) begin
                        $display("ERROR: MOSI data mismatch");
                        errors = errors + 1;
                    end
                    else
                        $display("PASS: Slave received %h",
                                 slave_rx_data);

                    if (rx_empty !== 0) begin
                        $display("ERROR: RX FIFO empty");
                        errors = errors + 1;
                    end
                    else if (rx_data_out !== slave_response) begin
                        $display("ERROR: Expected %h, received %h",
                                 slave_response, rx_data_out);
                        errors = errors + 1;
                    end
                    else
                        $display("PASS: Master received %h",
                                 rx_data_out);

                    @(negedge clk);
                    rx_rd_en = 1;

                    @(negedge clk);
                    rx_rd_en = 0;

                    #1;

                    if (rx_empty !== 1) begin
                        $display("ERROR: RX FIFO read failed");
                        errors = errors + 1;
                    end
                    else
                        $display("PASS: RX FIFO read");
                end
            end
        end
    endtask

    // Main stress sequence

    initial begin

        errors = 0;
        rst_n = 0;
        tx_wr_en = 0;
        rx_rd_en = 0;
        tx_data_in = 0;
        start = 0;
        spi_mode = 0;
        clk_divider = 2;
        slave_tx_data = 0;

        $dumpfile("simulation/spi_master_stress_tb.vcd");
        $dumpvars(0, spi_master_stress_tb);

        $display("======================================");
        $display("SPI MASTER STRESS VERIFICATION");
        $display("======================================");

        repeat (3) @(negedge clk);
        rst_n = 1;
        @(negedge clk);

        if (cs_n == 1 && busy == 0)
            $display("PASS: Initial reset");
        else begin
            $display("ERROR: Initial reset");
            errors = errors + 1;
        end

        // Different modes and clock dividers

        run_transfer(8'hA5, 8'h3C, 2'b00, 16'd1);
        run_transfer(8'h3C, 8'hC3, 2'b01, 16'd2);
        run_transfer(8'h96, 8'h69, 2'b10, 16'd4);
        run_transfer(8'h5A, 8'hA6, 2'b11, 16'd3);

        // Consecutive transactions

        $display("CONSECUTIVE TRANSFER TESTS");

        run_transfer(8'h12, 8'h21, 2'b00, 16'd2);
        run_transfer(8'h34, 8'h43, 2'b00, 16'd2);
        run_transfer(8'h56, 8'h65, 2'b00, 16'd2);

        // Reset during an active transaction

        $display("--------------------------------");
        $display("RESET DURING ACTIVE TRANSFER");

        @(negedge clk);
        spi_mode = 2'b11;
        clk_divider = 16'd4;
        slave_tx_data = 8'h7B;
        tx_data_in = 8'hB7;
        tx_wr_en = 1;

        @(negedge clk);
        tx_wr_en = 0;
        tx_data_in = 0;

        wait (ready == 1'b1);

        @(negedge clk);
        start = 1;

        @(negedge clk);
        start = 0;

        wait_count = 0;
        while ((slave_bit_count < 2) && (wait_count < 1000)) begin
            @(negedge clk);
            wait_count = wait_count + 1;
        end

        if (slave_bit_count >= 2 && busy == 1) begin

            @(negedge clk);
            rst_n = 0;

            repeat (3) @(negedge clk);

            if (busy == 0 && cs_n == 1 && done == 0) begin
                $display("PASS: Reset aborted active transfer");
            end
            else begin
                $display("ERROR: Reset abort verification");
                errors = errors + 1;
            end

            if (rx_empty == 1)
                $display("PASS: RX FIFO reset");
            else begin
                $display("ERROR: RX FIFO reset");
                errors = errors + 1;
            end

            @(negedge clk);
            rst_n = 1;

            repeat (2) @(negedge clk);

            // Verify operation after reset
            run_transfer(8'hB7, 8'h7B, 2'b10, 16'd2);

        end
        else begin
            $display("ERROR: Could not start reset-abort test");
            errors = errors + 1;
        end

        // Final result

        $display("======================================");

        if (errors == 0)
            $display("ALL SPI STRESS TESTS PASSED");
        else
            $display("SPI STRESS TESTS FAILED: %0d ERRORS",
                     errors);

        $display("======================================");

        $finish;
    end

    initial begin
        #200000;
        $display("ERROR: SIMULATION TIMEOUT");
        $finish;
    end

endmodule
