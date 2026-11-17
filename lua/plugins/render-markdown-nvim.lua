return {
  {
    'MeanderingProgrammer/render-markdown.nvim',
    dependencies = { 'nvim-treesitter/nvim-treesitter', 'nvim-tree/nvim-web-devicons' },
    ft = { 'markdown', 'quarto' },
    config = function()
      local zebra = require('config.markdown-zebra').setup()
      local review = require('config.markdown-review')
      require("render-markdown").setup({
        render = { diff = false },
        ignore = review.ignore,
        custom_handlers = { markdown = zebra },
        render_modes = { 'n', 'i', 'c', 't' },
        anti_conceal = {
          enabled = true,
          above = 0,
          below = 0,
        },
        html = {
          tag = {
            details = {},
            summary = { icon = '▾ ', highlight = 'RenderMarkdownInfo' },
          },
        },
        pipe_table = {
          enabled = true,
          cell = 'padded',
          wrap = true,
        },
      })
      review.setup()
      require('config.markdown-viewport').setup()
    end,
  }
}
