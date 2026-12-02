-- Debug ROM: press buttons at given frames and take screenshots.
-- Env: BOOT_OUT, PRESSES ("frame:button,..." e.g. "300:x,420:a"; a button
-- is held for 4 frames), SHOTS ("frame:name,..."), END (last frame).
local dir = os.getenv("BOOT_OUT") or "/tmp"
local frame = 0
local presses, shots = {}, {}
for f, b in string.gmatch(os.getenv("PRESSES") or "", "(%d+):(%a+)") do
  presses[#presses + 1] = { tonumber(f), b }
end
for f, n in string.gmatch(os.getenv("SHOTS") or "", "(%d+):([%w_]+)") do
  shots[tonumber(f)] = n
end
local last = tonumber(os.getenv("END") or "600")
emu.addEventCallback(function()
  for _, p in ipairs(presses) do
    if frame >= p[1] and frame < p[1] + 4 then emu.setInput({ [p[2]] = true }, 0) end
  end
end, emu.eventType.inputPolled)
emu.addEventCallback(function()
  frame = frame + 1
  if shots[frame] then
    local fh = io.open(string.format("%s/%s.png", dir, shots[frame]), "wb")
    fh:write(emu.takeScreenshot()); fh:close()
  end
  if frame >= last then
    -- DUMP="addr:len,..." (hex work ram) -> dump.txt
    local out = io.open(dir .. "/dump.txt", "w")
    for a, n in string.gmatch(os.getenv("DUMP") or "", "(%x+):(%d+)") do
      local s = a .. ":"
      for i = 0, tonumber(n) - 1 do
        s = s .. string.format(" %02X", emu.read(tonumber(a, 16) + i, emu.memType.snesWorkRam))
      end
      out:write(s .. "\n")
    end
    out:close()
    emu.stop()
  end
end, emu.eventType.endFrame)
