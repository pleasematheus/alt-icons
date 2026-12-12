module
prelude
public import Trusted.MirSemantics

@[expose] public section

namespace Spec

open Trusted.MirAst Trusted.MirSemantics

def unsigned (width : IntWidth) (n : Nat) : Val :=
  .scalar ⟨width, false, BitVec.ofNat 128 n⟩

def result (value : Val) : TerminalOut :=
  .returned ⟨value, ⟨[]⟩⟩

noncomputable def returns (program : Program) (body : Nat)
    (args : List Val) (value : Val) : Prop :=
  let entry := entryProgForBody program body
  let query : Query := { args := args }
  SatisfiesPost entry query (fun outcome => outcome = result value) ∧
    (¬ Diverges entry query) ∧ Behavior entry query (result value)

noncomputable def properties (program : Program) : Prop :=
  (∀ i : Nat, i < 65536 →
    returns program 0 [unsigned .i16 i] (unsigned .isize (6 + i * 16))) ∧
  (∀ i : Nat, i < 65536 →
    returns program 1 [unsigned .i16 i] (unsigned .isize (6 + i * 14))) ∧
  (∀ offset size : Nat, offset < 2^32 → size < 2^32 →
    returns program 2 [unsigned .i32 offset, unsigned .i32 size] (unsigned .i64 (offset + size))) ∧
  (∀ first index : Nat, first < 65536 → index < 65536 →
    returns program 3 [unsigned .i16 first, unsigned .i16 index]
      (unsigned .i16 (Nat.mod (first + index) 65536))) ∧
  (∀ size : Nat, size < 2^64 →
    returns program 4 [unsigned .isize size] (.bool (decide (0 < size ∧ size < 2^63)))) ∧
  (∀ low high : Nat, low < 256 → high < 256 →
    returns program 5 [unsigned .i8 low, unsigned .i8 high] (unsigned .i16 (low + high * 256))) ∧
  (∀ low high : Nat, low < 65536 → high < 65536 →
    returns program 6 [unsigned .i16 low, unsigned .i16 high] (unsigned .i32 (low + high * 65536)))

noncomputable def specs : Specs := ⟨fun _ _ => True, properties⟩

end Spec

end
