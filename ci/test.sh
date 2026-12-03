#!/bin/sh
# Runs the test suite twice: current game API and the old one (no C_Container / C_Item / C_Timer),
# then the Persian mode tests.
set -e
lua5.1 tests/run.lua ./
lua5.1 -e "LEGACY=true" tests/run.lua ./
lua5.1 tests/lang.lua ./
lua5.1 tests/lang_samples.lua ./
