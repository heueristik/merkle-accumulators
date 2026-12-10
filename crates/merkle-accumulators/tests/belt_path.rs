mod common;

use merkle_accumulators::Error;

use common::{belt, leaf};

#[test]
fn path_of_each_leaf_verifies_against_the_root_for_each_leaf_count_up_to_300() {
    for count in 1..=300 {
        let belt = belt(count);
        let root = belt.root();
        for index in 0..count {
            let path = belt.path(index).expect("the index is below the leaf count");

            assert!(
                path.verify(&leaf(index + 1), &root),
                "count {count} index {index}"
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
            assert!(
                path.verify(&leaf(index + 1), &root),
                "the unchanged path of count {count} index {index} verifies"
            );
            for position in 0..path.siblings.len() {
                let mut changed_node = path.clone();
                changed_node.siblings[position].node.0[0] ^= 0xff;
                let mut changed_side = path.clone();
                changed_side.siblings[position].is_left ^= true;

                assert!(
                    !changed_node.verify(&leaf(index + 1), &root),
                    "count {count} index {index} sibling {position} node"
                );
                assert!(
                    !changed_side.verify(&leaf(index + 1), &root),
                    "count {count} index {index} sibling {position} side"
                );
            }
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
