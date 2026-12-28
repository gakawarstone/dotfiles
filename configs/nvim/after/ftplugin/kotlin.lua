local mason = require("plugins.mason")
mason.ensure_installed({ "kotlin-language-server", "ktlint" })

if mason.use_external_tools and vim.fn.executable("kotlin-lsp") == 1 then
	vim.lsp.config("kotlin_lsp", { cmd = { "intellij-server", "--stdio" } })
	vim.lsp.enable("kotlin_lsp")
else
	vim.lsp.enable("kotlin_language_server")
end

require("conform").formatters_by_ft.kotlin = { "ktlint", timeout_ms = 10000 }
