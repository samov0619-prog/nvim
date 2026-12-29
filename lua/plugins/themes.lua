local os_theme_file = vim.fn.expand("~/.config/theme/current_theme")

return {
  {
    "cormacrelf/dark-notify",
    lazy = false,
    cond = function()
      return vim.uv.os_uname().sysname == "Darwin"
    end,
    config = function()
      vim.fn.mkdir(vim.fn.fnamemodify(os_theme_file, ":h"), "p")

      require('dark_notify').run({
        onchange = function(mode)
          vim.fn.writefile({ mode }, os_theme_file)
        end
      })
    end
  },
  {
    'sainnhe/sonokai',
    lazy = false,
    priority = 1000,
    config = function()
      local theme = require('config.theme')
      local function read_mode()
        if vim.fn.filereadable(os_theme_file) == 1 then return vim.fn.readfile(os_theme_file)[1] end
      end
      theme.setup(read_mode())
      local ev = vim.uv.new_fs_event()
      if ev then
        ev:start(os_theme_file, {}, vim.schedule_wrap(function(err)
          if err then error(err) end
          theme.set_mode(read_mode())
        end))
      end
    end
  }
}
