"""FF6 event-script command lengths (SNES), shared by the GBA event converter.

Sources: src/event/event_cmd.mac (encodings) and src/field/event.asm, obj.asm
(handlers).  Lengths include the opcode byte.  None = unused on the SNES
(the handler is a bare rts, which would hang the game).
"""

# fixed-length event commands $35-$ff
EVENT_LEN = {
    0x35: 2, 0x36: 2, 0x37: 3, 0x38: 1, 0x39: 1, 0x3A: 1, 0x3B: 1, 0x3C: 5,
    0x3D: 2, 0x3E: 2, 0x3F: 3, 0x40: 3, 0x41: 2, 0x42: 2, 0x43: 3, 0x44: 3,
    0x45: 1, 0x46: 2, 0x47: 1, 0x48: 3, 0x49: 1, 0x4A: 1, 0x4B: 3, 0x4C: 3,
    0x4D: 3, 0x4E: 1, 0x4F: 1, 0x50: 2, 0x51: 4, 0x52: 2, 0x53: 4, 0x54: 1,
    0x55: 2, 0x56: 2, 0x57: 2, 0x58: 2, 0x59: 2, 0x5A: 2, 0x5B: 1, 0x5C: 1,
    0x5D: 3, 0x5E: 3, 0x5F: 3, 0x60: 3, 0x61: 4, 0x62: 2, 0x63: 2, 0x64: 3,
    0x65: 3, 0x6A: 6, 0x6B: 6, 0x6C: 6, 0x70: 3, 0x71: 3, 0x72: 3, 0x73: 5,
    0x74: 5, 0x75: 1, 0x77: 2, 0x78: 2, 0x79: 4, 0x7A: 5, 0x7B: 1, 0x7C: 2,
    0x7D: 2, 0x7E: 3, 0x7F: 3, 0x80: 2, 0x81: 2, 0x82: 1, 0x83: 2, 0x84: 3,
    0x85: 3, 0x86: 2, 0x87: 2, 0x88: 4, 0x89: 4, 0x8A: 4, 0x8B: 3, 0x8C: 3,
    0x8D: 2, 0x8E: 1, 0x8F: 1, 0x90: 1, 0x91: 1, 0x92: 1, 0x93: 1, 0x94: 1,
    0x95: 1, 0x96: 1, 0x97: 1, 0x98: 2, 0x99: 4, 0x9A: 1, 0x9B: 2, 0x9C: 2,
    0x9D: 1, 0xA0: 6, 0xA1: 2, 0xA2: 1, 0xA6: 1, 0xA7: 2, 0xA8: 1, 0xA9: 1,
    0xAA: 1, 0xAB: 1, 0xAC: 1, 0xAD: 1, 0xAE: 1, 0xAF: 1, 0xB0: 2, 0xB1: 1,
    0xB2: 4, 0xB3: 5, 0xB4: 2, 0xB5: 2, 0xB7: 5, 0xB8: 2, 0xB9: 2, 0xBA: 2,
    0xBB: 1, 0xBC: 3, 0xBD: 4, 0xBF: 1,
    0xD0: 2, 0xD1: 2, 0xD2: 2, 0xD3: 2, 0xD4: 2, 0xD5: 2, 0xD6: 2, 0xD7: 2,
    0xD8: 2, 0xD9: 2, 0xDA: 2, 0xDB: 2, 0xDC: 2, 0xDD: 2, 0xDE: 1, 0xDF: 1,
    0xE0: 1, 0xE1: 1, 0xE2: 1, 0xE3: 1, 0xE4: 1, 0xE7: 2, 0xE8: 4, 0xE9: 4,
    0xEA: 4, 0xEB: 4, 0xEF: 3, 0xF0: 2, 0xF1: 3, 0xF2: 2, 0xF3: 2, 0xF4: 2,
    0xF5: 4, 0xF6: 4, 0xF7: 1, 0xF8: 1, 0xF9: 2, 0xFA: 1, 0xFB: 1, 0xFD: 1,
    0xFE: 1, 0xFF: 1,
}

# object-script commands $c6-$ff that are longer than one byte
OBJ_LEN = {0xC8: 2, 0xC9: 2, 0xD5: 3, 0xE0: 2, 0xE1: 2, 0xE2: 2, 0xE3: 2,
           0xE4: 2, 0xE5: 2, 0xE6: 2, 0xF9: 4, 0xFA: 2, 0xFB: 2, 0xFC: 2,
           0xFD: 2}
OBJ_VALID = set(range(0xC6)) | {0xC6, 0xC7, 0xCC, 0xCD, 0xCE, 0xCF, 0xD0,
                               0xD1, 0xD5, 0xD7, 0xDC, 0xDD, 0xFF} | set(OBJ_LEN)

# commands whose operands hold event-script addresses: op -> operand offsets
# (3-byte addresses, relative to the event script start)
ADDR_OPS = {0x7A: [2], 0xB2: [1], 0xB3: [2], 0xB7: [2], 0xBD: [1]}


def obj_len(op):
    return OBJ_LEN.get(op, 1)


def ev_len(d, p, nchoice=None):
    """Length of the event command at d[p]; None if unknown/unused.
    nchoice: number of choices of the last dialogue (needed for $b6)."""
    op = d[p]
    if op < 0x35:
        return 2 + (d[p + 1] & 0x7F)
    if op == 0xB6:
        return None if nchoice is None else 1 + 3 * nchoice
    if op == 0xBE:
        return 2 + 3 * d[p + 1]
    if 0xC0 <= op <= 0xCF:
        return 1 + 2 * ((op & 7) + 1) + 3
    if op in (0x73, 0x74):              # mod_bg_tiles: w*h tile bytes follow
        return 5 + d[p + 3] * d[p + 4]
    return EVENT_LEN.get(op)


# World-map scripts (after a load_map to map 0-2): WORLD mode for a walking
# party, VEHICLE mode with the AIRSHIP flag.  Lengths from src/world/event.asm
# and the assembled sizes of the WORLD/VEHICLE lines in event_main.asm.
def world_len(d, p):
    op = d[p]
    if op < 0xAC or 0xC0 <= op <= 0xC4 or 0xCA <= op <= 0xD1 or 0xD6 <= op <= 0xDF \
            or op >= 0xE1:
        return 1
    if 0xB0 <= op <= 0xBF:
        return 1 + 2 * ((op & 7) + 1) + 3
    return {0xC5: 3, 0xC6: 3, 0xC7: 3, 0xC8: 3, 0xC9: 3, 0xD2: 6, 0xD3: 6,
            0xD4: 3, 0xD5: 5, 0xE0: 2}.get(op)


def vehicle_len(d, p):
    op = d[p]
    if op < 0x80:
        return 2
    if 0xB0 <= op <= 0xBF:
        return 1 + 2 * ((op & 7) + 1) + 3
    if 0xC1 <= op <= 0xCF or op == 0xDE:
        return 3
    if op in (0xC0, 0xE0):
        return 2
    if op in (0xD2, 0xD3):
        return 6
    if op >= 0xD0:
        return 1
    return None


def map_load_mode(op, d, p, mode):
    """Script mode after a load_map at p (EVENT $6a/$6b, world/vehicle $d2/$d3)."""
    m = (d[p + 1] | d[p + 2] << 8) & 0x1FF
    if m >= 3:
        return "EVENT"
    return "VEHICLE" if d[p + 5] & 0x01 else "WORLD"


def addr_operands(d, p, length):
    """Offsets (relative to p) of 3-byte event addresses in the command at p,
    with a mask for the address bits (the rest are flags)."""
    op = d[p]
    if op in ADDR_OPS:
        return [(o, 0xFFFFFF) for o in ADDR_OPS[op]]
    if op == 0xA0:                       # start_timer: timer << 18 | addr
        return [(3, 0x03FFFF)]
    if op == 0xB6:
        return [(1 + 3 * i, 0xFFFFFF) for i in range((length - 1) // 3)]
    if op == 0xBE:                       # case: val << 20 | addr (18 bits)
        return [(2 + 3 * i, 0x0FFFFF) for i in range(d[p + 1])]  # 20-bit on GBA (SNES: 18)
    if 0xC0 <= op <= 0xCF:
        return [(length - 3, 0xFFFFFF)]
    return []


def obj_addr_operands(d, p, n):
    """Event addresses inside an object script d[p:p+n] ($f9 exec)."""
    out, q = [], p
    while q < p + n:
        op = d[q]
        if op == 0xF9:
            out.append(q + 1 - p)
        q += obj_len(op)
    return out, q == p + n
