local M = {}

M.servers = { "pyright", "ts_ls", "gopls", "lua_ls", "bashls", "jdtls", "clangd" }

M.parsers = {
	"bash", "css", "diff", "dockerfile", "go", "gomod", "html", "java", "javascript", "json",
	"lua", "luadoc", "markdown", "markdown_inline", "python", "query", "regex", "rust", "sql",
	"toml", "tsx", "typescript", "vim", "vimdoc", "xml", "yaml",
}

function M.install()
	-- Lazy installs missing plugins on startup.
	local lazy_plugin = require("lazy.core.plugin")
	for _, plugin in ipairs(require("lazy").plugins()) do
		assert(plugin._.installed and not lazy_plugin.has_errors(plugin), "Plugin setup failed: " .. plugin.name)
	end

	vim.cmd("Lazy! load mason.nvim")
	local registry = require("mason-registry")
	registry.refresh()
	local packages = require("mason-lspconfig").get_mappings().lspconfig_to_package
	local missing = {}
	for _, server in ipairs(M.servers) do
		local package = assert(packages[server], "No Mason package for " .. server)
		if not registry.is_installed(package) then
			table.insert(missing, package)
		end
	end
	if #missing > 0 then
		print("Installing Mason packages: " .. table.concat(missing, ", "))
		vim.cmd.MasonInstall({ args = vim.list_extend({ "--quiet" }, missing) })
		for _, package in ipairs(missing) do
			assert(registry.is_installed(package), "Mason package missing: " .. package)
		end
	end

	local treesitter = require("nvim-treesitter")
	treesitter.install(M.parsers):wait(300000)
	local installed = treesitter.get_installed()
	for _, parser in ipairs(M.parsers) do
		assert(vim.list_contains(installed, parser), "Tree-sitter parser missing: " .. parser)
	end
end

return M
