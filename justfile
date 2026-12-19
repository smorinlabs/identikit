set shell := ["bash", "-cu"]

default: all

# Run read-only checks (formatter check, linter, tests)
all: fmt-check lint test

# Install / sync dependencies
sync:
    uv sync

# Format with ruff
fmt:
    uv run ruff format src tests

# Check formatting without modifying files
fmt-check:
    uv run --locked --group dev ruff format --check src tests

# Lint with ruff
lint:
    uv run --locked --group dev ruff check src tests

# Run the unit test suite with coverage (default — skips integration)
test *ARGS:
    uv run pytest {{ARGS}}

# Run a single test path
test-one PATH:
    uv run pytest -x -vv --no-cov {{PATH}}

# Run integration tests only (real git / subprocess / filesystem)
test-integration *ARGS:
    uv run pytest -m integration --no-cov -ra {{ARGS}}

# Run BOTH unit and integration suites
test-all *ARGS:
    uv run pytest -m "" {{ARGS}}

# Run the CLI in dev
run *ARGS:
    uv run identikit {{ARGS}}

# Clean build artifacts
clean:
    rm -rf dist build .pytest_cache .ruff_cache .coverage htmlcov

# Run local CI parity checks for the current OS (override via LOCAL_CI_OS_OVERRIDE=Linux|Darwin; pass --dry-run to preview)
[group('workflow')]
[positional-arguments]
ci-local *args:
    #!/usr/bin/env bash
    set -euo pipefail
    export UV_LOCKED=1
    dry_run=0
    for arg in "$@"; do
        case "$arg" in
            --dry-run) dry_run=1 ;;
            *) echo "Unknown option for ci-local: $arg (supported: --dry-run)" >&2; exit 2 ;;
        esac
    done
    raw_os="${LOCAL_CI_OS_OVERRIDE:-$(uname -s)}"
    case "$raw_os" in
        Darwin|darwin|macOS|macos) target_os="macos" ;;
        Linux|linux)               target_os="linux" ;;
        *) echo "Unsupported OS for ci-local: ${raw_os}" >&2; exit 1 ;;
    esac
    echo "[ci-local] target_os=${target_os} (portable suite)"
    if [ "$dry_run" -eq 0 ]; then
        command -v uv >/dev/null 2>&1 || { echo "Missing prerequisite 'uv'. Install via: brew install uv" >&2; exit 1; }
    fi
    steps=(fmt-check lint test-all)
    for step in "${steps[@]}"; do
        echo "[ci-local] -> just ${step}"
        if [ "$dry_run" -eq 0 ]; then
            just "$step"
        fi
    done
