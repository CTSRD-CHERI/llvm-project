# RUN: llvm-mc -triple=riscv64 -mattr=+xcheri -show-encoding < %s | FileCheck %s
# RUN: llvm-mc -triple=riscv64 -mattr=+xcheri -filetype=obj < %s | llvm-objdump --mattr=+xcheri -d - | FileCheck %s --check-prefix=OBJ

# CHECK: csetidloc ca0, ca1, ca2
# CHECK-SAME: encoding: [0x5b,0x85,0xc5,0x36]
# OBJ: csetidloc ca0, ca1, ca2
csetidloc ca0, ca1, ca2
# CHECK: csetid ca0, ca1, ca2, a3
# CHECK-SAME: encoding: [0x7b,0x85,0xc5,0x68]
# OBJ: csetid ca0, ca1, ca2, a3
csetid ca0, ca1, ca2, a3
