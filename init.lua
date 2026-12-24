---Neovim entry point: loads the `lua/core/` modules and the keys that need no plugin, in order.
---
---`core.options` runs before `core.lazy` so plugin keymaps see the leader.
---Apart from `core.lazy`, nothing loaded here depends on a plugin, so the
---editor still works if one fails to load.

require("core.options")
require("core.lazy")
require("keymaps").map(require("keymaps.core"))
require("core.autocmds")
require("core.diagnostics")
