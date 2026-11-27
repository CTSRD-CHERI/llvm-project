//===-- RISCVInstrInfoXCheri.td - XCheri RISCV instructions -*- tblgen-*---===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

//===----------------------------------------------------------------------===//
// RISC-V specific DAG Nodes.
//===----------------------------------------------------------------------===//

// Target-dependent type requirements.
def SDT_RISCVCapCall        : SDTypeProfile<0, -1, [SDTCisVT<0, CLenVT>]>;

def SDT_RISCVCheriBoolUnary : SDTypeProfile<1, 1, [
  SDTCisInt<0>, SDTCisVT<1, CLenVT>
]>;

def SDT_RISCVCheriBoolBinary : SDTypeProfile<1, 2, [
  SDTCisInt<0>, SDTCisVT<1, CLenVT>, SDTCisVT<2, CLenVT>
]>;

def SDT_RISCVLoadTGOT : SDTypeProfile<1, 2, [
  SDTCisPtrTy<0>, SDTCisSameAs<0, 1>, SDTCisInt<2>
]>;

// Target-dependent nodes.
def riscv_cap_call        : SDNode<"RISCVISD::CAP_CALL", SDT_RISCVCapCall,
                                   [SDNPHasChain, SDNPOptInGlue, SDNPOutGlue,
                                    SDNPVariadic]>;
def riscv_cap_tail        : SDNode<"RISCVISD::CAP_TAIL", SDT_RISCVCapCall,
                                   [SDNPHasChain, SDNPOptInGlue, SDNPOutGlue,
                                    SDNPVariadic]>;
def riscv_cap_tag_get     : SDNode<"RISCVISD::CAP_TAG_GET",
                                   SDT_RISCVCheriBoolUnary>;
def riscv_cap_sealed_get  : SDNode<"RISCVISD::CAP_SEALED_GET",
                                   SDT_RISCVCheriBoolUnary>;
def riscv_cap_subset_test : SDNode<"RISCVISD::CAP_SUBSET_TEST",
                                   SDT_RISCVCheriBoolBinary>;
def riscv_cap_equal_exact : SDNode<"RISCVISD::CAP_EQUAL_EXACT",
                                   SDT_RISCVCheriBoolBinary>;
def riscv_cllc            : SDNode<"RISCVISD::CLLC", SDT_RISCVSymLoad>;
def riscv_clgc            : SDNode<"RISCVISD::CLGC", SDT_RISCVSymLoad,
                                   [SDNPHasChain, SDNPMayLoad, SDNPMemOperand]>;
def riscv_cla_tls_ie      : SDNode<"RISCVISD::CLA_TLS_IE", SDT_RISCVSymLoad,
                                   [SDNPHasChain, SDNPMayLoad, SDNPMemOperand]>;
def riscv_clc_tls_gd      : SDNode<"RISCVISD::CLC_TLS_GD", SDT_RISCVSymLoad>;
def riscv_load_tgot       : SDNode<"RISCVISD::LOAD_TGOT", SDT_RISCVLoadTGOT,
                                   [SDNPHasChain, SDNPMayLoad, SDNPMemOperand]>;

//===----------------------------------------------------------------------===//
// Operand and SDNode transformation definitions.
//===----------------------------------------------------------------------===//

def cap_call_symbol : Operand<CLenVT> {
  let ParserMatchClass = CallSymbol;
}

def pseudo_cap_jump_symbol : Operand<CLenVT> {
  let ParserMatchClass = PseudoJumpSymbol;
}

def CheriZeroOffsetMemOpOperand : AsmOperandClass {
  let Name = "CheriZeroOffsetMemOpOperand";
  let RenderMethod = "addRegOperands";
  let PredicateMethod = "isGPCR";
  let ParserMethod = "parseZeroOffsetMemOp";
}

def GPCRMemZeroOffset : MemOperand<GPCR> {
  let ParserMatchClass = CheriZeroOffsetMemOpOperand;
  let PrintMethod = "printZeroOffsetMemOp";
}

def YGPRZeroOffsetMemOpOperand : AsmOperandClass {
  let Name = "YGPRZeroOffsetMemOpOperand";
  let RenderMethod = "addRegOperands";
  let PredicateMethod = "isYGPR";
  let ParserMethod = "parseZeroOffsetMemOp";
  let DiagnosticType = "InvalidYGPR";
}

def YGPRMemZeroOffset : MemOperand<GPCR> {
  let ParserMatchClass = YGPRZeroOffsetMemOpOperand;
  let PrintMethod = "printZeroOffsetMemOp";
}

def RVYCompatZeroOffsetMemOpOperand : AsmOperandClass {
  let Name = "RVYCompatZeroOffsetMemOpOperand";
  let RenderMethod = "addRegOperands";
  let PredicateMethod = "isRVYCompatGPCR";
  let ParserMethod = "parseZeroOffsetMemOp";
  let DiagnosticType = "InvalidRVYCompatGPCR";
}

def RVYCompatMemZeroOffset : MemOperand<GPCR> {
  let ParserMatchClass = RVYCompatZeroOffsetMemOpOperand;
  let PrintMethod = "printZeroOffsetMemOp";
}

def GPCRMem : MemOperand<GPCR>;
def RVYCompatGPCRMem : MemOperand<GPCR> {
  let ParserMatchClass = RVYCompatGPCROperand;
}

def CSPMem : MemOperand<CSP>;
def RVYCompatCSPMem : MemOperand<CSP> {
  let ParserMatchClass = RVYCompatCSPOperand;
}

def GPCRCMem : MemOperand<GPCRC>;
def RVYCompatGPCRCMem : MemOperand<GPCRC> {
  let ParserMatchClass = RVYCompatGPCRCOperand;
}

// A 9-bit unsigned immediate where the least significant four bits are zero.
def uimm9_lsb0000 : Operand<XLenVT>,
                    ImmLeaf<XLenVT, [{return isShiftedUInt<5, 4>(Imm);}]> {
  let ParserMatchClass = UImmAsmOperand<9, "Lsb0000">;
  let EncoderMethod = "getImmOpValue";
  let DecoderMethod = "decodeUImmOperand<9>";
  let MCOperandPredicate = [{
    int64_t Imm;
    if (!MCOp.evaluateAsConstantImm(Imm))
      return false;
    return isShiftedUInt<5, 4>(Imm);
  }];
}

// A 10-bit unsigned immediate where the least significant four bits are zero.
def uimm10_lsb0000 : Operand<XLenVT>,
                     ImmLeaf<XLenVT, [{return isShiftedUInt<6, 4>(Imm);}]> {
  let ParserMatchClass = UImmAsmOperand<10, "Lsb0000">;
  let EncoderMethod = "getImmOpValue";
  let DecoderMethod = "decodeUImmOperand<10>";
  let MCOperandPredicate = [{
    int64_t Imm;
    if (!MCOp.evaluateAsConstantImm(Imm))
      return false;
    return isShiftedUInt<6, 4>(Imm);
  }];
}

def CapFrameAddrRegImm : ComplexPattern<cPTR, 2,
                                        "SelectCapFrameAddrRegImm",
                                        [frameindex, cptradd]>;
def CapRegImm : ComplexPattern<cPTR, 2, "SelectCapRegImm">;

//===----------------------------------------------------------------------===//
// Instruction Formats
//===----------------------------------------------------------------------===//

include "RISCVInstrFormatsXCheri.td"

//===----------------------------------------------------------------------===//
// Instruction Class Templates
//===----------------------------------------------------------------------===//

let hasSideEffects = 0, mayLoad = 0, mayStore = 0 in
class Cheri_r<bits<5> funct5, string opcodestr, RegisterClass rdClass=GPR,
              DAGOperand rs1Operand=GPCR>
    : RVInstCheriSrcDst<0x7f, funct5, 0, OPC_CHERI, (outs rdClass:$rd),
                        (ins rs1Operand:$rs1), opcodestr, "$rd, $rs1">;

let hasSideEffects = 0, mayLoad = 0, mayStore = 0 in
class Cheri_rr<bits<7> funct7, string opcodestr, RegisterClass rdClass=GPCR,
               RegisterClass rs2Class=GPR, RegisterClass rs1Class=GPCR>
    : RVInstR<funct7, 0, OPC_CHERI, (outs rdClass:$rd),
              (ins rs1Class:$rs1, rs2Class:$rs2),
              opcodestr, "$rd, $rs1, $rs2">;

let hasSideEffects = 0, mayLoad = 0, mayStore = 0 in
class Cheri_ri<bits<3> funct3, string opcodestr, bit simm>
    : RVInstI<funct3, OPC_CHERI, (outs GPCR:$rd),
              (ins GPCR:$rs1, !if(simm,simm12,uimm12):$imm12),
              opcodestr, "$rd, $rs1, $imm12">;

let hasSideEffects = 1, mayLoad = 0, mayStore = 0 in
class Cheri_clear<bits<5> funct5, string opcodestr>
    : RVInstCheriClear<0x7f, funct5, 0, OPC_CHERI, (outs),
                       (ins uimm2:$quarter, uimm8:$mask),
                       opcodestr, "$quarter, $mask">;

let hasSideEffects = 0, mayLoad = 1, mayStore = 0 in
class CheriLoad_r<bits<5> op, string opcodestr, RegisterClass rdClass,
                  RegisterOperand rs1Operand>
    : RVInstCheriSrcDst<0x7d, op, 0, OPC_CHERI, (outs rdClass:$rd),
                        (ins rs1Operand:$rs1), opcodestr, "$rd, $rs1">;

let hasSideEffects = 0, mayLoad = 0, mayStore = 1 in
class CheriStore_r<bits<5> op, string opcodestr, RegisterClass rs2Class,
                   RegisterOperand rs1Operand>
    : RVInstCheriTwoSrc<0x7c, op, 0, OPC_CHERI, (outs),
                        (ins rs2Class:$rs2, rs1Operand:$rs1),
                        opcodestr, "$rs2, $rs1">;

let hasSideEffects = 0, mayLoad = 0, mayStore = 1, Constraints = "$rd = $rs2" in
class CheriStoreCond_r<bits<5> op, string opcodestr, RegisterClass rs2Class,
                       RegisterOperand rs1Operand>
    : RVInstCheriTwoSrc<0x7c, op, 0, OPC_CHERI, (outs rs2Class:$rd),
                        (ins rs2Class:$rs2, rs1Operand:$rs1),
                        opcodestr, "$rs2, $rs1">;

let hasSideEffects = 0, mayLoad = 1, mayStore = 0 in
class LR_C_r<bit aq, bit rl, bits<3> funct3, string opcodestr>
    : RVInstRAtomic<0b00010, aq, rl, funct3, OPC_AMO,
                    (outs GPCR:$rd), (ins GPRMemZeroOffset:$rs1),
                    opcodestr, "$rd, $rs1"> {
  let rs2 = 0;
}

multiclass LR_C_r_aq_rl<string clenstr, bits<3> funct3, string opcodestr> {
  def _ # clenstr       : LR_C_r<0, 0, funct3, opcodestr>;
  def _AQ_ # clenstr    : LR_C_r<1, 0, funct3, opcodestr # ".aq">;
  def _RL_ # clenstr    : LR_C_r<0, 1, funct3, opcodestr # ".rl">;
  def _AQ_RL_ # clenstr : LR_C_r<1, 1, funct3, opcodestr # ".aqrl">;
}

let hasSideEffects = 0, mayLoad = 1, mayStore = 1 in
class AMO_C_rr<bits<5> funct5, bit aq, bit rl, bits<3> funct3, string opcodestr,
               RegisterClass rdClass>
    : RVInstRAtomic<funct5, aq, rl, funct3, OPC_AMO,
                    (outs rdClass:$rd), (ins GPRMemZeroOffset:$rs1, GPCR:$rs2),
                    opcodestr, "$rd, $rs2, $rs1">;

multiclass AMO_C_rr_aq_rl<string clenstr, bits<5> funct5, bits<3> funct3,
                          string opcodestr, RegisterClass rdClass> {
  def _ # clenstr       : AMO_C_rr<funct5, 0, 0, funct3, opcodestr, rdClass>;
  def _AQ_ # clenstr    : AMO_C_rr<funct5, 1, 0, funct3, opcodestr # ".aq",
                                   rdClass>;
  def _RL_ # clenstr    : AMO_C_rr<funct5, 0, 1, funct3, opcodestr # ".rl",
                                   rdClass>;
  def _AQ_RL_ # clenstr : AMO_C_rr<funct5, 1, 1, funct3, opcodestr # ".aqrl",
                                   rdClass>;
}

multiclass CheriLoad_ri<bits<3> funct3, string opcodestr> {
  let hasSideEffects = 0, mayLoad = 1, mayStore = 0,
      DecoderNamespace = "CapModeOnly_" in
  def "" : RVInstI<funct3, OPC_LOAD, (outs GPR:$rd),
                   (ins RVYCompatGPCRMem:$rs1, simm12:$imm12), opcodestr,
                   "$rd, ${imm12}(${rs1})">;
  def : InstAlias<"c" # opcodestr # " $rd, ${imm12}(${rs1})",
                  (!cast<Instruction>(NAME) GPR:$rd, GPCRMem:$rs1, simm12:$imm12),
                  0>;
}

multiclass CheriStore_ri<bits<3> funct3, string opcodestr> {
  let hasSideEffects = 0, mayLoad = 0, mayStore = 1,
      DecoderNamespace = "CapModeOnly_" in
  def "" : RVInstS<funct3, OPC_STORE, (outs),
                   (ins GPR:$rs2, RVYCompatGPCRMem:$rs1, simm12:$imm12),
                   opcodestr, "$rs2, ${imm12}(${rs1})">;
  def : InstAlias<"c" # opcodestr # "$rs2, ${imm12}(${rs1})",
                  (!cast<Instruction>(NAME) GPR:$rs2, GPCRMem:$rs1, simm12:$imm12),
                  0>;
}


multiclass CLR_r<bit aq, bit rl, bits<3> funct3, string opcodestr,
                 string Namespace> {
  let hasSideEffects = 0, mayLoad = 1, mayStore = 0,
      DecoderNamespace = Namespace in
  def "" : RVInstRAtomic<0b00010, aq, rl, funct3, OPC_AMO,
                         (outs GPR:$rd), (ins RVYCompatMemZeroOffset:$rs1),
                         opcodestr, "$rd, $rs1"> {
    let rs2 = 0;
  }
  def : InstAlias<"c" # opcodestr # "$rd, $rs1",
                  (!cast<Instruction>(NAME) GPR:$rd, GPCRMemZeroOffset:$rs1),
                  0>;
}

multiclass CLR_r_aq_rl<bits<3> funct3, string opcodestr,
                       string Namespace = "CapModeOnly_"> {
  defm ""     : CLR_r<0, 0, funct3, opcodestr, Namespace>;
  defm _AQ    : CLR_r<1, 0, funct3, opcodestr # ".aq", Namespace>;
  defm _RL    : CLR_r<0, 1, funct3, opcodestr # ".rl", Namespace>;
  defm _AQ_RL : CLR_r<1, 1, funct3, opcodestr # ".aqrl", Namespace>;
}

multiclass CAMO_rr<bits<5> funct5, bit aq, bit rl, bits<3> funct3,
                   string opcodestr, string Namespace> {
  let hasSideEffects = 0, mayLoad = 1, mayStore = 1,
      DecoderNamespace = Namespace in
  def "" : RVInstRAtomic<funct5, aq, rl, funct3, OPC_AMO,
                         (outs GPR:$rd), (ins RVYCompatMemZeroOffset:$rs1, GPR:$rs2),
                         opcodestr, "$rd, $rs2, $rs1">;
  def : InstAlias<"c" # opcodestr # "$rd, $rs2, $rs1",
                  (!cast<Instruction>(NAME) GPR:$rd, GPCRMemZeroOffset:$rs1,
                   GPR:$rs2), 0>;
}

multiclass CAMO_rr_aq_rl<bits<5> funct5, bits<3> funct3, string opcodestr,
                         string Namespace = "CapModeOnly_"> {
  defm ""     : CAMO_rr<funct5, 0, 0, funct3, opcodestr, Namespace>;
  defm _AQ    : CAMO_rr<funct5, 1, 0, funct3, opcodestr # ".aq", Namespace>;
  defm _RL    : CAMO_rr<funct5, 0, 1, funct3, opcodestr # ".rl", Namespace>;
  defm _AQ_RL : CAMO_rr<funct5, 1, 1, funct3, opcodestr # ".aqrl", Namespace>;
}

multiclass CLR_C_r<bit aq, bit rl, bits<3> funct3, string opcodestr,
                   string Namespace> {
let hasSideEffects = 0, mayLoad = 1, mayStore = 0,
    DecoderNamespace = Namespace in
  def "" : RVInstRAtomic<0b00010, aq, rl, funct3, OPC_AMO,
                         (outs GPCR:$rd), (ins GPCRMemZeroOffset:$rs1),
                         opcodestr, "$rd, $rs1"> {
    let rs2 = 0;
  }
  def : InstAlias<"c" # opcodestr # "$rd, $rs1",
                  (!cast<Instruction>(NAME) GPCR:$rd, GPCRMemZeroOffset:$rs1),
                  0>;
}

multiclass CLR_C_r_aq_rl<string clenstr, bits<3> funct3, string opcodestr,
                         string Namespace = "CapModeOnly_"> {
  defm _ # clenstr       : CLR_C_r<0, 0, funct3, opcodestr, Namespace>;
  defm _AQ_ # clenstr    : CLR_C_r<1, 0, funct3, opcodestr # ".aq", Namespace>;
  defm _RL_ # clenstr    : CLR_C_r<0, 1, funct3, opcodestr # ".rl", Namespace>;
  defm _AQ_RL_ # clenstr : CLR_C_r<1, 1, funct3, opcodestr # ".aqrl", Namespace>;
}

multiclass CAMO_C_rr<bits<5> funct5, bit aq, bit rl, bits<3> funct3,
                string opcodestr, RegisterClass rdClass, string Namespace> {
  let hasSideEffects = 0, mayLoad = 1, mayStore = 1,
      DecoderNamespace = Namespace in
  def "" : RVInstRAtomic<funct5, aq, rl, funct3, OPC_AMO,
                         (outs rdClass:$rd),
                         (ins GPCRMemZeroOffset:$rs1, GPCR:$rs2),
                         opcodestr, "$rd, $rs2, $rs1">;
  def : InstAlias<"c" # opcodestr # "$rd, $rs2, $rs1",
                 (!cast<Instruction>(NAME) rdClass:$rd, GPCRMemZeroOffset:$rs1,
                  GPCR:$rs2), 0>;
}

multiclass CAMO_C_rr_aq_rl<string clenstr, bits<5> funct5, bits<3> funct3,
                          string opcodestr, RegisterClass rdClass,
                          string Namespace = "CapModeOnly_"> {
  defm _ # clenstr       : CAMO_C_rr<funct5, 0, 0, funct3, opcodestr, rdClass,
                                     Namespace>;
  defm _AQ_ # clenstr    : CAMO_C_rr<funct5, 1, 0, funct3, opcodestr # ".aq",
                                     rdClass, Namespace>;
  defm _RL_ # clenstr    : CAMO_C_rr<funct5, 0, 1, funct3, opcodestr # ".rl",
                                     rdClass, Namespace>;
  defm _AQ_RL_ # clenstr : CAMO_C_rr<funct5, 1, 1, funct3, opcodestr # ".aqrl",
                                     rdClass, Namespace>;
}

let hasSideEffects = 0, mayLoad = 1, mayStore = 0 in
class CCheriStackLoad<bits<3> funct3, string OpcodeStr,
                      RegisterClass cls, DAGOperand opnd,
                      DAGOperand rs1Operand = RVYCompatCSPMem>
    : RVInst16CI<funct3, 0b10, (outs cls:$rd), (ins rs1Operand:$rs1, opnd:$imm),
                 OpcodeStr, "$rd, ${imm}(${rs1})">;

let hasSideEffects = 0, mayLoad = 0, mayStore = 1 in
class CCheriStackStore<bits<3> funct3, string OpcodeStr,
                       RegisterClass cls, DAGOperand opnd,
                       DAGOperand rs1Operand = RVYCompatCSPMem>
    : RVInst16CSS<funct3, 0b10, (outs), (ins cls:$rs2, rs1Operand:$rs1, opnd:$imm),
                  OpcodeStr, "$rs2, ${imm}(${rs1})">;

let hasSideEffects = 0, mayLoad = 1, mayStore = 0 in
class CCheriLoad_ri<bits<3> funct3, string OpcodeStr,
                    RegisterClass cls, DAGOperand opnd,
                    DAGOperand rs1Operand = RVYCompatGPCRCMem>
    : RVInst16CL<funct3, 0b00, (outs cls:$rd), (ins rs1Operand:$rs1, opnd:$imm),
                 OpcodeStr, "$rd, ${imm}(${rs1})">;

let hasSideEffects = 0, mayLoad = 0, mayStore = 1 in
class CCheriStore_rri<bits<3> funct3, string OpcodeStr,
                      RegisterClass cls, DAGOperand opnd,
                      DAGOperand rs1Operand = RVYCompatGPCRCMem>
    : RVInst16CS<funct3, 0b00, (outs), (ins cls:$rs2, rs1Operand:$rs1, opnd:$imm),
                 OpcodeStr, "$rs2, ${imm}(${rs1})">;

let hasSideEffects = 0, mayLoad = 1, mayStore = 0 in
class CheriLoadU_r<bits<5> op, string opcodestr, RegisterClass rdClass,
                  RegisterOperand rs1Operand>
    : RVInstCheriSrcDst<0x79, op, 0, OPC_CHERI, (outs rdClass:$rd),
                        (ins rs1Operand:$rs1), opcodestr, "$rd, $rs1">;

let hasSideEffects = 0, mayLoad = 0, mayStore = 1 in
class CheriStoreU_r<bits<5> op, string opcodestr, RegisterClass rs2Class,
                   RegisterOperand rs1Operand>
    : RVInstCheriTwoSrc<0x78, op, 0, OPC_CHERI, (outs),
                        (ins rs2Class:$rs2, rs1Operand:$rs1),
                        opcodestr, "$rs2, $rs1">;

let hasSideEffects = 0, mayLoad = 0, mayStore = 1, Constraints = "$rd = $rs2" in
class CheriStoreCondU_r<bits<5> op, string opcodestr, RegisterClass rs2Class,
                       RegisterOperand rs1Operand>
    : RVInstCheriTwoSrc<0x78, op, 0, OPC_CHERI, (outs rs2Class:$rd),
                        (ins rs2Class:$rs2, rs1Operand:$rs1),
                        opcodestr, "$rs2, $rs1">;

//===----------------------------------------------------------------------===//
// Capability-Inspection Instructions
//===----------------------------------------------------------------------===//

let Predicates = [HasCheri] in {
def CGetPerm   : Cheri_r<0x0, "cgetperm">;
def : InstAlias<"gcperm $rd, $rs1", (CGetPerm GPR:$rd, GPCR:$rs1), 0>;
def : InstAlias<"ypermr $rd, $rs1", (CGetPerm GPR:$rd, YGPR:$rs1), 0>;
def CGetType   : Cheri_r<0x1, "cgettype">;
def : InstAlias<"gctype $rd, $rs1", (CGetType GPR:$rd, GPCR:$rs1), 0>;
def : InstAlias<"ytyper $rd, $rs1", (CGetType GPR:$rd, YGPR:$rs1), 0>;
def CGetBase   : Cheri_r<0x2, "cgetbase">;
def : InstAlias<"gcbase $rd, $rs1", (CGetBase GPR:$rd, GPCR:$rs1), 0>;
def : InstAlias<"ybaser $rd, $rs1", (CGetBase GPR:$rd, YGPR:$rs1), 0>;
def CGetLen    : Cheri_r<0x3, "cgetlen">;
def : InstAlias<"gclen $rd, $rs1", (CGetLen GPR:$rd, GPCR:$rs1), 0>;
def : InstAlias<"ylenr $rd, $rs1", (CGetLen GPR:$rd, YGPR:$rs1), 0>;
def CGetTag    : Cheri_r<0x4, "cgettag">;
def : InstAlias<"gctag $rd, $rs1", (CGetTag GPR:$rd, GPCR:$rs1), 0>;
def : InstAlias<"ytagr $rd, $rs1", (CGetTag GPR:$rd, YGPR:$rs1), 0>;
def CGetSealed : Cheri_r<0x5, "cgetsealed">;
def CGetOffset : Cheri_r<0x6, "cgetoffset">;
def CGetFlags  : Cheri_r<0x7, "cgetflags">;
// NB: No alias for gcmode->cgetflags since the result is inverted.
def CGetHigh   : Cheri_r<0x17, "cgethigh">;
def : InstAlias<"gchi $rd, $rs1", (CGetHigh GPR:$rd, GPCR:$rs1), 0>;
def : InstAlias<"yhir $rd, $rs1", (CGetHigh GPR:$rd, YGPR:$rs1), 0>;
// For backwards compatibility we still accept cgetaddr from assembly.
let mayStore = false, mayLoad = false, Size = 4, isCodeGenOnly = false,
hasSideEffects = false in
def PseudoCGetAddr : Pseudo<(outs GPR:$rd), (ins GPCR:$cs1), [],
                            "cgetaddr", "$rd, $cs1">;
}

//===----------------------------------------------------------------------===//
// Capability-Modification Instructions
//===----------------------------------------------------------------------===//

let Predicates = [HasCheri] in {
let defsCanBeSealed = 1 in
def CSeal           : Cheri_rr<0xb, "cseal", GPCR, GPCR>;
def CUnseal         : Cheri_rr<0xc, "cunseal", GPCR, GPCR>;
def CAndPerm        : Cheri_rr<0xd, "candperm">;
def : InstAlias<"acperm $rd, $rs1, $rs2", (CAndPerm GPCR:$rd, GPCR:$rs1, GPR:$rs2), 0>;
def CSetFlags       : Cheri_rr<0xe, "csetflags">;
// NB: No alias for scmode->csetflags since the argument is inverted.
def CSetOffset      : Cheri_rr<0xf, "csetoffset">;
def CSetAddr        : Cheri_rr<0x10, "csetaddr">;
def : InstAlias<"scaddr $rd, $rs1, $rs2", (CSetAddr GPCR:$rd, GPCR:$rs1, GPR:$rs2), 0>;
def : InstAlias<"yaddrw $rd, $rs1, $rs2", (CSetAddr YGPR:$rd, YGPR:$rs1, GPR:$rs2), 0>;
def CSetHigh        : Cheri_rr<0x16, "csethigh">;
def : InstAlias<"schi $rd, $rs1, $rs2", (CSetHigh GPCR:$rd, GPCR:$rs1, GPR:$rs2), 0>;
def : InstAlias<"yhiw $rd, $rs1, $rs2", (CSetHigh YGPR:$rd, YGPR:$rs1, GPR:$rs2), 0>;
let isReMaterializable = 1, isAsCheapAsAMove = 1 in
def CIncOffset      : Cheri_rr<0x11, "cincoffset">;
def : InstAlias<"add $cd, $cs1, $rs2",
                (CIncOffset GPCR:$cd, GPCR:$cs1, GPR:$rs2), 0>;
def : InstAlias<"yadd $cd, $cs1, $rs2",
                (CIncOffset YGPR:$cd, YGPR:$cs1, GPR:$rs2), 0>;
let isReMaterializable = 1, isAsCheapAsAMove = 1 in
def CIncOffsetImm   : Cheri_ri<0x1, "cincoffset", 1>;
def : InstAlias<"addi $cd, $cs1, $imm",
                (CIncOffsetImm GPCR:$cd, GPCR:$cs1, simm12:$imm), 0>;
def : InstAlias<"add $cd, $cs1, $imm",
                (CIncOffsetImm GPCR:$cd, GPCR:$cs1, simm12:$imm), 0>;
def : InstAlias<"yaddi $cd, $cs1, $imm",
                (CIncOffsetImm YGPR:$cd, YGPR:$cs1, simm12:$imm), 0>;
def : InstAlias<"yadd $cd, $cs1, $imm",
                (CIncOffsetImm YGPR:$cd, YGPR:$cs1, simm12:$imm), 0>;
def CSetBounds      : Cheri_rr<0x8, "csetbounds">;
def : InstAlias<"scbndsr $cd, $cs1, $rs2",
                (CSetBounds GPCR:$cd, GPCR:$cs1, GPR:$rs2), 0>;
def : InstAlias<"ybndsrw $rd, $rs1, $rs2", (CSetBounds YGPR:$rd, YGPR:$rs1, GPR:$rs2), 0>;
def CSetBoundsExact : Cheri_rr<0x9, "csetboundsexact">;
def : InstAlias<"scbnds $cd, $cs1, $rs2",
                (CSetBoundsExact GPCR:$cd, GPCR:$cs1, GPR:$rs2), 0>;
def : InstAlias<"ybndsw $cd, $cs1, $rs2",
                (CSetBoundsExact YGPR:$cd, YGPR:$cs1, GPR:$rs2), 0>;
def CSetBoundsImm   : Cheri_ri<0x2, "csetbounds", 0>;
// TODO: should restrict the valid immediates for scbnds(i)
def : InstAlias<"scbndsi $cd, $cs1, $imm",
                (CSetBoundsImm GPCR:$cd, GPCR:$cs1, uimm12:$imm), 0>;
def : InstAlias<"scbnds $cd, $cs1, $imm",
                (CSetBoundsImm GPCR:$cd, GPCR:$cs1, uimm12:$imm), 0>;
def : InstAlias<"ybndsw $cd, $cs1, $imm",
                (CSetBoundsImm YGPR:$cd, YGPR:$cs1, uimm12:$imm), 0>;
def : InstAlias<"ybndswi $rd, $rs1, $imm", (CSetBoundsImm YGPR:$rd, YGPR:$rs1, uimm12:$imm), 0>;
def CClearTag       : Cheri_r<0xb, "ccleartag", GPCR>;
let defsCanBeSealed = 1 in
def CBuildCap       : Cheri_rr<0x1d, "cbuildcap", GPCR, GPCR, GPCRC0IsDDC>;
def : InstAlias<"cbld $cd, $cs1, $cs2",
                (CBuildCap GPCR:$cd, GPCRNoC0:$cs1, GPCR:$cs2), 0>;
def : InstAlias<"ybld $cd, $cs1, $cs2",
                (CBuildCap YGPR:$cd, YGPRNoX0:$cs1, YGPR:$cs2), 0>;
def CCopyType       : Cheri_rr<0x1e, "ccopytype", GPCR, GPCR>;
let defsCanBeSealed = 1 in
def CCSeal          : Cheri_rr<0x1f, "ccseal", GPCR, GPCR>;
let defsCanBeSealed = 1 in
def CSealEntry      : Cheri_r<0x11, "csealentry", GPCR>;
def : InstAlias<"sentry $rd, $rs1", (CSealEntry GPCR:$rd, GPCR:$rs1), 0>;
def : InstAlias<"ysentry $rd, $rs1", (CSealEntry YGPR:$rd, YGPR:$rs1), 0>;
def : InstAlias<"yseale $rd, $rs1", (CSealEntry YGPR:$rd, YGPR:$rs1), 0>;

def : InstAlias<"cincoffsetimm $cd, $cs1, $imm",
                (CIncOffsetImm GPCR:$cd, GPCR:$cs1, simm12:$imm), 0>;
def : InstAlias<"csetboundsimm $cd, $cs1, $imm",
                (CSetBoundsImm GPCR:$cd, GPCR:$cs1, uimm12:$imm), 0>;
def : InstAlias<"caddi $cd, $cs1, $imm",
                (CIncOffsetImm GPCR:$cd, GPCR:$cs1, simm12:$imm), 0>;
def : InstAlias<"cadd $cd, $cs1, $rs2",
                (CIncOffset GPCR:$cd, GPCR:$cs1, GPR:$rs2), 0>;
}

//===----------------------------------------------------------------------===//
// Pointer-Arithmetic Instructions
//===----------------------------------------------------------------------===//

let Predicates = [HasCheri] in {
let hasSideEffects = 0, mayLoad = 0, mayStore = 0, isCodeGenOnly = 0,
    isAsmParserOnly = 1 in
def PseudoCSub : Pseudo<(outs GPR:$rd), (ins GPCR:$cs1, GPCR:$cs2), [],
                        "csub", "$rd, $cs1, $cs2">;
let isMoveReg = 1, isReMaterializable = 1, isAsCheapAsAMove = 1,
    defsCanBeSealed = 1 in
def CMove       : Cheri_r<0xa, "cmove", GPCR>;
def : InstAlias<"cmv $cd, $cs1", (CMove GPCR:$cd, GPCR:$cs1), 0>;
def : InstAlias<"ymv $cd, $cs1", (CMove YGPR:$cd, YGPR:$cs1), 0>;
}

//===----------------------------------------------------------------------===//
// Control-Flow Instructions
//===----------------------------------------------------------------------===//

let Predicates = [HasCheri] in {
let isCall = 1, hasSideEffects = 0, mayLoad = 0, mayStore = 0 in
def JALR_CAP : RVInstCheriSrcDst<0x7f, 0xc, 0, OPC_CHERI, (outs GPCR:$rd),
                                 (ins GPCR:$rs1), "jalr.cap", "$rd, $rs1">;

let isCall = 1, hasSideEffects = 0, mayLoad = 0, mayStore = 0 in
def JALR_PCC : RVInstCheriSrcDst<0x7f, 0x14, 0, OPC_CHERI, (outs GPR:$rd),
                                 (ins GPR:$rs1), "jalr.pcc", "$rd, $rs1">;

let isCall = 1, hasSideEffects = 0, mayLoad = 0, mayStore = 0 in
def CInvoke : RVInstCheriTwoSrc<0x7e, 0x1, 0, OPC_CHERI, (outs),
                                (ins GPCR:$rs1, GPCR:$rs2),
                                "cinvoke", "$rs1, $rs2">;

def : InstAlias<"jalr.cap $cs1", (JALR_CAP C1, GPCR:$cs1), 1>;
def : InstAlias<"jr.cap $cs1",   (JALR_CAP C0, GPCR:$cs1), 1>;
def : InstAlias<"ret.cap",       (JALR_CAP C0,        C1), 2>;

def : InstAlias<"jalr.pcc $cs1", (JALR_PCC X1, GPR:$cs1), 1>;
def : InstAlias<"jr.pcc $cs1",   (JALR_PCC X0, GPR:$cs1), 1>;
def : InstAlias<"ret.pcc",       (JALR_PCC X0,       X1), 2>;
}

//===----------------------------------------------------------------------===//
// Assertion Instructions
//===----------------------------------------------------------------------===//

let Predicates = [HasCheri] in {
def CTestSubset : Cheri_rr<0x20, "ctestsubset", GPR, GPCR, GPCRC0IsDDC>;
def : InstAlias<"scss $rd, $cs1, $cs2",
                (CTestSubset GPR:$rd, GPCRNoC0:$cs1, GPCR:$cs2), 0>;
def : InstAlias<"yss $rd, $cs1, $cs2",
                (CTestSubset GPR:$rd, YGPRNoX0:$cs1, YGPR:$cs2), 0>;
def CSEQX       : Cheri_rr<0x21, "csetequalexact", GPR, GPCR, GPCR>;

def : InstAlias<"cseqx $rd, $cs1, $cs2", (CSEQX GPR:$rd, GPCR:$cs1, GPCR:$cs2)>;
def : InstAlias<"sceq $rd, $cs1, $cs2", (CSEQX GPR:$rd, GPCR:$cs1, GPCR:$cs2), 0>;
def : InstAlias<"yeq $rd, $cs1, $cs2", (CSEQX GPR:$rd, YGPR:$cs1, YGPR:$cs2), 0>;
}

//===----------------------------------------------------------------------===//
// Special Capabilty Register Access Instructions
//===----------------------------------------------------------------------===//

let Predicates = [HasCheri] in {
let hasSideEffects = 1, mayLoad = 0, mayStore = 0 in
def CSpecialRW : RVInstCheriSCR<0x1, 0, OPC_CHERI, (outs GPCR:$rd),
                                (ins special_capreg:$imm5, GPCR:$rs1),
                                "cspecialrw", "$rd, $imm5, $rs1">;

def : InstAlias<"cspecialr $cd, $scr",
                (CSpecialRW GPCR:$cd, special_capreg:$scr,           C0)>;
def : InstAlias<"cspecialw $scr, $cs",
                (CSpecialRW       C0, special_capreg:$scr, GPCRNoC0:$cs)>;
}

//===----------------------------------------------------------------------===//
// Fast Register-Clearing Instructions
//===----------------------------------------------------------------------===//

let Predicates = [HasCheri], hasSideEffects = 1 in {
def CClear  : Cheri_clear<0xe, "cclear">;
def FPClear : Cheri_clear<0x10, "fpclear">;
}

//===----------------------------------------------------------------------===//
// Adjusting to Compressed Capability Precision Instructions
//===----------------------------------------------------------------------===//

let Predicates = [HasCheri] in {
def CRRL : Cheri_r<0x8, "croundrepresentablelength", GPR, GPR>;
def CRAM : Cheri_r<0x9, "crepresentablealignmentmask", GPR, GPR>;

def : InstAlias<"crrl $rd, $rs1", (CRRL GPR:$rd, GPR:$rs1)>;
def : InstAlias<"cram $rd, $rs1", (CRAM GPR:$rd, GPR:$rs1)>;
def : InstAlias<"yamask $rd, $rs1", (CRAM GPR:$rd, GPR:$rs1), 0>;
}

//===----------------------------------------------------------------------===//
// Tag-Memory Access Instructions
//===----------------------------------------------------------------------===//

let Predicates = [HasCheri], hasSideEffects = 0, mayLoad = 1, mayStore = 0 in
def CLoadTags : Cheri_r<0x12, "cloadtags", GPR, GPCRMemZeroOffset>;

//===----------------------------------------------------------------------===//
// Memory-Access with Explicit Address Type Instructions
//===----------------------------------------------------------------------===//

let Predicates = [HasCheri] in {
def LB_DDC  : CheriLoad_r<0b00000, "lb.ddc",  GPR, GPRMemZeroOffset>;
def LH_DDC  : CheriLoad_r<0b00001, "lh.ddc",  GPR, GPRMemZeroOffset>;
def LW_DDC  : CheriLoad_r<0b00010, "lw.ddc",  GPR, GPRMemZeroOffset>;
def LBU_DDC : CheriLoad_r<0b00100, "lbu.ddc", GPR, GPRMemZeroOffset>;
def LHU_DDC : CheriLoad_r<0b00101, "lhu.ddc", GPR, GPRMemZeroOffset>;
}

let Predicates = [HasCheri, IsRV64] in {
def LWU_DDC : CheriLoad_r<0b00110, "lwu.ddc", GPR, GPRMemZeroOffset>;
def LD_DDC  : CheriLoad_r<0b00011, "ld.ddc",  GPR, GPRMemZeroOffset>;
}

let DecoderNamespace = "RISCV32Only_",
    Predicates = [HasCheri, IsRV32] in
def LC_DDC_64  : CheriLoad_r<0b00011, "lc.ddc", GPCR, GPRMemZeroOffset>;

let Predicates = [HasCheri, IsRV64] in
def LC_DDC_128 : CheriLoad_r<0b10111, "lc.ddc", GPCR, GPRMemZeroOffset>;

let Predicates = [HasCheri] in {
def SB_DDC  : CheriStore_r<0b00000, "sb.ddc", GPR, GPRMemZeroOffset>;
def SH_DDC  : CheriStore_r<0b00001, "sh.ddc", GPR, GPRMemZeroOffset>;
def SW_DDC  : CheriStore_r<0b00010, "sw.ddc", GPR, GPRMemZeroOffset>;
}

let Predicates = [HasCheri, IsRV64] in {
def SD_DDC  : CheriStore_r<0b00011, "sd.ddc", GPR, GPRMemZeroOffset>;
}

let DecoderNamespace = "RISCV32Only_",
    Predicates = [HasCheri, IsRV32] in
def SC_DDC_64  : CheriStore_r<0b00011, "sc.ddc", GPCR, GPRMemZeroOffset>;

let Predicates = [HasCheri, IsRV64] in
def SC_DDC_128 : CheriStore_r<0b00100, "sc.ddc", GPCR, GPRMemZeroOffset>;

let Predicates = [HasCheri] in {
def LB_CAP  : CheriLoad_r<0b01000, "lb.cap",  GPR, GPCRMemZeroOffset>;
def LH_CAP  : CheriLoad_r<0b01001, "lh.cap",  GPR, GPCRMemZeroOffset>;
def LW_CAP  : CheriLoad_r<0b01010, "lw.cap",  GPR, GPCRMemZeroOffset>;
def LBU_CAP : CheriLoad_r<0b01100, "lbu.cap", GPR, GPCRMemZeroOffset>;
def LHU_CAP : CheriLoad_r<0b01101, "lhu.cap", GPR, GPCRMemZeroOffset>;
}

let Predicates = [HasCheri, IsRV64] in {
def LWU_CAP : CheriLoad_r<0b01110, "lwu.cap", GPR, GPCRMemZeroOffset>;
def LD_CAP  : CheriLoad_r<0b01011, "ld.cap",  GPR, GPCRMemZeroOffset>;
}

let DecoderNamespace = "RISCV32Only_",
    Predicates = [HasCheri, IsRV32] in
def LC_CAP_64  : CheriLoad_r<0b01011, "lc.cap", GPCR, GPCRMemZeroOffset>;

let Predicates = [HasCheri, IsRV64] in
def LC_CAP_128 : CheriLoad_r<0b11111, "lc.cap", GPCR, GPCRMemZeroOffset>;

let Predicates = [HasCheri] in {
def SB_CAP  : CheriStore_r<0b01000, "sb.cap", GPR, GPCRMemZeroOffset>;
def SH_CAP  : CheriStore_r<0b01001, "sh.cap", GPR, GPCRMemZeroOffset>;
def SW_CAP  : CheriStore_r<0b01010, "sw.cap", GPR, GPCRMemZeroOffset>;
}

let Predicates = [HasCheri, IsRV64] in {
def SD_CAP  : CheriStore_r<0b01011, "sd.cap", GPR, GPCRMemZeroOffset>;
}

let DecoderNamespace = "RISCV32Only_",
    Predicates = [HasCheri, IsRV32] in
def SC_CAP_64  : CheriStore_r<0b01011, "sc.cap", GPCR, GPCRMemZeroOffset>;

let Predicates = [HasCheri, IsRV64] in
def SC_CAP_128 : CheriStore_r<0b01100, "sc.cap", GPCR, GPCRMemZeroOffset>;

let Predicates = [HasCheri, HasStdExtA] in {
def LR_B_DDC  : CheriLoad_r<0b10000, "lr.b.ddc",  GPR, GPRMemZeroOffset>;
def LR_H_DDC  : CheriLoad_r<0b10001, "lr.h.ddc",  GPR, GPRMemZeroOffset>;
def LR_W_DDC  : CheriLoad_r<0b10010, "lr.w.ddc",  GPR, GPRMemZeroOffset>;
}

let Predicates = [HasCheri, HasStdExtA, IsRV64] in
def LR_D_DDC  : CheriLoad_r<0b10011, "lr.d.ddc",  GPR, GPRMemZeroOffset>;

let DecoderNamespace = "RISCV32Only_",
    Predicates = [HasCheri, HasStdExtA, IsRV32] in
def LR_C_DDC_64  : CheriLoad_r<0b10011, "lr.c.ddc", GPCR, GPRMemZeroOffset>;

let Predicates = [HasCheri, HasStdExtA, IsRV64] in
def LR_C_DDC_128 : CheriLoad_r<0b10100, "lr.c.ddc", GPCR, GPRMemZeroOffset>;

let Predicates = [HasCheri, HasStdExtA] in {
def LR_B_CAP  : CheriLoad_r<0b11000, "lr.b.cap",  GPR, GPCRMemZeroOffset>;
def LR_H_CAP  : CheriLoad_r<0b11001, "lr.h.cap",  GPR, GPCRMemZeroOffset>;
def LR_W_CAP  : CheriLoad_r<0b11010, "lr.w.cap",  GPR, GPCRMemZeroOffset>;
}

let Predicates = [HasCheri, HasStdExtA, IsRV64] in
def LR_D_CAP  : CheriLoad_r<0b11011, "lr.d.cap",  GPR, GPCRMemZeroOffset>;

let DecoderNamespace = "RISCV32Only_",
    Predicates = [HasCheri, HasStdExtA, IsRV32] in
def LR_C_CAP_64  : CheriLoad_r<0b11011, "lr.c.cap", GPCR, GPCRMemZeroOffset>;

let Predicates = [HasCheri, HasStdExtA, IsRV64] in
def LR_C_CAP_128 : CheriLoad_r<0b11100, "lr.c.cap", GPCR, GPCRMemZeroOffset>;

let Predicates = [HasCheri, HasStdExtA] in {
def SC_B_DDC  : CheriStoreCond_r<0b10000, "sc.b.ddc",  GPR, GPRMemZeroOffset>;
def SC_H_DDC  : CheriStoreCond_r<0b10001, "sc.h.ddc",  GPR, GPRMemZeroOffset>;
def SC_W_DDC  : CheriStoreCond_r<0b10010, "sc.w.ddc",  GPR, GPRMemZeroOffset>;
}

let Predicates = [HasCheri, HasStdExtA, IsRV64] in
def SC_D_DDC  : CheriStoreCond_r<0b10011, "sc.d.ddc",  GPR, GPRMemZeroOffset>;

let DecoderNamespace = "RISCV32Only_",
    Predicates = [HasCheri, HasStdExtA, IsRV32] in
def SC_C_DDC_64  : CheriStoreCond_r<0b10011, "sc.c.ddc", GPCR, GPRMemZeroOffset>;

let Predicates = [HasCheri, HasStdExtA, IsRV64] in
def SC_C_DDC_128 : CheriStoreCond_r<0b10100, "sc.c.ddc", GPCR, GPRMemZeroOffset>;

let Predicates = [HasCheri, HasStdExtA] in {
def SC_B_CAP  : CheriStoreCond_r<0b11000, "sc.b.cap",  GPR, GPCRMemZeroOffset>;
def SC_H_CAP  : CheriStoreCond_r<0b11001, "sc.h.cap",  GPR, GPCRMemZeroOffset>;
def SC_W_CAP  : CheriStoreCond_r<0b11010, "sc.w.cap",  GPR, GPCRMemZeroOffset>;
}

let Predicates = [HasCheri, HasStdExtA, IsRV64] in
def SC_D_CAP  : CheriStoreCond_r<0b11011, "sc.d.cap",  GPR, GPCRMemZeroOffset>;

let DecoderNamespace = "RISCV32Only_",
    Predicates = [HasCheri, HasStdExtA, IsRV32] in
def SC_C_CAP_64  : CheriStoreCond_r<0b11011, "sc.c.cap", GPCR, GPCRMemZeroOffset>;

let Predicates = [HasCheri, HasStdExtA, IsRV64] in
def SC_C_CAP_128 : CheriStoreCond_r<0b11100, "sc.c.cap", GPCR, GPCRMemZeroOffset>;

//===----------------------------------------------------------------------===//
// Memory-Access Instructions
//===----------------------------------------------------------------------===//

let Predicates = [HasCheri, IsRV32, NotCapMode] in {
let DecoderNamespace = "RISCV32Only_",
    hasSideEffects = 0, mayLoad = 1, mayStore = 0 in
def LC_64  : RVInstI<0x3, OPC_LOAD, (outs GPCR:$rd),
                     (ins GPR:$rs1, simm12:$imm12),
                     "lc", "$rd, ${imm12}(${rs1})">;

let DecoderNamespace = "RISCV32Only_",
    hasSideEffects = 0, mayLoad = 0, mayStore = 1 in
def SC_64  : RVInstS<0x3, OPC_STORE, (outs),
                     (ins GPCR:$rs2, GPR:$rs1, simm12:$imm12),
                     "sc", "$rs2, ${imm12}(${rs1})">;

let EmitPriority = 0 in {
def : InstAlias<"lc $rd, (${rs1})",
                (LC_64  GPCR:$rd, GPR:$rs1, 0)>;
def : InstAlias<"sc $rs2, (${rs1})",
                (SC_64  GPCR:$rs2, GPR:$rs1, 0)>;
def : InstAlias<"ly $rd, ${imm12}(${rs1})",
                (LC_64  YGPR:$rd, GPR:$rs1, simm12:$imm12), 0>;
def : InstAlias<"sy $rs2, ${imm12}(${rs1})",
                (SC_64  YGPR:$rs2, GPR:$rs1, simm12:$imm12), 0>;
def : InstAlias<"ly $rd, (${rs1})",
                (LC_64  YGPR:$rd, GPR:$rs1, 0), 0>;
def : InstAlias<"sy $rs2, (${rs1})",
                (SC_64  YGPR:$rs2, GPR:$rs1, 0), 0>;
}
}

let Predicates = [HasCheri, IsRV64, NotCapMode] in {
let hasSideEffects = 0, mayLoad = 1, mayStore = 0 in
def LC_128  : RVInstI<0x2, OPC_MISC_MEM, (outs GPCR:$rd),
                      (ins GPR:$rs1, simm12:$imm12),
                      "lc", "$rd, ${imm12}(${rs1})">;

let hasSideEffects = 0, mayLoad = 0, mayStore = 1 in
def SC_128  : RVInstS<0x4, OPC_STORE, (outs),
                      (ins GPCR:$rs2, GPR:$rs1, simm12:$imm12),
                      "sc", "$rs2, ${imm12}(${rs1})">;

let EmitPriority = 0 in {
def : InstAlias<"lc $rd, (${rs1})",
                (LC_128  GPCR:$rd, GPR:$rs1, 0)>;
def : InstAlias<"sc $rs2, (${rs1})",
                (SC_128  GPCR:$rs2, GPR:$rs1, 0)>;
def : InstAlias<"ly $rd, ${imm12}(${rs1})",
                (LC_128  YGPR:$rd, GPR:$rs1, simm12:$imm12), 0>;
def : InstAlias<"sy $rs2, ${imm12}(${rs1})",
                (SC_128  YGPR:$rs2, GPR:$rs1, simm12:$imm12), 0>;
def : InstAlias<"ly $rd, (${rs1})",
                (LC_128  YGPR:$rd, GPR:$rs1, 0), 0>;
def : InstAlias<"sy $rs2, (${rs1})",
                (SC_128  YGPR:$rs2, GPR:$rs1, 0), 0>;
}
}

// Atomic instruction aliases multiclass for integer mode.
multiclass AtomicInstAliases<string asm, string opnds, string inst, string sfx,
                             dag args> {
  def : InstAlias<asm#opnds, !con((!cast<Instruction>(inst#sfx)), args), 0>;
  def : InstAlias<asm#".aq"#opnds,
                  !con((!cast<Instruction>(inst#"_AQ"#sfx)), args), 0>;
  def : InstAlias<asm#".rl"#opnds,
                  !con((!cast<Instruction>(inst#"_RL"#sfx)), args), 0>;
  def : InstAlias<asm#".aqrl"#opnds,
                  !con((!cast<Instruction>(inst#"_AQ_RL"#sfx)), args), 0>;
}

let Predicates = [HasCheri, HasStdExtA, IsRV32, NotCapMode] in {
let DecoderNamespace = "RISCV32Only_" in {
defm LR_C       : LR_C_r_aq_rl<"64", 0b011, "lr.c">;
defm SC_C       : AMO_C_rr_aq_rl<"64", 0b00011, 0b011, "sc.c", GPR>;
defm AMOSWAP_C  : AMO_C_rr_aq_rl<"64", 0b00001, 0b011, "amoswap.c", GPCR>;
}

defm : AtomicInstAliases<"lr.y", " $rd, $rs1", "LR_C", "_64",
                         (? YGPR:$rd, GPRMemZeroOffset:$rs1)>;
defm : AtomicInstAliases<"sc.y", " $rd, $rs2, $rs1", "SC_C", "_64",
                         (? GPR:$rd, GPRMemZeroOffset:$rs1, YGPR:$rs2)>;
defm : AtomicInstAliases<"amoswap.y", " $rd, $rs2, $rs1", "AMOSWAP_C", "_64",
                         (? YGPR:$rd, GPRMemZeroOffset:$rs1, YGPR:$rs2)>;
}

let Predicates = [HasCheri, HasStdExtA, IsRV64, NotCapMode] in {
defm LR_C       : LR_C_r_aq_rl<"128", 0b100, "lr.c">;
defm SC_C       : AMO_C_rr_aq_rl<"128", 0b00011, 0b100, "sc.c", GPR>;
defm AMOSWAP_C  : AMO_C_rr_aq_rl<"128", 0b00001, 0b100, "amoswap.c", GPCR>;

defm : AtomicInstAliases<"lr.y", " $rd, $rs1", "LR_C", "_128",
                         (? YGPR:$rd, GPRMemZeroOffset:$rs1)>;
defm : AtomicInstAliases<"sc.y", " $rd, $rs2, $rs1", "SC_C", "_128",
                         (? GPR:$rd, GPRMemZeroOffset:$rs1, YGPR:$rs2)>;
defm : AtomicInstAliases<"amoswap.y", " $rd, $rs2, $rs1", "AMOSWAP_C", "_128",
                         (? YGPR:$rd, GPRMemZeroOffset:$rs1, YGPR:$rs2)>;
}

//===----------------------------------------------------------------------===//
// As-User Capability-Authorized Memory-Access Instructions
//===----------------------------------------------------------------------===//

// non-atomics

let Predicates = [HasCheri] in {
def LB_U_CAP  : CheriLoadU_r<0b01000, "lb.u.cap",  GPR, GPCRMemAtomic>;
def LH_U_CAP  : CheriLoadU_r<0b01001, "lh.u.cap",  GPR, GPCRMemAtomic>;
def LW_U_CAP  : CheriLoadU_r<0b01010, "lw.u.cap",  GPR, GPCRMemAtomic>;
def LBU_U_CAP : CheriLoadU_r<0b01100, "lbu.u.cap", GPR, GPCRMemAtomic>;
def LHU_U_CAP : CheriLoadU_r<0b01101, "lhu.u.cap", GPR, GPCRMemAtomic>;
}

let Predicates = [HasCheri, IsRV64] in {
def LWU_U_CAP : CheriLoadU_r<0b01110, "lwu.u.cap", GPR, GPCRMemAtomic>;
def LD_U_CAP  : CheriLoadU_r<0b01011, "ld.u.cap",  GPR, GPCRMemAtomic>;
}

let DecoderNamespace = "RISCV32Only_",
    Predicates = [HasCheri, IsRV32] in
def LC_U_CAP_64  : CheriLoadU_r<0b01011, "lc.u.cap", GPCR, GPCRMemAtomic>;

let Predicates = [HasCheri, IsRV64] in
def LC_U_CAP_128 : CheriLoadU_r<0b11111, "lc.u.cap", GPCR, GPCRMemAtomic>;

let Predicates = [HasCheri] in {
def SB_U_CAP  : CheriStoreU_r<0b01000, "sb.u.cap", GPR, GPCRMemAtomic>;
def SH_U_CAP  : CheriStoreU_r<0b01001, "sh.u.cap", GPR, GPCRMemAtomic>;
def SW_U_CAP  : CheriStoreU_r<0b01010, "sw.u.cap", GPR, GPCRMemAtomic>;
}

let Predicates = [HasCheri, IsRV64] in {
def SD_U_CAP  : CheriStoreU_r<0b01011, "sd.u.cap", GPR, GPCRMemAtomic>;
}

let DecoderNamespace = "RISCV32Only_",
    Predicates = [HasCheri, IsRV32] in
def SC_U_CAP_64  : CheriStoreU_r<0b01011, "sc.u.cap", GPCR, GPCRMemAtomic>;

let Predicates = [HasCheri, IsRV64] in
def SC_U_CAP_128 : CheriStoreU_r<0b01100, "sc.u.cap", GPCR, GPCRMemAtomic>;

// atomics

let Predicates = [HasCheri, HasStdExtA] in {
def LR_B_U_CAP  : CheriLoadU_r<0b11000, "lr.b.u.cap",  GPR, GPCRMemAtomic>;
def LR_H_U_CAP  : CheriLoadU_r<0b11001, "lr.h.u.cap",  GPR, GPCRMemAtomic>;
def LR_W_U_CAP  : CheriLoadU_r<0b11010, "lr.w.u.cap",  GPR, GPCRMemAtomic>;
}

let Predicates = [HasCheri, HasStdExtA, IsRV64] in
def LR_D_U_CAP  : CheriLoadU_r<0b11011, "lr.d.u.cap",  GPR, GPCRMemAtomic>;

let DecoderNamespace = "RISCV32Only_",
    Predicates = [HasCheri, HasStdExtA, IsRV32] in
def LR_C_U_CAP_64  : CheriLoadU_r<0b11011, "lr.c.u.cap", GPCR, GPCRMemAtomic>;

let Predicates = [HasCheri, HasStdExtA, IsRV64] in
def LR_C_U_CAP_128 : CheriLoadU_r<0b11100, "lr.c.u.cap", GPCR, GPCRMemAtomic>;

let Predicates = [HasCheri, HasStdExtA] in {
def SC_B_U_CAP  : CheriStoreCondU_r<0b11000, "sc.b.u.cap",  GPR, GPCRMemAtomic>;
def SC_H_U_CAP  : CheriStoreCondU_r<0b11001, "sc.h.u.cap",  GPR, GPCRMemAtomic>;
def SC_W_U_CAP  : CheriStoreCondU_r<0b11010, "sc.w.u.cap",  GPR, GPCRMemAtomic>;
}

let Predicates = [HasCheri, HasStdExtA, IsRV64] in
def SC_D_U_CAP  : CheriStoreCondU_r<0b11011, "sc.d.u.cap",  GPR, GPCRMemAtomic>;

let DecoderNamespace = "RISCV32Only_",
    Predicates = [HasCheri, HasStdExtA, IsRV32] in
def SC_C_U_CAP_64  : CheriStoreCondU_r<0b11011, "sc.c.u.cap", GPCR, GPCRMemAtomic>;

let Predicates = [HasCheri, HasStdExtA, IsRV64] in
def SC_C_U_CAP_128 : CheriStoreCondU_r<0b11100, "sc.c.u.cap", GPCR, GPCRMemAtomic>;


//===----------------------------------------------------------------------===//
// Capability Mode Instructions
//===----------------------------------------------------------------------===//


/// 'I' (Integer) base

let DecoderNamespace = "CapModeOnly_" in {
let hasSideEffects = 0, mayLoad = 0, mayStore = 0 in {
let Predicates = [HasCheri, IsCapMode] in {
def AUIPCC : RVInstU<OPC_AUIPC, (outs GPCR:$rd), (ins uimm20_auipc:$imm20),
                     "auipcc", "$rd, $imm20">;

let isCall = 1 in
def CJAL : RVInstJ<OPC_JAL, (outs GPCR:$rd), (ins simm21_lsb0_jal:$imm20),
                   "jal", "$rd, $imm20">;

let isCall = 1 in
def CJALR : RVInstI<0b000, OPC_JALR, (outs GPCR:$rd),
                    (ins GPCR:$rs1, simm12:$imm12),
                    "jalr", "$rd, ${imm12}(${rs1})">;
} // Predicates = [HasCheri, IsCapMode]
} // hasSideEffects = 0, mayLoad = 0, mayStore = 0
} // DecoderNameSpace = "CapModeOnly_"

multiclass CPrefixedInstAlias<string Asm, dag Result, int Emit = 0> {
  def : InstAlias<Asm, Result, Emit>;
  def : InstAlias<"c" # Asm, Result, 0>;
}

multiclass CoercingLoadAlias<string opcodestr, Instruction inst, RegisterClass rdClass> {
  def : InstAlias<opcodestr # " $rd, (${rs1})", (inst rdClass:$rd, RVYCompatGPCRMem:$rs1, 0), 0>;
  def : InstAlias<opcodestr # " $rd, ${offset}(${rs1})", (inst rdClass:$rd, RVYCompatGPCRMem:$rs1, simm12:$offset), 0>;
  def : InstAlias<"c" # opcodestr # " $rd, (${rs1})", (inst rdClass:$rd, GPCRMem:$rs1, 0), 0>;
  def : InstAlias<"c" # opcodestr # " $rd, ${offset}(${rs1})", (inst rdClass:$rd, GPCRMem:$rs1, simm12:$offset), 0>;
}

multiclass CoercingStoreAlias<string opcodestr, Instruction inst, RegisterClass rs2Class> {
  def : InstAlias<opcodestr # " $rs2, (${rs1})", (inst rs2Class:$rs2, RVYCompatGPCRMem:$rs1, 0), 0>;
  def : InstAlias<opcodestr # " $rs2, ${offset}(${rs1})", (inst rs2Class:$rs2, RVYCompatGPCRMem:$rs1, simm12:$offset), 0>;
  def : InstAlias<"c" # opcodestr # " $rs2, (${rs1})", (inst rs2Class:$rs2, GPCRMem:$rs1, 0), 0>;
  def : InstAlias<"c" # opcodestr # " $rs2, ${offset}(${rs1})", (inst rs2Class:$rs2, GPCRMem:$rs1, simm12:$offset), 0>;
}

let Predicates = [HasCheri, IsCapMode] in {
// "cj" is the non-canonical form, but we provide this for completeness.
def : InstAlias<"j $offset",    (CJAL C0, simm21_lsb0_jal:$offset), 1>;
def : InstAlias<"cj $offset",   (CJAL C0, simm21_lsb0_jal:$offset), 0>;
def : InstAlias<"jal $offset",  (CJAL C1, simm21_lsb0_jal:$offset), 1>;
def : InstAlias<"cjal $offset", (CJAL C1, simm21_lsb0_jal:$offset), 0>;
def : InstAlias<"jal $rd, $offset",
                (CJAL RVYCompatGPCR:$rd, simm21_lsb0_jal:$offset), 0>;
def : InstAlias<"cjal $rd, $offset",
                (CJAL GPCR:$rd, simm21_lsb0_jal:$offset), 0>;
def : InstAlias<"jalr $rd, ${offset}(${rs1})",
                (CJALR RVYCompatGPCR:$rd, RVYCompatGPCR:$rs1, simm12:$offset), 0>;
def : InstAlias<"cjalr $rd, ${offset}(${rs1})",
                (CJALR GPCR:$rd, GPCR:$rs1, simm12:$offset), 0>;

// Non-zero offset aliases of "cjalr" are the lowest weight, followed by the
// two-register form, then the one-register forms and finally "cret".
def : InstAlias<"jr $rs",                 (CJALR                C0,  RVYCompatGPCR:$rs, 0), 3>;
def : InstAlias<"cjr $rs",                (CJALR                C0,           GPCR:$rs, 0), 0>;
def : InstAlias<"jr ${offset}(${rs})",    (CJALR                C0,  RVYCompatGPCR:$rs, simm12:$offset), 1>;
def : InstAlias<"cjr ${offset}(${rs})",   (CJALR                C0,           GPCR:$rs, simm12:$offset), 0>;
def : InstAlias<"jalr $rs",               (CJALR                C1,  RVYCompatGPCR:$rs, 0), 3>;
def : InstAlias<"cjalr $rs",              (CJALR                C1,           GPCR:$rs, 0), 0>;
def : InstAlias<"jalr ${offset}(${rs})",  (CJALR                C1,  RVYCompatGPCR:$rs, simm12:$offset), 1>;
def : InstAlias<"cjalr ${offset}(${rs})", (CJALR                C1,           GPCR:$rs, simm12:$offset), 0>;
def : InstAlias<"jalr $rd, $rs",          (CJALR RVYCompatGPCR:$rd,  RVYCompatGPCR:$rs, 0), 2>;
def : InstAlias<"cjalr $rd, $rs",         (CJALR          GPCR:$rd,           GPCR:$rs, 0), 0>;
def : InstAlias<"ret",                    (CJALR                C0,                 C1, 0), 4>;
def : InstAlias<"cret",                   (CJALR                C0,                 C1, 0), 0>;

// Non-canonical forms for jump targets also accepted by the assembler.
def : InstAlias<"jr $rs, $offset",         (CJALR                C0, RVYCompatGPCR:$rs, simm12:$offset), 0>;
def : InstAlias<"cjr $rs, $offset",        (CJALR                C0,          GPCR:$rs, simm12:$offset), 0>;
def : InstAlias<"jalr $rs, $offset",       (CJALR                C1, RVYCompatGPCR:$rs, simm12:$offset), 0>;
def : InstAlias<"cjalr $rs, $offset",      (CJALR                C1,          GPCR:$rs, simm12:$offset), 0>;
def : InstAlias<"jalr $rd, $rs, $offset",  (CJALR RVYCompatGPCR:$rd, RVYCompatGPCR:$rs, simm12:$offset), 0>;
def : InstAlias<"cjalr $rd, $rs, $offset", (CJALR          GPCR:$rd,          GPCR:$rs, simm12:$offset), 0>;
// Allow both `auipc c1`/`auipc x1` for RVY 0.9.3 and RVY 1.0 compatibility.
def : InstAlias<"auipc $rd, $imm20", (AUIPCC RVYCompatGPCR:$rd, uimm20_auipc:$imm20), 0>;
} // Predicates = [HasCheri, IsCapMode]


let Predicates = [HasCheri, IsCapMode] in {
defm CLB  : CheriLoad_ri<0b000, "lb">;
defm CLH  : CheriLoad_ri<0b001, "lh">;
defm CLW  : CheriLoad_ri<0b010, "lw">;
defm CLBU : CheriLoad_ri<0b100, "lbu">;
defm CLHU : CheriLoad_ri<0b101, "lhu">;

defm CSB : CheriStore_ri<0b000, "sb">;
defm CSH : CheriStore_ri<0b001, "sh">;
defm CSW : CheriStore_ri<0b010, "sw">;
} // Predicates = [HasCheri, IsCapMode]

let Predicates = [HasCheri, IsRV64, IsCapMode] in {
defm CLWU   : CheriLoad_ri<0b110, "lwu">;
defm CLD    : CheriLoad_ri<0b011, "ld">;
defm CSD    : CheriStore_ri<0b011, "sd">;
} // Predicates = [HasCheri, IsRV64, IsCapMode]

let Predicates = [HasCheri, IsRV32, IsCapMode] in {
let DecoderNamespace = "RISCV32CapModeOnly_",
    hasSideEffects = 0, mayLoad = 1, mayStore = 0 in
def CLC_64  : RVInstI<0x3, OPC_LOAD, (outs GPCR:$rd),
                      (ins GPCRMem:$rs1, simm12:$imm12),
                      "lc", "$rd, ${imm12}(${rs1})">;
def : InstAlias<"clc $rd, ${imm12}(${rs1})",
                (CLC_64  GPCR:$rd, GPCRMem:$rs1, simm12:$imm12), 0>;

let DecoderNamespace = "RISCV32CapModeOnly_",
    hasSideEffects = 0, mayLoad = 0, mayStore = 1 in
def CSC_64  : RVInstS<0x3, OPC_STORE, (outs),
                      (ins GPCR:$rs2, GPCRMem:$rs1, simm12:$imm12),
                      "sc", "$rs2, ${imm12}(${rs1})">;
def : InstAlias<"csc $rs2, ${imm12}(${rs1})",
                (CSC_64  GPCR:$rs2, GPCRMem:$rs1, simm12:$imm12), 0>;

defm : CPrefixedInstAlias<"lc $rd, (${rs1})", (CLC_64 GPCR:$rd, GPCRMem:$rs1, 0)>;
defm : CPrefixedInstAlias<"sc $rs2, (${rs1})", (CSC_64 GPCR:$rs2, GPCRMem:$rs1, 0)>;
def : InstAlias<"ly $rd, ${imm12}(${rs1})",
                (CLC_64  YGPR:$rd, YGPR:$rs1, simm12:$imm12), 0>;
def : InstAlias<"sy $rs2, ${imm12}(${rs1})",
                (CSC_64  YGPR:$rs2, YGPR:$rs1, simm12:$imm12), 0>;
def : InstAlias<"ly $rd, (${rs1})",
                (CLC_64  YGPR:$rd, YGPR:$rs1, 0), 0>;
def : InstAlias<"sy $rs2, (${rs1})",
                (CSC_64  YGPR:$rs2, YGPR:$rs1, 0), 0>;
}

let Predicates = [HasCheri, IsRV64, IsCapMode] in {
let DecoderNamespace = "CapModeOnly_",
    hasSideEffects = 0, mayLoad = 1, mayStore = 0 in
def CLC_128  : RVInstI<0x2, OPC_MISC_MEM, (outs GPCR:$rd),
                       (ins GPCRMem:$rs1, simm12:$imm12),
                       "lc", "$rd, ${imm12}(${rs1})">;
def : InstAlias<"clc $rd, ${imm12}(${rs1})",
                (CLC_128  GPCR:$rd, GPCRMem:$rs1, simm12:$imm12), 0>;

let DecoderNamespace = "CapModeOnly_",
    hasSideEffects = 0, mayLoad = 0, mayStore = 1 in
def CSC_128  : RVInstS<0x4, OPC_STORE, (outs),
                       (ins GPCR:$rs2, GPCRMem:$rs1, simm12:$imm12),
                       "sc", "$rs2, ${imm12}(${rs1})">;
def : InstAlias<"csc $rs2, ${imm12}(${rs1})",
                (CSC_128  GPCR:$rs2, GPCRMem:$rs1, simm12:$imm12), 0>;

defm : CPrefixedInstAlias<"lc $rd, (${rs1})", (CLC_128 GPCR:$rd, GPCRMem:$rs1, 0)>;
defm : CPrefixedInstAlias<"sc $rs2, (${rs1})", (CSC_128 GPCR:$rs2, GPCRMem:$rs1, 0)>;
def : InstAlias<"ly $rd, ${imm12}(${rs1})",
                (CLC_128  YGPR:$rd, YGPR:$rs1, simm12:$imm12), 0>;
def : InstAlias<"sy $rs2, ${imm12}(${rs1})",
                (CSC_128  YGPR:$rs2, YGPR:$rs1, simm12:$imm12), 0>;
def : InstAlias<"ly $rd, (${rs1})",
                (CLC_128  YGPR:$rd, YGPR:$rs1, 0), 0>;
def : InstAlias<"sy $rs2, (${rs1})",
                (CSC_128  YGPR:$rs2, YGPR:$rs1, 0), 0>;
}

let Predicates = [HasCheri, IsCapMode] in {
defm : CoercingLoadAlias<"lb", CLB, GPR>;
defm : CoercingLoadAlias<"lh", CLH, GPR>;
defm : CoercingLoadAlias<"lw", CLW, GPR>;
defm : CoercingLoadAlias<"lbu", CLBU, GPR>;
defm : CoercingLoadAlias<"lhu", CLHU, GPR>;

defm : CoercingStoreAlias<"sb", CSB, GPR>;
defm : CoercingStoreAlias<"sh", CSH, GPR>;
defm : CoercingStoreAlias<"sw", CSW, GPR>;
} // Predicates = [HasCheri, IsCapMode]

let Predicates = [HasCheri, IsRV64, IsCapMode] in {
defm : CoercingLoadAlias<"lwu", CLWU, GPR>;
defm : CoercingLoadAlias<"ld", CLD, GPR>;
defm : CoercingStoreAlias<"sd", CSD, GPR>;
} // Predicates = [HasCheri, IsRV64, IsCapMode]

/// 'A' (Atomic Instructions) extension

let Predicates = [HasCheri, HasStdExtA, IsCapMode] in {
defm CLR_B       : CLR_r_aq_rl<0b000, "lr.b">;
defm CSC_B       : CAMO_rr_aq_rl<0b00011, 0b000, "sc.b">;

defm CLR_H       : CLR_r_aq_rl<0b001, "lr.h">;
defm CSC_H       : CAMO_rr_aq_rl<0b00011, 0b001, "sc.h">;

defm CLR_W       : CLR_r_aq_rl<0b010, "lr.w">;
defm CSC_W       : CAMO_rr_aq_rl<0b00011, 0b010, "sc.w">;
defm CAMOSWAP_W  : CAMO_rr_aq_rl<0b00001, 0b010, "amoswap.w">;
defm CAMOADD_W   : CAMO_rr_aq_rl<0b00000, 0b010, "amoadd.w">;
defm CAMOXOR_W   : CAMO_rr_aq_rl<0b00100, 0b010, "amoxor.w">;
defm CAMOAND_W   : CAMO_rr_aq_rl<0b01100, 0b010, "amoand.w">;
defm CAMOOR_W    : CAMO_rr_aq_rl<0b01000, 0b010, "amoor.w">;
defm CAMOMIN_W   : CAMO_rr_aq_rl<0b10000, 0b010, "amomin.w">;
defm CAMOMAX_W   : CAMO_rr_aq_rl<0b10100, 0b010, "amomax.w">;
defm CAMOMINU_W  : CAMO_rr_aq_rl<0b11000, 0b010, "amominu.w">;
defm CAMOMAXU_W  : CAMO_rr_aq_rl<0b11100, 0b010, "amomaxu.w">;
} // Predicates = [HasCheri, HasStdExtA, IsCapMode]

let Predicates = [HasCheri, HasStdExtA, IsRV64, IsCapMode] in {
defm CLR_D       : CLR_r_aq_rl<0b011, "lr.d">;
defm CSC_D       : CAMO_rr_aq_rl<0b00011, 0b011, "sc.d">;
defm CAMOSWAP_D  : CAMO_rr_aq_rl<0b00001, 0b011, "amoswap.d">;
defm CAMOADD_D   : CAMO_rr_aq_rl<0b00000, 0b011, "amoadd.d">;
defm CAMOXOR_D   : CAMO_rr_aq_rl<0b00100, 0b011, "amoxor.d">;
defm CAMOAND_D   : CAMO_rr_aq_rl<0b01100, 0b011, "amoand.d">;
defm CAMOOR_D    : CAMO_rr_aq_rl<0b01000, 0b011, "amoor.d">;
defm CAMOMIN_D   : CAMO_rr_aq_rl<0b10000, 0b011, "amomin.d">;
defm CAMOMAX_D   : CAMO_rr_aq_rl<0b10100, 0b011, "amomax.d">;
defm CAMOMINU_D  : CAMO_rr_aq_rl<0b11000, 0b011, "amominu.d">;
defm CAMOMAXU_D  : CAMO_rr_aq_rl<0b11100, 0b011, "amomaxu.d">;
} // Predicates = [HasCheri, HasStdExtA, IsRV64, IsCapMode]

let Predicates = [HasCheri, HasStdExtA, IsRV32, IsCapMode] in {
defm CLR_C       : CLR_C_r_aq_rl<"64", 0b011, "lr.c", "RISCV32CapModeOnly_">;
defm CSC_C       : CAMO_C_rr_aq_rl<"64", 0b00011, 0b011, "sc.c", GPR,
                                   "RISCV32CapModeOnly_">;
defm CAMOSWAP_C  : CAMO_C_rr_aq_rl<"64", 0b00001, 0b011, "amoswap.c", GPCR,
                                   "RISCV32CapModeOnly_">;
defm : AtomicInstAliases<"lr.y", " $rd, $rs1", "CLR_C", "_64",
                         (? YGPR:$rd, YGPRMemZeroOffset:$rs1)>;
defm : AtomicInstAliases<"sc.y", " $rd, $rs2, $rs1", "CSC_C", "_64",
                         (? GPR:$rd, YGPRMemZeroOffset:$rs1, YGPR:$rs2)>;
defm : AtomicInstAliases<"amoswap.y", " $rd, $rs2, $rs1", "CAMOSWAP_C", "_64",
                         (? YGPR:$rd, YGPRMemZeroOffset:$rs1, YGPR:$rs2)>;
}

let Predicates = [HasCheri, HasStdExtA, IsRV64, IsCapMode] in {
defm CLR_C       : CLR_C_r_aq_rl<"128", 0b100, "lr.c">;
defm CSC_C       : CAMO_C_rr_aq_rl<"128", 0b00011, 0b100, "sc.c", GPR>;
defm CAMOSWAP_C  : CAMO_C_rr_aq_rl<"128", 0b00001, 0b100, "amoswap.c", GPCR>;
defm : AtomicInstAliases<"lr.y", " $rd, $rs1", "CLR_C", "_128",
                         (? YGPR:$rd, YGPRMemZeroOffset:$rs1)>;
defm : AtomicInstAliases<"sc.y", " $rd, $rs2, $rs1", "CSC_C", "_128",
                         (? GPR:$rd, YGPRMemZeroOffset:$rs1, YGPR:$rs2)>;
defm : AtomicInstAliases<"amoswap.y", " $rd, $rs2, $rs1", "CAMOSWAP_C", "_128",
                         (? YGPR:$rd, YGPRMemZeroOffset:$rs1, YGPR:$rs2)>;
}

/// 'F' (Single-Precision Floating-Point) extension

let Predicates = [HasCheri, HasStdExtF, IsCapMode] in {
let DecoderNamespace = "CapModeOnly_",
    hasSideEffects = 0, mayLoad = 1, mayStore = 0 in
def CFLW : RVInstI<0b010, OPC_LOAD_FP, (outs FPR32:$rd),
                   (ins GPCRMem:$rs1, simm12:$imm12),
                   "flw", "$rd, ${imm12}(${rs1})">;

let DecoderNamespace = "CapModeOnly_",
    hasSideEffects = 0, mayLoad = 0, mayStore = 1 in
def CFSW : RVInstS<0b010, OPC_STORE_FP, (outs),
                   (ins FPR32:$rs2, GPCRMem:$rs1, simm12:$imm12),
                   "fsw", "$rs2, ${imm12}(${rs1})">;

defm : CoercingLoadAlias<"flw", CFLW, FPR32>;
defm : CoercingStoreAlias<"fsw", CFSW, FPR32>;
} // Predicates = [HasCheri, HasStdExtF, IsCapMode]

/// 'D' (Single-Precision Floating-Point) extension

let Predicates = [HasCheri, HasStdExtD, IsCapMode] in {
let DecoderNamespace = "CapModeOnly_",
    hasSideEffects = 0, mayLoad = 1, mayStore = 0 in
def CFLD : RVInstI<0b011, OPC_LOAD_FP, (outs FPR64:$rd),
                   (ins RVYCompatGPCRMem:$rs1, simm12:$imm12),
                   "fld", "$rd, ${imm12}(${rs1})">;

let DecoderNamespace = "CapModeOnly_",
    hasSideEffects = 0, mayLoad = 0, mayStore = 1 in
def CFSD : RVInstS<0b011, OPC_STORE_FP, (outs),
                   (ins FPR64:$rs2, RVYCompatGPCRMem:$rs1, simm12:$imm12),
                   "fsd", "$rs2, ${imm12}(${rs1})">;

defm : CoercingLoadAlias<"fld", CFLD, FPR64>;
defm : CoercingStoreAlias<"fsd", CFSD, FPR64>;
} // Predicates = [HasCheri, HasStdExtD, IsCapMode]

/// 'C' (Compressed Instructions) extension

let DecoderNamespace = "CapModeOnly_" in {
let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode] in {

let hasSideEffects = 0, mayLoad = 0, mayStore = 0, Uses = [C2] in
def C_CIncOffsetImm4CSPN : RVInst16CIW<0b000, 0b00, (outs GPCRC:$rd),
                                       (ins CSP:$rs1, uimm10_lsb00nonzero:$imm),
                                       "c.cincoffset4cspn", "$rd, $rs1, $imm"> {
  bits<5> rs1;
  let Inst{12-11} = imm{5-4};
  let Inst{10-7} = imm{9-6};
  let Inst{6} = imm{2};
  let Inst{5} = imm{3};
}

let DecoderNamespace = "RISCV32CapModeOnly_",
    Predicates = [HasCheri, HasCheriRVC, HasStdExtC, HasStdExtD, IsRV32, IsCapMode] in
def C_CFLD : CCheriLoad_ri<0b001, "c.fld", FPR64C, uimm8_lsb000> {
  bits<8> imm;
  let Inst{12-10} = imm{5-3};
  let Inst{6-5} = imm{7-6};
}

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in
def C_CLC_128 : CCheriLoad_ri<0b001, "c.lc", GPCRC, uimm9_lsb0000, GPCRCMem> {
  bits<9> imm;
  let Inst{12-11} = imm{5-4};
  let Inst{10} = imm{8};
  let Inst{6-5} = imm{7-6};
}

def C_CLW : CCheriLoad_ri<0b010, "c.lw", GPRC, uimm7_lsb00> {
  bits<7> imm;
  let Inst{12-10} = imm{5-3};
  let Inst{6} = imm{2};
  let Inst{5} = imm{6};
}

let DecoderNamespace = "RISCV32CapModeOnly_",
    Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode] in
def C_CLC_64 : CCheriLoad_ri<0b011, "c.lc", GPCRC, uimm8_lsb000, GPCRCMem> {
  bits<8> imm;
  let Inst{12-10} = imm{5-3};
  let Inst{6-5} = imm{7-6};
}

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in
def C_CLD : CCheriLoad_ri<0b011, "c.ld", GPRC, uimm8_lsb000> {
  bits<8> imm;
  let Inst{12-10} = imm{5-3};
  let Inst{6-5} = imm{7-6};
}

let DecoderNamespace = "RISCV32CapModeOnly_",
    Predicates = [HasCheri, HasCheriRVC, HasStdExtC, HasStdExtD, IsRV32, IsCapMode] in
def C_CFSD : CCheriStore_rri<0b101, "c.fsd", FPR64C, uimm8_lsb000> {
  bits<8> imm;
  let Inst{12-10} = imm{5-3};
  let Inst{6-5} = imm{7-6};
}

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in
def C_CSC_128 : CCheriStore_rri<0b101, "c.sc", GPCRC, uimm9_lsb0000, GPCRCMem> {
  bits<9> imm;
  let Inst{12-11} = imm{5-4};
  let Inst{10} = imm{8};
  let Inst{6-5} = imm{7-6};
}

def C_CSW : CCheriStore_rri<0b110, "c.sw", GPRC, uimm7_lsb00> {
  bits<7> imm;
  let Inst{12-10} = imm{5-3};
  let Inst{6} = imm{2};
  let Inst{5} = imm{6};
}

let DecoderNamespace = "RISCV32CapModeOnly_",
    Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode]  in
def C_CSC_64 : CCheriStore_rri<0b111, "c.sc", GPCRC, uimm8_lsb000, GPCRCMem> {
  bits<8> imm;
  let Inst{12-10} = imm{5-3};
  let Inst{6-5} = imm{7-6};
}

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in
def C_CSD : CCheriStore_rri<0b111, "c.sd", GPRC, uimm8_lsb000> {
  bits<8> imm;
  let Inst{12-10} = imm{5-3};
  let Inst{6-5} = imm{7-6};
}

let hasSideEffects = 0, mayLoad = 0, mayStore = 0, isCall = 1,
    DecoderNamespace = "RISCV32CapModeOnly_", Defs = [C1],
    Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode]  in
def C_CJAL : RVInst16CJ<0b001, 0b01, (outs), (ins simm12_lsb0:$offset),
                        "c.jal", "$offset">;

let hasSideEffects = 0, mayLoad = 0, mayStore = 0 in
def C_CIncOffsetImm16CSP : RVInst16CI<0b011, 0b01, (outs CSP:$rd_wb),
                                      (ins CSP:$rd, simm10_lsb0000nonzero:$imm),
                                      "c.cincoffset16csp", "$rd, $imm"> {
  let Constraints = "$rd = $rd_wb";
  let Inst{12} = imm{9};
  let Inst{11-7} = 2;
  let Inst{6} = imm{4};
  let Inst{5} = imm{6};
  let Inst{4-3} = imm{8-7};
  let Inst{2} = imm{5};
}

let DecoderNamespace = "RISCV32CapModeOnly_",
    Predicates = [HasCheri, HasCheriRVC, HasStdExtC, HasStdExtD, IsRV32, IsCapMode] in
def C_CFLDCSP : CCheriStackLoad<0b001, "c.fldsp", FPR64, uimm9_lsb000> {
  let Inst{6-5} = imm{4-3};
  let Inst{4-2} = imm{8-6};
}

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in
def C_CLCCSP_128 : CCheriStackLoad<0b001, "c.lcsp", GPCRNoC0, uimm10_lsb0000, CSPMem> {
  let Inst{6} = imm{4};
  let Inst{5-2} = imm{9-6};
}

def C_CLWCSP : CCheriStackLoad<0b010, "c.lwsp", GPRNoX0, uimm8_lsb00> {
  let Inst{6-4} = imm{4-2};
  let Inst{3-2} = imm{7-6};
}

let DecoderNamespace = "RISCV32CapModeOnly_",
    Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode] in
def C_CLCCSP_64 : CCheriStackLoad<0b011, "c.lcsp", GPCRNoC0, uimm9_lsb000, CSPMem> {
  let Inst{6-5} = imm{4-3};
  let Inst{4-2} = imm{8-6};
}

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in
def C_CLDCSP : CCheriStackLoad<0b011, "c.ldsp", GPRNoX0, uimm9_lsb000> {
  let Inst{6-5} = imm{4-3};
  let Inst{4-2} = imm{8-6};
}

let hasSideEffects = 0, mayLoad = 0, mayStore = 0 in
def C_CJR : RVInst16CR<0b1000, 0b10, (outs), (ins GPCRNoC0:$rs1),
                       "c.jr", "$rs1"> {
  let isBranch = 1;
  let isBarrier = 1;
  let isTerminator = 1;
  let isIndirectBranch = 1;
  let rs2 = 0;
}

let hasSideEffects = 0, mayLoad = 0, mayStore = 0,
    isCall = 1, Defs = [C1], rs2 = 0 in
def C_CJALR : RVInst16CR<0b1001, 0b10, (outs), (ins GPCRNoC0:$rs1),
                         "c.jalr", "$rs1">;

let DecoderNamespace = "RISCV32CapModeOnly_",
    Predicates = [HasCheri, HasCheriRVC, HasStdExtC, HasStdExtD, IsRV32, IsCapMode] in
def C_CFSDCSP : CCheriStackStore<0b101, "c.fsdsp", FPR64, uimm9_lsb000> {
  let Inst{12-10} = imm{5-3};
  let Inst{9-7}   = imm{8-6};
}

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in
def C_CSCCSP_128 : CCheriStackStore<0b101, "c.scsp", GPCR, uimm10_lsb0000, CSPMem> {
  let Inst{12-11} = imm{5-4};
  let Inst{10-7}  = imm{9-6};
}

def C_CSWCSP : CCheriStackStore<0b110, "c.swsp", GPR, uimm8_lsb00> {
  let Inst{12-9} = imm{5-2};
  let Inst{8-7}  = imm{7-6};
}

let DecoderNamespace = "RISCV32CapModeOnly_",
    Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode] in
def C_CSCCSP_64 : CCheriStackStore<0b111, "c.scsp", GPCR, uimm9_lsb000, CSPMem> {
  let Inst{12-10} = imm{5-3};
  let Inst{9-7}   = imm{8-6};
}

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in
def C_CSDCSP : CCheriStackStore<0b111, "c.sdsp", GPR, uimm9_lsb000> {
  let Inst{12-10} = imm{5-3};
  let Inst{9-7}   = imm{8-6};
}

} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode]
} // DecoderNamespace = "CapModeOnly_"

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode] in {
def : InstAlias<"c.cincoffsetimm4cspn $rd, $rs1, $imm",
                (C_CIncOffsetImm4CSPN GPCRC:$rd, CSP:$rs1, uimm10_lsb00nonzero:$imm), 0>;
def : InstAlias<"c.cincoffsetimm16csp $rd, $imm",
                (C_CIncOffsetImm16CSP CSP:$rd, simm10_lsb0000nonzero:$imm), 0>;
def : InstAlias<"c.addi4spn $rd, $rs1, $imm", (C_CIncOffsetImm4CSPN GPCRC:$rd, CSP:$rs1, uimm10_lsb00nonzero:$imm)>;
def : InstAlias<"c.addi16sp $rd, $imm", (C_CIncOffsetImm16CSP CSP:$rd, simm10_lsb0000nonzero:$imm), 0>;
def : InstAlias<"c.clw $rd, ${imm}(${rs1})", (C_CLW GPRC:$rd, GPCRC:$rs1, uimm7_lsb00:$imm), 0>;
def : InstAlias<"c.csw $rs2, ${imm}(${rs1})", (C_CSW GPRC:$rs2, GPCRC:$rs1, uimm7_lsb00:$imm), 0>;
def : InstAlias<"c.clwcsp $rd, ${imm}(${rs1})", (C_CLWCSP GPRNoX0:$rd, CSP:$rs1, uimm8_lsb00:$imm), 0>;
def : InstAlias<"c.cswcsp $rs2, ${imm}(${rs1})", (C_CSWCSP GPR:$rs2, CSP:$rs1, uimm8_lsb00:$imm), 0>;
def : InstAlias<"c.cjalr $rs1", (C_CJALR GPCRNoC0:$rs1), 0>;
def : InstAlias<"c.jalr $rs1", (C_CJALR RVYCompatGPCRNoC0:$rs1)>;
def : InstAlias<"c.cjr $rs1", (C_CJR GPCRNoC0:$rs1), 0>;
def : InstAlias<"c.jr $rs1", (C_CJR RVYCompatGPCRNoC0:$rs1)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode]
let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in {
def : InstAlias<"c.cld $rd, ${imm}(${rs1})", (C_CLD GPRC:$rd, GPCRC:$rs1, uimm8_lsb000:$imm), 0>;
def : InstAlias<"c.csd $rs2, ${imm}(${rs1})", (C_CSD GPRC:$rs2, GPCRC:$rs1, uimm8_lsb000:$imm), 0>;
def : InstAlias<"c.cldcsp $rd, ${imm}(${rs1})", (C_CLDCSP GPRNoX0:$rd, CSP:$rs1, uimm9_lsb000:$imm), 0>;
def : InstAlias<"c.csdcsp $rs2, ${imm}(${rs1})", (C_CSDCSP GPR:$rs2, CSP:$rs1, uimm9_lsb000:$imm), 0>;
def : InstAlias<"c.csc $rs2, ${imm}(${rs1})", (C_CSC_128 GPCRC:$rs2, GPCRC:$rs1, uimm9_lsb0000:$imm), 0>;
def : InstAlias<"c.sy $rs2, ${imm}(${rs1})", (C_CSC_128 YGPRC:$rs2, YGPRC:$rs1, uimm9_lsb0000:$imm), 0>;
def : InstAlias<"c.csccsp $rs2, ${imm}(${rs1})", (C_CSCCSP_128 GPCR:$rs2, CSP:$rs1, uimm10_lsb0000:$imm), 0>;
def : InstAlias<"c.sysp $rs2, ${imm}(${rs1})", (C_CSCCSP_128 YGPRC:$rs2, YSP:$rs1, uimm10_lsb0000:$imm), 0>;
def : InstAlias<"c.clc $rd, ${imm}(${rs1})", (C_CLC_128 GPCRC:$rd, GPCRC:$rs1, uimm9_lsb0000:$imm), 0>;
def : InstAlias<"c.ly $rd, ${imm}(${rs1})", (C_CLC_128 YGPRC:$rd, YGPRC:$rs1, uimm9_lsb0000:$imm), 0>;
def : InstAlias<"c.clccsp $rd, ${imm}(${rs1})", (C_CLCCSP_128 GPCRNoC0:$rd, CSP:$rs1, uimm10_lsb0000:$imm), 0>;
def : InstAlias<"c.lysp $rd, ${imm}(${rs1})", (C_CLCCSP_128 YGPRNoX0:$rd, YSP:$rs1, uimm10_lsb0000:$imm), 0>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode]
let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode] in {
def : InstAlias<"c.csc $rs2, ${imm}(${rs1})", (C_CSC_64 GPCRC:$rs2, GPCRC:$rs1, uimm8_lsb000:$imm), 0>;
def : InstAlias<"c.sy $rs2, ${imm}(${rs1})", (C_CSC_64 YGPRC:$rs2, YGPRC:$rs1, uimm8_lsb000:$imm), 0>;
def : InstAlias<"c.csccsp $rs2, ${imm}(${rs1})", (C_CSCCSP_64 GPCR:$rs2, CSP:$rs1, uimm9_lsb000:$imm), 0>;
def : InstAlias<"c.sysp $rs2, ${imm}(${rs1})", (C_CSCCSP_64 YGPRC:$rs2, YSP:$rs1, uimm9_lsb000:$imm), 0>;
def : InstAlias<"c.clc $rd, ${imm}(${rs1})", (C_CLC_64 GPCRC:$rd, GPCRC:$rs1, uimm8_lsb000:$imm), 0>;
def : InstAlias<"c.ly $rd, ${imm}(${rs1})", (C_CLC_64 YGPRC:$rd, YGPRC:$rs1, uimm8_lsb000:$imm), 0>;
def : InstAlias<"c.clccsp $rd, ${imm}(${rs1})", (C_CLCCSP_64 GPCRNoC0:$rd, CSP:$rs1, uimm9_lsb000:$imm), 0>;
def : InstAlias<"c.lysp $rd, ${imm}(${rs1})", (C_CLCCSP_64 YGPRNoX0:$rd, YSP:$rs1, uimm9_lsb000:$imm), 0>;
def : InstAlias<"c.cjal $offset", (C_CJAL simm12_lsb0:$offset), 0>;
} // [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode]
let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, HasStdExtD, IsRV32,
                  IsCapMode] in {
def : InstAlias<"c.cfld $rd, ${imm}(${rs1})", (C_CFLD FPR64C:$rd, GPCRC:$rs1, uimm8_lsb000:$imm), 0>;
def : InstAlias<"c.cfsd $rs2, ${imm}(${rs1})", (C_CFSD FPR64C:$rs2, GPCRC:$rs1, uimm8_lsb000:$imm), 0>;
def : InstAlias<"c.cfldcsp $rd, ${imm}(${rs1})", (C_CFLDCSP FPR64:$rd, CSP:$rs1, uimm9_lsb000:$imm), 0>;
def : InstAlias<"c.cfsdcsp $rs2, ${imm}(${rs1})", (C_CFSDCSP FPR64:$rs2, CSP:$rs1, uimm9_lsb000:$imm), 0>;
def : InstAlias<"c.cj $offset", (C_J simm12_lsb0:$offset), 0>;
}

//===----------------------------------------------------------------------===//
// Pseudo-instructions and codegen patterns
//===----------------------------------------------------------------------===//

let Predicates = [HasCheri, IsCapMode] in {
let hasSideEffects = 0, mayLoad = 0, mayStore = 0, isCodeGenOnly = 0,
    isAsmParserOnly = 1, Size = 8 in
def PseudoCLLC : Pseudo<(outs GPCR:$dst), (ins bare_symbol:$src), [],
                        "cllc", "$dst, $src">;
def : InstAlias<"llc $dst, $src",
                (PseudoCLLC GPCR:$dst, bare_symbol:$src), 0>;
def : InstAlias<"lly $dst, $src",
                (PseudoCLLC YGPR:$dst, bare_symbol:$src), 0>;

def : Pat<(riscv_cllc tglobaladdr:$in), (PseudoCLLC tglobaladdr:$in)>;
def : Pat<(riscv_cllc tblockaddress:$in), (PseudoCLLC tblockaddress:$in)>;
def : Pat<(riscv_cllc tjumptable:$in), (PseudoCLLC tjumptable:$in)>;
def : Pat<(riscv_cllc tconstpool:$in), (PseudoCLLC tconstpool:$in)>;

let hasSideEffects = 0, mayLoad = 1, mayStore = 0, isCodeGenOnly = 0,
    isAsmParserOnly = 1, Size = 8 in
def PseudoCLGC : Pseudo<(outs GPCR:$dst), (ins bare_symbol:$src), [],
                        "clgc", "$dst, $src">;
def : InstAlias<"lgc $dst, $src",
                (PseudoCLGC GPCR:$dst, bare_symbol:$src), 0>;
def : InstAlias<"lgy $dst, $src",
                (PseudoCLGC YGPR:$dst, bare_symbol:$src), 0>;

def : Pat<(riscv_clgc tglobaladdr:$in), (PseudoCLGC tglobaladdr:$in)>;

let hasSideEffects = 0, mayLoad = 1, mayStore = 0, isCodeGenOnly = 0,
    isAsmParserOnly = 1, Size = 8 in
def PseudoCLA_TLS_IE : Pseudo<(outs GPR:$dst), (ins bare_symbol:$src), [],
                              "cla.tls.ie", "$dst, $src">;
def : InstAlias<"la.tls.ie $dst, $src",
                (PseudoCLA_TLS_IE GPR:$dst, bare_symbol:$src), 0>;

def : Pat<(riscv_cla_tls_ie tglobaltlsaddr:$in),
          (PseudoCLA_TLS_IE  tglobaltlsaddr:$in)>;

let hasSideEffects = 0, mayLoad = 0, mayStore = 0, isCodeGenOnly = 0,
    isAsmParserOnly = 1, Size = 8 in
def PseudoCLC_TLS_GD : Pseudo<(outs GPCR:$dst), (ins bare_symbol:$src), [],
                              "clc.tls.gd", "$dst, $src">;
def : InstAlias<"lc.tls.gd $dst, $src",
                (PseudoCLC_TLS_GD GPCR:$dst, bare_symbol:$src), 0>;
def : InstAlias<"ly.tls.gd $dst, $src",
                (PseudoCLC_TLS_GD YGPR:$dst, bare_symbol:$src), 0>;

def : Pat<(riscv_clc_tls_gd tglobaltlsaddr:$in),
          (PseudoCLC_TLS_GD  tglobaltlsaddr:$in)>;

let hasSideEffects = 0, mayLoad = 0, mayStore = 0, isCodeGenOnly = 0 in
def PseudoCIncOffsetTPRel : Pseudo<(outs GPCR:$rd),
                                   (ins GPCR:$rs1, GPR:$rs2,
                                        tprel_add_symbol:$src), [],
                                   "cincoffset", "$rd, $rs1, $rs2, $src">;
def : InstAlias<"add $rd, $rs1, $rs2, $src",
                (PseudoCIncOffsetTPRel GPCR:$rd, GPCR:$rs1, GPR:$rs2,
                                       tprel_add_symbol:$src), 0>;
def : InstAlias<"yadd $rd, $rs1, $rs2, $src",
                (PseudoCIncOffsetTPRel YGPR:$rd, YGPR:$rs1, GPR:$rs2,
                                       tprel_add_symbol:$src), 0>;
def : InstAlias<"cadd $rd, $rs1, $rs2, $src",
                (PseudoCIncOffsetTPRel GPCR:$rd, GPCR:$rs1, GPR:$rs2,
                                       tprel_add_symbol:$src), 0>;
}

let Predicates = [HasCheri, IsCapMode, IsRV32] in {
def : Pat<(riscv_load_tgot GPCR:$base, (XLenVT 0)),
          (CLC_64 GPCR:$base, 0)>;
def : Pat<(riscv_load_tgot GPCR:$base, tglobaltlsaddr:$lo),
          (CLC_64 GPCR:$base, tglobaltlsaddr:$lo)>;
}

let Predicates = [HasCheri, IsCapMode, IsRV64] in {
def : Pat<(riscv_load_tgot GPCR:$base, (XLenVT 0)),
          (CLC_128 GPCR:$base, 0)>;
def : Pat<(riscv_load_tgot GPCR:$base, tglobaltlsaddr:$lo),
          (CLC_128 GPCR:$base, tglobaltlsaddr:$lo)>;
}

let Predicates = [HasCheri, HasStdExtD, IsRV32] in {

// Stores an FPR via splitting to two GPRs.
let hasSideEffects = 0, mayLoad = 0, mayStore = 1,
    Constraints = "@earlyclobber $tmplo,@earlyclobber $tmphi",
    usesCustomInserter = 1 in
def SplitStoreF64Pseudo
    : Pseudo<(outs GPR:$tmplo, GPR:$tmphi, GPR:$tmpdst),
             (ins FPR64:$src, GPR:$dst), []>;

// Stores an FPR via splitting to two GPRs.
let hasSideEffects = 0, mayLoad = 0, mayStore = 1,
    Constraints = "@earlyclobber $tmplo,@earlyclobber $tmphi",
    usesCustomInserter = 1 in
def CheriSplitStoreF64Pseudo
    : Pseudo<(outs GPR:$tmplo, GPR:$tmphi, GPCR:$tmpdst),
             (ins FPR64:$src, GPCR:$dst), []>;

} // Predicates = [HasCheri, HasStdExtD, IsRV32]

class PatGpcr<SDPatternOperator OpNode, RVInstCheriSrcDst Inst, ValueType RetVt=XLenVT>
    : Pat<(RetVt (OpNode GPCR:$rs1)), (Inst GPCR:$rs1)>;

class PatGpcrGpcr<SDPatternOperator OpNode, RVInst Inst, ValueType RetVt=CLenVT>
    : Pat<(RetVt (OpNode GPCR:$rs1, GPCR:$rs2)), (Inst GPCR:$rs1, GPCR:$rs2)>;

class PatGpcrGpr<SDPatternOperator OpNode, RVInst Inst>
    : Pat<(OpNode GPCR:$rs1, (XLenVT GPR:$rs2)), (Inst GPCR:$rs1, GPR:$rs2)>;

class PatGpcrSimm12<SDPatternOperator OpNode, RVInstI Inst>
    : Pat<(OpNode GPCR:$rs1, simm12:$imm12), (Inst GPCR:$rs1, simm12:$imm12)>;

class PatGpcrUimm12<SDPatternOperator OpNode, RVInstI Inst>
    : Pat<(OpNode GPCR:$rs1, uimm12:$imm12), (Inst GPCR:$rs1, uimm12:$imm12)>;

class PatGprGpcr<SDPatternOperator OpNode, RVInst Inst>
    : Pat<(OpNode GPR:$rs1, GPCR:$rs2), (Inst GPR:$rs1, GPCR:$rs2)>;

/// Capability-Inspection Instructions

def : PatGpcr<int_cheri_cap_perms_get, CGetPerm>;
def : PatGpcr<int_cheri_cap_type_get, CGetType>;
def : PatGpcr<int_cheri_cap_base_get, CGetBase>;
def : PatGpcr<int_cheri_cap_length_get, CGetLen>;
def : PatGpcr<riscv_cap_tag_get, CGetTag>;
def : PatGpcr<riscv_cap_sealed_get, CGetSealed>;
def : PatGpcr<int_cheri_cap_offset_get, CGetOffset>;
def : PatGpcr<int_cheri_cap_flags_get, CGetFlags>;
def : Pat<(XLenVT (int_cheri_cap_address_get GPCR:$cs1)), (PseudoCGetAddr GPCR:$cs1)>;
def : PatGpcr<int_cheri_cap_high_get, CGetHigh>;

/// Capability-Modification Instructions

def : PatGpcrGpcr<int_cheri_cap_seal, CSeal>;
def : PatGpcrGpcr<int_cheri_cap_unseal, CUnseal>;
def : PatGpcrGpr<int_cheri_cap_perms_and, CAndPerm>;
def : PatGpcrGpr<int_cheri_cap_flags_set, CSetFlags>;
def : PatGpcrGpr<int_cheri_cap_offset_set, CSetOffset>;
def : PatGpcrGpr<int_cheri_cap_address_set, CSetAddr>;
def : PatGpcrGpr<int_cheri_cap_high_set, CSetHigh>;
def : PatGpcrGpr<cptradd, CIncOffset>;
def : PatGpcrSimm12<cptradd, CIncOffsetImm>;
def : PatGpcrGpr<int_cheri_cap_bounds_set, CSetBounds>;
def : PatGpcrGpr<int_cheri_cap_bounds_set_exact, CSetBoundsExact>;
def : PatGpcrUimm12<int_cheri_cap_bounds_set, CSetBoundsImm>;
def : PatGpcr<int_cheri_cap_tag_clear, CClearTag, CLenVT>;
def : PatGpcrGpcr<int_cheri_cap_build, CBuildCap>;
def : PatGpcrGpcr<int_cheri_cap_type_copy, CCopyType>;
def : PatGpcrGpcr<int_cheri_cap_conditional_seal, CCSeal>;
def : PatGpcr<int_cheri_cap_seal_entry, CSealEntry, CLenVT>;

// TODO: Make this rematerialisable like MIPS
def : PatGpcrGpr<int_cheri_bounded_stack_cap, CSetBounds>;
def : PatGpcrUimm12<int_cheri_bounded_stack_cap, CSetBoundsImm>;
def : PatGpcrGpr<int_cheri_bounded_stack_cap_dynamic, CSetBounds>;
def : PatGpcrUimm12<int_cheri_bounded_stack_cap_dynamic, CSetBoundsImm>;

def : Pat<(CapFrameAddrRegImm GPCR:$rs1, simm12:$imm12),
          (CIncOffsetImm GPCR:$rs1, simm12:$imm12)>;

/// Pointer-Arithmetic Instructions

// int_cheri_cap_to_pointer and int_cheri_cap_from_pointer are expanded in C++
// code for ISAv9, so we don't need replacement patterns here.
def : Pat<(XLenVT (int_cheri_cap_diff GPCR:$cs1, GPCR:$cs2)),
          (SUB (XLenVT (EXTRACT_SUBREG GPCR:$cs1, sub_cap_addr)),
               (XLenVT (EXTRACT_SUBREG GPCR:$cs2, sub_cap_addr)))>;

let Predicates = [IsPureCapABI] in {
def : Pat<(inttoptr (XLenVT GPR:$rs2)), (CIncOffset C0, GPR:$rs2)>;
def : Pat<(inttoptr simm12:$imm12), (CIncOffsetImm C0, simm12:$imm12)>;
def : Pat<(XLenVT (ptrtoint GPCR:$rs1)), (PseudoCGetAddr GPCR:$rs1)>;
}

/// Null Capability Patterns

def : Pat<(inttoptr (XLenVT 0)), (CLenVT (COPY C0))>;
def : Pat<(ptrtoint (CLenVT (inttoptr (XLenVT 0)))),
          (XLenVT (COPY (XLenVT X0)))>;

/// Pointer-Comparison Instructions

// Currently no dedicated instructions, so we:
// * Rely on a merged register file
// * Break untagged < tagged semantics
// * Can't implement exact equality
class CheriSetCCPatGpcrGpcr<PatFrag CondOp, dag GprGprDag>
    : Pat<(XLenVT (CondOp GPCR:$cs1, GPCR:$cs2)),
          (OutPatFrag<(ops node:$rs1, node:$rs2), GprGprDag>
            (XLenVT (EXTRACT_SUBREG GPCR:$cs1, sub_cap_addr)),
            (XLenVT (EXTRACT_SUBREG GPCR:$cs2, sub_cap_addr)))>;

multiclass CheriSetCCPatGpcrImm<PatFrag CondOp, Operand ImmTy, dag GprImmDag> {
  def : Pat<(XLenVT (CondOp GPCR:$cs1, (inttoptr ImmTy:$imm12))),
            (OutPatFrag<(ops node:$rs1, node:$imm12), GprImmDag>
              (XLenVT (EXTRACT_SUBREG GPCR:$cs1, sub_cap_addr)), ImmTy:$imm12)>;
  def : Pat<(XLenVT (CondOp GPCR:$cs1, (cptradd (inttoptr (XLenVT 0)), ImmTy:$imm12))),
            (OutPatFrag<(ops node:$rs1, node:$imm12), GprImmDag>
              (XLenVT (EXTRACT_SUBREG GPCR:$cs1, sub_cap_addr)), ImmTy:$imm12)>;
  def : Pat<(XLenVT (CondOp GPCR:$cs1,
              (int_cheri_cap_offset_set (inttoptr (XLenVT 0)), ImmTy:$imm12))),
            (OutPatFrag<(ops node:$rs1, node:$imm12), GprImmDag>
              (XLenVT (EXTRACT_SUBREG GPCR:$cs1, sub_cap_addr)), ImmTy:$imm12)>;
  def : Pat<(XLenVT (CondOp GPCR:$cs1,
              (int_cheri_cap_address_set (inttoptr (XLenVT 0)), ImmTy:$imm12))),
            (OutPatFrag<(ops node:$rs1, node:$imm12), GprImmDag>
              (XLenVT (EXTRACT_SUBREG GPCR:$cs1, sub_cap_addr)), ImmTy:$imm12)>;
}

multiclass CheriSetCCPatGpcrSimm12<PatFrag CondOp, dag GprImmDag>
    : CheriSetCCPatGpcrImm<CondOp, simm12, GprImmDag>;

multiclass CheriSetCCPatGpcrSimm12Plus1<PatFrag CondOp, dag GprImmDag>
    : CheriSetCCPatGpcrImm<CondOp, simm12_plus1, GprImmDag>;

class CheriSetCCPatGpcrNull<PatFrag CondOp, dag GprDag>
    : Pat<(XLenVT (CondOp GPCR:$cs1, (inttoptr (XLenVT 0)))),
          (OutPatFrag<(ops node:$rs1), GprDag>
            (XLenVT (EXTRACT_SUBREG GPCR:$cs1, sub_cap_addr)))>;

class Swap<PatFrag BinFrag>
    : PatFrag<(ops node:$a, node:$b), (BinFrag $b, $a)>;

// NB: Constants are wrapped as (cptradd (inttoptr 0) C) so the operand order
// isn't canonicalised like for integers so we have to add extra patterns for
// the commutative and inverse cases. Maybe we should support Constant:cN,
// represent them as (inttoptr C), or just canonicalise the current form?

def  : CheriSetCCPatGpcrGpcr<setlt, (SLT node:$rs1, node:$rs2)>;
defm : CheriSetCCPatGpcrSimm12<setlt, (SLTI node:$rs1, node:$imm12)>;
defm : CheriSetCCPatGpcrSimm12<Swap<setgt>, (SLTI node:$rs1, node:$imm12)>;
def  : CheriSetCCPatGpcrGpcr<setult, (SLTU node:$rs1, node:$rs2)>;
defm : CheriSetCCPatGpcrSimm12<setult, (SLTIU node:$rs1, node:$imm12)>;
defm : CheriSetCCPatGpcrSimm12<Swap<setugt>, (SLTIU node:$rs1, node:$imm12)>;

def  : CheriSetCCPatGpcrNull<seteq, (SLTIU node:$rs1, 1)>;
def  : CheriSetCCPatGpcrGpcr<seteq, (SLTIU (XOR node:$rs1, node:$rs2), 1)>;
defm : CheriSetCCPatGpcrSimm12Plus1<
           seteq, (SLTIU (ADDI node:$rs1, (NegImm node:$imm12)), 1)>;
defm : CheriSetCCPatGpcrSimm12Plus1<
           Swap<seteq>, (SLTIU (ADDI node:$rs1, (NegImm node:$imm12)), 1)>;
def  : CheriSetCCPatGpcrNull<setne, (SLTU (XLenVT X0), node:$rs1)>;
def  : CheriSetCCPatGpcrGpcr<setne, (SLTU (XLenVT X0), (XOR node:$rs1, node:$rs2))>;
defm : CheriSetCCPatGpcrSimm12Plus1<
           setne, (SLTU (XLenVT X0), (ADDI node:$rs1, (NegImm node:$imm12)))>;
defm : CheriSetCCPatGpcrSimm12Plus1<
           Swap<setne>, (SLTU (XLenVT X0), (ADDI node:$rs1, (NegImm node:$imm12)))>;
def  : CheriSetCCPatGpcrGpcr<setugt, (SLTU node:$rs2, node:$rs1)>;
def  : CheriSetCCPatGpcrGpcr<setuge, (XORI (SLTU node:$rs1, node:$rs2), 1)>;
def  : CheriSetCCPatGpcrGpcr<setule, (XORI (SLTU node:$rs2, node:$rs1), 1)>;
def  : CheriSetCCPatGpcrGpcr<setgt, (SLT node:$rs2, node:$rs1)>;
def  : CheriSetCCPatGpcrGpcr<setge, (XORI (SLT node:$rs1, node:$rs2), 1)>;
def  : CheriSetCCPatGpcrGpcr<setle, (XORI (SLT node:$rs2, node:$rs1), 1)>;

defm Select_GPCR : SelectCC_GPR_rrirr<GPCR, CLenVT>;

/// Control-Flow Instructions

// No dedicated instructions; see above

class CheriBccPat<PatFrag CondOp, RVInstB Inst>
    : Pat<(brcond (XLenVT (CondOp GPCR:$rs1, GPCR:$rs2)), bb:$imm12),
          (Inst
            (XLenVT (EXTRACT_SUBREG GPCR:$rs1, sub_cap_addr)),
            (XLenVT (EXTRACT_SUBREG GPCR:$rs2, sub_cap_addr)),
            simm13_lsb0:$imm12)>;

def : CheriBccPat<seteq, BEQ>;
def : CheriBccPat<setne, BNE>;
def : CheriBccPat<setlt, BLT>;
def : CheriBccPat<setge, BGE>;
def : CheriBccPat<setult, BLTU>;
def : CheriBccPat<setuge, BGEU>;

class CheriBccSwapPat<PatFrag CondOp, RVInst InstBcc>
    : Pat<(brcond (XLenVT (CondOp GPCR:$rs1, GPCR:$rs2)), bb:$imm12),
          (InstBcc
            (XLenVT (EXTRACT_SUBREG GPCR:$rs2, sub_cap_addr)),
            (XLenVT (EXTRACT_SUBREG GPCR:$rs1, sub_cap_addr)),
            simm13_lsb0:$imm12)>;

def : CheriBccSwapPat<setgt, BLT>;
def : CheriBccSwapPat<setle, BGE>;
def : CheriBccSwapPat<setugt, BLTU>;
def : CheriBccSwapPat<setule, BGEU>;

/// Assertion Instructions

def : PatGpcrGpcr<riscv_cap_subset_test, CTestSubset, XLenVT>;
def : PatGpcrGpcr<riscv_cap_equal_exact, CSEQX, XLenVT>;

/// Special Capability Register Access Instructions

def : Pat<(int_cheri_ddc_get), (CSpecialRW SCR_DDC.Encoding, C0)>;
let Predicates = [HasCheri, IsPureCapABI] in
def : Pat<(int_cheri_stack_cap_get), (CLenVT (COPY C2))>;

let Predicates = [HasCheri, IsCapMode] in
def : Pat<(int_cheri_pcc_get), (AUIPCC 0)>;

let Predicates = [HasCheri, NotCapMode] in
def : Pat<(int_cheri_pcc_get), (CSpecialRW SCR_PCC.Encoding, C0)>;

/// Fast Register-Clearing Instructions

/// Adjusting to Compressed Capability Precision Instructions

def : PatGpr<int_cheri_round_representable_length, CRRL>;
def : PatGpr<int_cheri_representable_alignment_mask, CRAM>;

/// Tag-Memory Access Instructions

def : PatGpcr<int_cheri_cap_load_tags, CLoadTags, XLenVT>;

/// Memory-Access with Explicit Address Type Instructions

multiclass CheriExplicitLdPat<PatFrag LoadOp, RVInst Inst,
                              RegisterClass AddrTy,
                              ValueType AddrVt = XLenVT,
                              ValueType ReturnVt = XLenVT> {
  def : Pat<(ReturnVt (LoadOp (AddrVt AddrTy:$rs1))), (Inst AddrTy:$rs1)>;
}

multiclass CheriExplicitStPat<PatFrag StoreOp, RVInst Inst,
                              RegisterClass StTy, RegisterClass AddrTy,
                              ValueType StoreVt = XLenVT,
                              ValueType AddrVt = XLenVT> {
  def : Pat<(StoreOp (StoreVt StTy:$rs2), (AddrVt AddrTy:$rs1)), (Inst StTy:$rs2, AddrTy:$rs1)>;
}

/// DDC-relative loads

let Predicates = [HasCheri, IsCapMode] in {
defm : CheriExplicitLdPat<sextloadi8, LB_DDC, GPR>;
defm : CheriExplicitLdPat<extloadi8, LB_DDC, GPR>;
defm : CheriExplicitLdPat<sextloadi16, LH_DDC, GPR>;
defm : CheriExplicitLdPat<extloadi16, LH_DDC, GPR>;
defm : CheriExplicitLdPat<zextloadi8, LBU_DDC, GPR>;
defm : CheriExplicitLdPat<zextloadi16, LHU_DDC, GPR>;
}

let Predicates = [HasCheri, IsCapMode, IsRV32] in {
defm : CheriExplicitLdPat<load, LW_DDC, GPR>;
defm : CheriExplicitLdPat<load, LC_DDC_64, GPR, XLenVT, CLenVT>;
}

let Predicates = [HasCheri, IsCapMode, IsRV64] in {
defm : CheriExplicitLdPat<sextloadi32, LW_DDC, GPR>;
defm : CheriExplicitLdPat<extloadi32, LW_DDC, GPR>;
defm : CheriExplicitLdPat<load, LD_DDC, GPR>;
defm : CheriExplicitLdPat<zextloadi32, LWU_DDC, GPR>;
defm : CheriExplicitLdPat<load, LC_DDC_128, GPR, XLenVT, CLenVT>;
}

let Predicates = [HasCheri, IsCapMode, HasStdExtF] in
def : Pat<(load (XLenVT GPR:$rs1)), (FMV_W_X (LW_DDC (XLenVT GPR:$rs1)))>;

let Predicates = [HasCheri, IsCapMode, HasStdExtD, IsRV32] in
def : Pat<(load (XLenVT GPR:$rs1)),
          (BuildPairF64Pseudo (LW_DDC (XLenVT GPR:$rs1)),
                              (LW_DDC (ADDI (XLenVT GPR:$rs1), 4)))>;

let Predicates = [HasCheri, IsCapMode, HasStdExtD, IsRV64] in
def : Pat<(load (XLenVT GPR:$rs1)), (FMV_D_X (LD_DDC (XLenVT GPR:$rs1)))>;

/// DDC-relative stores

let Predicates = [HasCheri, IsCapMode] in {
defm : CheriExplicitStPat<truncstorei8, SB_DDC, GPR, GPR>;
defm : CheriExplicitStPat<truncstorei16, SH_DDC, GPR, GPR>;
}

let Predicates = [HasCheri, IsCapMode, IsRV32] in {
defm : CheriExplicitStPat<store, SW_DDC, GPR, GPR>;
defm : CheriExplicitStPat<store, SC_DDC_64, GPCR, GPR, CLenVT, XLenVT>;
}

let Predicates = [HasCheri, IsCapMode, IsRV64] in {
defm : CheriExplicitStPat<truncstorei32, SW_DDC, GPR, GPR>;
defm : CheriExplicitStPat<store, SD_DDC, GPR, GPR>;
defm : CheriExplicitStPat<store, SC_DDC_128, GPCR, GPR, CLenVT, XLenVT>;
}

let Predicates = [HasCheri, IsCapMode, HasStdExtF] in
def : Pat<(store FPR32:$rs2, (XLenVT GPR:$rs1)),
          (SW_DDC (FMV_X_W FPR32:$rs2), (XLenVT GPR:$rs1))>;

let Predicates = [HasCheri, IsCapMode, HasStdExtD, IsRV32] in
def : Pat<(store FPR64:$rs2, (XLenVT GPR:$rs1)),
          (KILL (SplitStoreF64Pseudo FPR64:$rs2, (XLenVT GPR:$rs1)))>;

let Predicates = [HasCheri, IsCapMode, HasStdExtD, IsRV64] in
def : Pat<(store FPR64:$rs2, (XLenVT GPR:$rs1)),
          (SD_DDC (FMV_X_D FPR64:$rs2), (XLenVT GPR:$rs1))>;

/// Capability loads

let Predicates = [HasCheri, NotCapMode] in {
defm : CheriExplicitLdPat<sextloadi8, LB_CAP, GPCR, CLenVT, XLenVT>;
defm : CheriExplicitLdPat<extloadi8, LB_CAP, GPCR, CLenVT, XLenVT>;
defm : CheriExplicitLdPat<sextloadi16, LH_CAP, GPCR, CLenVT, XLenVT>;
defm : CheriExplicitLdPat<extloadi16, LH_CAP, GPCR, CLenVT, XLenVT>;
defm : CheriExplicitLdPat<zextloadi8, LBU_CAP, GPCR, CLenVT, XLenVT>;
defm : CheriExplicitLdPat<zextloadi16, LHU_CAP, GPCR, CLenVT, XLenVT>;
}

let Predicates = [HasCheri, NotCapMode, IsRV32] in {
defm : CheriExplicitLdPat<load, LW_CAP, GPCR, CLenVT, XLenVT>;
defm : CheriExplicitLdPat<load, LC_CAP_64, GPCR, CLenVT, CLenVT>;
}

let Predicates = [HasCheri, NotCapMode, IsRV64] in {
defm : CheriExplicitLdPat<sextloadi32, LW_CAP, GPCR, CLenVT, XLenVT>;
defm : CheriExplicitLdPat<extloadi32, LW_CAP, GPCR, CLenVT, XLenVT>;
defm : CheriExplicitLdPat<load, LD_CAP, GPCR, CLenVT, XLenVT>;
defm : CheriExplicitLdPat<zextloadi32, LWU_CAP, GPCR, CLenVT, XLenVT>;
defm : CheriExplicitLdPat<load, LC_CAP_128, GPCR, CLenVT, CLenVT>;
}

let Predicates = [HasCheri, NotCapMode, HasStdExtF] in
def : Pat<(load GPCR:$rs1), (FMV_W_X (LW_CAP GPCR:$rs1))>;

let Predicates = [HasCheri, NotCapMode, HasStdExtD, IsRV32] in
def : Pat<(load GPCR:$rs1),
          (BuildPairF64Pseudo (LW_CAP GPCR:$rs1),
                              (LW_CAP (CIncOffsetImm GPCR:$rs1, 4)))>;

let Predicates = [HasCheri, NotCapMode, HasStdExtD, IsRV64] in
def : Pat<(load GPCR:$rs1), (FMV_D_X (LD_CAP GPCR:$rs1))>;

/// Capability stores

let Predicates = [HasCheri, NotCapMode] in {
defm : CheriExplicitStPat<truncstorei8, SB_CAP, GPR, GPCR, XLenVT, CLenVT>;
defm : CheriExplicitStPat<truncstorei16, SH_CAP, GPR, GPCR, XLenVT, CLenVT>;
}

let Predicates = [HasCheri, NotCapMode, IsRV32] in {
defm : CheriExplicitStPat<store, SW_CAP, GPR, GPCR, XLenVT, CLenVT>;
defm : CheriExplicitStPat<store, SC_CAP_64, GPCR, GPCR, CLenVT, CLenVT>;
}

let Predicates = [HasCheri, NotCapMode, IsRV64] in {
defm : CheriExplicitStPat<truncstorei32, SW_CAP, GPR, GPCR, XLenVT, CLenVT>;
defm : CheriExplicitStPat<store, SD_CAP, GPR, GPCR, XLenVT, CLenVT>;
defm : CheriExplicitStPat<store, SC_CAP_128, GPCR, GPCR, CLenVT, CLenVT>;
}

let Predicates = [HasCheri, NotCapMode, HasStdExtF] in
def : Pat<(store FPR32:$rs2, GPCR:$rs1),
          (SW_CAP (FMV_X_W FPR32:$rs2), GPCR:$rs1)>;

let Predicates = [HasCheri, NotCapMode, HasStdExtD, IsRV32] in
def : Pat<(store FPR64:$rs2, GPCR:$rs1),
          (KILL (CheriSplitStoreF64Pseudo FPR64:$rs2, GPCR:$rs1))>;

let Predicates = [HasCheri, NotCapMode, HasStdExtD, IsRV64] in
def : Pat<(store FPR64:$rs2, GPCR:$rs1),
          (SD_CAP (FMV_X_D FPR64:$rs2), GPCR:$rs1)>;

/// Non-Capability Mode Instructions

/// Memory-Access Instructions

multiclass AMOCapPat<string CLenStr, string AtomicOp, string BaseInst> {
  def : PatGprGpcr<!cast<PatFrag>(AtomicOp#"_monotonic"),
                   !cast<RVInst>(BaseInst#"_"#CLenStr)>;
  def : PatGprGpcr<!cast<PatFrag>(AtomicOp#"_acquire"),
                   !cast<RVInst>(BaseInst#"_AQ_"#CLenStr)>;
  def : PatGprGpcr<!cast<PatFrag>(AtomicOp#"_release"),
                   !cast<RVInst>(BaseInst#"_RL_"#CLenStr)>;
  def : PatGprGpcr<!cast<PatFrag>(AtomicOp#"_acq_rel"),
                   !cast<RVInst>(BaseInst#"_AQ_RL_"#CLenStr)>;
  def : PatGprGpcr<!cast<PatFrag>(AtomicOp#"_seq_cst"),
                   !cast<RVInst>(BaseInst#"_AQ_RL_"#CLenStr)>;
}

let Predicates = [HasCheri, IsRV32, NotCapMode] in {
def : LdPat<load, LC_64, c64>;
def : StPat<store, SC_64, GPCR, c64>;
} // Predicates = [HasCheri, IsRV32, NotCapMode]

let Predicates = [HasCheri, IsRV64, NotCapMode] in {
def : LdPat<load, LC_128, c128>;
def : StPat<store, SC_128, GPCR, c128>;
} // Predicates = [HasCheri, IsRV64, NotCapMode]

let Predicates = [HasCheri, HasStdExtA, IsRV32, NotCapMode] in {
def : LdPat<atomic_load_cap, LC_64, c64>;
def : AtomicStPat<atomic_store_cap, SC_64, GPCR, c64>;
defm : AMOCapPat<"64", "atomic_swap_cap", "AMOSWAP_C">;
} // Predicates = [HasCheri, HasStdExtA, IsRV32, NotCapMode]

let Predicates = [HasCheri, HasStdExtA, IsRV64, NotCapMode] in {
def : LdPat<atomic_load_cap, LC_128, c128>;
def : AtomicStPat<atomic_store_cap, SC_128, GPCR, c128>;
defm : AMOCapPat<"128", "atomic_swap_cap", "AMOSWAP_C">;
} // Predicates = [HasCheri, HasStdExtA, IsRV64, NotCapMode]

let Predicates = [HasCheri, HasStdExtA] in {
def PseudoAtomicLoadAddCap : PseudoAMO<GPCR> { let Size = 16; }
def PseudoAtomicLoadSubCap : PseudoAMO<GPCR> { let Size = 20; }
def PseudoAtomicLoadAndCap : PseudoAMO<GPCR> { let Size = 20; }
def PseudoAtomicLoadOrCap : PseudoAMO<GPCR> { let Size = 20; }
def PseudoAtomicLoadXorCap : PseudoAMO<GPCR> { let Size = 20; }
def PseudoAtomicLoadMaxCap : PseudoAMO<GPCR> { let Size = 24; }
def PseudoAtomicLoadMinCap : PseudoAMO<GPCR> { let Size = 24; }
def PseudoAtomicLoadUMaxCap : PseudoAMO<GPCR> { let Size = 24; }
def PseudoAtomicLoadUMinCap : PseudoAMO<GPCR> { let Size = 24; }
def PseudoAtomicLoadNandCap : PseudoAMO<GPCR> { let Size = 24; }
def PseudoCmpXchgCap : PseudoCmpXchg<GPCR> { let Size = 16; }
} // Predicates = [HasCheri, HasStdExtA]f

let Predicates = [HasCheri, HasStdExtA, NotCapMode] in {
defm : PseudoAMOPat<"atomic_load_add_cap", PseudoAtomicLoadAddCap, GPCR>;
defm : PseudoAMOPat<"atomic_load_sub_cap", PseudoAtomicLoadSubCap, GPCR>;
defm : PseudoAMOPat<"atomic_load_and_cap", PseudoAtomicLoadAndCap, GPCR>;
defm : PseudoAMOPat<"atomic_load_or_cap", PseudoAtomicLoadOrCap, GPCR>;
defm : PseudoAMOPat<"atomic_load_xor_cap", PseudoAtomicLoadXorCap, GPCR>;
defm : PseudoAMOPat<"atomic_load_max_cap", PseudoAtomicLoadMaxCap, GPCR>;
defm : PseudoAMOPat<"atomic_load_min_cap", PseudoAtomicLoadMinCap, GPCR>;
defm : PseudoAMOPat<"atomic_load_umax_cap", PseudoAtomicLoadUMaxCap, GPCR>;
defm : PseudoAMOPat<"atomic_load_umin_cap", PseudoAtomicLoadUMinCap, GPCR>;
defm : PseudoAMOPat<"atomic_load_nand_cap", PseudoAtomicLoadNandCap, GPCR>;
defm : PseudoCmpXchgPat<"atomic_cmp_swap_cap", PseudoCmpXchgCap, CLenVT, GPCR>;
} // Predicates = [HasCheri, HasStdExtA, NotCapMode]

/// Capability Mode Instructions

multiclass CheriLdPat<PatFrag LoadOp, RVInst Inst, ValueType ReturnVt = XLenVT> {
  def : Pat<(ReturnVt (LoadOp (CapRegImm GPCR:$rs1, simm12:$imm12))),
            (Inst GPCR:$rs1, simm12:$imm12)>;
}

multiclass CheriStPat<PatFrag StoreOp, RVInst Inst, RegisterClass StTy, ValueType StoreVt = XLenVT> {
  def : Pat<(StoreOp (StoreVt StTy:$rs2), (CapRegImm GPCR:$rs1, simm12:$imm12)),
            (Inst (StoreVt StTy:$rs2), GPCR:$rs1, simm12:$imm12)>;
}

multiclass CheriAtomicStPat<PatFrag StoreOp, RVInst Inst, RegisterClass StTy, ValueType StoreVt>
    : CheriStPat<Swap<StoreOp>, Inst, StTy, StoreVt>;

multiclass CheriAMOPat<string AtomicOp, string BaseInst> {
  def : PatGpcrGpr<!cast<PatFrag>(AtomicOp#"_monotonic"),
                   !cast<RVInst>(BaseInst)>;
  def : PatGpcrGpr<!cast<PatFrag>(AtomicOp#"_acquire"),
                   !cast<RVInst>(BaseInst#"_AQ")>;
  def : PatGpcrGpr<!cast<PatFrag>(AtomicOp#"_release"),
                   !cast<RVInst>(BaseInst#"_RL")>;
  def : PatGpcrGpr<!cast<PatFrag>(AtomicOp#"_acq_rel"),
                   !cast<RVInst>(BaseInst#"_AQ_RL")>;
  def : PatGpcrGpr<!cast<PatFrag>(AtomicOp#"_seq_cst"),
                   !cast<RVInst>(BaseInst#"_AQ_RL")>;
}

multiclass CheriAMOSubPat<string AtomicOp, string BaseInst> {
  def : Pat<(!cast<PatFrag>(AtomicOp#"_monotonic") GPCR:$addr, (XLenVT GPR:$incr)),
            (!cast<RVInst>(BaseInst) GPCR:$addr, (SUB (XLenVT X0), (XLenVT GPR:$incr)))>;
  def : Pat<(!cast<PatFrag>(AtomicOp#"_acquire") GPCR:$addr, (XLenVT GPR:$incr)),
            (!cast<RVInst>(BaseInst#"_AQ") GPCR:$addr, (SUB (XLenVT X0), (XLenVT GPR:$incr)))>;
  def : Pat<(!cast<PatFrag>(AtomicOp#"_release") GPCR:$addr, (XLenVT GPR:$incr)),
            (!cast<RVInst>(BaseInst#"_RL") GPCR:$addr, (SUB (XLenVT X0), (XLenVT GPR:$incr)))>;
  def : Pat<(!cast<PatFrag>(AtomicOp#"_acq_rel") GPCR:$addr, (XLenVT GPR:$incr)),
            (!cast<RVInst>(BaseInst#"_AQ_RL") GPCR:$addr, (SUB (XLenVT X0), (XLenVT GPR:$incr)))>;
  def : Pat<(!cast<PatFrag>(AtomicOp#"_seq_cst") GPCR:$addr, (XLenVT GPR:$incr)),
            (!cast<RVInst>(BaseInst#"_AQ_RL") GPCR:$addr, (SUB (XLenVT X0), (XLenVT GPR:$incr)))>;
}

class PseudoCheriAMO<RegisterClass ValTy=GPR>
    : Pseudo<(outs ValTy:$res, ValTy:$scratch),
             (ins GPCR:$addr, ValTy:$incr, ixlenimm:$ordering), []> {
  let Constraints = "@earlyclobber $res,@earlyclobber $scratch";
  let mayLoad = 1;
  let mayStore = 1;
  let hasSideEffects = 0;
}

multiclass PseudoCheriAMOPat<string AtomicOp, Instruction BaseInst,
                             RegisterClass ValTy=GPR> {
  defvar vt = ValTy.RegTypes[0];
  def : Pat<(!cast<PatFrag>(AtomicOp#"_monotonic") GPCR:$addr, (vt ValTy:$incr)),
            (BaseInst GPCR:$addr, ValTy:$incr, 2)>;
  def : Pat<(!cast<PatFrag>(AtomicOp#"_acquire") GPCR:$addr, (vt ValTy:$incr)),
            (BaseInst GPCR:$addr, ValTy:$incr, 4)>;
  def : Pat<(!cast<PatFrag>(AtomicOp#"_release") GPCR:$addr, (vt ValTy:$incr)),
            (BaseInst GPCR:$addr, ValTy:$incr, 5)>;
  def : Pat<(!cast<PatFrag>(AtomicOp#"_acq_rel") GPCR:$addr, (vt ValTy:$incr)),
            (BaseInst GPCR:$addr, ValTy:$incr, 6)>;
  def : Pat<(!cast<PatFrag>(AtomicOp#"_seq_cst") GPCR:$addr, (vt ValTy:$incr)),
            (BaseInst GPCR:$addr, ValTy:$incr, 7)>;
}

class PseudoCheriCmpXchg<RegisterClass ValTy=GPR>
    : Pseudo<(outs ValTy:$res, GPR:$scratch),
             (ins GPCR:$addr, ValTy:$cmpval, ValTy:$newval, ixlenimm:$ordering), []> {
  let Constraints = "@earlyclobber $res,@earlyclobber $scratch";
  let mayLoad = 1;
  let mayStore = 1;
  let hasSideEffects = 0;
}

multiclass PseudoCheriCmpXchgPat<string Op, Pseudo CmpXchgInst,
                                 RegisterClass ValTy=GPR> {
  defvar vt = ValTy.RegTypes[0];
  def : Pat<(!cast<PatFrag>(Op#"_monotonic") GPCR:$addr, (vt ValTy:$cmp), (vt ValTy:$new)),
            (CmpXchgInst GPCR:$addr, ValTy:$cmp, ValTy:$new, 2)>;
  def : Pat<(!cast<PatFrag>(Op#"_acquire") GPCR:$addr, (vt ValTy:$cmp), (vt ValTy:$new)),
            (CmpXchgInst GPCR:$addr, ValTy:$cmp, ValTy:$new, 4)>;
  def : Pat<(!cast<PatFrag>(Op#"_release") GPCR:$addr, (vt ValTy:$cmp), (vt ValTy:$new)),
            (CmpXchgInst GPCR:$addr, ValTy:$cmp, ValTy:$new, 5)>;
  def : Pat<(!cast<PatFrag>(Op#"_acq_rel") GPCR:$addr, (vt ValTy:$cmp), (vt ValTy:$new)),
            (CmpXchgInst GPCR:$addr, ValTy:$cmp, ValTy:$new, 6)>;
  def : Pat<(!cast<PatFrag>(Op#"_seq_cst") GPCR:$addr, (vt ValTy:$cmp), (vt ValTy:$new)),
            (CmpXchgInst GPCR:$addr, ValTy:$cmp, ValTy:$new, 7)>;
}

multiclass CheriAMOCapPat<string CLenStr, string AtomicOp, string BaseInst> {
  def : PatGpcrGpcr<!cast<PatFrag>(AtomicOp#"_monotonic"),
                    !cast<RVInst>(BaseInst#"_"#CLenStr), CLenVT>;
  def : PatGpcrGpcr<!cast<PatFrag>(AtomicOp#"_acquire"),
                    !cast<RVInst>(BaseInst#"_AQ_"#CLenStr), CLenVT>;
  def : PatGpcrGpcr<!cast<PatFrag>(AtomicOp#"_release"),
                    !cast<RVInst>(BaseInst#"_RL_"#CLenStr), CLenVT>;
  def : PatGpcrGpcr<!cast<PatFrag>(AtomicOp#"_acq_rel"),
                    !cast<RVInst>(BaseInst#"_AQ_RL_"#CLenStr), CLenVT>;
  def : PatGpcrGpcr<!cast<PatFrag>(AtomicOp#"_seq_cst"),
                    !cast<RVInst>(BaseInst#"_AQ_RL_"#CLenStr), CLenVT>;
}

let Predicates = [HasCheri, HasStdExtA] in {
def PseudoCheriAtomicSwap8 : PseudoCheriAMO { let Size = 16; }
def PseudoCheriAtomicLoadAdd8 : PseudoCheriAMO { let Size = 16; }
def PseudoCheriAtomicLoadSub8 : PseudoCheriAMO { let Size = 16; }
def PseudoCheriAtomicLoadAnd8 : PseudoCheriAMO { let Size = 16; }
def PseudoCheriAtomicLoadOr8 : PseudoCheriAMO { let Size = 16; }
def PseudoCheriAtomicLoadXor8 : PseudoCheriAMO { let Size = 16; }
def PseudoCheriAtomicLoadMax8 : PseudoCheriAMO { let Size = 24; }
def PseudoCheriAtomicLoadMin8 : PseudoCheriAMO { let Size = 24; }
def PseudoCheriAtomicLoadUMax8 : PseudoCheriAMO { let Size = 24; }
def PseudoCheriAtomicLoadUMin8 : PseudoCheriAMO { let Size = 24; }
def PseudoCheriAtomicLoadNand8 : PseudoCheriAMO { let Size = 20; }
def PseudoCheriCmpXchg8 : PseudoCheriCmpXchg { let Size = 16; }

def PseudoCheriAtomicSwap16 : PseudoCheriAMO { let Size = 16; }
def PseudoCheriAtomicLoadAdd16 : PseudoCheriAMO { let Size = 16; }
def PseudoCheriAtomicLoadSub16 : PseudoCheriAMO { let Size = 16; }
def PseudoCheriAtomicLoadAnd16 : PseudoCheriAMO { let Size = 16; }
def PseudoCheriAtomicLoadOr16 : PseudoCheriAMO { let Size = 16; }
def PseudoCheriAtomicLoadXor16 : PseudoCheriAMO { let Size = 16; }
def PseudoCheriAtomicLoadMax16 : PseudoCheriAMO { let Size = 24; }
def PseudoCheriAtomicLoadMin16 : PseudoCheriAMO { let Size = 24; }
def PseudoCheriAtomicLoadUMax16 : PseudoCheriAMO { let Size = 24; }
def PseudoCheriAtomicLoadUMin16 : PseudoCheriAMO { let Size = 24; }
def PseudoCheriAtomicLoadNand16 : PseudoCheriAMO { let Size = 20; }
def PseudoCheriCmpXchg16 : PseudoCheriCmpXchg { let Size = 16; }

def PseudoCheriAtomicLoadNand32 : PseudoCheriAMO { let Size = 20; }
def PseudoCheriCmpXchg32 : PseudoCheriCmpXchg { let Size = 16; }

def PseudoCheriAtomicLoadAddCap : PseudoCheriAMO<GPCR> { let Size = 16; }
def PseudoCheriAtomicLoadSubCap : PseudoCheriAMO<GPCR> { let Size = 20; }
def PseudoCheriAtomicLoadAndCap : PseudoCheriAMO<GPCR> { let Size = 20; }
def PseudoCheriAtomicLoadOrCap : PseudoCheriAMO<GPCR> { let Size = 20; }
def PseudoCheriAtomicLoadXorCap : PseudoCheriAMO<GPCR> { let Size = 20; }
def PseudoCheriAtomicLoadMaxCap : PseudoCheriAMO<GPCR> { let Size = 24; }
def PseudoCheriAtomicLoadMinCap : PseudoCheriAMO<GPCR> { let Size = 24; }
def PseudoCheriAtomicLoadUMaxCap : PseudoCheriAMO<GPCR> { let Size = 24; }
def PseudoCheriAtomicLoadUMinCap : PseudoCheriAMO<GPCR> { let Size = 24; }
def PseudoCheriAtomicLoadNandCap : PseudoCheriAMO<GPCR> { let Size = 24; }
def PseudoCheriCmpXchgCap : PseudoCheriCmpXchg<GPCR> { let Size = 16; }
} // Predicates = [HasCheri, HasStdExtA]

let Predicates = [HasCheri, HasStdExtA, IsRV64] in {
def PseudoCheriAtomicLoadNand64 : PseudoCheriAMO { let Size = 20; }
def PseudoCheriCmpXchg64 : PseudoCheriCmpXchg { let Size = 16; }
} // Predicates = [HasCheri, HasStdExtA, IsRV64]

/// 'I' (Integer) base

let Predicates = [HasCheri, IsCapMode, IsPureCapABI] in {
let isBarrier = 1, isBranch = 1, isTerminator = 1 in
def PseudoCBR : Pseudo<(outs), (ins simm21_lsb0_jal:$imm20), [(br bb:$imm20)]>,
                PseudoInstExpansion<(CJAL C0, simm21_lsb0_jal:$imm20)>;

let isCall = 1, Defs = [C1] in
let isBarrier = 1, isBranch = 1, isIndirectBranch = 1, isTerminator = 1 in
def PseudoCBRIND : Pseudo<(outs), (ins GPCR:$rs1, simm12:$imm12), []>,
                   PseudoInstExpansion<(CJALR C0, GPCR:$rs1, simm12:$imm12)>;

def : Pat<(brind GPCR:$rs1), (PseudoCBRIND GPCR:$rs1, 0)>;
def : Pat<(brind (cptradd GPCR:$rs1, simm12:$imm12)),
          (PseudoCBRIND GPCR:$rs1, simm12:$imm12)>;
} // Predicates = [HasCheri, IsCapMode, IsPureCapABI]

let Predicates = [HasCheri, IsCapMode],
    isCall = 1, isBarrier = 1, isCodeGenOnly = 0, hasSideEffects = 0,
    mayStore = 0, mayLoad = 0, Size = 8 in
def PseudoCCALLReg : Pseudo<(outs GPCR:$rd),
                            (ins cap_call_symbol:$func), []> {
  let AsmString = "ccall\t$rd, $func";
}
let Predicates = [HasCheri, IsCapMode] in
def : InstAlias<"call $rd, $func",
                (PseudoCCALLReg RVYCompatGPCR:$rd, cap_call_symbol:$func), 0>;

let Predicates = [HasCheri, IsCapMode],
    isCall = 1, Defs = [C1], isCodeGenOnly = 0, Size = 8 in
def PseudoCCALL : Pseudo<(outs), (ins cap_call_symbol:$func), []> {
  let AsmString = "ccall\t$func";
}
let Predicates = [HasCheri, IsCapMode] in
def : InstAlias<"call $func",
                (PseudoCCALL cap_call_symbol:$func), 0>;

let Predicates = [HasCheri, IsCapMode, IsPureCapABI] in {
def : Pat<(riscv_cap_call tglobaladdr:$func),
          (PseudoCCALL tglobaladdr:$func)>;
def : Pat<(riscv_cap_call texternalsym:$func),
          (PseudoCCALL texternalsym:$func)>;
} // Predicates = [HasCheri, IsCapMode, IsPureCapABI]

let Predicates = [HasCheri, IsCapMode, IsPureCapABI],
    isCall = 1, Defs = [C1] in
def PseudoCCALLIndirect : Pseudo<(outs), (ins GPCR:$rs1),
                                 [(riscv_cap_call GPCR:$rs1)]>,
                          PseudoInstExpansion<(CJALR C1, GPCR:$rs1, 0)>;

let Predicates = [HasCheri, IsCapMode, IsPureCapABI],
    isBarrier = 1, isReturn = 1, isTerminator = 1 in
def PseudoCRET : Pseudo<(outs), (ins), [(riscv_ret_glue)]>,
                 PseudoInstExpansion<(CJALR C0, C1, 0)>;

let Predicates = [HasCheri, IsCapMode],
    isCall = 1, isTerminator = 1, isReturn = 1, isBarrier = 1, Uses = [C2],
    isCodeGenOnly = 0, Size = 8 in
def PseudoCTAIL : Pseudo<(outs), (ins cap_call_symbol:$dst), []> {
  let AsmString = "ctail\t$dst";
}
let Predicates = [HasCheri, IsCapMode] in
def : InstAlias<"tail $func",
                (PseudoCTAIL cap_call_symbol:$func), 0>;

let Predicates = [HasCheri, IsCapMode, IsPureCapABI],
    isCall = 1, isTerminator = 1, isReturn = 1, isBarrier = 1, Uses = [C2] in
def PseudoCTAILIndirect : Pseudo<(outs), (ins GPCRTC:$rs1),
                                 [(riscv_cap_tail GPCRTC:$rs1)]>,
                          PseudoInstExpansion<(CJALR C0, GPCR:$rs1, 0)>;

let Predicates = [HasCheri, IsCapMode, IsPureCapABI] in {
def : Pat<(riscv_cap_tail tglobaladdr:$dst),
          (PseudoCTAIL texternalsym:$dst)>;
def : Pat<(riscv_cap_tail texternalsym:$dst),
          (PseudoCTAIL texternalsym:$dst)>;
} // Predicates = [HasCheri, IsCapMode, IsPureCapABI]

let Predicates = [HasCheri, IsCapMode, IsPureCapABI] in
let isCall = 0, isBarrier = 1, isBranch = 1, isTerminator = 1, Size = 8,
    isCodeGenOnly = 0, hasSideEffects = 0, mayStore = 0, mayLoad = 0 in
def PseudoCJump : Pseudo<(outs GPCR:$rd),
                         (ins pseudo_cap_jump_symbol:$target), []> {
  let AsmString = "cjump\t$target, $rd";
}
let Predicates = [HasCheri, IsCapMode, IsPureCapABI] in
def : InstAlias<"jump $target, $rd",
                (PseudoCJump GPCR:$rd, pseudo_cap_jump_symbol:$target), 0>;

defm : CheriLdPat<sextloadi8, CLB>, Requires<[HasCheri, IsCapMode]>;
defm : CheriLdPat<extloadi8, CLB>, Requires<[HasCheri, IsCapMode]>;
defm : CheriLdPat<sextloadi16, CLH>, Requires<[HasCheri, IsCapMode]>;
defm : CheriLdPat<extloadi16, CLH>, Requires<[HasCheri, IsCapMode]>;
defm : CheriLdPat<load, CLW>, Requires<[HasCheri, IsRV32, IsCapMode]>;
defm : CheriLdPat<zextloadi8, CLBU>, Requires<[HasCheri, IsCapMode]>;
defm : CheriLdPat<zextloadi16, CLHU>, Requires<[HasCheri, IsCapMode]>;

defm : CheriStPat<truncstorei8, CSB, GPR>, Requires<[HasCheri, IsCapMode]>;
defm : CheriStPat<truncstorei16, CSH, GPR>, Requires<[HasCheri, IsCapMode]>;
defm : CheriStPat<store, CSW, GPR>, Requires<[HasCheri, IsRV32, IsCapMode]>;

let Predicates = [HasCheri, IsRV64, IsCapMode] in {

/// Loads

defm : CheriLdPat<sextloadi32, CLW>;
defm : CheriLdPat<extloadi32, CLW>;
defm : CheriLdPat<zextloadi32, CLWU>;
defm : CheriLdPat<load, CLD>;

/// Stores

defm : CheriStPat<truncstorei32, CSW, GPR>;
defm : CheriStPat<store, CSD, GPR>;
} // Predicates = [HasCheri, IsRV64, IsCapMode]

/// Other pseudo-instructions

// Pessimistically assume the stack pointer will be clobbered
let Predicates = [HasCheri, IsPureCapABI] in {
let Defs = [C2], Uses = [C2] in {
def ADJCALLSTACKDOWNCAP : Pseudo<(outs), (ins i32imm:$amt1, i32imm:$amt2),
                                 [(callseq_start timm:$amt1, timm:$amt2)]>;
def ADJCALLSTACKUPCAP   : Pseudo<(outs), (ins i32imm:$amt1, i32imm:$amt2),
                                 [(callseq_end timm:$amt1, timm:$amt2)]>;
} // Defs = [C2], Uses = [C2]
} // Predicates = [HasCheri, IsPureCapABI]

/// 'A' (Atomic Instructions) extension

let Predicates = [HasCheri, HasStdExtA, IsCapMode] in {

/// Atomic loads and stores

// Fences will be inserted for atomic load/stores according to the logic in
// RISCVTargetLowering::{emitLeadingFence,emitTrailingFence}.

defm : CheriLdPat<atomic_load_8,  CLB>;
defm : CheriLdPat<atomic_load_16, CLH>;
defm : CheriLdPat<atomic_load_32, CLW>;

defm : CheriAtomicStPat<atomic_store_8,  CSB, GPR, XLenVT>;
defm : CheriAtomicStPat<atomic_store_16, CSH, GPR, XLenVT>;
defm : CheriAtomicStPat<atomic_store_32, CSW, GPR, XLenVT>;

/// AMOs

defm : CheriAMOPat<"atomic_swap_32", "CAMOSWAP_W">;
defm : CheriAMOPat<"atomic_load_add_32", "CAMOADD_W">;
defm : CheriAMOSubPat<"atomic_load_sub_32", "CAMOADD_W">;
defm : CheriAMOPat<"atomic_load_and_32", "CAMOAND_W">;
defm : CheriAMOPat<"atomic_load_or_32", "CAMOOR_W">;
defm : CheriAMOPat<"atomic_load_xor_32", "CAMOXOR_W">;
defm : CheriAMOPat<"atomic_load_max_32", "CAMOMAX_W">;
defm : CheriAMOPat<"atomic_load_min_32", "CAMOMIN_W">;
defm : CheriAMOPat<"atomic_load_umax_32", "CAMOMAXU_W">;
defm : CheriAMOPat<"atomic_load_umin_32", "CAMOMINU_W">;

/// Pseudo AMOs

defm : PseudoCheriAMOPat<"atomic_swap_8", PseudoCheriAtomicSwap8>;
defm : PseudoCheriAMOPat<"atomic_load_add_8", PseudoCheriAtomicLoadAdd8>;
defm : PseudoCheriAMOPat<"atomic_load_sub_8", PseudoCheriAtomicLoadSub8>;
defm : PseudoCheriAMOPat<"atomic_load_and_8", PseudoCheriAtomicLoadAnd8>;
defm : PseudoCheriAMOPat<"atomic_load_or_8", PseudoCheriAtomicLoadOr8>;
defm : PseudoCheriAMOPat<"atomic_load_xor_8", PseudoCheriAtomicLoadXor8>;
defm : PseudoCheriAMOPat<"atomic_load_max_8", PseudoCheriAtomicLoadMax8>;
defm : PseudoCheriAMOPat<"atomic_load_min_8", PseudoCheriAtomicLoadMin8>;
defm : PseudoCheriAMOPat<"atomic_load_umax_8", PseudoCheriAtomicLoadUMax8>;
defm : PseudoCheriAMOPat<"atomic_load_umin_8", PseudoCheriAtomicLoadUMin8>;
defm : PseudoCheriAMOPat<"atomic_load_nand_8", PseudoCheriAtomicLoadNand8>;

defm : PseudoCheriAMOPat<"atomic_swap_16", PseudoCheriAtomicSwap16>;
defm : PseudoCheriAMOPat<"atomic_load_add_16", PseudoCheriAtomicLoadAdd16>;
defm : PseudoCheriAMOPat<"atomic_load_sub_16", PseudoCheriAtomicLoadSub16>;
defm : PseudoCheriAMOPat<"atomic_load_and_16", PseudoCheriAtomicLoadAnd16>;
defm : PseudoCheriAMOPat<"atomic_load_or_16", PseudoCheriAtomicLoadOr16>;
defm : PseudoCheriAMOPat<"atomic_load_xor_16", PseudoCheriAtomicLoadXor16>;
defm : PseudoCheriAMOPat<"atomic_load_max_16", PseudoCheriAtomicLoadMax16>;
defm : PseudoCheriAMOPat<"atomic_load_min_16", PseudoCheriAtomicLoadMin16>;
defm : PseudoCheriAMOPat<"atomic_load_umax_16", PseudoCheriAtomicLoadUMax16>;
defm : PseudoCheriAMOPat<"atomic_load_umin_16", PseudoCheriAtomicLoadUMin16>;
defm : PseudoCheriAMOPat<"atomic_load_nand_16", PseudoCheriAtomicLoadNand16>;

defm : PseudoCheriAMOPat<"atomic_load_nand_32", PseudoCheriAtomicLoadNand32>;

defm : PseudoCheriAMOPat<"atomic_load_add_cap", PseudoCheriAtomicLoadAddCap, GPCR>;
defm : PseudoCheriAMOPat<"atomic_load_sub_cap", PseudoCheriAtomicLoadSubCap, GPCR>;
defm : PseudoCheriAMOPat<"atomic_load_and_cap", PseudoCheriAtomicLoadAndCap, GPCR>;
defm : PseudoCheriAMOPat<"atomic_load_or_cap", PseudoCheriAtomicLoadOrCap, GPCR>;
defm : PseudoCheriAMOPat<"atomic_load_xor_cap", PseudoCheriAtomicLoadXorCap, GPCR>;
defm : PseudoCheriAMOPat<"atomic_load_max_cap", PseudoCheriAtomicLoadMaxCap, GPCR>;
defm : PseudoCheriAMOPat<"atomic_load_min_cap", PseudoCheriAtomicLoadMinCap, GPCR>;
defm : PseudoCheriAMOPat<"atomic_load_umax_cap", PseudoCheriAtomicLoadUMaxCap, GPCR>;
defm : PseudoCheriAMOPat<"atomic_load_umin_cap", PseudoCheriAtomicLoadUMinCap, GPCR>;
defm : PseudoCheriAMOPat<"atomic_load_nand_cap", PseudoCheriAtomicLoadNandCap, GPCR>;

/// Compare and exchange

defm : PseudoCheriCmpXchgPat<"atomic_cmp_swap_8", PseudoCheriCmpXchg8>;
defm : PseudoCheriCmpXchgPat<"atomic_cmp_swap_16", PseudoCheriCmpXchg16>;
defm : PseudoCheriCmpXchgPat<"atomic_cmp_swap_32", PseudoCheriCmpXchg32>;

defm : PseudoCheriCmpXchgPat<"atomic_cmp_swap_cap", PseudoCheriCmpXchgCap, GPCR>;

} // Predicates = [HasCheri, HasStdExtA, IsCapMode]

let Predicates = [HasCheri, HasStdExtA, IsRV64, IsCapMode] in {

/// 64-bit atomic loads and stores

// Fences will be inserted for atomic load/stores according to the logic in
// RISCVTargetLowering::{emitLeadingFence,emitTrailingFence}.
defm : CheriLdPat<atomic_load_64, CLD>;
defm : CheriAtomicStPat<atomic_store_64, CSD, GPR, XLenVT>;

/// 64-bit AMOs

defm : CheriAMOPat<"atomic_swap_64", "CAMOSWAP_D">;
defm : CheriAMOPat<"atomic_load_add_64", "CAMOADD_D">;
defm : CheriAMOSubPat<"atomic_load_sub_64", "CAMOADD_D">;
defm : CheriAMOPat<"atomic_load_and_64", "CAMOAND_D">;
defm : CheriAMOPat<"atomic_load_or_64", "CAMOOR_D">;
defm : CheriAMOPat<"atomic_load_xor_64", "CAMOXOR_D">;
defm : CheriAMOPat<"atomic_load_max_64", "CAMOMAX_D">;
defm : CheriAMOPat<"atomic_load_min_64", "CAMOMIN_D">;
defm : CheriAMOPat<"atomic_load_umax_64", "CAMOMAXU_D">;
defm : CheriAMOPat<"atomic_load_umin_64", "CAMOMINU_D">;

/// 64-bit pseudo AMOs

defm : PseudoCheriAMOPat<"atomic_load_nand_64", PseudoCheriAtomicLoadNand64>;

/// 64-bit compare and exchange

defm : PseudoCheriCmpXchgPat<"atomic_cmp_swap_64", PseudoCheriCmpXchg64>;

} // Predicates = [HasCheri, HasStdExtA, IsRV64, IsCapMode]

let Predicates = [HasCheri, HasStdExtA, IsRV32, IsCapMode] in {
defm : CheriLdPat<atomic_load_cap, CLC_64, CLenVT>;
defm : CheriAtomicStPat<atomic_store_cap, CSC_64, GPCR, CLenVT>;
defm : CheriAMOCapPat<"64", "atomic_swap_cap", "CAMOSWAP_C">;
} // Predicates = [HasCheri, HasStdExtA, IsRV32, IsCapMode]

let Predicates = [HasCheri, HasStdExtA, IsRV64, IsCapMode] in {
defm : CheriLdPat<atomic_load_cap, CLC_128, CLenVT>;
defm : CheriAtomicStPat<atomic_store_cap, CSC_128, GPCR, CLenVT>;
defm : CheriAMOCapPat<"128", "atomic_swap_cap", "CAMOSWAP_C">;
} // Predicates = [HasCheri, HasStdExtA, IsRV64, IsCapMode]

/// 'F' (Single-Precision Floating-Point) extension

let Predicates = [HasCheri, HasStdExtF, IsCapMode] in {

/// Loads

defm : CheriLdPat<load, CFLW, f32>;

/// Stores

defm : CheriStPat<store, CFSW, FPR32, f32>;

} // Predicates = [HasCheri, HasStdExtF, IsCapMode]

/// 'D' (Single-Precision Floating-Point) extension

let Predicates = [HasCheri, HasStdExtD, IsCapMode] in {

/// Loads

defm : CheriLdPat<load, CFLD, f64>;

/// Stores

defm : CheriStPat<store, CFSD, FPR64, f64>;

} // Predicates = [HasCheri, HasStdExtD, IsCapMode]

/// 'XCheri' extension

let Predicates = [HasCheri, IsRV32, IsCapMode] in {
defm : CheriLdPat<load, CLC_64, CLenVT>;
defm : CheriStPat<store, CSC_64, GPCR, CLenVT>;
} // Predicates = [HasCheri, IsRV32, IsCapMode]

let Predicates = [HasCheri, IsRV64, IsCapMode] in {
defm : CheriLdPat<load, CLC_128, CLenVT>;
defm : CheriStPat<store, CSC_128, GPCR, CLenVT>;
} // Predicates = [HasCheri, IsRV64, IsCapMode]

//===----------------------------------------------------------------------===//
// Compress Instruction tablegen backend.
//===----------------------------------------------------------------------===//

// Quadrant 0
let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode] in {
def : CompressPat<(CIncOffsetImm GPCRC:$rd, CSP:$rs1, uimm10_lsb00nonzero:$imm),
                  (C_CIncOffsetImm4CSPN GPCRC:$rd, CSP:$rs1, uimm10_lsb00nonzero:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, HasStdExtD, IsRV32, IsCapMode] in {
def : CompressPat<(CFLD FPR64C:$rd, RVYCompatGPCRCMem:$rs1, uimm8_lsb000:$imm),
                  (C_CFLD FPR64C:$rd, RVYCompatGPCRCMem:$rs1, uimm8_lsb000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, HasStdExtD, IsRV32, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in {
def : CompressPat<(CLC_128 GPCRC:$rd, GPCRCMem:$rs1, uimm9_lsb0000:$imm),
                  (C_CLC_128 GPCRC:$rd, GPCRCMem:$rs1, uimm9_lsb0000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode] in {
def : CompressPat<(CLW GPRC:$rd, RVYCompatGPCRCMem:$rs1, uimm7_lsb00:$imm),
                  (C_CLW GPRC:$rd, RVYCompatGPCRCMem:$rs1, uimm7_lsb00:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode] in {
def : CompressPat<(CLC_64 GPCRC:$rd, GPCRCMem:$rs1, uimm8_lsb000:$imm),
                  (C_CLC_64 GPCRC:$rd, GPCRCMem:$rs1, uimm8_lsb000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in {
def : CompressPat<(CLD GPRC:$rd, RVYCompatGPCRCMem:$rs1, uimm8_lsb000:$imm),
                  (C_CLD GPRC:$rd, RVYCompatGPCRCMem:$rs1, uimm8_lsb000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, HasStdExtD, IsRV32, IsCapMode] in {
def : CompressPat<(CFSD FPR64C:$rs2, RVYCompatGPCRCMem:$rs1, uimm8_lsb000:$imm),
                  (C_CFSD FPR64C:$rs2, RVYCompatGPCRCMem:$rs1, uimm8_lsb000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, HasStdExtD, IsRV32, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in {
def : CompressPat<(CSC_128 GPCRC:$rs2, GPCRCMem:$rs1, uimm9_lsb0000:$imm),
                  (C_CSC_128 GPCRC:$rs2, GPCRCMem:$rs1, uimm9_lsb0000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode] in {
def : CompressPat<(CSW GPRC:$rs2, RVYCompatGPCRCMem:$rs1, uimm7_lsb00:$imm),
                  (C_CSW GPRC:$rs2, RVYCompatGPCRCMem:$rs1, uimm7_lsb00:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode] in {
def : CompressPat<(CSC_64 GPCRC:$rs2, GPCRCMem:$rs1, uimm8_lsb000:$imm),
                  (C_CSC_64 GPCRC:$rs2, GPCRCMem:$rs1, uimm8_lsb000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in {
def : CompressPat<(CSD GPRC:$rs2, RVYCompatGPCRCMem:$rs1, uimm8_lsb000:$imm),
                  (C_CSD GPRC:$rs2, RVYCompatGPCRCMem:$rs1, uimm8_lsb000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode]

// Quadrant 1
let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode] in {
def : CompressPat<(CJAL C1, simm12_lsb0:$offset),
                  (C_CJAL simm12_lsb0:$offset)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode] in {
def : CompressPat<(CIncOffsetImm C2, C2, simm10_lsb0000nonzero:$imm),
                  (C_CIncOffsetImm16CSP C2, simm10_lsb0000nonzero:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode] in {
def : CompressPat<(CJAL C0, simm12_lsb0:$offset),
                  (C_J simm12_lsb0:$offset)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode]

// Quadrant 2
let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, HasStdExtD, IsRV32, IsCapMode] in {
def : CompressPat<(CFLD FPR64:$rd, RVYCompatCSPMem:$rs1, uimm9_lsb000:$imm),
                  (C_CFLDCSP FPR64:$rd, RVYCompatCSPMem:$rs1, uimm9_lsb000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, HasStdExtD, IsRV32, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in {
def : CompressPat<(CLC_128 GPCRNoC0:$rd, CSPMem:$rs1, uimm10_lsb0000:$imm),
                  (C_CLCCSP_128 GPCRNoC0:$rd, CSPMem:$rs1, uimm10_lsb0000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode] in {
def : CompressPat<(CLW GPRNoX0:$rd, RVYCompatCSPMem:$rs1,  uimm8_lsb00:$imm),
                  (C_CLWCSP GPRNoX0:$rd, RVYCompatCSPMem:$rs1, uimm8_lsb00:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode] in {
def : CompressPat<(CLC_64 GPCRNoC0:$rd, CSPMem:$rs1, uimm9_lsb000:$imm),
                  (C_CLCCSP_64 GPCRNoC0:$rd, CSPMem:$rs1, uimm9_lsb000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in {
def : CompressPat<(CLD GPRNoX0:$rd, RVYCompatCSPMem:$rs1, uimm9_lsb000:$imm),
                  (C_CLDCSP GPRNoX0:$rd, RVYCompatCSPMem:$rs1, uimm9_lsb000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode] in {
def : CompressPat<(CJALR C0, GPCRNoC0:$rs1, 0),
                  (C_CJR GPCRNoC0:$rs1)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode] in {
def : CompressPat<(CJALR C1, GPCRNoC0:$rs1, 0),
                  (C_CJALR GPCRNoC0:$rs1)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, HasStdExtD, IsRV32, IsCapMode] in {
def : CompressPat<(CFSD FPR64:$rs2, RVYCompatCSPMem:$rs1, uimm9_lsb000:$imm),
                  (C_CFSDCSP FPR64:$rs2, RVYCompatCSPMem:$rs1, uimm9_lsb000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, HasStdExtD, IsRV32, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in {
def : CompressPat<(CSC_128 GPCR:$rs2, CSPMem:$rs1, uimm10_lsb0000:$imm),
                  (C_CSCCSP_128 GPCR:$rs2, CSPMem:$rs1, uimm10_lsb0000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode] in {
def : CompressPat<(CSW GPR:$rs2, RVYCompatCSPMem:$rs1, uimm8_lsb00:$imm),
                  (C_CSWCSP GPR:$rs2, RVYCompatCSPMem:$rs1, uimm8_lsb00:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode] in {
def : CompressPat<(CSC_64 GPCR:$rs2, CSPMem:$rs1, uimm9_lsb000:$imm),
                  (C_CSCCSP_64 GPCR:$rs2, CSPMem:$rs1, uimm9_lsb000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV32, IsCapMode]

let Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode] in {
def : CompressPat<(CSD GPR:$rs2, RVYCompatCSPMem:$rs1, uimm9_lsb000:$imm),
                  (C_CSDCSP GPR:$rs2, RVYCompatCSPMem:$rs1, uimm9_lsb000:$imm)>;
} // Predicates = [HasCheri, HasCheriRVC, HasStdExtC, IsRV64, IsCapMode]
