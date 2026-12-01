-- Log the frame at which given routines execute. Env: ADDRS (name=hex,...),
-- PRESS (frames to press START, also repeats every PRESS_EVERY frames after
-- the last listed press if set), FRAMES (run length), BOOT_OUT.
local dir = os.getenv("BOOT_OUT") or "/tmp"
local total = tonumber(os.getenv("FRAMES") or "6000")
local every = tonumber(os.getenv("PRESS_EVERY") or "0")
local presses = {}
for n in string.gmatch(os.getenv("PRESS") or "", "%d+") do presses[#presses + 1] = tonumber(n) end
local frame = 0
local log = io.open(dir .. "/trace_log.txt", "w")

for name, hex in string.gmatch(os.getenv("ADDRS") or "", "([%w_]+)=(%x+)") do
  local a = tonumber(hex, 16)
  emu.addMemoryCallback(function()
    log:write(string.format("[%6d] %s\n", frame, name)); log:flush()
  end, emu.callbackType.exec, a, a, emu.cpuType.snes, emu.memType.snesMemory)
end

local function pressing()
  for _, p in ipairs(presses) do
    if frame >= p and frame < p + 6 then return true end
  end
  local lastp = presses[#presses] or 0
  return every > 0 and frame > lastp and (frame - lastp) % every < 6
end

emu.addEventCallback(function()
  if pressing() then
    local b = os.getenv("BUTTON") or "start"
    emu.setInput({ [b] = true }, 0)
  end
end, emu.eventType.inputPolled)

emu.addEventCallback(function()
  frame = frame + 1
  if frame >= total then log:close(); emu.stop() end
end, emu.eventType.endFrame)
