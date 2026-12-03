"""Decode the FF6 Advance (GBA, US) script from the user's own ROM.

The output is copyrighted game text: write it under build/ (untracked), never commit it.

Format (found by tracing the intro in Mesen):
  * TEXT bank at 0x174454: "????" "TEXT" u8 ver, u16 count, u8 ?, u32 size, then u32 offsets
    (relative to the bank start) at +0x10.
  * Characters are frequency-ordered codes; 0x00-0x7F take one byte, 0x80-0x7FF take two
    bytes in UTF-8 style (110xxxxx 10xxxxxx). Code 0x0E ends a string.
  * The dialogue font ("FONT" at 0x162CD0) begins with an ASCII->code map (u16 per char,
    0x00-0x7E, at FONT+8), which gives the decode table for every plain ASCII glyph.

  * A second TEXT bank (menus, descriptions, location names) at 0x1654F8 uses the menu
    font ("FONT" at 0x161FF4) for its decode table; its strings end with code 0x04 and
    0x9D is its newline.

Usage: python3 -I gba_text.py <gba> [first] [last]    -> "index<TAB>text" lines on stdout
       python3 -I gba_text.py --menu <gba> [first] [last]   (the menu bank)
"""
import struct
import sys

FONT = 0x162CD0
BANK = 0x174454
END = 0x0E
MENU_FONT = 0x161FF4
MENU_BANK = 0x1654F8
MENU_END = 0x04


def use_menu_bank():
    """Switch the module to the menu text bank."""
    global FONT, BANK, END
    FONT, BANK, END = MENU_FONT, MENU_BANK, MENU_END


def load_table(g, font=None):
    font = FONT if font is None else font
    assert g[font:font + 4] == b"FONT"
    dec = {}
    for ch in range(0x7F):
        code = struct.unpack_from("<H", g, font + 8 + 2 * ch)[0]
        if code == 0xFFFF:
            break
        dec.setdefault(code, ch)
    return dec


def strings(g, bank=None):
    bank = BANK if bank is None else bank
    assert g[bank + 4:bank + 8] == b"TEXT"
    count = struct.unpack_from("<H", g, bank + 9)[0]
    offs = struct.unpack_from(f"<{count}I", g, bank + 0x10)
    return [bank + o for o in offs]


def codes(g, p, end=None):
    """Yield the codes of the string at p (terminator excluded)."""
    end = END if end is None else end
    while True:
        b = g[p]
        if b < 0x80:
            c, p = b, p + 1
        elif b >> 5 == 6:
            c, p = (b & 0x1F) << 6 | (g[p + 1] & 0x3F), p + 2
        else:
            raise ValueError(f"bad lead byte {b:#x} at {p:#x}")
        if c == end:
            return
        yield c


def decode(g, p, dec, end=None):
    out = []
    for c in codes(g, p, end):
        ch = dec.get(c)
        if ch is None or ch < 0x20:
            out.append("{%03X}" % c)
        else:
            out.append(chr(ch))
    return "".join(out)


def main():
    if sys.argv[1] == "--menu":
        use_menu_bank()
        del sys.argv[1]
    g = open(sys.argv[1], "rb").read()
    dec = load_table(g)
    ptrs = strings(g)
    lo = int(sys.argv[2], 0) if len(sys.argv) > 2 else 0
    hi = int(sys.argv[3], 0) if len(sys.argv) > 3 else len(ptrs) - 1
    for i in range(lo, hi + 1):
        try:
            s = decode(g, ptrs[i], dec)
        except ValueError as e:
            s = f"<{e}>"
        print(f"{i}\t{s}")


if __name__ == "__main__":
    main()
