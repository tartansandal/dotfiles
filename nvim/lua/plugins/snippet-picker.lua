-- <leader>se: fuzzy-search the snippets blink would offer in this buffer
-- (snippets/, snippets.local/, friendly-snippets) and expand the chosen one
-- at the cursor.
--
-- blink has no public API for listing snippets, so this builds a registry from
-- blink's internal snippet modules with the same options as its snippets
-- source. A blink update that moves those internals breaks only this picker,
-- not completion. The registry is rebuilt on each call, so edits to snippet
-- files show up here without a restart.

local function pick_snippet()
  local opts = require("blink.cmp.config").sources.providers.snippets.opts or {}
  local registry = require("blink.cmp.sources.snippets.default.registry").new(opts)
  local utils = require("blink.cmp.sources.snippets.utils")
  local ft = vim.bo.filetype

  -- Same order as blink's snippets source: global, extended, then filetype.
  local snippets = registry:get_global_snippets()
  vim.list_extend(snippets, registry:get_extended_snippets(ft))
  vim.list_extend(snippets, registry:get_snippets_for_ft(ft))

  local width = 0
  for _, s in ipairs(snippets) do
    width = math.max(width, vim.api.nvim_strwidth(s.prefix))
  end

  -- Scopes blink's per-expansion variable cache (any value but -1).
  local preview_key = vim.uv.hrtime()
  local items = {}
  for i, s in ipairs(snippets) do
    local body = type(s.body) == "table" and table.concat(s.body, "\n") or s.body
    -- read_snippet falls back to the snippet's key for a missing description,
    -- which usually just repeats the prefix.
    local desc = s.description ~= s.prefix and s.description or ""
    -- Preview the body as it would read once inserted: variables resolved
    -- for this buffer, placeholders showing their defaults.
    local parsed = utils.safe_parse(registry:expand_vars(body, preview_key))
    items[i] = {
      idx = i,
      text = s.prefix .. " " .. desc,
      prefix = s.prefix,
      desc = desc,
      body = body,
      preview = { text = parsed and tostring(parsed) or body, ft = ft },
    }
  end

  Snacks.picker({
    title = "Snippets",
    items = items,
    preview = "preview",
    format = function(item)
      local pad = string.rep(" ", width - vim.api.nvim_strwidth(item.prefix) + 2)
      return {
        { item.prefix .. pad, "Special" },
        { item.desc, "Comment" },
      }
    end,
    confirm = function(picker, item)
      picker:close()
      if not item then
        return
      end
      vim.schedule(function()
        -- Resolve blink's variables ($CURRENT_YEAR, $LINE_COMMENT, ...).
        vim.snippet.expand(registry:expand_vars(item.body, vim.uv.hrtime()))
      end)
    end,
  })
end

return {
  {
    "saghen/blink.cmp",
    -- Declared on blink so the key loads it: completion is otherwise lazy-loaded
    -- on InsertEnter, and the picker reads blink's resolved config.
    keys = {
      { "<leader>se", pick_snippet, desc = "Snippets" },
    },
  },
}
