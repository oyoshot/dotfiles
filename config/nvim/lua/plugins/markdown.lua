return {
	"MeanderingProgrammer/markdown.nvim",
	-- FileType patterns match the whole value, so list the compound type that
	-- core/options.lua sets for .mdx too.
	ft = { "markdown", "markdown.mdx" },
	name = "render-markdown", -- Only needed if you have another plugin named markdown.nvim
	config = function()
		require("render-markdown").setup({})
	end,
}
