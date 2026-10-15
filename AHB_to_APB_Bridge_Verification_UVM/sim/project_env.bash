#!/bin/bash

## UVM library path
export UVM_HOME=/path/to/questasim/verilog_src/uvm-1.2

## Verify root path
export BRIDGE_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

## AHB VIP Design root path
export AHB_AGT_ROOT=$BRIDGE_ROOT/ahb_agt

## APB VIP Design root path
export APB_AGT_ROOT=$BRIDGE_ROOT/apb_agt
