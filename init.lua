---Neovim entry point: loads the `lua/core/` modules in order.
---
---`core.options` runs before `core.lazy` so plugin keymaps see the leader.
---Apart from `core.lazy`, nothing loaded here depends on a plugin, so the
---editor still works if one fails to load.

require("core.options")
require("core.lazy")
require("core.keymaps")
require("core.autocmds")
require("core.diagnostics")
