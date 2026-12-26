
`timescale 1ns/1ps

// ============================================================
// PROJECT : SPI MASTER CONTROLLER WITH FIFO BUFFERING
// MODULE  : SYNCHRONOUS FIFO
// PURPOSE : Temporary storage of transmission and reception data
// DATA WIDTH : 8 BITS
// FIFO DEPTH : 16 WORDS
// ============================================================

module sync_fifo #(
    parameter DATA_WIDTH = 8,
    parameter ADDR_WIDTH = 4,
    parameter DEPTH = 16
)(
    input wire clk,
    input wire rst_n,

    input wire wr_en,
    input wire rd_en,

    input wire [DATA_WIDTH-1:0] din,
    output wire [DATA_WIDTH-1:0] dout,

    output wire full,
    output wire empty,

    output reg [ADDR_WIDTH:0] count
);

    // FIFO memory
    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    // Read and write pointers
    reg [ADDR_WIDTH-1:0] wr_ptr;
    reg [ADDR_WIDTH-1:0] rd_ptr;

    // Accepted read and write operations
    wire rd_accept;
    wire wr_accept;

    // FIFO status indicators
    assign full  = (count == DEPTH);
    assign empty = (count == 0);

    // Read operation is permitted only when FIFO is not empty
    assign rd_accept = rd_en && !empty;

    // Write operation is permitted when space is available
    // Simultaneous read and write are allowed when FIFO is full
    assign wr_accept = wr_en && (!full || rd_accept);

    // Combinational FIFO data output
    assign dout = mem[rd_ptr];

    // FIFO sequential logic
    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin
            wr_ptr <= 0;
            rd_ptr <= 0;
            count  <= 0;
        end

        else begin

            // Write operation
            if (wr_accept) begin
                mem[wr_ptr] <= din;

                if (wr_ptr == DEPTH-1)
                    wr_ptr <= 0;
                else
                    wr_ptr <= wr_ptr + 1'b1;
            end

            // Read operation
            if (rd_accept) begin

                if (rd_ptr == DEPTH-1)
                    rd_ptr <= 0;
                else
                    rd_ptr <= rd_ptr + 1'b1;

            end

            // FIFO occupancy update
            case ({wr_accept, rd_accept})

                2'b10: count <= count + 1'b1;

                2'b01: count <= count - 1'b1;

                2'b11: count <= count;

                default: count <= count;

            endcase

        end

    end

endmodule
