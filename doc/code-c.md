# C tooling

- Mason installs `clang-format` and `clangd`.
- Conform uses its built-in `clang-format` formatter for C. `<leader>cf` formats
  the buffer without saving it. Native `.clang-format` / `_clang-format`
  discovery and LLVM's fallback style apply; no editor-wide style is forced.
- `clangd --clang-tidy` provides compiler diagnostics, supported clang-tidy
  checks, navigation, completion and code actions (`<leader>lca`). It reads
  `.clang-tidy` and `.clangd`; no separate nvim-lint process duplicates its checks.
  Not all standalone clang-tidy checks are available inside clangd.
- For real projects, expose the build system's `compile_commands.json` to clangd
  so it knows include paths, defines and language flags. Alternatively use
  `compile_flags.txt` for simple projects. The editor does not generate a database
  or build the project.
- Conform's existing LSP fallback can format via clangd if the standalone
  formatter is unavailable.

After restarting Neovim, check installation in `:Mason`. In a C file, use
`:checkhealth vim.lsp` and `:ConformInfo` to inspect the active tools.

## Tests

```fish
nvim -n --headless -u NONE -i NONE -l /home/samov/.config/nvim/tests/code-c.lua
```

Configuration checks need only the installed Neovim plugins. Integration checks
also need runnable `clang-format` and `clangd` on PATH or in Mason's bin directory;
otherwise they are explicitly skipped.

References: [Mason registry](https://mason-registry.dev/registry/list),
[clangd checks and formatting](https://clangd.llvm.org/features),
[project setup](https://clangd.llvm.org/installation#project-setup).
