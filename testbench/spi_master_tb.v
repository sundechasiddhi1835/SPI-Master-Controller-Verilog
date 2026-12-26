
`timescale 1ns/1ps

// ============================================================
// PROJECT : SPI MASTER CONTROLLER WITH FIFO BUFFERING
// MODULE  : SPI MASTER TESTBENCH
// PURPOSE : Independent SPI Slave Functional Verification
// TESTS   : SPI MODES 0, 1, 2 AND 3
// ============================================================

module spi_master_tb;

    reg clk;
    reg rst_n;

    // Master TX FIFO interface
    reg tx_wr_en;
    reg [7:0] tx_data_in;
    wire tx_full;
    wire tx_empty;

    // Master RX FIFO interface
    reg rx_rd_en;
    wire [7:0] rx_data_out;
    wire rx_full;
    wire rx_empty;

    // SPI configuration
    reg start;
    reg [1:0] spi_mode;
    reg [15:0] clk_divider;

    // SPI interface
    wire mosi;
    reg miso;
    wire sclk;
    wire cs_n;

    // Controller status
    wire busy;
    wire done;
    wire ready;

    // Independent SPI Slave registers
    reg [7:0] slave_tx_data;
    reg [7:0] slave_rx_data;
    integer slave_bit_count;

    integer errors;

    // ========================================================
    // CLOCK GENERATION
    // 10 ns clock period
    // ========================================================

    initial clk = 0;
    always #5 clk = ~clk;

    // ========================================================
    // SPI MASTER INSTANTIATION
    // ========================================================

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

    // ========================================================
    // INDEPENDENT SPI SLAVE MODEL
    //
    // The Slave independently:
    // 1. Receives MOSI data.
    // 2. Transmits its own MISO response.
    // 3. Supports all four SPI modes.
    // ========================================================

    initial begin

        miso = 0;
        slave_tx_data = 0;
        slave_rx_data = 0;
        slave_bit_count = 0;

    end

    // Slave selects and prepares response
    always @(negedge cs_n) begin

        slave_rx_data = 8'h00;
        slave_bit_count = 0;

        // CPHA 0: First response bit is ready
        // before the first leading clock edge.
        if (spi_mode[0] == 0)
            miso = slave_tx_data[7];

        // CPHA 1: First response bit is provided
        // on the first leading clock edge.
        else
            miso = 1'b0;

    end

    // Slave responds to SPI clock transitions
    always @(sclk) begin

        // Allow master nonblocking signal updates
        // to settle before the Slave observes them.
        #1;

        // Include the final clock transition,
        // when CS is released and DONE is asserted.
        if ((!cs_n) || done) begin

            // LEADING EDGE
            if (sclk != spi_mode[1]) begin

                if (spi_mode[0] == 0) begin

                    // CPHA 0:
                    // Slave captures MOSI on leading edge.
                    slave_rx_data = {
                        slave_rx_data[6:0],
                        mosi
                    };

                    slave_bit_count = slave_bit_count + 1;

                end

                else begin

                    // CPHA 1:
                    // Slave presents its next MISO bit.
                    if (slave_bit_count < 8)
                        miso = slave_tx_data[7-slave_bit_count];

                end

            end

            // TRAILING EDGE
            else begin

                if (spi_mode[0] == 0) begin

                    // CPHA 0:
                    // Slave prepares the next MISO bit.
                    if (slave_bit_count < 8)
                        miso = slave_tx_data[7-slave_bit_count];

                end

                else begin

                    // CPHA 1:
                    // Slave captures MOSI on trailing edge.
                    slave_rx_data = {
                        slave_rx_data[6:0],
                        mosi
                    };

                    slave_bit_count = slave_bit_count + 1;

                end

            end

        end

    end

    // ========================================================
    // SPI TRANSACTION VERIFICATION TASK
    // ========================================================

    task spi_transfer_check;

        input [7:0] master_data;
        input [7:0] slave_response;
        input [1:0] mode_value;

        begin

            $display("--------------------------------");
            $display("Testing SPI Mode %0d", mode_value);

            // Configure next transaction
            @(negedge clk);

            spi_mode = mode_value;
            slave_tx_data = slave_response;

            tx_data_in = master_data;
            tx_wr_en = 1'b1;

            // Complete FIFO write
            @(negedge clk);

            tx_wr_en = 1'b0;
            tx_data_in = 0;

            // Wait until the Master is ready
            wait (ready == 1'b1);

            // Start SPI transfer
            @(negedge clk);

            start = 1'b1;

            @(negedge clk);

            start = 1'b0;

            // Wait for transfer completion
            wait (done == 1'b1);

            // Wait for RX FIFO write operation
            @(posedge clk);

            #2;

            // Verify controller status
            if (busy !== 1'b0) begin

                $display("ERROR: Controller busy after transfer");

                errors = errors + 1;

            end

            else
                $display("PASS: Controller completion");

            // Verify chip select
            if (cs_n !== 1'b1) begin

                $display("ERROR: Chip select not released");

                errors = errors + 1;

            end

            else
                $display("PASS: Chip select release");

            // Verify idle clock polarity
            if (sclk !== mode_value[1]) begin

                $display("ERROR: Incorrect SCLK idle polarity");

                errors = errors + 1;

            end

            // Verify Slave received all eight bits
            if (slave_bit_count != 8) begin

                $display(
                    "ERROR: Slave received %0d bits",
                    slave_bit_count
                );

                errors = errors + 1;

            end

            // Verify transmitted data at Slave
            if (slave_rx_data !== master_data) begin

                $display(
                    "ERROR: MOSI TX=%h Slave RX=%h",
                    master_data,
                    slave_rx_data
                );

                errors = errors + 1;

            end

            else begin

                $display(
                    "PASS: Slave received MOSI data %h",
                    slave_rx_data
                );

            end

            // Verify RX FIFO contains Slave response
            if (rx_empty !== 1'b0) begin

                $display("ERROR: RX FIFO is empty");

                errors = errors + 1;

            end

            else if (rx_data_out !== slave_response) begin

                $display(
                    "ERROR: Expected MISO response %h, Got %h",
                    slave_response,
                    rx_data_out
                );

                errors = errors + 1;

            end

            else begin

                $display(
                    "PASS: Master received MISO data %h",
                    rx_data_out
                );

            end

            // Read and remove received byte
            @(negedge clk);

            rx_rd_en = 1'b1;

            @(negedge clk);

            rx_rd_en = 1'b0;

            #1;

            // Verify RX FIFO is empty after reading
            if (rx_empty !== 1'b1) begin

                $display("ERROR: RX FIFO read verification");

                errors = errors + 1;

            end

            else begin

                $display("PASS: RX FIFO read verification");

            end

        end

    endtask

    // ========================================================
    // MAIN TEST SEQUENCE
    // ========================================================

    initial begin

        errors = 0;

        rst_n = 0;

        tx_wr_en = 0;
        tx_data_in = 0;

        rx_rd_en = 0;

        start = 0;

        spi_mode = 0;
        clk_divider = 2;

        miso = 0;

        // Generate waveform file
        $dumpfile("simulation/spi_master_tb.vcd");
        $dumpvars(0, spi_master_tb);

        $display("================================");
        $display("SPI MASTER FUNCTIONAL VERIFICATION");
        $display("INDEPENDENT SPI SLAVE TEST");
        $display("================================");

        // Reset
        repeat (3) @(negedge clk);

        rst_n = 1;

        @(negedge clk);

        if (cs_n == 1'b1 && busy == 1'b0) begin

            $display("PASS: Reset verification");

        end

        else begin

            $display("ERROR: Reset verification");

            errors = errors + 1;

        end

        // MODE 0
        spi_transfer_check(
            8'hA5,
            8'h3C,
            2'b00
        );

        // MODE 1
        spi_transfer_check(
            8'h3C,
            8'hC3,
            2'b01
        );

        // MODE 2
        spi_transfer_check(
            8'h96,
            8'h69,
            2'b10
        );

        // MODE 3
        spi_transfer_check(
            8'h5A,
            8'hA6,
            2'b11
        );

        // Final results
        $display("================================");

        if (errors == 0)

            $display("ALL INDEPENDENT SPI TESTS PASSED");

        else

            $display(
                "SPI VERIFICATION FAILED: %0d ERRORS",
                errors
            );

        $display("================================");

        $finish;

    end

    // Simulation timeout
    initial begin

        #50000;

        $display("ERROR: SIMULATION TIMEOUT");

        $finish;

    end

endmodule
