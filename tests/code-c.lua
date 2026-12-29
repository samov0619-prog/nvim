-- Run: nvim -n --headless -u NONE -i NONE -l tests/code-c.lua
local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
vim.opt.rtp:prepend(root)
for _, plugin in ipairs({ "nvim-lspconfig", "conform.nvim", "nvim-lint" }) do
  vim.opt.rtp:append(vim.fn.stdpath("data") .. "/lazy/" .. plugin)
end
vim.env.PATH = vim.env.PATH .. ":" .. vim.fn.stdpath("data") .. "/mason/bin"
vim.o.hidden, vim.o.swapfile, vim.o.backup, vim.o.writebackup = true, false, false, false
local api = vim.api

-- Inspect installation policy without installing tools or accessing the network.
local installed_lsp, installed_tools
package.loaded.mason = { setup = function() end }
package.loaded["config.mason-fzf-autoclose"] = { setup = function() end }
package.loaded["mason-lspconfig"] = { setup = function(opts) installed_lsp = opts.ensure_installed end }
package.loaded["mason-tool-installer"] = { setup = function(opts) installed_tools = opts.ensure_installed end }
local mason = dofile(root .. "/lua/plugins/mason-nvim.lua")
mason[1].config()
mason[2].config()
assert(vim.tbl_contains(installed_lsp, "clangd"))
assert(vim.tbl_contains(installed_tools, "clang-format"))
assert(not vim.tbl_contains(installed_tools, "clang-tidy"), "Use embedded clang-tidy, not a second CLI")

package.loaded.lazydev = { setup = function() end }
local enable, enabled = vim.lsp.enable
vim.lsp.enable = function(names) enabled = names end
dofile(root .. "/lua/plugins/nvim-lspconfig.lua")[1].config()
vim.lsp.enable = enable
assert(vim.tbl_contains(enabled, "clangd"))
assert(vim.deep_equal(vim.lsp.config.clangd.cmd, { "clangd", "--clang-tidy" }))
assert(vim.tbl_contains(vim.lsp.config.clangd.filetypes, "c"), "Inherit upstream clangd config")
require("conform.log").set_handler(function() end)
dofile(root .. "/lua/plugins/conform-nvim.lua")[1].config()
local conform = require("conform")
assert(vim.deep_equal(conform.formatters_by_ft.c, { "clang-format" }))
assert(conform.get_formatter_config("clang-format", 0).command == "clang-format", "Use the built-in formatter")
assert(conform.default_format_opts.lsp_format == "fallback")
print("PASS: Mason installation, native clangd/tidy config and built-in Conform formatter")

if vim.fn.executable("clang-format") ~= 1 or vim.fn.executable("clangd") ~= 1 then
  print("SKIP: real formatting/diagnostics checks require clang-format and clangd")
  vim.cmd("qa!")
  return
end

local directory = assert(vim.uv.fs_mkdtemp("/tmp/opencode/code-c-XXXXXX"))
local function write(name, lines) vim.fn.writefile(lines, directory .. "/" .. name) end
write(".clang-format", { "BasedOnStyle: LLVM", "IndentWidth: 4" })
write(".clang-tidy", { "Checks: '-*,readability-braces-around-statements'" })
write("compile_flags.txt", { "-xc", "-std=c17", "-Wall", "-Wextra" })
write("example.c", { "int example(int value){if(value)return 1;return 0;}" })
dofile(root .. "/lua/plugins/nvim-lint.lua")[1].config()
vim.lsp.enable("clangd")
vim.cmd.edit(vim.fn.fnameescape(directory .. "/example.c"))
vim.bo.filetype = "c"
local buf = api.nvim_get_current_buf()
local function wait(predicate, label) assert(vim.wait(15000, predicate, 10), label) end
local function has_code(code)
  for _, diagnostic in ipairs(vim.diagnostic.get(buf)) do
    if diagnostic.code == code then return true end
  end
  return false
end
wait(function() return has_code("readability-braces-around-statements") end, "Embedded clang-tidy reads project config")
local client = assert(vim.lsp.get_clients({ bufnr = buf, name = "clangd" })[1])
assert(client.config.root_dir == directory)
local disk = vim.fn.readfile(directory .. "/example.c")
local code = require("config.code")
code.format_file()
wait(function() return not code.is_running(buf) end, "C formatting finishes")
assert(vim.deep_equal(api.nvim_buf_get_lines(buf, 0, -1, false), {
  "int example(int value) {", "    if (value)", "        return 1;", "    return 0;", "}",
}), "clang-format uses project indentation")
assert(vim.deep_equal(vim.fn.readfile(directory .. "/example.c"), disk), "Formatting does not save the file")
api.nvim_buf_set_lines(buf, 0, -1, false, { "int example(void) { return unknown_name; }" })
wait(function() return has_code("undeclared_var_use") end, "clangd checks unsaved changes")
assert(vim.deep_equal(vim.fn.readfile(directory .. "/example.c"), disk), "Diagnostics do not save the file")
print("PASS: real project-aware formatting, embedded clang-tidy and unsaved compiler diagnostics")
vim.lsp.enable("clangd", false)
wait(function() return client:is_stopped() end, "clangd stops before fixture cleanup")
vim.fn.delete(directory, "rf")
vim.cmd("qa!")
