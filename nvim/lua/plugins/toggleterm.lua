-- Terminal inside Neovim: Ctrl+\ toggles a split at the bottom.
-- No Esc / Ctrl+hjkl overrides in the terminal: they would break zsh VI mode,
-- Ctrl+L (clear) and Ctrl+K (kill line). Use Ctrl+\ Ctrl+n for normal mode.
return {
	"akinsho/toggleterm.nvim",
	version = "*",
	keys = { [[<C-\>]] },
	opts = {
		open_mapping = [[<C-\>]],
		direction = "horizontal",
		size = 15,
		shade_terminals = false,
	},
}
