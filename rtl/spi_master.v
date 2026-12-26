
`timescale 1ns/1ps

// ============================================================
// PROJECT : SPI MASTER CONTROLLER WITH FIFO BUFFERING
// MODULE  : SPI MASTER CONTROLLER
// DESCRIPTION:
// Programmable SPI Master supporting:
// SPI Modes 0, 1, 2 and 3
// Configurable clock divider
// 8-bit serial transmission and reception
// TX FIFO and RX FIFO integration
// ============================================================

module spi_master (

    input wire clk,
    input wire rst_n,

    // Transmission FIFO interface
    input wire tx_wr_en,
    input wire [7:0] tx_data_in,
    output wire tx_full,
    output wire tx_empty,

    // Reception FIFO interface
    input wire rx_rd_en,
    output wire [7:0] rx_data_out,
    output wire rx_full,
    output wire rx_empty,

    // SPI configuration
    input wire start,
    input wire [1:0] spi_mode,
    input wire [15:0] clk_divider,

    // SPI external interface
    input wire miso,
    output reg mosi,
    output reg sclk,
    output reg cs_n,

    // Status signals
    output reg busy,
    output reg done,
    output wire ready

);

    // ========================================================
    // TX FIFO SIGNALS
    // ========================================================

    wire [7:0] tx_fifo_dout;
    wire tx_fifo_rd_en;
    wire [4:0] tx_fifo_count;

    // ========================================================
    // RX FIFO SIGNALS
    // ========================================================

    reg rx_fifo_wr_en;
    reg [7:0] rx_fifo_din;
    wire [4:0] rx_fifo_count;

    // ========================================================
    // SPI INTERNAL REGISTERS
    // ========================================================

    reg [7:0] tx_shift;
    reg [7:0] rx_shift;

    reg [2:0] bit_count;

    reg cpol_reg;
    reg cpha_reg;

    reg [15:0] div_count;
    reg [15:0] divider_limit;

    reg last_sampled;

    // ========================================================
    // START CONTROL
    // ========================================================

    // A transfer starts only when:
    // 1. Controller is idle
    // 2. TX FIFO contains data
    // 3. RX FIFO has available space
    // 4. Previous RX FIFO write is completed

    assign ready = !busy &&
                   !tx_empty &&
                   !rx_full &&
                   !rx_fifo_wr_en;

    assign tx_fifo_rd_en = start && ready;

    // ========================================================
    // TRANSMISSION FIFO
    // ========================================================

    sync_fifo #(
        .DATA_WIDTH(8),
        .ADDR_WIDTH(4),
        .DEPTH(16)
    ) TX_FIFO (

        .clk(clk),
        .rst_n(rst_n),

        .wr_en(tx_wr_en),
        .rd_en(tx_fifo_rd_en),

        .din(tx_data_in),
        .dout(tx_fifo_dout),

        .full(tx_full),
        .empty(tx_empty),

        .count(tx_fifo_count)

    );

    // ========================================================
    // RECEPTION FIFO
    // ========================================================

    sync_fifo #(
        .DATA_WIDTH(8),
        .ADDR_WIDTH(4),
        .DEPTH(16)
    ) RX_FIFO (

        .clk(clk),
        .rst_n(rst_n),

        .wr_en(rx_fifo_wr_en),
        .rd_en(rx_rd_en),

        .din(rx_fifo_din),
        .dout(rx_data_out),

        .full(rx_full),
        .empty(rx_empty),

        .count(rx_fifo_count)

    );

    // ========================================================
    // SPI MASTER CONTROL LOGIC
    // ========================================================

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            tx_shift <= 0;
            rx_shift <= 0;

            bit_count <= 0;

            cpol_reg <= 0;
            cpha_reg <= 0;

            div_count <= 0;
            divider_limit <= 0;

            last_sampled <= 0;

            mosi <= 0;
            sclk <= 0;
            cs_n <= 1;

            busy <= 0;
            done <= 0;

            rx_fifo_wr_en <= 0;
            rx_fifo_din <= 0;

        end

        else begin

            // Default pulse signals
            done <= 0;
            rx_fifo_wr_en <= 0;

            // =================================================
            // IDLE STATE
            // =================================================

            if (!busy) begin

                sclk <= spi_mode[1];
                cs_n <= 1;

                if (tx_fifo_rd_en) begin

                    busy <= 1;
                    cs_n <= 0;

                    cpol_reg <= spi_mode[1];
                    cpha_reg <= spi_mode[0];

                    // Load transmission data
                    tx_shift <= tx_fifo_dout;

                    // Clear reception register
                    rx_shift <= 0;

                    bit_count <= 0;
                    last_sampled <= 0;

                    div_count <= 0;

                    // Divider value represents system
                    // clock cycles between SPI transitions.
                    divider_limit <=
                        (clk_divider == 0) ?
                        16'd0 : clk_divider - 1'b1;

                    // CPHA = 0 requires first bit to be
                    // available before the leading edge.
                    if (spi_mode[0] == 0)
                        mosi <= tx_fifo_dout[7];
                    else
                        mosi <= 0;

                end

            end

            // =================================================
            // ACTIVE TRANSFER STATE
            // =================================================

            else begin

                if (div_count >= divider_limit) begin

                    div_count <= 0;

                    // Generate SPI clock transition
                    sclk <= ~sclk;

                    // =================================================
                    // LEADING EDGE
                    // =================================================

                    if (sclk == cpol_reg) begin

                        if (cpha_reg == 0) begin

                            // CPHA 0: Sample MISO
                            rx_shift <= {
                                rx_shift[6:0],
                                miso
                            };

                            if (bit_count == 7)
                                last_sampled <= 1;

                            else
                                bit_count <= bit_count + 1'b1;

                        end

                        else begin

                            // CPHA 1: Present MOSI data
                            mosi <= tx_shift[7];

                            tx_shift <= {
                                tx_shift[6:0],
                                1'b0
                            };

                        end

                    end

                    // =================================================
                    // TRAILING EDGE
                    // =================================================

                    else begin

                        if (cpha_reg == 0) begin

                            // CPHA 0: Update MOSI

                            if (last_sampled) begin

                                // Final transfer completion
                                busy <= 0;
                                done <= 1;

                                cs_n <= 1;
                                sclk <= cpol_reg;

                                mosi <= 0;

                                // Store received byte
                                rx_fifo_wr_en <= 1;
                                rx_fifo_din <= rx_shift;

                            end

                            else begin

                                mosi <= tx_shift[6];

                                tx_shift <= {
                                    tx_shift[6:0],
                                    1'b0
                                };

                            end

                        end

                        else begin

                            // CPHA 1: Sample MISO
                            rx_shift <= {
                                rx_shift[6:0],
                                miso
                            };

                            if (bit_count == 7) begin

                                // Final transfer completion
                                busy <= 0;
                                done <= 1;

                                cs_n <= 1;
                                sclk <= cpol_reg;

                                mosi <= 0;

                                // Store final received byte
                                rx_fifo_wr_en <= 1;

                                rx_fifo_din <= {
                                    rx_shift[6:0],
                                    miso
                                };

                            end

                            else begin

                                bit_count <= bit_count + 1'b1;

                            end

                        end

                    end

                end

                else begin

                    div_count <= div_count + 1'b1;

                end

            end

        end

    end

endmodule
