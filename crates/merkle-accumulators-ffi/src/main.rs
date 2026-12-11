//! Runs the `MerkleMountainBelt` and the `GrowingDepthMerkleTree` of `merkle-accumulators` for the differential
//! contract tests:
//! `merkle-accumulators-ffi <command> <input>`.
//!
//! The input and the output are ABI encodings in hexadecimal with a `0x` prefix, as `vm.toString` writes them and
//! `vm.ffi` reads them:
//! - `belt-roots (bytes32[] leaves, uint256[] appendSizes)` gives `bytes32[]`, the root of the belt after each append.
//! - `growing-depth-tree-roots (bytes32[] leaves, uint256[] appendSizes)` gives `bytes32[]`, the root of the tree after
//!   each append.

use alloy_primitives::{B256, U256, hex};
use alloy_sol_types::SolValue;
use anyhow::{Context, bail, ensure};
use merkle_accumulators::{Error, GrowingDepthMerkleTree, MerkleMountainBelt};

/// An append-only list of leaves with a root.
trait Accumulator: Default {
    fn append(&mut self, leaves: &[B256]) -> Result<(), Error>;
    fn root(&self) -> B256;
}

impl Accumulator for MerkleMountainBelt {
    fn append(&mut self, leaves: &[B256]) -> Result<(), Error> {
        MerkleMountainBelt::append(self, leaves)
    }

    fn root(&self) -> B256 {
        MerkleMountainBelt::root(self)
    }
}

impl Accumulator for GrowingDepthMerkleTree {
    fn append(&mut self, leaves: &[B256]) -> Result<(), Error> {
        GrowingDepthMerkleTree::append(self, leaves)
    }

    fn root(&self) -> B256 {
        GrowingDepthMerkleTree::root(self)
    }
}

fn main() -> anyhow::Result<()> {
    let mut arguments = std::env::args().skip(1);
    let (Some(command), Some(input), None) = (arguments.next(), arguments.next(), arguments.next())
    else {
        bail!("usage: merkle-accumulators-ffi <belt-roots | growing-depth-tree-roots> <hex input>");
    };

    let input = hex::decode(&input).context("the input is not hexadecimal")?;
    let output = match command.as_str() {
        "belt-roots" => roots::<MerkleMountainBelt>(&input)?,
        "growing-depth-tree-roots" => roots::<GrowingDepthMerkleTree>(&input)?,
        _ => bail!("unknown command {command}"),
    };

    print!("{}", hex::encode_prefixed(output));

    Ok(())
}

/// Appends the leaves in batches of the append sizes, and returns the root after each append.
fn roots<A: Accumulator>(input: &[u8]) -> anyhow::Result<Vec<u8>> {
    let (leaves, append_sizes) = <(Vec<B256>, Vec<U256>)>::abi_decode_params(input)
        .context("the input is not (bytes32[], uint256[])")?;

    let mut accumulator = A::default();
    let mut roots = Vec::with_capacity(append_sizes.len());
    let mut next = 0usize;

    for (append, size) in append_sizes.iter().enumerate() {
        let batch = usize::try_from(*size)
            .ok()
            .and_then(|size| leaves.get(next..next.checked_add(size)?))
            .with_context(|| {
                format!(
                    "append {append} of {size} leaves goes past the {} leaves",
                    leaves.len()
                )
            })?;

        accumulator
            .append(batch)
            .with_context(|| format!("append {append} of {size} leaves fails"))?;

        roots.push(accumulator.root());
        next += batch.len();
    }

    ensure!(
        next == leaves.len(),
        "the appends take {next} of the {} leaves",
        leaves.len()
    );

    Ok(roots.abi_encode())
}
