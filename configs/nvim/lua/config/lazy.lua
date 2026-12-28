local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
	vim.fn.system({
		"git",
		"clone",
		"--filter=blob:none",
		"https://github.com/folke/lazy.nvim.git",
		"--branch=stable", -- latest stable release
		lazypath,
	})
end
vim.opt.rtp:prepend(lazypath)

-- lazy.nvim rewrites its lockfile after each install and update. On the laptop
-- this directory is in the read-only Nix store, so start from a fresh copy.
local lockfile = vim.fn.stdpath("config") .. "/lazy-lock.json"
if vim.uv.fs_stat(lockfile) and not vim.uv.fs_access(lockfile, "W") then
	local lines = vim.fn.readfile(lockfile)
	vim.fn.mkdir(vim.fn.stdpath("state"), "p")
	lockfile = vim.fn.stdpath("state") .. "/lazy-lock.json"
	vim.fn.writefile(lines, lockfile)
end

require("lazy").setup({
	lockfile = lockfile,
	spec = {
		-- import your plugins
		{ import = "plugins" },
	},
	-- Configure any other settings here. See the documentation for more details.
	-- colorscheme that will be used when installing plugins.
	install = { colorscheme = { "catppuccin" } },
	-- automatically check for plugin updates
	checker = { enabled = false },
})
