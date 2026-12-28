return {
	"stevearc/conform.nvim",
	opts = {
		format_on_save = function(bufnr)
			return {
				-- Allow time for ktlint's JVM startup.
				timeout_ms = vim.bo[bufnr].filetype == "kotlin" and 10000 or 500,
				lsp_format = "fallback",
			}
		end,
	},
}
