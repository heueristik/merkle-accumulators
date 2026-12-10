# Stop a recipe on a failed command, an unset variable or a failed pipe
set shell := ["bash", "-euo", "pipefail", "-c"]

# List the recipes
default:
    @just --list

# Run every check that CI runs
check: contracts-check

# --- Contracts ---

# Install the Soldeer dependencies of the contracts
contracts-deps:
    cd contracts && forge soldeer install

# Install the contract tooling from the lockfile
contracts-tooling:
    cd contracts && bun install --frozen-lockfile

# Remove the build artifacts of the contracts
contracts-clean:
    cd contracts && forge clean

# Build the contracts
contracts-build *args:
    cd contracts && forge build {{ args }}

# Run the contract tests
contracts-test *args:
    cd contracts && forge test {{ args }}

# Run every contract check that CI runs
contracts-check: contracts-fmt-check contracts-lint contracts-static-analysis contracts-clean contracts-build contracts-test

# Show the test coverage of contracts/src, for which the target is 100%
contracts-coverage:
    cd contracts && forge coverage --ir-minimum --report summary --no-match-coverage '^(test|vendor)/'

# Lint the contracts: forge lint, then solhint for the rules that forge lint lacks
contracts-lint:
    cd contracts && forge lint --deny notes
    cd contracts && bunx --bun solhint --config .solhint.json 'src/**/*.sol'
    cd contracts && bunx --bun solhint --config .solhint.other.json 'test/**/*.sol'

# Run slither on the contracts
contracts-static-analysis:
    cd contracts && slither .
    cd contracts && forge clean

# Format the contracts
contracts-fmt *args:
    cd contracts && forge fmt {{ args }}

# Check the format of the contracts
contracts-fmt-check:
    cd contracts && forge fmt --check
