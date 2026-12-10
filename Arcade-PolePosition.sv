//============================================================================
//
//  Pole Position: arcade hardware for MiSTer
//  Copyright (C) 2026 Rodimus
//
//  Top level from the RodimusCoresMaster template (Konami82 / Pac-Man lineage, MikeJ / Sorgelig)
//
//  Permission is hereby granted, free of charge, to any person obtaining a
//  copy of this software and associated documentation files (the "Software"),
//  to deal in the Software without restriction, including without limitation
//  the rights to use, copy, modify, merge, publish, distribute, sublicense,
//  and/or sell copies of the Software, and to permit persons to whom the
//  Software is furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
//  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
//  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
//  FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
//  DEALINGS IN THE SOFTWARE.
//
//============================================================================

module emu
(
    `include "sys/emu_ports.vh"
);

wire        clk_sys;
wire        locked;
wire [127:0] status;
wire  [1:0] buttons;
wire        forced_scandoubler;
wire        direct_video;
wire        video_rotated;
wire [21:0] gamma_bus;
wire [10:0] ps2_key;
wire [24:0] ps2_mouse;
wire        ioctl_download;
wire        ioctl_upload;
wire        ioctl_upload_req;
wire  [7:0] ioctl_din;
wire        ioctl_wr;
wire  [7:0] ioctl_index;
wire [24:0] ioctl_addr;
wire  [7:0] ioctl_dout;
wire [15:0] joystick_0, joystick_1;
wire [15:0] joystick_l_analog_0, joystick_r_analog_0;
wire  [7:0] joystick_lt_analog_0, joystick_rt_analog_0;   // analog triggers 0..255 (pedals)
wire  [8:0] spinner_0;
wire  [7:0] paddle_0;
wire        pause_cpu;
wire        hblank, vblank;
wire [10:0] hs_address;                  // hiscore.v <-> board RAM
wire  [7:0] hs_data_in, hs_data_out;
wire        hs_write_enable, hs_pause;
/* verilator lint_off UNUSED */
wire        hs_configured;
/* verilator lint_on UNUSED */

assign USER_OUT = '1;
assign {UART_RTS, UART_TXD, UART_DTR} = 0;
assign {SD_SCK, SD_MOSI, SD_CS} = 'Z;
assign {SDRAM_DQ, SDRAM_A, SDRAM_BA, SDRAM_CLK, SDRAM_CKE, SDRAM_DQML, SDRAM_DQMH, SDRAM_nWE, SDRAM_nCAS, SDRAM_nRAS, SDRAM_nCS} = 'Z;

assign VGA_F1 = 0;
assign VGA_SCALER = 0;
assign VGA_DISABLE = 0;
assign FB_FORCE_BLANK = 0;
assign HDMI_FREEZE = 0;
assign HDMI_BLACKOUT = 0;
assign HDMI_BOB_DEINT = 0;

assign LED_DISK  = 0;
assign LED_POWER = 0;
assign BUTTONS   = 0;

// Status map (fleet layout): 0 reset, [9:8] aspect, [12] orientation, [18:16] scandoubler fx, [19] pause
// on OSD, [20] dim, [21] hiscore autosave, [22] flip, [24:23] steering, [28:25] sensitivity (bit 28 = fast table),
// [29] steering direction, [30] pedals, [32:31] pedal axis, [33] watchdog off, [34] service mode, [35] palette swatch,
// [42:37] H position, [46:43] V position.
wire [1:0] ar     = status[9:8];
wire       turned = status[12];

// Pole Position's monitor shape: 2880 x 2191 (horizontal) / 2191 x 2880 (turned)
assign VIDEO_ARX = (!ar) ? (turned ? 12'd2191 : 12'd2880) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (turned ? 12'd2880 : 12'd2191) : 12'd0;

`include "build_id.v"
localparam CONF_STR = {
	"Pole Position;;",
	"P1,Video Options;",
	"P1O89,Aspect Ratio,Original,Full screen,[ARC1],[ARC2];",
	"P1OC,Orientation,Horz,Vert;",
	"P1OM,Flip Screen,Off,On;",
	"P1O[42:37],H Position (CRT),0,+1,+2,+3,+4,+5,+6,+7,+8,+9,+10,+11,+12,+13,+14,+15,+16,+17,+18,+19,+20,+21,+22,+23,+24,+25,+26,+27,+28,+29,+30,+31,-32,-31,-30,-29,-28,-27,-26,-25,-24,-23,-22,-21,-20,-19,-18,-17,-16,-15,-14,-13,-12,-11,-10,-9,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[46:43],V Position (CRT),0,+1,+2,+3,+4,+5,+6,+7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1OGI,Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"-;",
	"P2,Game Options;",
	"P2O[24:23],Steering,D-pad,Analog stick/wheel,Paddle;",
	"P2O[28:25],Steering Sensitivity,1.0x,0.75x,0.5x,0.25x,0.125x,1.25x,1.5x,2.0x,2.5x,3.0x,3.5x,4.0x,5.0x,6.0x,7.0x,8.0x;",
	"P2O[29],Steering Direction,Normal,Reversed;",
	"P2O[30],Pedals,Digital buttons,Analog;",
	"P2O[32:31],Pedal Axis,Left stick Y,Right stick Y,Wheel;",
	"P2-;",
	"P2-,Spinner and mouse always steer;",
	"P2-,Analog pedals: up = gas, down = brake;",
	"P2-,Triggers always: RT = gas, LT = brake;",
	"P2-,Wheel: USB wheel gas + brake pedals;",
	"P2-;",
	"P2O[33],Watchdog,On,Off;",
	"P2O[34],Service Mode,Off,On;",
	"P2O[35],Palette Swatch,Off,On;",
	"-;",
	"P3,Pause Options;",
	"P3OJ,Pause when OSD is open,On,Off;",
	"P3OK,Dim video after 10s,On,Off;",
	"-;",
	"P4,High Score Options;",
	"P4OL,Autosave Hiscores,Off,On;",
	"-;",
	"DIP;",
	"-;",
	"R0,Reset;",
	// button slots: keep identical to the MRA <buttons> list
	"J1,Accelerate,Brake,Gear,Service Mode,Coin,Start 1P,Start 2P,Pause;",
	"jn,A,B,X,Y,Select,Start,R,L;",
	"V,v",`BUILD_DATE
};

hps_io #(.CONF_STR(CONF_STR)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),
	.gamma_bus(gamma_bus),
	.direct_video(direct_video),
	.forced_scandoubler(forced_scandoubler),

	.buttons(buttons),
	.status(status),
	.status_menumask({15'd0, direct_video}),

	.ioctl_download(ioctl_download),
	.ioctl_upload(ioctl_upload),
	.ioctl_upload_req(ioctl_upload_req),
	.ioctl_wr(ioctl_wr),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),
	.ioctl_din(ioctl_din),
	.ioctl_index(ioctl_index),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1),
	.joystick_l_analog_0(joystick_l_analog_0),
	.joystick_r_analog_0(joystick_r_analog_0),
	.joystick_lt_analog_0(joystick_lt_analog_0),
	.joystick_rt_analog_0(joystick_rt_analog_0),
	.spinner_0(spinner_0),
	.paddle_0(paddle_0),
	.ps2_key(ps2_key),
	.ps2_mouse(ps2_mouse)
);

pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),
	.locked(locked)
);

// DIP switches A / B (MRA index 254)
reg [7:0] dsw[2] = '{8'hFF, 8'h74};
always @(posedge clk_sys)
	if (ioctl_wr && (ioctl_index == 8'd254) && !ioctl_addr[24:1])
		dsw[ioctl_addr[0]] <= ioctl_dout;

// Keyboard: fleet layout + extra keys (kbx[0] = F3 reset; the rest decoded but unused)
/* verilator lint_off UNUSED */
wire [12:0] kb;
wire  [6:0] kbx;
/* verilator lint_on UNUSED */
ctl_keyboard #(.STD_EXT(1), .NX(7), .NXO(7), .XKEYS({24'h11_1B_06, 24'h11_1C_05, 24'h11_34_04, 24'h11_2B_03,
                                                     24'h11_23_02, 24'h11_2D_01, 24'h11_04_00})) u_kb
(
	.clk(clk_sys), .ps2_key(ps2_key), .pause(pause_cpu), .kb(kb), .kbx(kbx)
);

wire m_right1   = joystick_0[0] | kb[3];
wire m_left1    = joystick_0[1] | kb[2];
wire m_down1    = joystick_0[2] | kb[1];
wire m_up1      = joystick_0[3] | kb[0];
wire m_gear_btn = joystick_0[6] | kb[4] | kb[5];
wire m_gear1;                                          // gear lever: each press toggles low / high
ctl_toggle u_gear(.clk(clk_sys), .clear(1'b0), .btn(m_gear_btn), .pause(pause_cpu), .q(m_gear1));
wire m_service_mode = joystick_0[7];
wire m_coin1  = joystick_0[8]  | kb[8];
wire m_coin2  = joystick_1[8]  | kb[9];
wire m_start1 = joystick_0[9]  | kb[6];
wire m_start2 = joystick_0[10] | joystick_1[9] | kb[7];
wire m_pause  = joystick_0[11];

// Service Mode OSD switch: a rising edge resets the board (the game reads the switch at boot)
reg service = 1'b0, service_r = 1'b0, service_trigger = 1'b0;
always @(posedge clk_sys) begin
	service         <= status[34];
	service_r       <= service;
	service_trigger <= service & ~service_r;
end

wire rom_download = ioctl_download & (ioctl_index == 8'd0);
wire sub_illegal;
assign LED_USER = rom_download | sub_illegal;

wire reset = RESET | status[0] | buttons[1] | ioctl_download | ~locked | service_trigger | kbx[0];

// Steering: ctl_steer (Pole Position's IPT_DIAL counter), 16-step sensitivity, the D-pad follows it (SENS4)
wire       steer_mouse_ev;
wire [9:0] steer_mouse_dx;
/* verilator lint_off UNUSED */
wire [9:0] steer_mouse_dy;
wire [2:0] steer_mouse_btn;
/* verilator lint_on UNUSED */
ctl_mouse u_mouse(.clk(clk_sys), .ps2_mouse(ps2_mouse), .ev(steer_mouse_ev), .dx(steer_mouse_dx), .dy(steer_mouse_dy),
                  .btn(steer_mouse_btn));
wire [7:0] steer_pos;
ctl_steer #(.RATE(1'b1), .SENS4(1'b1)) u_steer
(
	.clk         (clk_sys),
	.reset       (reset),
	.pause       (pause_cpu),
	.mode        (status[24:23]),
	.sensitivity (status[27:25]),
	.sens_fast   (status[28]),
	.reverse     (status[29]),
	.left        (m_left1),
	.right       (m_right1),
	.spinner     (spinner_0),
	.mouse_ev    (steer_mouse_ev),
	.mouse_dx    (steer_mouse_dx),
	.analog_x    (joystick_l_analog_0[7:0]),
	.paddle      (paddle_0),
	.steer_pos   (steer_pos)
);

// Pedals: digital (D-pad up / down or buttons, ramped), analog stick Y, or a recognised wheel (Main_MiSTer puts its gas
// on the left stick Y and its brake on the right stick Y, pressed = negative); triggers always (RT gas, LT brake)
wire       pedal_analog = status[30];
wire       pedal_wheel  = status[32:31] == 2'd2;
wire [7:0] pedal_y_raw  = status[31] ? joystick_r_analog_0[15:8] : joystick_l_analog_0[15:8];
wire       m_accel1 = (pedal_analog ? 1'b0 : m_up1)   | joystick_0[4];
wire       m_brake1 = (pedal_analog ? 1'b0 : m_down1) | joystick_0[5];
wire pedal_tick;
ctl_tick #(.MODE(0)) u_pedal_tick(.clk(clk_sys), .pause(pause_cpu), .vblank(vblank), .period(18'd0), .tick(pedal_tick));
wire [7:0] pp_accel, pp_brake;
ctl_pedal #(.FULL(8'h90), .RAMP(8'd16), .DZ(8'd8), .PAUSE_MODE(1)) u_pedal
(
	.clk(clk_sys), .pause(pause_cpu), .tick(pedal_tick), .accel_btn(m_accel1), .brake_btn(m_brake1),
	.analog_en(pedal_analog & ~pedal_wheel), .axis(pedal_y_raw),
	.trig_en(1'b1), .accel_trig(joystick_rt_analog_0), .brake_trig(joystick_lt_analog_0),
	.wheel_en(pedal_analog & pedal_wheel), .wheel_accel(joystick_l_analog_0[15:8]), .wheel_brake(joystick_r_analog_0[15:8]),
	.accel(pp_accel), .brake(pp_brake)
);

// Video: 4-bit RGB from the board, pause dim, then 1 pixel right (the board's picture is columns 0-254: column 255 is
// past the edge, and the flip mirror needs the shift to land on 0-254 too)
wire        hs, vs;
wire        ce_pix;
wire  [3:0] r, g, b;
wire [11:0] rgb_out;
pause #(4,4,4,12) pause
(
	.*,
	.user_button(m_pause),
	.pause_request(hs_pause),
	.options(~status[20:19])
);

reg [11:0] rgb_d1 = 12'd0;
always @(posedge clk_sys) if (ce_pix) rgb_d1 <= rgb_out;

wire rotate_ccw = 1'b1;
wire no_rotate  = ~turned | direct_video;
wire flip       = 1'b0;
screen_rotate screen_rotate (.*);

arcade_video #(256,12) arcade_video
(
	.*,
	.clk_video(clk_sys),
	.RGB_in(rgb_d1),
	.HBlank(hblank),
	.VBlank(vblank),
	.HSync(hs),
	.VSync(vs),
	.fx(status[18:16])
);

wire [15:0] audio;
assign AUDIO_L   = audio;
assign AUDIO_R   = audio;
assign AUDIO_S   = 1;
assign AUDIO_MIX = 0;

polepos_dispatcher polepos_dispatcher
(
	.clk(clk_sys),
	.reset(reset),
	.pause(pause_cpu),

	.ioctl_index(ioctl_index),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),
	.ioctl_wr(ioctl_wr),
	.ioctl_wr0(ioctl_wr & rom_download),

	.wdog_en(~status[33]),
	.sub_illegal(sub_illegal),

	.video_r(r),
	.video_g(g),
	.video_b(b),
	.video_hs(hs),
	.video_vs(vs),
	.video_en(ce_pix),
	.blank_h(hblank),
	.blank_v(vblank),

	.flip(status[22]),
	.h_offset(status[42:37]),
	.v_offset(status[46:43]),
	.diag_swatch(status[35]),

	.audio(audio),

	.self_test(status[34] | m_service_mode),

	.service(kb[10]),
	.coin1(m_coin1),
	.coin2(m_coin2),
	.start1(m_start1),
	.start2(m_start2),
	.fire1(m_gear1),

	.dip_switch_a(dsw[0]),
	.dip_switch_b(dsw[1]),

	.steer_in(steer_pos),
	.accel_in(pp_accel),
	.brake_in(pp_brake),

	.hs_address(hs_address),
	.hs_data_out(hs_data_out),
	.hs_data_in(hs_data_in),
	.hs_write(hs_write_enable)
);

// Hiscore: the 2034-byte range needs an 11-bit capture buffer
hiscore #(
	.HS_ADDRESSWIDTH(11),
	.HS_SCOREWIDTH(11),
	.CFG_ADDRESSWIDTH(2),
	.CFG_LENGTHWIDTH(2)
) hi (
	.*,
	.clk(clk_sys),
	.paused(pause_cpu),
	.autosave(status[21]),
	.ram_address(hs_address),
	.data_from_ram(hs_data_out),
	.data_to_ram(hs_data_in),
	.data_from_hps(ioctl_dout),
	.data_to_hps(ioctl_din),
	.ram_write(hs_write_enable),
	.ram_intent_read(),
	.ram_intent_write(),
	.pause_cpu(hs_pause),
	.configured(hs_configured)
);

endmodule
