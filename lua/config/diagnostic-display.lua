-- Only change presentation. Global and per-buffer enablement belong to code-review.
local M = {}
local severity = vim.diagnostic.severity
local warnings = false
local baseline = false

local function inline()
  return { severity = warnings and { min = severity.WARN } or severity.ERROR }
end

function M.apply(profile)
  baseline = profile == 'baseline'
  vim.diagnostic.config({
    virtual_text = baseline or inline(),
    signs = true,
    underline = baseline or { severity = severity.ERROR },
    update_in_insert = false,
    severity_sort = not baseline,
  })
end

function M.toggle_warnings()
  if baseline then
    vim.notify('Baseline shows all diagnostics. Use :ThemeProfile candidate to toggle warning text.')
    return
  end
  warnings = not warnings
  vim.diagnostic.config({ virtual_text = inline() })
  vim.notify('Inline warning text: ' .. (warnings and 'on' or 'off'))
end

return M
