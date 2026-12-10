#!/usr/bin/env python3
"""Generate MRAs for the PolePosition core straight from MAME source. Engine: RodimusCoresMaster_MiSTer/tools/mra_lib.py
(its docstring has the release layout, the ioctl index map and the game-ID block).

Usage:
    gen_mra.py <releases_dir> [set ...]      (no sets: every supported set)
    gen_mra.py --check                       every GAME() in DRIVERS accounted for, every ROM_START parsed
"""
import sys
sys.path.insert(0, "/Work/Projects/RodimusCoresMaster_MiSTer/tools")
import mra_lib

# Namco MCU mask ROMs (MAME device sets): every set loads all four, as the hand-made MRAs did (topracern's bootleg I/O
# board leaves the 51xx / 52xx unused; the variant bits gate them)
MCU_ROMS = [("namco51.zip", "51xx.bin", "c2f57ef8", 0x40000, 0x400),
            ("namco53.zip", "53xx.bin", "b326fecb", 0x40400, 0x400),
            ("namco54.zip", "54xx.bin", "ee7357e0", 0x40800, 0x400),
            ("namco52.zip", "52xx.bin", "3257d11e", 0x40C00, 0x400)]


class Core(mra_lib.Core):
    RBF = "PolePosition"
    DRIVERS = ["polepos.cpp"]
    MACRO_HEADERS = []
    CLK_HZ, FRAME_HZ = 49_152_000, 49_152_000 / 8 / (384 * 264)   # clk_sys; pixel = clk / 8, raster 384 x 264
    ART_NATIVE = (256, 224)
    ARTWORK = False                                                 # no artwork module in this core
    REGIONS = {                                                     # index 0 layout (polepos_dispatcher.sv)
        "maincpu":    (0x00000, 0x3000),                            # main Z80 program
        "sub1_hi":    (0x04000, 0x4000),                            # Z8002 #1 program, even bytes (word bits 15-8)
        "sub1_lo":    (0x08000, 0x4000),                            #   odd bytes (bits 7-0)
        "sub2_hi":    (0x0C000, 0x4000),                            # Z8002 #2 program, even bytes
        "sub2_lo":    (0x10000, 0x4000),                            #   odd bytes
        "chars":      (0x14000, 0x2000),                            # alpha layer (4 KB sets mirrored: pre_place)
        "tiles":      (0x16000, 0x2000),                            # view layer (4 KB sets mirrored)
        "sprites":    (0x18000, 0x4000),                            # small sprites, then big sprites: one block
        "bigsprites": (0x1C000, 0x10000),
        "road":       (0x2C000, 0x5000),
        "scalelut":   (0x31000, 0x1000),                            # sprite vertical scaling
        "proms":      (0x32000, 0x1040),                            # colour / lookup / road PROMs (+ 2 decoder PROMs)
        "namco":      (0x33040, 0x0100),                            # WSG waveform PROM (right after proms, as before)
        "engine":     (0x34000, 0x4000),                            # engine sound waveforms
        "52xx":       (0x38000, 0x8000),                            # 52XX voice samples
        "soundz80bl": (0x38000, 0x2000),                            # speech bootlegs: speech Z80 program (no 52XX)
    }
    IGNORED_REGIONS = {"user1", "cpu_pals", "pals"}                 # sync chain PROM / PALs: not used by the core
    ROM_PARALLEL = {                                                # every region is its own block, read concurrently
        "maincpu":    "main Z80 fetches every CPU cycle",
        "sub1_hi":    "Z8002 #1 word fetch (high byte) every CPU cycle",
        "sub1_lo":    "Z8002 #1 word fetch (low byte), same clock as sub1_hi",
        "sub2_hi":    "Z8002 #2 word fetch (high byte) while #1 runs",
        "sub2_lo":    "Z8002 #2 word fetch (low byte), same clock as sub2_hi",
        "chars":      "video: alpha layer every pixel",
        "tiles":      "video: view layer, same clock as chars",
        "sprites":    "video: sprite generator, same clock as the tile layers",
        "bigsprites": "video: sprite generator (one block with sprites)",
        "road":       "video: road generator, same clock as the layers",
        "scalelut":   "video: sprite scaling, same clock as the sprite fetch",
        "proms":      "palette / lookup PROMs every pixel (one copy per reader)",
        "namco":      "WSG waveform every sample",
        "engine":     "engine sound every sample",
        "52xx":       "52XX voice samples / speech Z80 program",
        "soundz80bl": "speech bootleg Z80 program (the 52xx window)",
    }
    # variant = the board-select bits (dispatcher pp_mod): [0] PP2 IC25 custom, [1] bootleg I/O board, [2] bootleg
    # speech board
    SUPPORTED = {
        ("polepos", "empty_init"): 0x00,
        ("polepos2", "empty_init"): 0x01,
        ("topracern", "empty_init"): 0x02,
        ("polepos2bi", "empty_init"): 0x06,
    }
    FOUR_PLAYERS = False
    PORTS = [("IN0",), ("DSWA",), ("DSWB",), ("UNUSED3",), ("UNUSED4",), ("UNUSED5",)]
    PORT_SLOTS = 6
    BUTTONS_BY_MACHINE = {m: {1: "Accelerate", 2: "Brake", 3: "Gear", 4: "Service Mode"}
                          for m in ("polepos", "polepos2", "topracern", "polepos2bi")}
    SERIES_BY_PARENT = {"polepos": ("Pole Position", "Driving"), "polepos2": ("Pole Position", "Driving")}
    DEFAULT_CATEGORY = "Driving"
    PLAYERS = "1"
    # hiscore: the owner's hand-made config (every set): hiscore.dat's first range only - the core's hiscore port is
    # 11 bits wide (main CPU RAM 3000-37FF), so hiscore.dat's second range (4080) would land on 0080
    HISCORE_BLOCK = ("01 FF FF FF 00 FF 00 02 00 02 00 01 00 FF 00 00", "00 00 30 00 07 F2 B0 95")
    HISCORE_NVRAM = 2034

    def port_fixup(self, g, ports):
        # IN0's PORT_SERVICE switch: this core's Service Mode is the OSD option + button 4 (top level), so the DIP bytes
        # stay DSWA / DSWB = index-254 bytes 0 / 1 (top level dsw[0] / dsw[1])
        return {**ports, "IN0": [f for f in ports["IN0"] if f["kind"] != "dip"]}

    def hiscore_xml(self, g):
        rows = "\n".join(f"            {r}" for r in self.HISCORE_BLOCK)
        return f"""
    <!-- Index 3: Hiscore -->
    <rom index="3" md5="none">
        <part>
{rows}
        </part>
    </rom>

    <!-- Index 4: NVRAM -->
    <rom index="4"></rom>
    <nvram index="4" size="{self.HISCORE_NVRAM}"></nvram>
"""

    def pre_place(self, segs, g, variant):
        out = []
        for s in segs:
            out.append(s)
            if s["region"] in ("chars", "tiles") and s["rsize"] == 0x1000:        # 4 KB layer ROM: A12 unused
                out.append(dict(s, dst=s["dst"] + 0x1000))
        # every region window written whole (00 where no ROM), so no byte of a previous game survives a load
        for region, (base, size) in self.REGIONS.items():
            have = sorted((s["dst"], s["dst"] + s["len"]) for s in out if s["region"] == region)
            if region == "soundz80bl" or (region == "52xx" and not have and
                                          any(s["region"] == "soundz80bl" for s in out)):
                continue                                                         # the shared window: filled once
            pos = 0
            for a, e in have + [(size, size)]:
                if a > pos:
                    out.append(dict(name=None, crc=None, fill=0, src=0, dst=pos, len=a - pos, region=region,
                                    rsize=size))
                pos = max(pos, e)
        sz = [s for s in out if s["region"] == "soundz80bl"]
        if sz:                                                                   # speech bootleg: rest of the window
            end = max(s["dst"] + s["len"] for s in sz)
            out.append(dict(name=None, crc=None, fill=0, src=0, dst=end, len=0x8000 - end, region="52xx",
                            rsize=0x8000))
        return out

    def mra(self, g, games, with_art=False):
        x = super().mra(g, games, with_art)
        zips = "|".join(z for z, *_ in MCU_ROMS)
        head = '<rom index="0" md5="none" zip="'
        i = x.index(head) + len(head)
        j = x.index('"', i)
        return x[:j] + "|" + zips + x[j:]                       # the MCU ROMs come from MAME's device sets

    def place(self, segs, setname, machine):
        out = super().place(segs, setname, machine)
        for z, fname, crc, base, size in MCU_ROMS:
            out.setdefault(0, []).append(dict(name=fname, crc=crc, src=0, dst=0, len=size, flen=size, region="mcu",
                                              rsize=size, addr=base, zip=z))
        out[0].sort(key=lambda s: s["addr"])
        return out


if __name__ == "__main__":
    Core().main(sys.argv)
