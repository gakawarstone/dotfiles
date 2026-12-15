local file = io.open("/proc/sys/kernel/hostname", "r")
local hostname = file and file:read("*l")
if file then file:close() end

return {
    pc = hostname == "archlinux",
    laptop = hostname == "gklaptop",
}
