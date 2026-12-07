return {
  'neovim/nvim-lspconfig',

  event = { "BufReadPre", "BufNewFile" },

  init = function()
    local ok, wk = pcall(require, "which-key")
    if ok then
      wk.add({
        { "<leader>l", group = "[l]sp ..." },
        { "<leader>lg", group = "[g]oto ...", },
      })
    end
  end,

  keys = {
    { "<leader>lgD", vim.lsp.buf.declaration,                            desc = "LSP: goto [D]eclaration" },
    { "<leader>lgd", "<cmd>Telescope lsp_definitions<CR>",               desc = "LSP: goto [d]efinition" },
    { "<leader>lgr", "<cmd>Telescope lsp_references<CR>",                desc = "LSP: goto [r]eferences" },
    { "<leader>lgi", "<cmd>Telescope lsp_implementations<CR>",           desc = "LSP: goto [i]mplementation" },
    { "<leader>lgt", "<cmd>Telescope lsp_type_definitions<CR>",          desc = "LSP: goto [t]ype definition" },
    { "<leader>lgs", "<cmd>Telescope lsp_document_symbols<CR>",          desc = "LSP: goto document [s]ymbols" },
    { "<leader>lgw", "<cmd>Telescope lsp_dynamic_workspace_symbols<CR>", desc = "LSP: goto [w]orkspace symbols" },
    { "<leader>lr",  vim.lsp.buf.rename,                                 desc = "LSP: [r]ename symbol" },
    { "<leader>lc",  vim.lsp.buf.code_action,                            desc = "LSP: [c]ode action" },
    { "<leader>lK",  vim.lsp.buf.hover,                                  desc = "LSP: symbol documentation" },
    { "<leader>ld",  vim.diagnostic.open_float,                          desc = "LSP: show [d]iagnostic" },
  },

  config = function()
    local lifecycle = vim.api.nvim_create_augroup('lsp-highlight', { clear = true })
    local highlights = vim.api.nvim_create_augroup('lsp-highlight-buffer', { clear = true })
    local method = 'textDocument/documentHighlight'

    vim.api.nvim_create_autocmd('LspAttach', {
      group = lifecycle,
      callback = function(event)
        local client = vim.lsp.get_client_by_id(event.data.client_id)
        if client and client:supports_method(method, event.buf) then
          vim.api.nvim_clear_autocmds({ group = highlights, buffer = event.buf })
          vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
            group = highlights,
            buffer = event.buf,
            callback = vim.lsp.buf.document_highlight,
          })

          vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
            group = highlights,
            buffer = event.buf,
            callback = vim.lsp.buf.clear_references,
          })
        end
      end,
    })

    vim.api.nvim_create_autocmd('LspDetach', {
      group = lifecycle,
      callback = function(event)
        for _, client in ipairs(vim.lsp.get_clients({ bufnr = event.buf, method = method })) do
          if client.id ~= event.data.client_id then
            return
          end
        end
        vim.api.nvim_clear_autocmds({ group = highlights, buffer = event.buf })
        vim.api.nvim_buf_call(event.buf, vim.lsp.buf.clear_references)
      end,
    })
  end
}
