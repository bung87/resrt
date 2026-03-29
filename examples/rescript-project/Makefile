# ReScript Runtime Integration Makefile
# Provides workflow: .res -> .bs.js -> execution

# Configuration
RESRT_ROOT := ../..
BUILD_DIR := $(RESRT_ROOT)/build
RESRT_EXEC := $(BUILD_DIR)/examples/rescript_exec
RESCRIPT := npx rescript

# Source files
RES_SOURCES := $(wildcard src/*.res)
JS_OUTPUTS := $(RES_SOURCES:.res=.bs.js)

# Colors for output
BLUE := \033[36m
GREEN := \033[32m
YELLOW := \033[33m
RED := \033[31m
NC := \033[0m # No Color

.PHONY: all build clean test setup run run-hello run-math run-data run-option run-main

# Default target
all: build test

# Setup: Check prerequisites
setup:
	@echo "$(BLUE)Checking prerequisites...$(NC)"
	@which node > /dev/null || (echo "$(RED)Node.js not found. Please install Node.js$(NC)" && exit 1)
	@which npx > /dev/null || (echo "$(RED)npx not found. Please install npm$(NC)" && exit 1)
	@test -f $(RESRT_EXEC) || (echo "$(RED)resrt not built. Run: cd $(RESRT_ROOT) && mkdir build && cd build && cmake .. && make$(NC)" && exit 1)
	@echo "$(GREEN)✓ All prerequisites met$(NC)"

# Build ReScript sources
build: setup $(JS_OUTPUTS)
	@echo "$(GREEN)✓ Build complete$(NC)"

# Compile .res to .bs.js
%.bs.js: %.res
	@echo "$(BLUE)Compiling $<...$(NC)"
	$(RESCRIPT) build
	@test -f $@ || (echo "$(RED)Failed to generate $@$(NC)" && exit 1)
	@echo "$(GREEN)  ✓ Generated $@$(NC)"

# Clean generated files
clean:
	@echo "$(YELLOW)Cleaning...$(NC)"
	$(RESCRIPT) clean
	rm -f src/*.bs.js src/*.js
	rm -rf lib
	@echo "$(GREEN)✓ Clean complete$(NC)"

# Test all files
test: run-hello run-math run-data run-option run-main
	@echo ""
	@echo "$(GREEN)========================================$(NC)"
	@echo "$(GREEN)  All ReScript integration tests passed!$(NC)"
	@echo "$(GREEN)========================================$(NC)"

# Run individual test files
run-hello: src/Hello.bs.js
	@echo ""
	@echo "$(BLUE)Running Hello.bs.js...$(NC)"
	$(RESRT_EXEC) $<

run-math: src/Math.bs.js
	@echo ""
	@echo "$(BLUE)Running Math.bs.js...$(NC)"
	$(RESRT_EXEC) $<

run-data: src/Data.bs.js
	@echo ""
	@echo "$(BLUE)Running Data.bs.js...$(NC)"
	$(RESRT_EXEC) $<

run-option: src/OptionResult.bs.js
	@echo ""
	@echo "$(BLUE)Running OptionResult.bs.js...$(NC)"
	$(RESRT_EXEC) $<

run-main: src/Main.bs.js
	@echo ""
	@echo "$(BLUE)Running Main.bs.js...$(NC)"
	$(RESRT_EXEC) $<

# Quick run with compiled output
run: src/Main.bs.js
	$(RESRT_EXEC) $<

# Build and run in one step
quick:
	$(RESCRIPT) build && $(RESRT_EXEC) src/Main.bs.js

# Debug: Show generated JS for a file
debug-%: src/%.bs.js
	@echo "$(BLUE)Generated JavaScript for $*:$(NC)"
	@echo "----------------------------------------"
	@cat $<
	@echo "----------------------------------------"

# Help
help:
	@echo "ReScript Runtime Integration - Available targets:"
	@echo ""
	@echo "  $(GREEN)make setup$(NC)      - Check prerequisites"
	@echo "  $(GREEN)make build$(NC)      - Compile all .res files to .bs.js"
	@echo "  $(GREEN)make test$(NC)       - Run all test files"
	@echo "  $(GREEN)make run$(NC)        - Build and run Main.bs.js"
	@echo "  $(GREEN)make quick$(NC)      - Fast build + run"
	@echo "  $(GREEN)make clean$(NC)      - Remove generated files"
	@echo ""
	@echo "  Individual tests:"
	@echo "    $(YELLOW)make run-hello$(NC)   - Run Hello.bs.js"
	@echo "    $(YELLOW)make run-math$(NC)    - Run Math.bs.js"
	@echo "    $(YELLOW)make run-data$(NC)    - Run Data.bs.js"
	@echo "    $(YELLOW)make run-option$(NC)  - Run OptionResult.bs.js"
	@echo "    $(YELLOW)make run-main$(NC)    - Run Main.bs.js"
	@echo ""
	@echo "  Debug:"
	@echo "    $(YELLOW)make debug-Hello$(NC)  - Show generated JS for Hello.res"
	@echo ""
