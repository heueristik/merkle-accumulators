//! Checks the membership paths of the growing-depth Merkle tree.

mod common;

use merkle_accumulators::Error;

use common::{assert_verify_fails_on_each_changed_sibling, growing_depth_tree, leaf};

#[test]
fn path_of_each_leaf_verifies_against_the_root_for_each_leaf_count_up_to_300() {
    for count in 1..=300 {
        let tree = growing_depth_tree(count);
        let root = tree.root();

        for index in 0..count {
            let path = tree.path(index).expect("the index is below the leaf count");

            assert!(
                path.verify(&leaf(index + 1), &root),
                "count {count} index {index}"
            );
            assert_eq!(
                path.siblings.len(),
                tree.depth() as usize,
                "the path of count {count} index {index} has one sibling for each level"
            );
        }
    }
}

#[test]
fn verify_fails_on_a_path_with_a_changed_sibling_node_or_side() {
    for count in 1..=64 {
        let tree = growing_depth_tree(count);
        let root = tree.root();

        for index in 0..count {
            let path = tree.path(index).expect("the index is below the leaf count");

            assert_verify_fails_on_each_changed_sibling(
                &path,
                &leaf(index + 1),
                &root,
                &format!("count {count} index {index}"),
            );
        }
    }
}

#[test]
fn path_errors_on_an_index_outside_the_tree() {
    assert_eq!(
        growing_depth_tree(5).path(5),
        Err(Error::IndexOutOfRange {
            index: 5,
            leaf_count: 5
        })
    );
}
