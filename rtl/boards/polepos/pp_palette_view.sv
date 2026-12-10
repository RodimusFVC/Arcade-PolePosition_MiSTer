//  Based on MAME polepos_v.cpp (Ernesto Corvi, Juergen Buchmueller, Alex Pasadyn, Aaron Giles, Nicola Salmoria, BSD-3-Clause)
//  Copyright (C) 2026 Rodimus

`default_nettype none

module pp_palette_view
(
    input  wire        clk,

    // view colour lookup PROM (dispatcher ROM block, one clock read)
    output wire [7:0]  lut_addr,
    input  wire [3:0]  lut_data,
    // colour PROMs {R, G, B} (dispatcher ROM block, one clock read)
    output wire [7:0]  rgb_addr,
    input  wire [11:0] rgb_data,

    input  wire [5:0]  color,
    input  wire [1:0]  pixel,

    output wire [7:0]  r,
    output wire [7:0]  g,
    output wire [7:0]  b
);
    // stage 1: lookup PROM read; stage 2: colour PROM read
    assign lut_addr = {color, pixel};
    assign rgb_addr = {4'h0, lut_data};

    function [7:0] dac(input [3:0] n);
        dac = (n[0] ? 8'h0e : 8'h00) + (n[1] ? 8'h1f : 8'h00)
            + (n[2] ? 8'h43 : 8'h00) + (n[3] ? 8'h8f : 8'h00);
    endfunction

    assign r = dac(rgb_data[11:8]);
    assign g = dac(rgb_data[7:4]);
    assign b = dac(rgb_data[3:0]);

endmodule

`default_nettype wire
