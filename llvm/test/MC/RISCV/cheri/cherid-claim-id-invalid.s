# RUN: not llvm-mc -triple=riscv64 -mattr=+xcheri < %s 2>&1 | FileCheck %s

# CHECK: error: invalid operand for instruction
cclaimid ca0, ca1, ca2
# CHECK: error: invalid operand for instruction
cclaimid a0, a1, ca2
# CHECK: error: invalid operand for instruction
cclaimid a0, ca1, a2
