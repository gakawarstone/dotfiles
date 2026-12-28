local file = io.open("/proc/sys/kernel/hostname", "r")
local hostname = file and file:read("*l")
if file then file:close() end

return {
    -- The PC is called archlinux on Arch and gkpc on NixOS.
    pc = hostname == "archlinux" or hostname == "gkpc",
    laptop = hostname == "gklaptop",
}
