# Runs the tests with `make test`, using Neovim's own test framework.

# Neovim commit to download the framework from. Pinned because the framework
# still changes often, and the one in Neovim 0.12 can only test Neovim itself.
NVIM_TEST_VERSION ?= 7e394dbb896eaf86cb1046666dd423d512cda55f

# During a test these variables point at temporary folders. Save the user's
# values first, so the tests can still find the installed plugins and tools.
export USER_XDG_CONFIG_HOME := $(XDG_CONFIG_HOME)
export USER_XDG_DATA_HOME := $(XDG_DATA_HOME)
export USER_XDG_CACHE_HOME := $(XDG_CACHE_HOME)

# Defines `make test`. Copied from Neovim, so replace it instead of editing it.
include test/plugin_test.mk
