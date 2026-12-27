-- lua hello.lua
local names = {}

for line in io.lines("/etc/os-release") do
    local key, value = line:match("^(%w+)=(.*)$")
    if key then names[key] = value end
end

print("Hello from " .. _VERSION .. " on " .. names.NAME .. "!")
