//  Based on MAME polepos_v.cpp (Ernesto Corvi, Juergen Buchmueller, Alex Pasadyn, Aaron Giles, Nicola Salmoria, BSD-3-Clause)
//  Copyright (C) 2026 Rodimus

`default_nettype none

module pp_sprite_gen
(
    input  wire        clk,
    input  wire        ce,
    input  wire [8:0]  hpos,
    input  wire [8:0]  vpos,
    input  wire [8:0]  ynext,

    output wire [10:0] scan_sprite_addr,
    input  wire [15:0] scan_sprite_dout,

    output reg  [11:0] scalelut_addr,
    input  wire [7:0]  scalelut_data,

    output reg  [16:0] sprgfx_addr,
    input  wire [7:0]  sprgfx_data,

    // sprite colour lookup PROM (dispatcher ROM block, one clock read): transparent pen test
    output wire [9:0]  lut_addr,
    input  wire [3:0]  lut_data,

    // line buffer, two RAM-pool blocks: [0] = bits 7-0, [1] = bits 11-8; port A = clear / write, port B = scan-out
    output ram_pool_pkg::pram_i_t [1:0] lb_i,
    input  ram_pool_pkg::pram_o_t [1:0] lb_o,

    output wire [3:0]  sprite_pen,
    output wire [5:0]  sprite_color,
    output wire        sprite_bank,
    output wire        sprite_active
);
    localparam [3:0] S_IDLE=0, S_CLR=1, S_A0=2, S_A1=3, S_A2=4, S_A3=5,
                     S_CALC=6, S_CALC2=13, S_SCALE=7, S_DSET=8, S_FLO=9,
                     S_FHI=10, S_PIX=11, S_DONE=12,
                     S_A4=14,
                     S_FLOW=15;
    reg [3:0]  st;
    reg [8:0]  ygen, ygen_prev;
    reg        gbank;
    reg [8:0]  clr_i;
    reg [1:0]  attr_sel;

    reg [5:0]  spr;
    reg [15:0] p0w, p1w, s0w, s1w;
    reg [9:0]  sx;
    reg [9:0]  sy;
    reg [5:0]  sizex, sizey;
    reg [6:0]  code;
    reg        flipx, big, bank;
    reg [5:0]  color;
    reg [4:0]  dy;
    reg [9:0]  xx;
    reg [6:0]  siz, offs, xcnt;
    reg [7:0]  byte_lo;

    assign scan_sprite_addr =
        (attr_sel==2'd0) ? (11'h380 + {3'd0, spr, 1'b0})           :
        (attr_sel==2'd1) ? (11'h380 + {3'd0, spr, 1'b0} + 11'd1)   :
        (attr_sel==2'd2) ? (11'h780 + {3'd0, spr, 1'b0})           :
                           (11'h780 + {3'd0, spr, 1'b0} + 11'd1);

    wire [9:0] yin = ({1'b0, ygen} - sy) & 10'h1ff;
    wire       on_v = (ygen >= 9'h10) && (ygen < 9'hf0);
    wire       covered = on_v && (yin <= {4'd0, sizey});

    wire [4:0] offsxor = flipx ? (big ? 5'h1f : 5'h0f) : 5'h00;
    wire [4:0] col     = offs[5:1] ^ offsxor;
    wire [1:0] cq      = col[1:0];
    wire [16:0] blo_small = {code, 6'd0} + {8'd0, dy, 2'd0} + {14'd0, col[4:2]};
    wire [16:0] blo_big   = 17'h04000 + {code, 8'd0} + {6'd0, dy, 3'd0} + {14'd0, col[4:2]};
    wire [16:0] byte_lo_a = big ? blo_big : blo_small;
    wire [16:0] hi_off    = big ? 17'h08000 : 17'h02000;
    wire p0b = byte_lo    [3'd7 - {1'b0, cq}];
    wire p1b = byte_lo    [3'd3 - {1'b0, cq}];
    wire p2b = sprgfx_data[3'd7 - {1'b0, cq}];
    wire p3b = sprgfx_data[3'd3 - {1'b0, cq}];
    wire [3:0] pen = {p0b, p1b, p2b, p3b};
    // S_PIX reads the lookup PROM at {color, pen}; the pixel waits one clock in pend_* for the answer and is
    // written then, if opaque (S_PIX states are four clocks apart, so pending writes never overlap)
    assign lut_addr = {color, pen};
    reg         pend;
    reg  [8:0]  pend_a;
    reg  [11:0] pend_d;
    wire        lb_pix = pend && (lut_data != 4'hF);

    wire [7:0] siz_sum = {1'b0, siz} + 8'd1 + {2'd0, sizex};
    wire       siz_carry = siz_sum[6];

    always @(posedge clk) begin
        pend <= 1'b0;
        case (st)
        S_IDLE: ;
        S_CLR: if (!lb_pix) begin   // a pending pixel owns the write port this clock: the clear waits one
            clr_i <= clr_i + 9'd1;
            if (clr_i[7:0] == 8'hff) begin spr <= 6'd0; attr_sel <= 2'd0; st <= S_A0; end
        end
        S_A0: begin                          attr_sel <= 2'd1; st <= S_A1; end
        S_A1: begin p0w <= scan_sprite_dout; attr_sel <= 2'd2; st <= S_A2; end
        S_A2: begin p1w <= scan_sprite_dout; attr_sel <= 2'd3; st <= S_A3; end
        S_A3: begin s0w <= scan_sprite_dout;                   st <= S_A4; end
        S_A4: begin s1w <= scan_sprite_dout;                   st <= S_CALC; end
        S_CALC: begin
            sx    <= p1w[9:0] - 10'h40 + 10'd4;
            sy    <= 10'd513 - {1'b0, p0w[8:0]};
            sizex <= s1w[13:8];
            sizey <= s0w[13:8];
            code  <= s0w[6:0];
            flipx <= s0w[7];
            big   <= s0w[15];
            color <= s1w[5:0];
            st    <= S_CALC2;
        end
        S_CALC2: begin
            bank <= (sy >= 10'd128);
            scalelut_addr <= {yin[5:0], sizey};
            st <= covered ? S_SCALE : S_DONE;
        end
        S_SCALE: st <= S_DSET;
        S_DSET: begin
            dy   <= big ? scalelut_data[4:0] : {1'b0, scalelut_data[4:1]};
            xx   <= sx;
            siz  <= 7'd0;
            offs <= 7'd0;
            xcnt <= big ? 7'h40 : 7'h20;
            st   <= S_FLO;
        end
        S_FLO:  begin sprgfx_addr <= byte_lo_a;             st <= S_FLOW; end
        S_FLOW: begin sprgfx_addr <= byte_lo_a + hi_off;    st <= S_FHI;  end
        S_FHI:  begin byte_lo    <= sprgfx_data;            st <= S_PIX;  end
        S_PIX: begin
            pend   <= (xx < 10'h100);
            pend_a <= {gbank, xx[7:0]};
            pend_d <= {1'b1, bank, color, pen};
            offs <= offs + 7'd1;
            siz  <= siz_sum[5:0];
            if (siz_carry) xx <= (xx + 10'd1) & 10'h3ff;
            xcnt <= xcnt - 7'd1;
            st   <= (xcnt == 7'd1) ? S_DONE : S_FLO;
        end
        S_DONE: begin
            if (spr == 6'd63) st <= S_IDLE;
            else begin spr <= spr + 6'd1; attr_sel <= 2'd0; st <= S_A0; end
        end
        default: st <= S_IDLE;
        endcase

        if (vpos != ygen_prev) begin
            ygen  <= ynext;
            gbank <= ~vpos[0];
            clr_i <= 9'd0;
            st    <= S_CLR;
        end
        ygen_prev <= vpos;
    end

    // line buffer write: a pending opaque pixel at pend_a, else S_CLR clears {gbank, clr_i}
    wire        lb_clr = (st == S_CLR) && !lb_pix;
    wire [8:0]  lb_wa  = lb_pix ? pend_a : {gbank, clr_i[7:0]};
    wire [11:0] lb_wd  = lb_pix ? pend_d : 12'd0;

    wire        disp_bank = vpos[0];
    wire [8:0]  lb_ra = {disp_bank, hpos[7:0]};

    assign lb_i[0] = '{a_addr: {7'd0, lb_wa}, a_d: lb_wd[7:0], a_we: lb_clr | lb_pix,
                       b_addr: {7'd0, lb_ra}, b_d: 8'd0, b_we: 1'b0};
    assign lb_i[1] = '{a_addr: {7'd0, lb_wa}, a_d: {4'd0, lb_wd[11:8]}, a_we: lb_clr | lb_pix,
                       b_addr: {7'd0, lb_ra}, b_d: 8'd0, b_we: 1'b0};

    wire [11:0] oent = {lb_o[1].b_q[3:0], lb_o[0].b_q};
    assign sprite_active = oent[11];
    assign sprite_bank   = oent[10];
    assign sprite_color  = oent[9:4];
    assign sprite_pen    = oent[3:0];

endmodule

`default_nettype wire
