module
prelude
public import Expected
import Anneal.MirSymExec
import Init.Data.Int.Order

namespace Proof

open Trusted.MirAst Trusted.MirSemantics Anneal.MirWp Anneal.MirTotal Anneal.MirSymExec
open Spec (returns unsigned)

private theorem uintNat {w : IntWidth} {n : Nat} (fits : n < intWidthModulus w) :
    (BitVec.ofNat 128 n).toNat = n := by
  have widthBound : intWidthModulus w ≤ 2^128 := by cases w <;> decide
  exact Nat.mod_eq_of_lt (Nat.lt_of_lt_of_le fits widthBound)

private theorem uintBits {w : IntWidth} {n : Nat} (fits : n < intWidthModulus w) :
    (BitVec.ofNat 128 n).toNat < intWidthModulus w := by
  rw [uintNat fits]
  exact fits

private theorem uintTruncate {w : IntWidth} {n : Nat} (fits : n < intWidthModulus w) :
    truncateBitsComp w (BitVec.ofNat 128 n) = BitVec.ofNat 128 n := by
  rw [truncateBitsComp_eq]
  exact truncateBits_of_toNat_lt (uintBits fits)

private theorem uintDecode {w : IntWidth} {n : Nat} (fits : n < intWidthModulus w) :
    decodeScalar ⟨w, false, BitVec.ofNat 128 n⟩ = Int.ofNat n := by
  rw [decodeScalar_unsigned_of_lt (uintBits fits), uintNat fits]

private theorem evalCast {src dst : IntWidth} {n : Nat}
    (inputFits : n < intWidthModulus src) (outputFits : n < intWidthModulus dst) :
    evalIntToIntCastComp (.scalar ⟨src, false, BitVec.ofNat 128 n⟩) (.int dst false) =
      .ok (.scalar ⟨dst, false, BitVec.ofNat 128 n⟩) := by
  change Except.ok (Val.scalar ⟨dst, false, truncateBitsComp dst
    (BitVec.ofNat 128 (truncateBitsComp src (BitVec.ofNat 128 n)).toNat)⟩) = _
  rw [uintTruncate inputFits, uintNat inputFits, uintTruncate outputFits]

private theorem evalMul {w : IntWidth} {a b : Nat}
    (ha : a < intWidthModulus w) (hb : b < intWidthModulus w)
    (productFits : a * b < intWidthModulus w) :
    evalBinOpComp .mul (.scalar ⟨w, false, BitVec.ofNat 128 a⟩)
      (.scalar ⟨w, false, BitVec.ofNat 128 b⟩) =
      .ok (.scalar ⟨w, false, BitVec.ofNat 128 (a * b)⟩) := by
  rw [evalBinOpComp_eq, evalBinOp_mul_eq, uintDecode ha, uintDecode hb]
  have converted : bvOfInt 128 (Int.ofNat (a * b)) = BitVec.ofNat 128 (a * b) := by
    apply bitVec_eq_of_toNat_eq
    exact bvOfInt_ofNat_toNat 128 (a * b)
  change Except.ok (Val.scalar ⟨w, false, truncateBits w (bvOfInt 128 (Int.ofNat (a * b)))⟩) = _
  rw [converted, truncateBits_of_toNat_lt (uintBits productFits)]

private theorem evalAddMod {w : IntWidth} {a b : Nat}
    (ha : a < intWidthModulus w) (hb : b < intWidthModulus w) :
    evalBinOpComp .add (.scalar ⟨w, false, BitVec.ofNat 128 a⟩)
      (.scalar ⟨w, false, BitVec.ofNat 128 b⟩) =
      .ok (.scalar ⟨w, false, BitVec.ofNat 128 (Nat.mod (a + b) (intWidthModulus w))⟩) := by
  rw [evalBinOpComp_eq, evalBinOp_add_unsigned_eq w (uintBits ha) (uintBits hb),
    uintNat ha, uintNat hb]

private theorem evalAdd {w : IntWidth} {a b : Nat}
    (ha : a < intWidthModulus w) (hb : b < intWidthModulus w)
    (sumFits : a + b < intWidthModulus w) :
    evalBinOpComp .add (.scalar ⟨w, false, BitVec.ofNat 128 a⟩)
      (.scalar ⟨w, false, BitVec.ofNat 128 b⟩) =
      .ok (.scalar ⟨w, false, BitVec.ofNat 128 (a + b)⟩) := by
  have remainder : Nat.mod (a + b) (intWidthModulus w) = a + b := Nat.mod_eq_of_lt sumFits
  rw [evalAddMod ha hb, remainder]

private def arg (w : IntWidth) (n : Nat) : SymScalar := .var n w false
private def literal (w : IntWidth) (n : Nat) : SymScalar := .lit ⟨w, false, BitVec.ofNat 128 n⟩

private def one (w : IntWidth) : List SymVal := [.scalar (arg w 0)]
private def two (w : IntWidth) : List SymVal := [.scalar (arg w 0), .scalar (arg w 1)]
private def oneEnv (w : IntWidth) (a : Nat) : SymEnv := fun _ => unsigned w a
private def twoEnv (w : IntWidth) (a b : Nat) : SymEnv
  | 0 => unsigned w a
  | _ => unsigned w b

private theorem oneArgs {w : IntWidth} {a : Nat} (ha : a < intWidthModulus w) :
    (one w).map (SymVal.eval (oneEnv w a)) = [unsigned w a] := by
  simp only [one, oneEnv, arg, List.map, SymVal.eval, SymScalar.eval, unsigned, uintTruncate ha]

private theorem twoArgs {w : IntWidth} {a b : Nat}
    (ha : a < intWidthModulus w) (hb : b < intWidthModulus w) :
    (two w).map (SymVal.eval (twoEnv w a b)) = [unsigned w a, unsigned w b] := by
  simp only [two, twoEnv, arg, List.map, SymVal.eval, SymScalar.eval, unsigned,
    uintTruncate ha, uintTruncate hb]

private theorem validOne {body : Body} {w : IntWidth} {a : Nat}
    (signature : (body.locals.drop 1).take body.argumentCount = [.int w false])
    (ha : a < intWidthModulus w) :
    ValidEntryArgs body [unsigned w a] := by
  unfold ValidEntryArgs
  rw [signature]
  exact checkArgsMatch_cons_iff.mpr ⟨_, [], rfl, checkVal_scalar_of_toNat_lt (uintBits ha), rfl⟩

private theorem validTwo {body : Body} {w : IntWidth} {a b : Nat}
    (signature : (body.locals.drop 1).take body.argumentCount = [.int w false, .int w false])
    (ha : a < intWidthModulus w) (hb : b < intWidthModulus w) :
    ValidEntryArgs body [unsigned w a, unsigned w b] := by
  unfold ValidEntryArgs
  rw [signature]
  exact checkArgsMatch_cons_iff.mpr ⟨_, _, rfl, checkVal_scalar_of_toNat_lt (uintBits ha),
    checkArgsMatch_cons_iff.mpr ⟨_, [], rfl, checkVal_scalar_of_toNat_lt (uintBits hb), rfl⟩⟩

private theorem symbolicReturns {body : Body} {id steps : Nat} {template : List SymVal}
    {out : SymVal} {args : List Val} {value : Val}
    (found : Trusted.MirSemantics.getElem? Captured.program.bodies id = some body)
    (admitted : BodyStaticAdmitted Captured.program body = true)
    (noCalls : bodyHasAnyCall body = false)
    (env : SymEnv)
    (inputs : template.map (SymVal.eval env) = args)
    (valid : ValidEntryArgs body args)
    (execution : symRunSteps body steps (symEntry body template) = .ret out)
    (output : out.eval env = value) :
    returns Captured.program id args value := by
  rw [← inputs] at valid
  have computed := symRunSteps_entry_behavior found admitted env valid execution noCalls
  rw [inputs, output] at computed
  exact ⟨computed.2.2.2.2, computed.2.2.2.1, computed.2.2.1⟩

private def offsetExpr (stride : Nat) : SymScalar :=
  .binOp .add (literal .isize 6)
    (.binOp .mul (.cast .isize false (arg .i16 0)) (literal .isize stride))

private theorem offsetReturns {id : Nat} {body : Body} {stride : Nat}
    (small : stride ≤ 16)
    (found : Trusted.MirSemantics.getElem? Captured.program.bodies id = some body)
    (admitted : BodyStaticAdmitted Captured.program body = true)
    (noCalls : bodyHasAnyCall body = false)
    (signature : (body.locals.drop 1).take body.argumentCount = [.int .i16 false])
    (execution : symRunSteps body 11 (symEntry body (one .i16)) = .ret (.scalar (offsetExpr stride)))
    (i : Nat) (hi : i < 65536) :
    returns Captured.program id [unsigned .i16 i] (unsigned .isize (6 + i * stride)) := by
  have iFits : i < intWidthModulus .isize := Nat.lt_trans hi (by decide)
  have strideFits : stride < intWidthModulus .isize := Nat.lt_of_le_of_lt small (by decide)
  have productBound : i * stride < 1048576 := Nat.lt_of_le_of_lt
    (Nat.mul_le_mul_left i small) (Nat.mul_lt_mul_of_pos_right hi (by decide))
  have productFits : i * stride < intWidthModulus .isize := Nat.lt_trans productBound (by decide)
  have sumFits : 6 + i * stride < intWidthModulus .isize :=
    Nat.lt_trans (Nat.add_lt_add_left productBound 6) (by decide)
  have headerFits : 6 < intWidthModulus .isize := by decide
  apply symbolicReturns found admitted noCalls (oneEnv .i16 i) (oneArgs hi)
    (validOne signature hi) execution
  simp only [offsetExpr, literal, arg, oneEnv, SymScalar.eval, SymVal.eval, unsigned,
    uintTruncate headerFits, uintTruncate strideFits, uintTruncate (w := .i16) hi,
    evalCast (src := .i16) hi iFits,
    evalMul iFits strideFits productFits, evalAdd headerFits productFits sumFits]

private theorem fileOffset (i : Nat) (hi : i < 65536) :
    returns Captured.program 0 [unsigned .i16 i] (unsigned .isize (6 + i * 16)) :=
  offsetReturns (by decide) rfl rfl rfl rfl rfl i hi

private theorem groupOffset (i : Nat) (hi : i < 65536) :
    returns Captured.program 1 [unsigned .i16 i] (unsigned .isize (6 + i * 14)) :=
  offsetReturns (by decide) rfl rfl rfl rfl rfl i hi

private theorem imageEnd (offset size : Nat) (ho : offset < 2^32) (hs : size < 2^32) :
    returns Captured.program 2 [unsigned .i32 offset, unsigned .i32 size]
      (unsigned .i64 (offset + size)) := by
  have offsetFits : offset < intWidthModulus .i64 := Nat.lt_trans ho (by decide)
  have sizeFits : size < intWidthModulus .i64 := Nat.lt_trans hs (by decide)
  have sumFits : offset + size < intWidthModulus .i64 :=
    Nat.lt_trans (Nat.add_lt_add ho hs) (by decide)
  let output := SymVal.scalar
    (.binOp .add (.cast .i64 false (arg .i32 0)) (.cast .i64 false (arg .i32 1)))
  have execution : symRunSteps Captured.body_2 16 (symEntry Captured.body_2 (two .i32)) =
      .ret output := rfl
  apply symbolicReturns rfl rfl rfl (twoEnv .i32 offset size) (twoArgs ho hs)
    (validTwo rfl ho hs) execution
  simp only [output, arg, twoEnv, SymVal.eval, SymScalar.eval, unsigned,
    uintTruncate (w := .i32) ho, uintTruncate (w := .i32) hs,
    evalCast (src := .i32) ho offsetFits, evalCast (src := .i32) hs sizeFits,
    evalAdd offsetFits sizeFits sumFits]

private theorem resourceId (first index : Nat) (hf : first < 65536) (hi : index < 65536) :
    returns Captured.program 3 [unsigned .i16 first, unsigned .i16 index]
      (unsigned .i16 (Nat.mod (first + index) 65536)) := by
  let output := SymVal.scalar (.binOp .add (arg .i16 0) (arg .i16 1))
  have execution : symRunSteps Captured.body_3 16 (symEntry Captured.body_3 (two .i16)) =
      .ret output := rfl
  apply symbolicReturns rfl rfl rfl (twoEnv .i16 first index) (twoArgs hf hi)
    (validTwo rfl hf hi) execution
  simp only [output, arg, twoEnv, SymVal.eval, SymScalar.eval, unsigned,
    uintTruncate (w := .i16) hf, uintTruncate (w := .i16) hi, evalAddMod (w := .i16) hf hi] <;> rfl

private theorem returnsFromExecution {body : Body} {id : Nat} {args : List Val} {value : Val}
    (found : Trusted.MirSemantics.getElem? Captured.program.bodies id = some body)
    (admitted : BodyStaticAdmitted Captured.program body = true)
    (noCalls : bodyHasAnyCall body = false)
    (valid : ValidEntryArgs body args)
    (execution : Executes body (mkState 0 0 (initLocalsLoop body args 0 body.locals)) value) :
    returns Captured.program id args value := by
  have ⟨fuel, runs⟩ := executes_iff_wpState.mp execution
  have run : execProg (entryProgForBody Captured.program id) fuel { args := args }
      (fun out => out = Spec.result value) := by
    unfold execProg
    rw [initState_entryProgForBody found admitted valid]
    exact execOutcomeState_entryProg_of_noFault found (isSingleFrame0_mkState 0 0 _) runs noCalls
  have verified := spec_and_behavior_of_wp_eq (wpProg_of_execProg run)
  exact ⟨verified.2.2.2 _ rfl, verified.2.2.1, verified.2.1⟩

private def nonzero : SymBool := .cmp .ne (arg .isize 0) (literal .isize 0)
private def fitsSigned : SymBool := .cmp .le (arg .isize 0) (literal .isize 9223372036854775807)

private theorem resourceSize (size : Nat) (hs : size < 2^64) :
    returns Captured.program 4 [unsigned .isize size] (.bool (decide (0 < size ∧ size < 2^63))) := by
  let env := oneEnv .isize size
  have hzero : 0 < intWidthModulus .isize := by decide
  have hmax : 9223372036854775807 < intWidthModulus .isize := by decide
  have hSize : size < intWidthModulus .isize := hs
  have nonzeroOp : evalBinOpComp .ne (unsigned .isize size) (unsigned .isize 0) =
      .ok (.bool (decide (0 < size))) := by
    unfold unsigned
    rw [evalBinOpComp_eq, (evalBinOp_cmp_eq .isize false _ _).2.1,
      uintDecode hSize, uintDecode hzero]
    cases size <;> rfl
  have rangeOp : evalBinOpComp .le (unsigned .isize size) (unsigned .isize 9223372036854775807) =
      .ok (.bool (decide (size < 2^63))) := by
    unfold unsigned
    rw [evalBinOpComp_eq, (evalBinOp_cmp_eq .isize false _ _).2.2.2.1,
      uintDecode hSize, uintDecode hmax]
    have sameBound : Int.ofNat size ≤ Int.ofNat 9223372036854775807 ↔ size < 2^63 :=
      Int.ofNat_le.trans ⟨Nat.lt_succ_of_le, Nat.le_of_lt_succ⟩
    simp only [sameBound]
  have nonzeroEval : nonzero.eval env = decide (0 < size) := by
    dsimp only [nonzero, SymBool.eval, arg, literal, SymScalar.eval, env, oneEnv, unsigned]
    rw [uintTruncate hSize, uintTruncate hzero]
    change (match evalBinOpComp .ne (unsigned .isize size) (unsigned .isize 0) with
      | .ok (.bool flag) => flag | _ => false) = _
    rw [nonzeroOp]
  have rangeEval : (SymVal.bool fitsSigned).eval env = .bool (decide (size < 2^63)) := by
    dsimp only [fitsSigned, SymVal.eval, SymBool.eval, arg, literal, SymScalar.eval, env, oneEnv, unsigned]
    rw [uintTruncate hSize, uintTruncate hmax]
    change Val.bool (match evalBinOpComp .le (unsigned .isize size) (unsigned .isize 9223372036854775807) with
      | .ok (.bool flag) => flag | _ => false) = _
    rw [rangeOp]
  have paths : symRunPaths Captured.body_4 20 (.lit true) (symEntry Captured.body_4 (one .isize)) =
      some [(nonzero, .bool fitsSigned), (.not nonzero, .conc (.bool false))] := rfl
  have ⟨_, member, active, execution⟩ := symRunPaths_sound rfl paths env rfl
  have valid := validOne (body := Captured.body_4) rfl hSize
  rw [symEntry_toState, oneArgs hSize] at execution
  cases member with
  | head _ =>
      change nonzero.eval env = true at active
      rw [nonzeroEval] at active
      have positive : 0 < size := of_decide_eq_true active
      rw [rangeEval] at execution
      have specResult : decide (0 < size ∧ size < 2^63) = decide (size < 2^63) := by
        simp only [positive, true_and]
      rw [specResult]
      exact returnsFromExecution rfl rfl rfl valid execution
  | tail _ rest =>
      cases rest with
      | head _ =>
          change (!nonzero.eval env) = true at active
          rw [nonzeroEval] at active
          have notPositive : ¬ 0 < size := by
            intro positive
            rw [decide_eq_true positive] at active
            cases active
          have specResult : decide (0 < size ∧ size < 2^63) = false :=
            decide_eq_false (fun h => notPositive h.1)
          rw [specResult]
          exact returnsFromExecution rfl rfl rfl valid execution
      | tail _ empty => cases empty

private def decoder (dst src : IntWidth) (radix : Nat) : SymVal :=
  .scalar (.binOp .add (.cast dst false (arg src 0))
    (.binOp .mul (.cast dst false (arg src 1)) (literal dst radix)))

private theorem decodeReturns {id : Nat} {body : Body} {src dst : IntWidth} {radix : Nat}
    (modulus : intWidthModulus src = radix)
    (baseFits : radix < intWidthModulus dst)
    (squareFits : radix * radix ≤ intWidthModulus dst)
    (found : Trusted.MirSemantics.getElem? Captured.program.bodies id = some body)
    (admitted : BodyStaticAdmitted Captured.program body = true)
    (noCalls : bodyHasAnyCall body = false)
    (signature : (body.locals.drop 1).take body.argumentCount = [.int src false, .int src false])
    (execution : symRunSteps body 20 (symEntry body (two src)) = .ret (decoder dst src radix))
    (low high : Nat) (hlo : low < radix) (hhi : high < radix) :
    returns Captured.program id [unsigned src low, unsigned src high]
      (unsigned dst (low + high * radix)) := by
  have lowSrc : low < intWidthModulus src := modulus.symm ▸ hlo
  have highSrc : high < intWidthModulus src := modulus.symm ▸ hhi
  have lowDst := Nat.lt_trans hlo baseFits
  have highDst := Nat.lt_trans hhi baseFits
  have nextWord : low + high * radix < (high + 1) * radix := by
    rw [Nat.add_mul, Nat.one_mul, Nat.add_comm low]
    exact Nat.add_lt_add_left hlo _
  have nextLimit : (high + 1) * radix ≤ radix * radix :=
    Nat.mul_le_mul_right radix (Nat.succ_le_of_lt hhi)
  have sumFits := Nat.lt_of_lt_of_le nextWord (Nat.le_trans nextLimit squareFits)
  have productFits := Nat.lt_of_le_of_lt (Nat.le_add_left (high * radix) low) sumFits
  apply symbolicReturns found admitted noCalls (twoEnv src low high) (twoArgs lowSrc highSrc)
    (validTwo signature lowSrc highSrc) execution
  simp only [decoder, arg, literal, twoEnv, SymVal.eval, SymScalar.eval, unsigned,
    uintTruncate lowSrc, uintTruncate highSrc, uintTruncate baseFits,
    evalCast lowSrc lowDst, evalCast highSrc highDst, evalMul highDst baseFits productFits,
    evalAdd lowDst productFits sumFits]

private theorem decode16 (low high : Nat) (hlo : low < 256) (hhi : high < 256) :
    returns Captured.program 5 [unsigned .i8 low, unsigned .i8 high]
      (unsigned .i16 (low + high * 256)) :=
  decodeReturns rfl (by decide) (by decide) rfl rfl rfl rfl rfl low high hlo hhi

private theorem decode32 (low high : Nat) (hlo : low < 65536) (hhi : high < 65536) :
    returns Captured.program 6 [unsigned .i16 low, unsigned .i16 high]
      (unsigned .i32 (low + high * 65536)) :=
  decodeReturns rfl (by decide) (by decide) rfl rfl rfl rfl rfl low high hlo hhi

private theorem canonicalUnsigned {v : Val} {w : IntWidth}
    (valid : checkVal v (.int w false) = true) :
    ∃ n, n < intWidthModulus w ∧ v = unsigned w n := by
  have ⟨bits, eqValue, truncated⟩ := checkVal_int_iff.mp valid
  have bounded := Nat.mod_lt bits.toNat (intWidth_modulus_pos w)
  change Nat.mod bits.toNat (intWidthModulus w) < intWidthModulus w at bounded
  rw [← toNat_truncateBits w bits, truncated] at bounded
  have valueBits : BitVec.ofNat 128 bits.toNat = bits := by
    apply bitVec_eq_of_toNat_eq
    exact Nat.mod_eq_of_lt bits.isLt
  refine ⟨bits.toNat, bounded, ?_⟩
  rw [eqValue, unsigned, valueBits]

private theorem verifiedOne {body : Body} {id : Nat} {w : IntWidth} {safety : List Val → Prop}
    (found : Trusted.MirSemantics.getElem? Captured.program.bodies id = some body)
    (admitted : BodyStaticAdmitted Captured.program body = true)
    (signature : (body.locals.drop 1).take body.argumentCount = [.int w false])
    (resultValue : Nat → Val)
    (verified : ∀ n, n < intWidthModulus w → returns Captured.program id [unsigned w n] (resultValue n)) :
    BodyVerified Captured.program id body safety := by
  refine ⟨found, admitted, ?_⟩
  intro args valid _
  unfold ValidEntryArgs at valid
  rw [signature] at valid
  have ⟨_, rest, split, valueOk, restOk⟩ := checkArgsMatch_cons_iff.mp valid
  have ⟨n, limit, canonical⟩ := canonicalUnsigned valueOk
  rw [split, canonical, checkArgsMatch_nil_iff.mp restOk]
  exact (verified n limit).1.1

private theorem verifiedTwo {body : Body} {id : Nat} {w : IntWidth} {safety : List Val → Prop}
    (found : Trusted.MirSemantics.getElem? Captured.program.bodies id = some body)
    (admitted : BodyStaticAdmitted Captured.program body = true)
    (signature : (body.locals.drop 1).take body.argumentCount = [.int w false, .int w false])
    (resultValue : Nat → Nat → Val)
    (verified : ∀ a b, a < intWidthModulus w → b < intWidthModulus w →
      returns Captured.program id [unsigned w a, unsigned w b] (resultValue a b)) :
    BodyVerified Captured.program id body safety := by
  refine ⟨found, admitted, ?_⟩
  intro args valid _
  unfold ValidEntryArgs at valid
  rw [signature] at valid
  have ⟨_, _, first, firstOk, restOk⟩ := checkArgsMatch_cons_iff.mp valid
  have ⟨_, _, second, secondOk, tailOk⟩ := checkArgsMatch_cons_iff.mp restOk
  have ⟨a, limitA, canonicalA⟩ := canonicalUnsigned firstOk
  have ⟨b, limitB, canonicalB⟩ := canonicalUnsigned secondOk
  rw [first, second, canonicalA, canonicalB, checkArgsMatch_nil_iff.mp tailOk]
  exact (verified a b limitA limitB).1.1

public theorem verify : Expected.claim := by
  have bodies : BodiesVerified Captured.program Spec.specs 0 Captured.program.bodies :=
    ⟨verifiedOne rfl rfl rfl _ fileOffset, verifiedOne rfl rfl rfl _ groupOffset,
     verifiedTwo rfl rfl rfl _ imageEnd, verifiedTwo rfl rfl rfl _ resourceId,
     verifiedOne rfl rfl rfl _ resourceSize, verifiedTwo rfl rfl rfl _ decode16,
     verifiedTwo rfl rfl rfl _ decode32, True.intro⟩
  refine ⟨rfl, rfl, rfl, rfl, rfl, rfl, ?_, fileOffset, groupOffset, imageEnd,
    resourceId, resourceSize, decode16, decode32⟩
  intro id body found
  have verified := bodiesVerified_getElem bodies id body found
  exact Nat.zero_add id ▸ verified

end Proof
