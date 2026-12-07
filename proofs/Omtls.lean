/-
  Omtls.lean: properties of MODELS of omtls's record layer and key schedule (Lean 4, core only, no Mathlib).
  Each model is written next to the Omega code it describes (src/tls.om). These theorems do not prove that the
  compiled Omega code implements the models; the tests do that work (see proofs/README.md).
-/

namespace Omtls

/-! ## Record-length bounds (RFC 8446 5.1, 5.2; src/tls.om ot_tl_rdrec, ot_tl_dec, ot_tl_pump1, ot_tl_fill) -/

/-- The record buffer is `uchar 16645`: 5 header bytes and the body the reader accepted. -/
def recBuf : Nat := 16645
/-- ot_tl_rdrec refuses a protected record longer than 2^14 + 256 and a plaintext one longer than 2^14. -/
def limit (prot : Bool) : Nat := if prot then 16384 + 256 else 16384

/-- Every record the reader accepts fits the buffer, header included. -/
theorem record_fits (prot : Bool) (n : Nat) (h : n ≤ limit prot) : 5 + n ≤ recBuf := by
  cases prot <;> simp [limit, recBuf] at * <;> omega

/-- ot_tl_dec: after the record_overflow check, at most 2^14 plaintext bytes reach ot_tl_pend (`uchar 16400`). -/
theorem inner_fits_pending (m : Nat) (hcheck : ¬ m > 16384) : m ≤ 16400 := by omega

/-- Handshake reassembly: a body length read from 24 bits is at most 2^24 - 1, the size of ot_tl_hm. -/
theorem hs_body_fits (b0 b1 b2 : Nat) (h0 : b0 < 256) (h1 : b1 < 256) (h2 : b2 < 256) :
    b0 * 65536 + b1 * 256 + b2 ≤ 16777215 := by omega

/-- ot_tl_fill appends a record (at most 2^14 bytes) only when at most 3 bytes are queued:
    the queue `uchar 32800` never overflows. -/
theorem queue_fits (q m : Nat) (hq : q ≤ 3) (hm : m ≤ 16384) : q + m ≤ 32800 := by omega

/-! ## Per-record nonces (RFC 8446 5.3): nonce = iv XOR (64-bit sequence number, left-padded) -/

def nonce (iv seq : Nat) : Nat := iv ^^^ seq

/-- For a fixed key and iv, distinct sequence numbers give distinct nonces. -/
theorem nonce_injective (iv a b : Nat) (h : nonce iv a = nonce iv b) : a = b := by
  unfold nonce at h
  have h' : iv ^^^ (iv ^^^ a) = iv ^^^ (iv ^^^ b) := by rw [h]
  simpa [← Nat.xor_assoc, Nat.xor_self, Nat.zero_xor] using h'

/-- ot_tl_dec and ot_tl_wrec refuse sequence number 2^64 - 1, so the counter never wraps:
    every sequence number used fits the 64 low bits of the nonce. -/
theorem seq_fits (s : Nat) (h : s < 2^64 - 1) : s + 1 < 2^64 := by omega

/-! ## HkdfLabel (RFC 8446 7.1; src/tls.om ot_tl_info) and the key-schedule labels -/

/-- uint16 length, opaque label<7..255> = "tls13 " ++ label, opaque context<0..255>. -/
def hkdfLabel (len : Nat) (label ctx : List Nat) : List Nat :=
  [len / 256, len % 256] ++ [6 + label.length] ++ ([116, 108, 115, 49, 51, 32] ++ label) ++ [ctx.length] ++ ctx

theorem hkdfLabel_length (len : Nat) (label ctx : List Nat) :
    (hkdfLabel len label ctx).length = 4 + 6 + label.length + ctx.length := by
  simp [hkdfLabel]; omega

/-- Labels of at most 12 bytes and contexts of at most 32 bytes fit ot_tl_info's `uchar 330`. -/
theorem hkdfLabel_fits (len : Nat) (label ctx : List Nat) (hl : label.length ≤ 12) (hc : ctx.length ≤ 32) :
    (hkdfLabel len label ctx).length ≤ 330 := by
  rw [hkdfLabel_length]; omega

/-- The labels used by src/tls.om, as ASCII: derived, c hs traffic, s hs traffic, c ap traffic, s ap traffic,
    key, iv, finished, traffic upd. -/
def labels : List (List Nat) :=
  [ [100,101,114,105,118,101,100],
    [99,32,104,115,32,116,114,97,102,102,105,99],
    [115,32,104,115,32,116,114,97,102,102,105,99],
    [99,32,97,112,32,116,114,97,102,102,105,99],
    [115,32,97,112,32,116,114,97,102,102,105,99],
    [107,101,121],
    [105,118],
    [102,105,110,105,115,104,101,100],
    [116,114,97,102,102,105,99,32,117,112,100] ]

theorem labels_distinct : labels.Nodup := by decide

theorem labels_short : ∀ l ∈ labels, l.length ≤ 12 := by decide

/-- The encoding determines the label: two derivations with the same length and context but different
    labels feed HKDF-Expand different info strings. -/
theorem hkdfLabel_injective_label (len : Nat) (l1 l2 ctx : List Nat)
    (h : hkdfLabel len l1 ctx = hkdfLabel len l2 ctx) : l1 = l2 := by
  simp [hkdfLabel] at h
  exact h.2

/-! ## Broken-Model Negative Controls (Proving Non-Vacuity) -/

/-- Negative Control 1: Dropping the protected record cap (`limit true = 16640`) overflows `recBuf` (`16645`). -/
theorem neg_ctrl_oversized_protected_record_overflows_buf :
    ¬ (5 + (limit true + 1) ≤ recBuf) := by
  simp [limit, recBuf]

/-- Negative Control 2: Dropping sequence-number XOR from per-record nonces (matching mutant
    `tls-nonce-without-sequence`) breaks injectivity immediately. -/
def buggyNonce (iv _seq : Nat) : Nat := iv

theorem neg_ctrl_nonce_without_seq_collides (iv : Nat) :
    ¬ (∀ a b : Nat, buggyNonce iv a = buggyNonce iv b → a = b) := by
  intro hinj
  have h := hinj 0 1 rfl
  contradiction

/-- Negative Control 3: Allowing sequence number `2^64 - 1` wraps `(s + 1) mod 2^64` back to `0`,
    reusing the initial AEAD nonce. -/
theorem neg_ctrl_seq_wrap_hits_zero :
    let s := 2^64 - 1
    ¬ (s + 1 < 2^64) ∧ (s + 1) % 2^64 = 0 := by
  omega

/-- Negative Control 4: Colliding two TLS 1.3 key-schedule labels breaks `Nodup` domain separation. -/
def brokenLabels : List (List Nat) :=
  [ [100,101,114,105,118,101,100],
    [115,32,104,115,32,116,114,97,102,102,105,99],
    [115,32,104,115,32,116,114,97,102,102,105,99],
    [99,32,97,112,32,116,114,97,102,102,105,99],
    [115,32,97,112,32,116,114,97,102,102,105,99],
    [107,101,121],
    [105,118],
    [102,105,110,105,115,104,101,100],
    [116,114,97,102,102,105,99,32,117,112,100] ]

theorem neg_ctrl_duplicate_hkdf_label_breaks_distinct : ¬ brokenLabels.Nodup := by
  decide

end Omtls

#print axioms Omtls.record_fits
#print axioms Omtls.inner_fits_pending
#print axioms Omtls.hs_body_fits
#print axioms Omtls.queue_fits
#print axioms Omtls.nonce_injective
#print axioms Omtls.seq_fits
#print axioms Omtls.hkdfLabel_length
#print axioms Omtls.hkdfLabel_fits
#print axioms Omtls.labels_distinct
#print axioms Omtls.labels_short
#print axioms Omtls.hkdfLabel_injective_label
#print axioms Omtls.neg_ctrl_oversized_protected_record_overflows_buf
#print axioms Omtls.neg_ctrl_nonce_without_seq_collides
#print axioms Omtls.neg_ctrl_seq_wrap_hits_zero
#print axioms Omtls.neg_ctrl_duplicate_hkdf_label_breaks_distinct
