"""Emit FF6 event code in the disassembly's macro syntax (src/event/event_cmd.mac).

Commands without a macro form here are emitted as `.byte` with a comment, which
still assembles.  Enum names come from a ca65 debug file (enum scopes).
"""
import re

import ff6_event as fe


class Enums:
    SKIP = ("FIRST_", "LAST_", "NUM_", "ARRAY_LENGTH", "_")

    def __init__(self, dbg_path, want):
        kv = re.compile(r'(\w+)=("[^"]*"|[^,]+)')
        scopes, self.tbl = {}, {w: {} for w in want}
        for ln in open(dbg_path):
            if ln.startswith("scope\t"):
                f = dict(kv.findall(ln.strip()))
                n = f["name"].strip('"')
                if f.get("type") == "enum" and n in want:
                    scopes[f["id"]] = n
            elif ln.startswith("sym\t") and "type=equ" in ln:
                f = dict(kv.findall(ln.strip()))
                e = scopes.get(f.get("scope"))
                if e is None:
                    continue
                n, v = f["name"].strip('"'), int(f["val"], 16)
                cur = self.tbl[e].get(v)
                if cur is None or (cur.startswith(self.SKIP) and not n.startswith(self.SKIP)):
                    self.tbl[e][v] = n

    def get(self, enum, v, fallback=None):
        n = self.tbl.get(enum, {}).get(v)
        return n if n else fallback


def hx(v, w=2):
    return f"${v:0{w}x}"


class Emitter:
    def __init__(self, d, enums, label, ext_label, dlg_text=None, gba_ops=True):
        """d: script bytes; label(off) -> name for a target in this code;
        ext_label(off) -> name/expression for a target outside it."""
        self.d, self.en, self.label, self.ext_label = d, enums, label, ext_label
        self.dlg_text = dlg_text or {}
        self.gba = gba_ops
        self.obj_labels = {}

    def prepare(self, obj_script_offsets):
        """Label object-script branch targets.  A branch may jump into another
        object's script, so targets are collected over all scripts first; a
        target that is not a command boundary keeps its branch as raw bytes."""
        d, bounds, targets = self.d, set(), set()
        for p in obj_script_offsets:
            q, end = p + 2, p + 2 + (d[p + 1] & 0x7F)
            while q < end:
                bounds.add(q)
                op = d[q]
                if 0xFA <= op <= 0xFD:
                    k = d[q + 1]
                    targets.add(q - k if op in (0xFA, 0xFC) else q + k)
                q += fe.obj_len(op)
        self.obj_labels = {t: f"ObjB_{t:05x}" for t in targets & bounds}

    # --- operand helpers ---------------------------------------------------
    def addr(self, p):
        d = self.d
        return d[p] | d[p + 1] << 8 | d[p + 2] << 16

    def tgt(self, t):
        return self.label(t) or self.ext_label(t)

    def obj(self, v):
        return self.en.get("EVENT_OBJ", v)

    def char(self, v):
        return self.en.get("CHAR", v)

    def sw(self, w):
        return f"${w & 0x7FFF:04x}={w >> 15}"

    def raw(self, b, note):
        return [f".byte {', '.join(hx(x) for x in b)}" + (f"  ; {note}" if note else "")]

    # --- object scripts ----------------------------------------------------
    def obj_script(self, p):
        d = self.d
        n = d[p + 1] & 0x7F
        name = self.obj(d[p])
        if name is None:
            return None
        flags = "" if d[p + 1] & 0x80 else ", ASYNC"
        out = [f"obj_script {name}{flags}"]
        body, q, end = [], p + 2, p + 2 + n
        tg = self.obj_labels
        q = p + 2
        while q < end:
            if q in tg:
                body.append(f"{tg[q]}:")
            op = d[q]
            ln = fe.obj_len(op)
            last = q + ln >= end
            body.append("        " + self.obj_cmd(q, tg, last))
            q += ln
        if q != end:
            return None
        return out + body

    def obj_cmd(self, q, tg, last):
        d = self.d
        op = d[q]
        dirs = ["UP", "RIGHT", "DOWN", "LEFT"]
        if op < 0x80:
            n = self.en.get("MAP_SPRITE_FRAME", op)
            return f"action {n}" if n else f".byte {hx(op)}  ; action"
        if op < 0xA0:
            return f"move {dirs[op & 3]}, {((op >> 2) & 7) + 1}"
        if op < 0xA4:
            return f"move {['UP_RIGHT', 'DOWN_RIGHT', 'DOWN_LEFT', 'UP_LEFT'][op - 0xA0]}"
        if 0xC0 <= op <= 0xC5:
            return f"speed {['SLOWER', 'SLOW', 'NORMAL', 'FAST', 'FASTER', 'FASTEST'][op - 0xC0]}"
        simple = {0xC6: "anim_on", 0xC7: "anim_off", 0xD0: "show_obj", 0xD1: "hide_obj",
                  0xD7: "scroll_obj", 0xDC: "jump_low", 0xDD: "jump_high"}
        if op in simple:
            return simple[op]
        if 0xCC <= op <= 0xCF:
            return f"dir {dirs[op - 0xCC]}"
        if op == 0xC8:
            return f"layer {d[q + 1]}"
        if op == 0xD5:
            return f"pos {{{d[q + 1]}, {d[q + 2]}}}"
        if op == 0xE0:
            return f"wait {d[q + 1]}"
        if 0xE1 <= op <= 0xE3:
            return f"set_switch ${(op - 0xE1) << 8 | d[q + 1]:04x}"
        if 0xE4 <= op <= 0xE6:
            return f"clr_switch ${(op - 0xE4) << 8 | d[q + 1]:04x}"
        if op == 0xF9:
            return f"exec {self.tgt(self.addr(q + 1))}"
        if 0xFA <= op <= 0xFD:
            k = d[q + 1]
            t = q - k if op in (0xFA, 0xFC) else q + k
            m = "branch_rand" if op < 0xFC else ("branch_end" if last else "branch")
            if t not in tg:
                s = f".byte {hx(op)}, {hx(k)}  ; {m} to ${t:05x}, not a command start"
                if m == "branch_end":        # close the script like branch_end does
                    s += "\n        _ObjEnd := *\n        set_script_mode EVENT"
                return s
            return f"{m} {tg[t]}"
        if op == 0xFF:
            # only the last byte closes the script; an earlier $ff is dead data
            return "end" if last else ".byte $ff  ; end (more script bytes follow)"
        return ".byte " + ", ".join(hx(x) for x in d[q:q + fe.obj_len(op)])

    # --- world / vehicle scripts (raw bytes, symbolic jump targets) --------
    def world_cmd(self, p, n, mode):
        d = self.d
        b = d[p:p + n]
        op = b[0]
        if 0xB0 <= op <= 0xBF:
            sws = ", ".join(f"${b[1 + 2 * i] | b[2 + 2 * i] << 8:04x}" for i in range((op & 7) + 1))
            return [f".byte {hx(op)}", f".word {sws}  ; if_{'any' if op < 0xB8 else 'all'}",
                    f".faraddr _event_addr {self.tgt(self.addr(p + n - 3))}"]
        if op in (0xD2, 0xD3):
            w = b[1] | b[2] << 8
            note = f"load_map ${w & 0x1FF:03x}, {{{b[3]}, {b[4]}}}" + (", ASYNC" if op == 0xD3 else "")
            return self.raw(b, note)
        if mode == "VEHICLE" and op < 0x80:
            return self.raw(b, "move_vehicle")
        if op == 0xFF:
            return [".byte $ff  ; end"]
        return self.raw(b, "")

    # --- event commands ----------------------------------------------------
    def cmd(self, p, n):
        """Lines for the event command at p (length n)."""
        d = self.d
        b = d[p:p + n]
        op = b[0]
        en = self.en
        if op < 0x35:
            r = self.obj_script(p)
            return r if r else self.raw(b, "obj script (unparsed)")
        simple = {0x38: "lock_camera", 0x39: "unlock_camera", 0x3A: "player_ctrl_on",
                  0x3B: "player_ctrl_off", 0x45: "sort_obj", 0x47: "update_party",
                  0x49: "wait_dlg", 0x4A: "wait_key", 0x4E: "rand_battle",
                  0x4F: "restore_save", 0x54: "fixed_clr_off", 0x5B: "pause_fade",
                  0x5C: "wait_fade", 0x75: "wait_bg", 0x7B: "restore_default_party",
                  0x82: "reset_default_party", 0x8E: "treasure_battle", 0x8F: "give_bushido",
                  0x90: "give_blitz", 0x91: "wait_15f", 0x92: "wait_30f", 0x93: "wait_45f",
                  0x94: "wait_60f", 0x95: "wait_120f", 0x96: "fade_in", 0x97: "fade_out",
                  0x9A: "colosseum_menu", 0x9D: "order_menu", 0xA2: "clr_overlay",
                  0xA6: "pyramid_off", 0xAB: "load_menu", 0xAC: "restore_game",
                  0xAF: "colosseum_battle", 0xB1: "end_loop", 0xF7: "continue_song",
                  0xF8: "wait_spc", 0xFA: "wait_song", 0xFB: "wait_sfx", 0xFD: "event_cmd_fd",
                  0xFE: "return", 0xFF: "no_event"}
        if op in simple:
            return [simple[op]]
        cut = {0xA8: "FLOATING_CONT", 0xA9: "TITLE", 0xAA: "INTRO", 0xAD: "RUIN",
               0xAE: "TRAIN", 0xBB: "THE_END", 0xBF: "FALCON"}
        if op in cut:
            return [f"cutscene {cut[op]}"]
        if 0xDE <= op <= 0xE4:
            return ["set_case " + ["PARTY_CHARS", "OBJ_CHARS", "INIT_CHARS", "AVAIL_CHARS",
                                   "TOP_CHAR", "ALL_PARTIES", "CURR_PARTY"][op - 0xDE]]
        objops = {0x35: "wait_obj", 0x36: "pass_on", 0x3D: "create_obj", 0x3E: "delete_obj",
                  0x41: "show_obj", 0x42: "hide_obj", 0x78: "pass_off", 0x7C: "collision_on",
                  0x7D: "collision_off", 0x8D: "remove_equip"}
        if op in objops and self.obj(b[1]):
            return [f"{objops[op]} {self.obj(b[1])}"]
        if op == 0x37 and self.obj(b[1]) and en.get("MAP_SPRITE_GFX", b[2]):
            return [f"obj_gfx {self.obj(b[1])}, {en.get('MAP_SPRITE_GFX', b[2])}"]
        if op == 0x43 and self.obj(b[1]) and en.get("MAP_SPRITE_PAL", b[2]):
            return [f"obj_pal {self.obj(b[1])}, {en.get('MAP_SPRITE_PAL', b[2])}"]
        if op == 0x3C:
            cs = [self.char(c) if c != 0xFF else "" for c in b[1:5]]
            if all(c is not None for c in cs):
                return ["party_chars " + ", ".join(cs).rstrip(", ")]
        if op == 0x3F and self.char(b[1]):
            return [f"char_party {self.char(b[1])}, {b[2]}"]
        if op in (0x77, 0x98, 0x9C) and self.char(b[1]):
            return [f"{ {0x77: 'norm_lvl', 0x98: 'name_menu', 0x9C: 'opt_equip'}[op]} {self.char(b[1])}"]
        if op == 0x46:
            return [f"activate_party {b[1]}"]
        if op in (0x48, 0x4B):
            w = b[1] | b[2] << 8
            i = w & 0x3FFF
            fl = [f for f, m in (("BOTTOM", 0x8000), ("TEXT_ONLY", 0x4000)) if w & m]
            if op == 0x48:
                fl.append("ASYNC")
            f = "" if not fl else ", " + (fl[0] if len(fl) == 1 else "{" + ", ".join(fl) + "}")
            out = [f"dlg DLG_{i}{f}"]
            t = self.dlg_text.get(i)
            if t:
                out.append("        ; " + t[:150])
            return out
        if op in (0x4C, 0x4D):
            bg = "DEFAULT" if b[2] & 0x3F == 0x3F else en.get("BATTLE_BG", b[2] & 0x3F)
            if bg is None:
                return self.raw(b, "battle")
            fl = [f for f, m in (("NO_BLUR", 0x80), ("NO_SFX", 0x40)) if b[2] & m]
            if op == 0x4C:
                fl.append("COLLISION")
            f = "" if not fl else ", " + (fl[0] if len(fl) == 1 else "{" + ", ".join(fl) + "}")
            return [f"battle {b[1]}, {bg}{f}"]
        if op == 0x69 and self.gba:
            return [f"battle_ex ${b[3] | b[4] << 8:03x}, {hx(b[2])}, {hx(b[1])}  "
                    "; GBA: formation battle (no SNES equivalent yet)"]
        if op in (0xE5, 0xE6) and self.gba:
            return [f"{'set' if op == 0xE5 else 'clr'}_xbit {hx(b[1])}  ; GBA: switch ${0x4000 + b[1]:04x}"]
        if op in (0x59, 0x5A):
            return [f"{'fade_in' if op == 0x59 else 'fade_out'} {b[1]}"]
        if op in (0x6A, 0x6B, 0x79) or op == 0x6C:
            if op == 0x79:
                return [f"set_party_map {b[1]}, ${b[2] | b[3] << 8:03x}"]
            w = b[1] | b[2] << 8
            dd = ["UP", "RIGHT", "DOWN", "LEFT"][(w >> 12) & 3]
            if op == 0x6C:
                return [f"set_parent_map ${w & 0x1FF:03x}, {{{b[3]}, {b[4]}}}, "
                        f"{['UP', 'RIGHT', 'DOWN', 'LEFT'][b[5] & 3]}"]
            fl = [f for f, m in (("SHOW_TITLE", 0x0800), ("Z_UPPER", 0x0400),
                                 ("SET_PARENT", 0x0200)) if w & m]
            fl += [f for f, m in (("STARTUP_EVENT", 0x80), ("NO_FADE_IN", 0x40),
                                  ("SAME_SIZE", 0x20), ("CHOCOBO", 0x02), ("AIRSHIP", 0x01)) if b[5] & m]
            if op == 0x6B:
                fl.append("ASYNC")
            extra = (w & 0xC000) | (b[5] & 0x1C)
            f = "" if not fl else ", " + (fl[0] if len(fl) == 1 else "{" + ", ".join(fl) + "}")
            out = f"load_map ${w & 0x1FF:03x}, {{{b[3]}, {b[4]}}}, {dd}{f}"
            return [out] if not extra else self.raw(b, out + " (+unknown bits)")
        if op == 0x7A and self.obj(b[1]):
            return [f"obj_event {self.obj(b[1])}, {self.tgt(self.addr(p + 2))}"]
        if op == 0x7E:
            return [f"party_pos {{{b[1]}, {b[2]}}}"]
        if op in (0x80, 0x81):
            it = en.get("ITEM", b[1])
            nm = "give_item" if op == 0x80 else "take_item"
            return [f"{nm} {it}"] if it else self.raw(b, nm)
        if op == 0x83:
            if self.gba and n == 3:          # GBA: give item, 16-bit id
                i = b[1] | b[2] << 8
                it = en.get("ITEM", i)
                return [f"give_item_hi {it}"] if it and i >= 0x100 else \
                    self.raw(b, f"GBA give item ${i:03x}")
            it = en.get("ITEM", b[1] + 0x100)
            return [f"give_item_hi {it}"] if it else self.raw(b, "give_item_hi")
        if op in (0x84, 0x85):
            return [f"{'give_gil' if op == 0x84 else 'take_gil'} {b[1] | b[2] << 8}"]
        if op in (0x86, 0x87):
            a = en.get("ATTACK", b[1])
            nm = "give_genju" if op == 0x86 else "take_genju"
            return [f"{nm} {a}"] if a else self.raw(b, f"{nm} attack {hx(b[1])}")
        if op == 0x9B:
            s = en.get("SHOP", b[1])
            return [f"shop_menu {s}"] if s else self.raw(b, "shop_menu")
        if op == 0x99:
            return self.raw(b, f"party_menu {b[1] & 0x7F}")
        if op == 0xA0:
            w = b[1] | b[2] << 8
            a = self.addr(p + 3)
            return self.raw(b[:3], f"start_timer {a >> 18}, {w}") + \
                [f".faraddr ({(a >> 18) & 0x3F} << 18) | _event_addr {self.tgt(a & 0x3FFFF)}"]
        if op == 0xB0:
            return [f"loop {b[1]}"]
        if op == 0xA1:
            return [f"stop_timer {b[1]}"]
        if op == 0x58:
            v = b[1]
            names = [n for n, m in (("BG1", 0x10), ("BG2", 0x20), ("BG3", 0x40),
                                    ("SPRITES", 0x80)) if v & m]
            if not names:
                return self.raw(b, "shake")
            lay = "ALL" if len(names) == 4 else (
                names[0] if len(names) == 1 else "{" + ", ".join(names) + "}")
            return [f"shake {lay}, {v & 3}, {(v >> 2) & 3}"]
        if op == 0x44 and self.obj(b[1]):
            v = b[2]
            kind = {0x00: "NONE", 0x20: "CHOCOBO", 0x40: "MAGITEK", 0x60: "RAFT"}.get(v & 0x60)
            if v & 0x1F == 0:
                f = kind if not v & 0x80 else "{" + kind + ", SHOW_RIDER}"
                return [f"vehicle {self.obj(b[1])}, {f}"]
        if op == 0x55 and b[1] & 0x1F == 0:
            c = {0x00: "BLACK", 0x20: "RED", 0x60: "YELLOW", 0x40: "GREEN", 0xC0: "CYAN",
                 0x80: "BLUE", 0xA0: "MAGENTA", 0xE0: "WHITE"}[b[1] & 0xE0]
            return [f"flash {c}"]
        if op in (0x73, 0x74):
            # the macro ORs the layer into {x, y}, i.e. into the y byte
            lay = {0x00: "BG1", 0x40: "BG2", 0x80: "BG3"}.get(b[2] & 0xC0)
            if lay:
                a = ", ASYNC" if op == 0x74 else ""
                out = [f"mod_bg_tiles {lay}, {{{b[1]}, {b[2] & 0x3F}}}, {{{b[3]}, {b[4]}}}{a}"]
                tiles = b[5:]
                for k in range(0, len(tiles), 16):
                    out.append("        .byte " + ",".join(hx(x) for x in tiles[k:k + 16]))
                return out
        if op == 0xB2:
            return [f"call {self.tgt(self.addr(p + 1))}"]
        if op == 0xB3:
            return [f"call {self.tgt(self.addr(p + 2))}, {b[1]}"]
        if op == 0xB4:
            return [f"wait {b[1]}"]
        if op == 0xB5:
            return [f"wait_15f {b[1]}"]
        if op == 0xB6:
            return ["choice " + ", ".join(self.tgt(self.addr(p + 1 + 3 * i))
                                          for i in range((n - 1) // 3))]
        if op == 0xB7:
            return [f"if_b_switch {hx(b[1])}, {self.tgt(self.addr(p + 2))}"]
        if op in (0xB8, 0xB9):
            return [f"{'set' if op == 0xB8 else 'clr'}_b_switch {hx(b[1])}"]
        if op == 0xBC:
            return [f"loop_until ${(b[1] | b[2] << 8):04x}"]
        if op == 0xBD:
            return [f"if_rand {self.tgt(self.addr(p + 1))}"]
        if op == 0xBE:
            out = ["if_case"]
            for i in range(b[1]):
                a = self.addr(p + 2 + 3 * i)
                c = self.char(a >> 20)
                out.append(f"        case {('CHAR::' + c) if c else a >> 20}, {self.tgt(a & 0xFFFFF)}")
            return out + ["        end_case"]
        if 0xC0 <= op <= 0xCF:
            k = (op & 7) + 1
            sws = [b[1 + 2 * i] | b[2 + 2 * i] << 8 for i in range(k)]
            t = self.tgt(self.addr(p + 1 + 2 * k))
            if k == 1 and op == 0xC0:
                return [f"if_switch {self.sw(sws[0])}, {t}"]
            return [("if_any" if op < 0xC8 else "if_all")] + \
                [f"        switch {self.sw(w)}" for w in sws] + [f"        goto {t}"]
        if 0xD0 <= op <= 0xDD:
            s = (op - 0xD0) // 2 << 8 | b[1]
            return [f"{'set_switch' if op % 2 == 0 else 'clr_switch'} ${s:04x}"]
        if op == 0xE7 and self.char(b[1]):
            return [f"portrait {self.char(b[1])}"]
        if 0xE8 <= op <= 0xEB:
            return [f"{['set_var', 'add_var', 'sub_var', 'cmp_var'][op - 0xE8]} {b[1]}, ${b[2] | b[3] << 8:04x}"]
        if op in (0xF0, 0xF1):
            s = en.get("SONG", b[1] & 0x7F, hx(b[1] & 0x7F))
            f = ", PAUSE_CURRENT" if b[1] & 0x80 else ""
            if op == 0xF0:
                return [f"play_song {s}{f}"]
            return [f"fade_in_song {s}, {b[2]}{f}"]
        if op in (0xF2, 0xF3):
            return [f"{'fade_out_song' if op == 0xF2 else 'resume_song'} {b[1]}"]
        if op == 0xF4:
            return [f"sfx {b[1]}"]
        if op == 0xF5:
            return [f"sfx {b[1]}, {b[2]}, {b[3]}"]
        if op == 0xF9:
            return [f"wait_song {b[1]}"]
        names = {0x40: "char_prop", 0x44: "vehicle", 0x50: "mod_bg_pal", 0x51: "mod_bg_pal",
                 0x52: "mod_sprite_pal", 0x53: "mod_sprite_pal", 0x55: "flash",
                 0x56: "fixed_clr", 0x57: "fixed_clr", 0x58: "shake", 0x5D: "scroll_bg",
                 0x5E: "scroll_bg", 0x5F: "scroll_bg", 0x60: "load_pal", 0x61: "filter_pal",
                 0x62: "mosaic", 0x63: "flashlight", 0x64: "bg_anim_frame", 0x65: "bg_anim_rate",
                 0x70: "scroll_bg", 0x71: "scroll_bg", 0x72: "scroll_bg", 0x73: "mod_bg_tiles",
                 0x74: "mod_bg_tiles, ASYNC", 0x7F: "char_name", 0x88: "and_status",
                 0x89: "set_status", 0x8A: "toggle_status", 0x8B: "hp", 0x8C: "mp",
                 0xA1: "stop_timer", 0xA7: "pyramid_on", 0xBA: "ending", 0xEF: "play_song+vol",
                 0xF6: "spc_cmd"}
        return self.raw(b, names.get(op, f"op {hx(op)}"))
