//  Based on MAME polepos.cpp (Ernesto Corvi, Juergen Buchmueller, Alex Pasadyn, Aaron Giles, Nicola Salmoria, BSD-3-Clause)
//  Copyright (C) 2026 Rodimus
//
//  Pole Position raster: 6.144 MHz pixel clock (ce), 384 x 264, 256 x 224 visible.
//  hpos counts 128-511 (the board's H counter: bit 8 high = the 256 visible pixels 256-511), vpos 0-263.
//  Blanking: H 128-255, V 240-15 (visible lines 16-239). HSync 29 pixels from hpos 177 + h_offset; VSync 7 lines from
//  line 260 + v_offset, wrapped at 263 (an offset that pushes it past line 262 continues at line 0).
//  All outputs registered on ce.
`default_nettype none

module pp_video_timing
(
    input  wire              clk,
    input  wire              ce,
    input  wire signed [5:0] h_offset,
    input  wire signed [3:0] v_offset,
    output logic       [8:0] hpos = 9'd0,
    output logic       [8:0] vpos = 9'd15,
    output logic             hsync = 1'b1,
    output logic             vsync = 1'b0,
    output logic             hblank = 1'b0,
    output logic             vblank = 1'b0
);

    // sync edges (constant while the OSD offsets are)
    wire [8:0] hs_on  = 9'd177 + {{3{h_offset[5]}}, h_offset};
    wire [8:0] hs_off = hs_on + 9'd29;
    wire [9:0] vs_on0  = 10'd260 + {{6{v_offset[3]}}, v_offset};
    wire [9:0] vs_off0 = 10'd267 + {{6{v_offset[3]}}, v_offset};
    wire [8:0] vs_on  = (vs_on0  >= 10'd263) ? 9'(vs_on0  - 10'd263) : vs_on0[8:0];
    wire [8:0] vs_off = (vs_off0 >= 10'd263) ? 9'(vs_off0 - 10'd263) : vs_off0[8:0];

    always_ff @(posedge clk) if (ce) begin
        if (hpos == 9'd511) begin
            hpos <= 9'd128;
            vpos <= (vpos == 9'd263) ? 9'd0 : vpos + 9'd1;
        end
        else hpos <= hpos + 9'd1;

        if (hpos == hs_on)       hsync <= 1'b1;
        else if (hpos == hs_off) hsync <= 1'b0;

        if (vpos == vs_on)       vsync <= 1'b1;
        else if (vpos == vs_off) vsync <= 1'b0;

        if (hpos == 9'd128)      hblank <= 1'b1;
        else if (hpos == 9'd256) hblank <= 1'b0;

        if (vpos == 9'd240)      vblank <= 1'b1;
        else if (vpos == 9'd16)  vblank <= 1'b0;
    end

endmodule

`default_nettype wire
