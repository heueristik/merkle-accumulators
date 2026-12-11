# Stop a recipe on a failed command, an unset variable or a failed pipe
set shell := ["bash", "-euo", "pipefail", "-c"]

# List the recipes
default:
    @just --list

# Run every check that CI runs
check: contracts-check crates-check test-differential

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

# Run the contract tests, without the differential tests and the benchmark
contracts-test *args:
    cd contracts && forge test {{ args }}

# Run every contract check that CI runs
contracts-check: contracts-fmt-check contracts-lint contracts-static-analysis contracts-clean contracts-build contracts-test

# Show the test coverage of contracts/src
contracts-coverage:
    cd contracts && forge coverage --report summary --no-match-coverage '^(test|vendor)/'

# Run the gas benchmark, which writes its values to contracts/snapshots/AppendGasBenchmark.json, and draw its charts in contracts/docs/
contracts-benchmark:
    cd contracts && FOUNDRY_PROFILE=benchmark forge test
    jq -r --arg hash poseidon2 -f contracts/test/benchmark/bar-chart.jq contracts/snapshots/AppendGasBenchmark.json > contracts/docs/benchmark-poseidon2.svg
    jq -r --arg hash keccak256 -f contracts/test/benchmark/bar-chart.jq contracts/snapshots/AppendGasBenchmark.json > contracts/docs/benchmark-keccak256.svg
    jq -r --arg hash poseidon2 -f contracts/test/benchmark/line-chart.jq contracts/snapshots/AppendGasCurve.json > contracts/docs/benchmark-poseidon2-leaf-count.svg
    jq -r --arg hash keccak256 -f contracts/test/benchmark/line-chart.jq contracts/snapshots/AppendGasCurve.json > contracts/docs/benchmark-keccak256-leaf-count.svg

# Lint the contracts: forge lint, then solhint for the rules that forge lint lacks
contracts-lint:
    cd contracts && forge lint --deny notes
    cd contracts && bunx --bun solhint --max-warnings 0 --config .solhint.json 'src/**/*.sol'
    cd contracts && bunx --bun solhint --max-warnings 0 --config .solhint.other.json 'test/**/*.sol'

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

# --- Crates ---

# Build the crates
crates-build *args:
    cargo build --all-targets {{ args }}

# Run the crate tests, with the known-answer tests of up to 15 million leaves
crates-test *args:
    cargo test --release {{ args }}

# Show the test coverage of the crates, which needs `rustup component add llvm-tools-preview`
crates-coverage:
    #!/usr/bin/env bash
    set -euo pipefail
    export CARGO_TARGET_DIR=target/coverage
    export RUSTFLAGS="-C instrument-coverage"
    export LLVM_PROFILE_FILE="$PWD/$CARGO_TARGET_DIR/%p-%m.profraw"
    mkdir -p "${CARGO_TARGET_DIR:?}"
    rm -f "${CARGO_TARGET_DIR:?}"/*.profraw
    llvm=$(dirname "$(find "$(rustc --print sysroot)" -name llvm-profdata -type f | head -1)")
    cargo test --release -p merkle-accumulators --lib --tests --no-run --message-format=json > "$CARGO_TARGET_DIR/build.json"
    cargo test --release -p merkle-accumulators --lib --tests
    "$llvm/llvm-profdata" merge -sparse "$CARGO_TARGET_DIR"/*.profraw -o "$CARGO_TARGET_DIR/coverage.profdata"
    objects=$(jq -r 'select(.profile.test == true) | .executable | select(. != null)' "$CARGO_TARGET_DIR/build.json" | sort -u | sed 's/^/--object /' | tr '\n' ' ')
    "$llvm/llvm-cov" report --instr-profile="$CARGO_TARGET_DIR/coverage.profdata" $objects --ignore-filename-regex='(/\.cargo/|/rustc/|/tests/|/benches/)'

# Run every crate check that CI runs
crates-check: crates-fmt-check crates-lint crates-build crates-test

# Run the timing benchmark, which writes its values to target/criterion/, and draw its charts in crates/merkle-accumulators/docs/
crates-benchmark:
    cargo bench -p merkle-accumulators --bench timing
    jq -n -r --arg operation root -f crates/merkle-accumulators/benches/line-chart.jq target/criterion/*/*/*/new/estimates.json > crates/merkle-accumulators/docs/benchmark-root.svg
    jq -n -r --arg operation path-of-the-newest-leaf -f crates/merkle-accumulators/benches/line-chart.jq target/criterion/*/*/*/new/estimates.json > crates/merkle-accumulators/docs/benchmark-path-of-the-newest-leaf.svg
    jq -n -r --arg operation path-of-the-oldest-leaf -f crates/merkle-accumulators/benches/line-chart.jq target/criterion/*/*/*/new/estimates.json > crates/merkle-accumulators/docs/benchmark-path-of-the-oldest-leaf.svg

# Lint the crates
crates-lint:
    cargo clippy --all-targets --no-deps -- -D warnings

# Format the crates
crates-fmt *args:
    cargo fmt --all {{ args }}

# Check the format of the crates
crates-fmt-check:
    cargo fmt --all -- --check

# --- Both ---

# Compare the roots of the contracts with the roots of the crates on random appends
test-differential *args:
    cargo build --release -p merkle-accumulators-ffi
    cd contracts && FOUNDRY_PROFILE=differential forge test {{ args }}

# --- Publishing ---

# Publish the crate to crates.io, which needs CARGO_REGISTRY_TOKEN
crates-publish version *args: (assert-version version)
    cargo publish --locked --package merkle-accumulators {{ args }}

# Publish the contracts to soldeer.xyz, which needs SOLDEER_API_TOKEN and the project merkle-accumulators on soldeer.xyz
contracts-publish version *args: (assert-version version)
    cd contracts && forge soldeer push merkle-accumulators~{{ version }} {{ args }}

# Fail unless the version is the one that Cargo.toml declares, which both packages carry
[private]
assert-version version:
    #!/usr/bin/env bash
    set -euo pipefail
    declared=$(cargo metadata --format-version 1 --no-deps | jq -r '.packages[] | select(.name == "merkle-accumulators") | .version')
    if [[ "{{ version }}" != "$declared" ]]; then
        echo "the version {{ version }} is not the version $declared of Cargo.toml" >&2
        exit 1
    fi
