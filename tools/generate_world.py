#!/usr/bin/env python3
from generate_city_layout import main as generate_core
from extract_reference_map import main as extract_reference
from generate_tree_assets import main as generate_trees
from generate_regional_layout import main as generate_region


if __name__ == "__main__":
    generate_core()
    extract_reference()
    generate_trees()
    generate_region()
