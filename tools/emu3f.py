#!/usr/bin/env python3
"""Headless 3F console for testing the SaveKey logic without opening Stella.

6502 (py65), 3F banking, RIOT timer and ports, the SaveKey model of temple_of_fate/tools/emu.py.
No picture. It counts scanlines (WSYNC, 76 cycles per line) to tell how long a frame is.
Run with temple_of_fate/.venv/bin/python (it has py65).
"""
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "temple_of_fate/tools"))
from emu import SaveKey, Bus          # noqa: E402
from py65.devices.mpu6502 import MPU  # noqa: E402

LINE = 76


class Emu3F:
    def __init__(self, rom, sym=None, key=None, present=True):
        self.rom = Path(rom).read_bytes()
        self.nbanks = len(self.rom) // 2048
        self.sym = {}
        sym = Path(sym or Path(rom).with_suffix(".sym"))
        for line in (sym.read_text().splitlines() if sym.exists() else []):
            m = re.match(r"(\S+)\s+([0-9a-f]{4})\b", line)
            if m:
                self.sym[m[1]] = int(m[2], 16)
        self.bank = 7
        self.ram = bytearray(128)
        self.tia = [0] * 64
        self.key = SaveKey(present)
        if key is not None:
            self.key.mem[:] = key
        self.held = set()
        self.swacnt = 0
        self.timer = (0, 0)
        self.pending = []
        self.vsync = False
        self.frames = 0
        self.vsync_at = []           # processor cycle of each VSYNC start
        self.trace = None            # a list: every TIA write is added as (write cycle, register, value)
        self.mpu = MPU(memory=Bus(self))
        self.mpu.pc = self.read(0xFFFC) | self.read(0xFFFD) << 8

    # ------------------------------------------------------------ bus
    def read(self, a):
        a &= 0x1FFF
        if a & 0x1000:
            o = a & 0xFFF
            if o < 0x800:
                return self.rom[self.bank * 2048 + o]
            return self.rom[(self.nbanks - 1) * 2048 + o - 0x800]
        if a & 0x80:
            return self.io_read(a & 0x1F) if a & 0x200 else self.ram[a & 0x7F]
        if a < 0x40:
            raise RuntimeError(f"read of ${a:04x}: 3F claims $00-$3F, use the TIA mirror at $40")
        return self.tia_read(a & 0x0F)

    def write(self, a, v):
        a &= 0x1FFF
        if a & 0x1000:
            return
        if a & 0x80:
            if a & 0x200:
                r = a & 0x1F
                if r == 0x16:
                    self.timer = (v, self.mpu.processorCycles + 3)
                elif r == 1:
                    self.swacnt = v
                    self.key.lines(v)
            else:
                self.ram[a & 0x7F] = v
        elif a < 0x40:
            self.bank = v % self.nbanks            # 3F: any write to $00-$3F picks the window bank
        else:
            self.pending.append((a & 0x3F, v))

    def io_read(self, r):
        if r == 0:
            v = 0xFF
            for name, bit in (("right", 0x80), ("left", 0x40), ("down", 0x20), ("up", 0x10)):
                if name in self.held:
                    v &= ~bit
            if not self.key.read_sda(self.swacnt):
                v &= ~0x04
            return v
        if r == 2:
            return 0xFF
        if r == 4:
            value, start = self.timer
            t = self.mpu.processorCycles - start
            if t < value * 64:
                return max(0, (value * 64 - 1 - t) // 64)
            return (256 - (t - value * 64)) & 0xFF
        return 0

    def tia_read(self, r):
        if r == 0x0C:
            return 0 if "fire" in self.held else 0x80
        return 0

    # ------------------------------------------------------------ run
    def step(self):
        m = self.mpu
        m.step()
        if self.pending:
            for r, v in self.pending:
                if self.trace is not None:
                    self.trace.append((m.processorCycles - 1, r, v))
                if r == 0x02:                      # WSYNC
                    m.processorCycles += -m.processorCycles % LINE
                else:
                    self.tia[r] = v
                    if r == 0x00:                  # VSYNC
                        on = bool(v & 2)
                        if on and not self.vsync:
                            self.frames += 1
                            self.vsync_at.append(m.processorCycles)
                        self.vsync = on
            self.pending.clear()

    def frame(self, *held):
        """Run until the next VSYNC with these inputs held; returns the length of the frame that ended, in lines."""
        self.held = set(held)
        n = self.frames
        for _ in range(3_000_000):
            self.step()
            if self.frames > n:
                if len(self.vsync_at) >= 2:
                    return round((self.vsync_at[-1] - self.vsync_at[-2]) / LINE)
                return None
        raise RuntimeError(f"no VSYNC, pc=${self.mpu.pc:04x}")

    def run(self, n, *held):
        return [self.frame(*held) for _ in range(n)]

    def __getitem__(self, name):
        return self.ram[self.sym[name] - 0x80]

    def __setitem__(self, name, v):
        self.ram[self.sym[name] - 0x80] = v
