//! Checks the membership paths of the belt.

mod common;

use merkle_accumulators::Error;

use common::{assert_verify_fails_on_each_changed_sibling, belt, leaf};

#[test]
fn path_of_each_leaf_verifies_against_the_root_for_each_leaf_count_up_to_300() {
    for count in 1..=300 {
        let belt = belt(count);
        let root = belt.root();

        for index in 0..count {
            let path = belt.path(index).expect("the index is below the leaf count");
            let k = count - index;
            // `ilog2` rounds log2 down, so a path within this bound is also within 2 log2 k + 3.
            let maximum_length = 2 * k.ilog2() + 3;

            assert!(
                path.verify(&leaf(index + 1), &root),
                "count {count} index {index}"
            );
            assert!(
                path.siblings.len() <= maximum_length as usize,
                "count {count} index {index}: the path of the {k}-th newest leaf has {} siblings, more than 2 ilog2 k + 3 = {maximum_length}",
                path.siblings.len()
            );
        }
    }
}

#[test]
fn verify_fails_on_a_path_with_a_changed_sibling_node_or_side() {
    for count in 1..=64 {
        let belt = belt(count);
        let root = belt.root();

        for index in 0..count {
            let path = belt.path(index).expect("the index is below the leaf count");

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
fn path_errors_on_an_index_outside_the_belt() {
    assert_eq!(
        belt(3).path(3),
        Err(Error::IndexOutOfRange {
            index: 3,
            leaf_count: 3
        })
    );
}
