---Neovim entry point: loads the `lua/core/` modules and the keys that need no plugin, in order.
---
---`core.options` runs before `core.lazy` so plugin keymaps see the leader.
---The startup order is in `docs/architecture.md` (Overview).

require("core.options")
require("core.lazy")
require("keymaps").map(require("keymaps.core"))
require("core.autocmds")
require("core.diagnostics")
