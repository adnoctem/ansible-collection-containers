# Copyright Ad Noctem Collective
# SPDX-License-Identifier: MIT

DBG_MAKEFILE ?=
ifeq ($(DBG_MAKEFILE),1)
$(warning ***** starting Makefile for goal(s) "$(MAKECMDGOALS)")
$(warning ***** $(shell date))
else
# If we're not debugging the Makefile, don't echo recipes.
MAKEFLAGS += -s
endif

# -------------------------------------
# Configuration
# -------------------------------------

SHELL := /bin/bash

export ROOT_DIR = $(shell git rev-parse --show-toplevel)
export PROJ_NAME = $(shell basename "$(ROOT_DIR)")

# ---------------------------
# Constants
# ---------------------------

OUT_DIR := $(ROOT_DIR)/dist
BUILD_DIR := $(ROOT_DIR)/build
SCRIPT_DIR := $(ROOT_DIR)/scripts

# Executables
pre_commit := pre-commit
bun := bun
uv := uv
docker := docker

EXECUTABLES := $(pre_commit) $(bun) $(uv) $(docker)

# pre-commit is the one place linters and formatters are configured. These
# lists name the hooks each target runs; an ecosystem appends its own.
LINT_HOOKS := check-yaml markdownlint actionlint zizmor typos gitleaks shellcheck ansible-lint
FORMAT_HOOKS := end-of-file-fixer trailing-whitespace mixed-line-ending prettier-format shfmt

# The ansible-core releases the roles are tested on, one dependency group
# each in pyproject.toml. The first is the default.
ANSIBLE_CORE_VERSIONS := 2.22 2.21

# Ansible keeps its collections, temporary files and Galaxy cache here instead
# of in ~/.ansible, so that a test run never installs this collection where a
# playbook run from the same machine would pick it up.
export ANSIBLE_HOME := $(ROOT_DIR)/.cache/ansible

define USAGE
$(PROJ_NAME) Makefile

Targets:
--------
env            - Set up the development environment
teardown       - Remove the development environment again
lint           - Run the linting hooks from .pre-commit-config.yaml
format         - Run the formatting hooks from .pre-commit-config.yaml
test           - Run the Molecule scenarios on one ansible-core release
test-all       - Run the Molecule scenarios on every tested ansible-core release
build          - Build the collection archive into dist/
tools-check    - Check that the required tools are installed
clean          - Remove the build and distribution directories
endef

# ---------------------------
# User-defined variables
# ---------------------------
PRINT_HELP ?=
ANSIBLE_CORE ?= $(firstword $(ANSIBLE_CORE_VERSIONS))
SCENARIO ?=

# ---------------------------
# Custom functions
# ---------------------------

# The colors mean what libsh's do: green for success, yellow for a notice that
# needs attention, red for a failure, cyan for status. Everything else, above
# all instructions, is printed in the terminal's own color.
define log
 @case ${2} in \
	cyan)    echo -e "\e[36m${1}\e[0m" ;; \
	red)     echo -e "\e[31m${1}\e[0m" ;; \
	green)   echo -e "\e[32m${1}\e[0m" ;; \
	yellow)  echo -e "\e[33m${1}\e[0m" ;; \
	*)       echo -e "${1}" ;; \
 esac
endef

define log_info
 $(call log, $(1), "cyan")
endef

define log_success
 $(call log, $(1), "green")
endef

define log_notice
 $(call log, $(1), "yellow")
endef

define log_error
 $(call log, $(1), "red")
endef

# ---------------------------
#   Development Environment
# ---------------------------

define ENV_INFO
# Install the locked test tools into .venv/ and the pre-commit hook into Git.
#
# Arguments:
#   PRINT_HELP: 'y' or 'n'
endef
.PHONY: env
ifeq ($(PRINT_HELP), y)
env:
	$(info $(ENV_INFO))
else
env: tools-check
	$(uv) sync --locked
	$(pre_commit) install
	$(call log_success, "The development environment is ready.")
endif

define TEARDOWN_INFO
# Remove the development environment that 'env' created.
#
# Arguments:
#   PRINT_HELP: 'y' or 'n'
endef
.PHONY: teardown
ifeq ($(PRINT_HELP), y)
teardown:
	$(info $(TEARDOWN_INFO))
else
teardown:
	$(pre_commit) uninstall
	rm -rf $(ROOT_DIR)/.venv $(ROOT_DIR)/.cache
	$(call log_success, "Removed .venv/, .cache/ and the pre-commit hook.")
endif

# ---------------------------
#   Linting and Formatting
# ---------------------------

define LINT_INFO
# Run the linting hooks listed in LINT_HOOKS, one by one, over all files.
#
# Arguments:
#   PRINT_HELP: 'y' or 'n'
endef
.PHONY: lint
ifeq ($(PRINT_HELP), y)
lint:
	$(info $(LINT_INFO))
else
lint:
	for hook in $(LINT_HOOKS); do $(pre_commit) run --all-files "$$hook" || exit 1; done
endif

define FORMAT_INFO
# Run the formatting hooks listed in FORMAT_HOOKS, one by one, over all files.
#
# Arguments:
#   PRINT_HELP: 'y' or 'n'
endef
.PHONY: format
ifeq ($(PRINT_HELP), y)
format:
	$(info $(FORMAT_INFO))
else
format:
	for hook in $(FORMAT_HOOKS); do $(pre_commit) run --all-files "$$hook" || true; done
endif

# ---------------------------
#   Testing and Building
# ---------------------------

define TEST_INFO
# Run the Molecule scenarios in extensions/molecule/ in Docker containers, on
# Debian 13, Ubuntu 24.04 and Ubuntu 26.04. Each scenario starts its own
# containers and removes them again.
#
# Arguments:
#   ANSIBLE_CORE: the ansible-core release, one of $(ANSIBLE_CORE_VERSIONS)
#   SCENARIO: one scenario, such as 'docker'; every scenario when empty
#   PRINT_HELP: 'y' or 'n'
endef
.PHONY: test
ifeq ($(PRINT_HELP), y)
test:
	$(info $(TEST_INFO))
else
test:
	$(call log_info, "Testing with ansible-core $(ANSIBLE_CORE)..")
	$(uv) run --locked --no-default-groups --group test --group ansible-core-$(subst .,-,$(ANSIBLE_CORE)) \
		molecule test $(if $(SCENARIO),--scenario-name $(SCENARIO),--all)
endif

define TEST_ALL_INFO
# Run 'test' once for every ansible-core release in ANSIBLE_CORE_VERSIONS.
#
# Arguments:
#   SCENARIO: one scenario, such as 'docker'; every scenario when empty
#   PRINT_HELP: 'y' or 'n'
endef
.PHONY: test-all
ifeq ($(PRINT_HELP), y)
test-all:
	$(info $(TEST_ALL_INFO))
else
test-all:
	for version in $(ANSIBLE_CORE_VERSIONS); do $(MAKE) test ANSIBLE_CORE="$$version" || exit 1; done
endif

define BUILD_INFO
# Build the collection archive, adnoctem-containers-<version>.tar.gz, into
# dist/. galaxy.yml's build_ignore decides what it leaves out.
#
# Arguments:
#   PRINT_HELP: 'y' or 'n'
endef
.PHONY: build
ifeq ($(PRINT_HELP), y)
build:
	$(info $(BUILD_INFO))
else
build:
	$(uv) run --locked ansible-galaxy collection build --force --output-path $(OUT_DIR)
endif

# ---------------------------
#   Housekeeping
# ---------------------------

.PHONY: help
help:
	$(info $(USAGE))

.PHONY: tools-check
tools-check:
	$(foreach exe,$(EXECUTABLES), $(if $(shell command -v $(exe) 2> /dev/null), $(info Found $(exe)), $(info Please install $(exe))))

.PHONY: clean
clean:
	$(call log_info, "Removing the build and distribution directories..")
	rm -rf $(OUT_DIR) $(BUILD_DIR)
