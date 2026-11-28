#!/usr/bin/env python3
"""Make a .mem file for Vivado updatemem from a firmware .bin.
usage: bin2mem.py fw.bin out.mem [ibex.mmi] [--bytes]
The start address is taken from the first AddressSpace Begin= in the MMI (default 0).
Default: one 32-bit little-endian word per line. --bytes: bytes in ascending address order."""
import re, sys

args = [a for a in sys.argv[1:] if not a.startswith("--")]
byte_mode = "--bytes" in sys.argv
data = open(args[0], "rb").read()
data += b"\0" * (-len(data) % 4)
base = 0
if len(args) > 3 or (len(args) == 3 and args[2].endswith(".mmi")):
    m = re.search(r'<AddressSpace[^>]*Begin="(\d+)"', open(args[2]).read())
    if m:
        base = int(m.group(1))
with open(args[1], "w") as f:
    f.write("@%08X\n" % base)
    if byte_mode:
        for i in range(0, len(data), 16):
            f.write(" ".join("%02X" % b for b in data[i:i + 16]) + "\n")
    else:
        for i in range(0, len(data), 4):
            f.write("%08X\n" % int.from_bytes(data[i:i + 4], "little"))
print("wrote %s: %d bytes at 0x%X" % (args[1], len(data), base))
