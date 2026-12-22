#!/usr/bin/env python3
from generate_city_layout import main as generate_core
from generate_regional_layout import main as generate_region


if __name__ == "__main__":
    generate_core()
    generate_region()
