module
prelude
public import Expected
import Anneal.MirWp.V2ReturnMem
import Anneal.MirWp.V2StepShield

namespace Proof

open Trusted.MirAst Trusted.MirSemantics Anneal.MirWp
open Spec (identifier resourcePointer)

private def widened (bits : BitVec 128) : Val := .scalar ⟨.isize, false, bits⟩
private def empty : LocalSlot := .immediate none
private def slot (value : Val) : LocalSlot := .immediate (some value)

private theorem pointerCorrect (q : Query) (valid : ValidEntryArgsV2 Captured.body_0 q) :
    WellFormedV2 (entryProgForBody Captured.program 0) q ∧
      ∃ bits : BitVec 128, q.args = [identifier bits] ∧
        BehaviorV2 (entryProgForBody Captured.program 0) q
          (.returned ⟨resourcePointer bits, q.callerMem⟩) := by
  have argsValid : checkArgsMatchV2 q.args [.int .i16 false] = true := valid.2.1
  have ⟨arg, argsEq, argValid⟩ := checkArgsMatchV2_singleton_inv argsValid
  have ⟨bits, valueEq, trunc16⟩ := checkValV2_int_iff.mp argValid
  have canonical : q.args = [identifier bits] := by rw [argsEq, valueEq]; rfl
  have bitsLt16 := Nat.mod_lt bits.toNat (intWidth_modulus_pos .i16)
  change Nat.mod bits.toNat (intWidthModulus .i16) < intWidthModulus .i16 at bitsLt16
  rw [← toNat_truncateBits .i16 bits, trunc16] at bitsLt16
  have bitsLtSize : bits.toNat < intWidthModulus .isize := Nat.lt_trans bitsLt16 (by decide)
  have truncSize := truncateBits_of_toNat_lt bitsLtSize
  have bitsEq : BitVec.ofNat 128 bits.toNat = bits := by
    apply bitVec_eq_of_toNat_eq
    exact Nat.mod_eq_of_lt bits.isLt
  have widen : evalIntToIntCast (identifier bits) (.int .isize false) = .ok (widened bits) := by
    change Except.ok (Val.scalar ⟨.isize, false,
      truncateBits .isize (BitVec.ofNat 128 (truncateBits .i16 bits).toNat)⟩) = _
    rw [trunc16, bitsEq, truncSize]
    rfl
  let p := entryProgForBody Captured.program 0
  let cm := q.callerMem
  let m := entryMemoryWithCaller cm
  let s := fun pc locals => stateV2 (frameV2 0 0 pc locals) cm m
  let incoming := slot (identifier bits)
  let usizeSlot := slot (widened bits)
  let pointerSlot := slot (resourcePointer bits)
  have initial : initStateV2 p q = .ok (s 0 [empty, incoming, .dead, .dead]) := by
    rw [initStateV2_ok_of_admitted (body := Captured.body_0) rfl rfl valid, canonical]
    rfl
  have step1 : evalStepV2 p (s 0 [empty, incoming, .dead, .dead]) =
      .step (s 1 [empty, incoming, empty, .dead]) :=
    evalStepV2_storageLive rfl rfl rfl rfl rfl rfl rfl
  have step2 : evalStepV2 p (s 1 [empty, incoming, empty, .dead]) =
      .step (s 2 [empty, incoming, empty, empty]) :=
    evalStepV2_storageLive rfl rfl rfl rfl rfl rfl rfl
  have validInput : checkValV2 (identifier bits) (.int .i16 false) = true :=
    checkValV2_int_iff.mpr ⟨bits, rfl, trunc16⟩
  have step3 : evalStepV2 p (s 2 [empty, incoming, empty, empty]) =
      .step (s 3 [empty, incoming, empty, incoming]) :=
    evalStepV2_assign_local rfl rfl rfl rfl rfl (writePlaceDestV2_immediate_ok validInput rfl rfl)
  have validSize : checkValV2 (widened bits) (.int .isize false) = true :=
    checkValV2_int_iff.mpr ⟨bits, rfl, truncSize⟩
  have step4 : evalStepV2 p (s 3 [empty, incoming, empty, incoming]) =
      .step (s 4 [empty, incoming, usizeSlot, empty]) := by
    have written : writePlaceDestV2 [empty, incoming, empty, empty] m (.local 2) (.int .isize false)
        (widened bits) = .ok ([empty, incoming, usizeSlot, empty], m) :=
      writePlaceDestV2_immediate_ok validSize rfl rfl
    refine evalStepV2_assign_local rfl rfl rfl rfl ?_ written
    change (match evalIntToIntCast (identifier bits) (.int .isize false) with
      | .ok value => Except.ok (value, [empty, incoming, empty, empty], m)
      | .error kind => Except.error kind) = _
    rw [widen]
  have step5 : evalStepV2 p (s 4 [empty, incoming, usizeSlot, empty]) =
      .step (s 5 [empty, incoming, usizeSlot, .dead]) :=
    evalStepV2_storageDead rfl rfl rfl rfl rfl rfl rfl
  have validPtr : checkValV2 (resourcePointer bits) (.rawPtr .shared (.int .i16 false)) = true := rfl
  have step6 : evalStepV2 p (s 5 [empty, incoming, usizeSlot, .dead]) =
      .step (s 6 [pointerSlot, incoming, empty, .dead]) :=
    evalStepV2_assign_local rfl rfl rfl rfl rfl (writePlaceDestV2_immediate_ok validPtr rfl rfl)
  have step7 : evalStepV2 p (s 6 [pointerSlot, incoming, empty, .dead]) =
      .step (s 7 [pointerSlot, incoming, .dead, .dead]) :=
    evalStepV2_storageDead rfl rfl rfl rfl rfl rfl rfl
  have done : evalStepV2 p (s 7 [pointerSlot, incoming, .dead, .dead]) =
      .done (.returned ⟨resourcePointer bits, cm⟩) := by
    have returned := evalStepV2_return_ok_of_noRodata (p := p) (defId := 0) (b := 0) (i := 7)
      (l := [pointerSlot, incoming, .dead, .dead]) (cm := cm) (m := m)
      rfl rfl rfl rfl rfl rfl rfl rfl rfl rfl rfl rfl
    rw [extractReturnMemoryV2_entry_eq _ valid.1] at returned
    exact returned
  have verified := wellFormed_and_behaviorV2_of_runsV2 initial
    (runsV2_step step1 (runsV2_step step2 (runsV2_step step3 (runsV2_step step4
    (runsV2_step step5 (runsV2_step step6 (runsV2_step step7 (runsV2_done done rfl))))))))
  exact ⟨verified.1, bits, canonical, verified.2⟩

public theorem verify : Expected.claim := by
  refine ⟨rfl, rfl, rfl, rfl, rfl, rfl, ?_, ?_⟩
  · intro id body found
    cases id with
    | zero =>
      have eqBody : Captured.body_0 = body := Option.some.inj found
      subst body
      exact ⟨found, rfl, fun q valid _ => (pointerCorrect q valid).1⟩
    | succ _ => cases found
  · intro body found q valid
    have eqBody : Captured.body_0 = body := Option.some.inj found
    subst body
    exact (pointerCorrect q valid).2

end Proof
