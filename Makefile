NVIM ?= nvim
MINI_TEST = $(NVIM) --headless --noplugin -u tests/minimal_init.lua

.PHONY: bootstrap test test-unit test-integration lint format bench

bootstrap:
	sh scripts/bootstrap.sh

test: test-unit test-integration

test-unit: bootstrap
	$(MINI_TEST) -c "lua MiniTest.run({ collect = { find_files = function() return vim.fn.globpath('tests/unit', '*_spec.lua', true, true) end } })"

test-integration: bootstrap
	$(MINI_TEST) -c "lua MiniTest.run({ collect = { find_files = function() return vim.fn.globpath('tests/integration', '*_spec.lua', true, true) end } })"

lint:
	sh scripts/check-pure-core.sh
	stylua --check lua plugin tests
	luacheck lua plugin tests

format:
	stylua lua plugin tests

bench:
	sh scripts/startup-bench.sh
