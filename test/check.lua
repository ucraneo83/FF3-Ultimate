-- test/check.lua: one scripted check for tools/run_checks.py (Mesen2 harness, mesenh).
-- Env (frames are counted from power-on):
--   SEQ     "f:button,..."      presses held 4 frames (a b x y l r up down left right start select)
--   POKE    "f:addr=val,..."    work ram writes (hex), once
--   SPOKE   "f:offset=val,..."  save ram writes (hex), once
--   SRMLOAD path              a save file copied into save ram at frame 1
--   HOLD    "f0-f1:addr=val,..." work ram written every frame in f0..f1
--   BATTLE  "f:group"           start battle group (hex) at frame f (debug ROM field)
--   WIN     "f"                 from frame f on, monsters die (hp 0, wounded)
--   EV      "f:hex"             run these event bytes at frame f (field; an FE is appended)
--   HASH    "f,f,..."           hash video memory at these frames (and save PNG if SHOTS=1)
--   READ    "f:addr:len,..."    log work ram bytes at frame f
--   APUFAKE 1                   "the end" waits for bytes from the ending song: give them at once
--   END     last frame
-- Writes check_log.txt: "hash F XXXXXXXX pc BBAAAA", "vscroll F bg1,bg2,bg3", "ram F ADDR: .. ..", "end F pc BBAAAA".
local dir = os.getenv("BOOT_OUT") or "/tmp"
local W, S = emu.memType.snesWorkRam, emu.memType.snesSaveRam
local frame = 0
local last = tonumber(os.getenv("END") or "600")
local shots = os.getenv("SHOTS") == "1"
local log = io.open(dir .. "/check_log.txt", "w")

local seq, pokes, spokes, holds, hashes, reads, evs = {}, {}, {}, {}, {}, {}, {}
for f, b in string.gmatch(os.getenv("SEQ") or "", "(%d+):(%a+)") do seq[#seq + 1] = { tonumber(f), b } end
for f, a, v in string.gmatch(os.getenv("POKE") or "", "(%d+):(%x+)=(%x+)") do
  pokes[#pokes + 1] = { tonumber(f), tonumber(a, 16), tonumber(v, 16) } end
for f, a, v in string.gmatch(os.getenv("SPOKE") or "", "(%d+):(%x+)=(%x+)") do
  spokes[#spokes + 1] = { tonumber(f), tonumber(a, 16), tonumber(v, 16) } end
for f0, f1, a, v in string.gmatch(os.getenv("HOLD") or "", "(%d+)-(%d+):(%x+)=(%x+)") do
  holds[#holds + 1] = { tonumber(f0), tonumber(f1), tonumber(a, 16), tonumber(v, 16) } end
for f in string.gmatch(os.getenv("HASH") or "", "(%d+)") do hashes[tonumber(f)] = true end
for f, a, n in string.gmatch(os.getenv("READ") or "", "(%d+):(%x+):(%d+)") do
  reads[#reads + 1] = { tonumber(f), tonumber(a, 16), tonumber(n) } end
for f, h in string.gmatch(os.getenv("EV") or "", "(%d+):(%x+)") do evs[tonumber(f)] = h end
local bframe, bgroup = string.match(os.getenv("BATTLE") or "", "(%d+):(%x+)")
bframe = tonumber(bframe); bgroup = tonumber(bgroup or "0", 16)
local win = tonumber(os.getenv("WIN") or "")

-- WATCH "addr,n,f0": log the first n writes to this work ram word from frame f0 (debugging)
local wa, wn, wf = string.match(os.getenv("WATCH") or "", "(%x+),(%d+),?(%d*)")
if wa then
  wa, wn, wf = tonumber(wa, 16), tonumber(wn), tonumber(wf) or 0
  local count = 0
  emu.addMemoryCallback(function(addr, value)
    if count < wn and frame >= wf then
      count = count + 1
      local st = emu.getState()
      log:write(string.format("write %d %04X=%02X pc %02X%04X\n", frame, addr & 0xFFFF, value, st["cpu.k"] or 0, st["cpu.pc"] or 0))
    end
  end, emu.callbackType.write, 0x7E0000 + wa, 0x7E0000 + wa + 1, emu.cpuType.snes, emu.memType.snesMemory)
end

emu.addEventCallback(function()
  local inp = {}
  for _, p in ipairs(seq) do
    if frame >= p[1] and frame < p[1] + 4 then inp[p[2]] = true end
  end
  if next(inp) then emu.setInput(inp, 0) end
end, emu.eventType.inputPolled)

if os.getenv("APUFAKE") then
  for port, v in pairs({ [0x2141] = 2, [0x2143] = 0 }) do
    emu.addMemoryCallback(function(addr, value)
      if (emu.getState()["cpu.k"] or 0) == 0xE5 then return v end
    end, emu.callbackType.read, port, port, emu.cpuType.snes, emu.memType.snesMemory)
  end
end

local function pc()
  local st = emu.getState()
  return ((st["cpu.k"] or 0) << 16) | (st["cpu.pc"] or 0)
end

-- FNV-1a over the emulated video memory: VRAM, palettes (CGRAM) and the sprite table (OAM).
-- The frame buffer itself can't be used: the harness may read it while a frame is being
-- drawn, so animated frames hash differently from run to run; video memory is exact.
local VIDEO = { { emu.memType.snesVideoRam, 0x10000 }, { emu.memType.snesCgRam, 0x200 },
                { emu.memType.snesSpriteRam, 0x220 } }
local function screen_hash()
  local h = 0x811C9DC5
  for _, m in ipairs(VIDEO) do
    for i = 0, m[2] - 1 do
      h = ((h ~ emu.read(i, m[1])) * 0x01000193) & 0xFFFFFFFF
    end
  end
  return h
end

-- run event bytes: put them in save ram at $3000 and point the event reader there ($31:7000)
local function inject(hex)
  local i = 0
  for b in string.gmatch(hex, "%x%x") do emu.write(0x3000 + i, tonumber(b, 16), S); i = i + 1 end
  emu.write(0x3000 + i, 0xFE, S)
  emu.write(0xE5, 0x00, W); emu.write(0xE6, 0x70, W); emu.write(0xE7, 0x31, W)
  emu.write(0x5F4, 0x00, W); emu.write(0x5F5, 0x70, W); emu.write(0x5F6, 0x31, W)
  emu.write(0x594, 0x00, W); emu.write(0x595, 0x00, W); emu.write(0x596, 0xCA, W)
  emu.write(0x5C7, 1, W); emu.write(0xE8, 3, W); emu.write(0xE9, 0, W)
end

emu.addEventCallback(function()
  frame = frame + 1
  for _, p in ipairs(pokes) do if p[1] == frame then emu.write(p[2], p[3], W) end end
  for _, p in ipairs(spokes) do if p[1] == frame then emu.write(p[2], p[3], S) end end
  if frame == 1 and os.getenv("SRMLOAD") then   -- SRMLOAD=path: a save file into save ram
    local fh = io.open(os.getenv("SRMLOAD"), "rb")
    if fh then
      local d = fh:read("*a"); fh:close()
      for i = 1, #d do emu.write(i - 1, d:byte(i), S) end
    end
  end
  for _, h in ipairs(holds) do if frame >= h[1] and frame <= h[2] then emu.write(h[3], h[4], W) end end
  if evs[frame] then inject(evs[frame]) end
  if bframe == frame then          -- debug ROM: battle group in $11E0, then the battle flag
    emu.write(0x11E0, bgroup & 0xFF, W); emu.write(0x11E1, bgroup >> 8, W)
    emu.write(0x56, 1, W)
  end
  if win and frame >= win then     -- monsters: hp 0 and wounded
    for y = 8, 18, 2 do
      if emu.read(0x3BF4 + y, W) + emu.read(0x3BF5 + y, W) > 0 then
        emu.write(0x3BF4 + y, 0, W); emu.write(0x3BF5 + y, 0, W)
        emu.write(0x3EE4 + y, emu.read(0x3EE4 + y, W) | 0x80, W)
      end
    end
  end
  for _, r in ipairs(reads) do
    if r[1] == frame then
      local t = {}
      for i = 0, r[3] - 1 do t[#t + 1] = string.format("%02X", emu.read(r[2] + i, W)) end
      log:write(string.format("ram %d %04X: %s\n", frame, r[2], table.concat(t, " ")))
    end
  end
  if hashes[frame] then
    log:write(string.format("hash %d %08X pc %06X\n", frame, screen_hash(), pc()))
    local st = emu.getState()      -- vertical scroll of bg1-bg3 on the last line (the hash doesn't see it)
    log:write(string.format("vscroll %d %d,%d,%d\n", frame, st["ppu.layers[0].vscroll"] or -1,
      st["ppu.layers[1].vscroll"] or -1, st["ppu.layers[2].vscroll"] or -1))
    if shots then
      local f = io.open(string.format("%s/f%05d.png", dir, frame), "wb"); f:write(emu.takeScreenshot()); f:close()
    end
  end
  if frame >= last then
    log:write(string.format("end %d pc %06X\n", frame, pc()))
    log:close(); emu.stop(0)
  end
end, emu.eventType.endFrame)
