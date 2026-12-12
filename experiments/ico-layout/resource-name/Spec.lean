module
prelude
public import Trusted.MirSemantics

@[expose] public section

namespace Spec

open Trusted.MirAst Trusted.MirSemantics

def identifier (bits : BitVec 128) : Val := .scalar ⟨.i16, false, bits⟩

def resourcePointer (bits : BitVec 128) : Val :=
  .ptr ⟨none, UInt64.ofNat bits.toNat, .isize⟩

def property (program : Program) : Prop :=
  ∀ body, Trusted.MirSemantics.getElem? program.bodies 0 = some body →
    ∀ q, ValidEntryArgsV2 body q →
      ∃ bits : BitVec 128, q.args = [identifier bits] ∧
        BehaviorV2 (entryProgForBody program 0) q
          (.returned ⟨resourcePointer bits, q.callerMem⟩)

def specs : SpecsV2 := ⟨fun _ _ => True, property⟩

end Spec

end
