# RUN: llvm-mc -triple=riscv64 -mattr=+xcheri -show-encoding < %s | FileCheck %s
# RUN: llvm-mc -triple=riscv64 -mattr=+xcheri -filetype=obj < %s | llvm-objdump --mattr=+xcheri -d - | FileCheck %s --check-prefix=OBJ

# CHECK: cclaimid a0, ca1, ca2
# CHECK-SAME: encoding: [0x5b,0x85,0xc5,0x38]
# OBJ: cclaimid a0, ca1, ca2
cclaimid a0, ca1, ca2
# CHECK: cclaimid zero, ca1, ca2
# CHECK-SAME: encoding: [0x5b,0x80,0xc5,0x38]
# OBJ: cclaimid zero, ca1, ca2
cclaimid zero, ca1, ca2
# CHECK: cclaimid a0, ca0, ca0
# CHECK-SAME: encoding: [0x5b,0x05,0xa5,0x38]
# OBJ: cclaimid a0, ca0, ca0
cclaimid a0, ca0, ca0
