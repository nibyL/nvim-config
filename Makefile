.PHONY: fmt fmt-check lint check test help

help:
	@echo
	@echo   Neovim config - quality targets
	@echo   --------------------------------
	@echo   make fmt        - Format Lua files with stylua (modifies files)
	@echo   make fmt-check  - Check formatting without modifying files
	@echo   make lint       - Lint Lua files with luacheck
	@echo   make check      - Run fmt-check + lint (what CI runs)
	@echo   make test       - Run plenary test suite
	@echo   make help       - Show this message
	@echo

fmt:
	@echo Formatting Lua files...
	stylua lua/ init.lua tests/
	@echo Done.

fmt-check:
	@echo Checking Lua formatting...
	stylua --check lua/ init.lua tests/
	@echo Done.

lint:
	@echo Linting Lua files...
	luacheck init.lua lua tests
	@echo Done.

check: fmt-check lint
	@echo
	@echo All checks passed.

test:
	@echo Running tests...
	nvim --headless -u tests/minimal_init.lua -c "PlenaryBustedDirectory tests/ {minimal_init = 'tests/minimal_init.lua'}"
	@echo Done.
