# RUN: not llvm-mc -triple=riscv64 -mattr=+xcheri < %s 2>&1 | FileCheck %s

# CHECK: error: invalid operand for instruction
csetidloc ca0, ca1, a2
# CHECK: error: invalid operand for instruction
csetid ca0, ca1, a2, a3
# CHECK: error: invalid operand for instruction
csetid ca0, ca1, ca2, ca3
