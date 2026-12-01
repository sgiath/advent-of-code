module
public import Day01.Keysort.Merge
@[expose] public section

/-! The merge scheduling of `:lists.keysort/2` (`keymergel/4`, `rkeymergel/4`) merges sorted runs
into a sorted permutation of their concatenation. -/

namespace Day01.Keysort
open Lynx

/-! Mergel scheduling. Runs and the accumulator are lists of encoded runs; `o` is OTP's constant
`asc`/`desc` flag, which only decides the argument order of each merge. -/

def pack (runs : List (List (Term × Int))) : Term := Term.list (runs.map enc)

@[simp] theorem pack_nil : pack [] = .nil := rfl
@[simp] theorem pack_cons (run : List (Term × Int)) (runs : List (List (Term × Int))) :
    pack (run :: runs) = .cons (enc run) (pack runs) := rfl

def oT (o : Bool) : Term :=
  match o with
  | false => .atom "asc"
  | true => .atom "desc"

def sched (d o : Bool) (runs acc : List (List (Term × Int))) : Except Exception Term :=
  match d with
  | false => Erlang.lists.«keymergel/4» (.integer 2) (pack runs) (pack acc) (oT o)
  | true => Erlang.lists.«rkeymergel/4» (.integer 2) (pack runs) (pack acc) (oT o)

def three (d o : Bool) (a b c : List (Term × Int)) : List (Term × Int) :=
  if d = o then (merged d a b c).reverse else (merged d c b a).reverse

def two (d o : Bool) (a b : List (Term × Int)) : List (Term × Int) :=
  if d = o then (List.merge a b (sel d)).reverse else (List.merge b a (sel d)).reverse

theorem merge3_eval (d : Bool) (xs : List (Term × Int)) (D : Term) (h2 : Term × Int)
    (ys : List (Term × Int)) (h3 : Term × Int) (zs : List (Term × Int)) :
    f1 d xs [] D h2 ys h3 zs = .ok (enc (merged d xs (h2 :: ys) (h3 :: zs)).reverse) := by
  simpa using (three_model d _).1 xs ys zs rfl [] D h2 h3

theorem merge2_eval (d : Bool) (xs : List (Term × Int)) (h : Term × Int) (ys : List (Term × Int)) :
    first d xs h ys [] = .ok (enc (List.merge xs (h :: ys) (sel d)).reverse) := by
  simpa using (merge2_model d _ xs ys rfl).1 h []

theorem eq_desc_asc : Erlang.erlang.«==/2» (.atom "desc") (.atom "asc") = .ok (.atom "false") := by
  rfl

theorem eq_asc_desc : Erlang.erlang.«==/2» (.atom "asc") (.atom "desc") = .ok (.atom "false") := by
  rfl

theorem sched_three (d o : Bool) (x y z : Term × Int) (xs ys zs : List (Term × Int))
    (runs acc : List (List (Term × Int))) :
    sched d o ((x :: xs) :: (y :: ys) :: (z :: zs) :: runs) acc =
      sched d o runs (three d o (x :: xs) (y :: ys) (z :: zs) :: acc) := by
  cases d <;> cases o
  · have e := merge3_eval false (x :: xs) (oT false) y ys z zs
    simp only [f1, oT, enc_cons, enc_nil] at e
    simp only [sched, three, oT, pack_cons]
    rw [Erlang.lists.«keymergel/4».eq_def]
    simp [element_entry, e]
  · have e := merge3_eval false (z :: zs) (oT true) y ys x xs
    simp only [f1, oT, enc_cons, enc_nil] at e
    simp only [sched, three, oT, pack_cons]
    rw [Erlang.lists.«keymergel/4».eq_def]
    simp [element_entry, e, eq_desc_asc]
  · have e := merge3_eval true (z :: zs) (oT false) y ys x xs
    simp only [f1, oT, enc_cons, enc_nil] at e
    simp only [sched, three, oT, pack_cons]
    rw [Erlang.lists.«rkeymergel/4».eq_def]
    simp [element_entry, e]
  · have e := merge3_eval true (x :: xs) (oT true) y ys z zs
    simp only [f1, oT, enc_cons, enc_nil] at e
    simp only [sched, three, oT, pack_cons]
    rw [Erlang.lists.«rkeymergel/4».eq_def]
    simp [element_entry, e, eq_desc_asc]


theorem sched_two (d o : Bool) (x y : Term × Int) (xs ys : List (Term × Int))
    (acc : List (List (Term × Int))) :
    sched d o [x :: xs, y :: ys] acc = sched d o [] (two d o (x :: xs) (y :: ys) :: acc) := by
  cases d <;> cases o
  · have e := merge2_eval false (x :: xs) y ys
    simp only [first, enc_cons, enc_nil] at e
    simp only [sched, two, oT, pack_cons, pack_nil]
    rw [Erlang.lists.«keymergel/4».eq_def]
    simp [element_entry, e]
  · have e := merge2_eval false (y :: ys) x xs
    simp only [first, enc_cons, enc_nil] at e
    simp only [sched, two, oT, pack_cons, pack_nil]
    rw [Erlang.lists.«keymergel/4».eq_def]
    simp [element_entry, e]
  · have e := merge2_eval true (y :: ys) x xs
    simp only [first, enc_cons, enc_nil] at e
    simp only [sched, two, oT, pack_cons, pack_nil]
    rw [Erlang.lists.«rkeymergel/4».eq_def]
    simp [element_entry, e]
  · have e := merge2_eval true (x :: xs) y ys
    simp only [first, enc_cons, enc_nil] at e
    simp only [sched, two, oT, pack_cons, pack_nil]
    rw [Erlang.lists.«rkeymergel/4».eq_def]
    simp [element_entry, e]

theorem sched_leaf (o : Bool) (x : Term × Int) (xs : List (Term × Int)) :
    sched false o [x :: xs] [] = .ok (enc (x :: xs)) := by
  cases o <;> simp only [sched, oT, pack_cons, pack_nil] <;>
    rw [Erlang.lists.«keymergel/4».eq_def] <;> simp

theorem sched_one (d o : Bool) (x : Term × Int) (xs : List (Term × Int))
    (a : List (Term × Int)) (acc : List (List (Term × Int))) :
    sched d o [x :: xs] (a :: acc) = sched (!d) o ((x :: xs).reverse :: a :: acc) [] := by
  have e := reverse_enc (x :: xs) []
  simp only [enc_cons, enc_nil, List.append_nil] at e
  cases d <;> cases o <;> simp only [sched, oT, pack_cons, pack_nil, Bool.not_false, Bool.not_true]
  all_goals first
    | conv => lhs; rw [Erlang.lists.«keymergel/4».eq_def]
    | conv => lhs; rw [Erlang.lists.«rkeymergel/4».eq_def]
  all_goals simp [e]

theorem sched_one_desc (o : Bool) (x : Term × Int) (xs : List (Term × Int)) :
    sched true o [x :: xs] [] = sched false o [(x :: xs).reverse] [] := by
  have e := reverse_enc (x :: xs) []
  simp only [enc_cons, enc_nil, List.append_nil] at e
  cases o <;> simp only [sched, oT, pack_cons, pack_nil] <;>
    (conv => lhs; rw [Erlang.lists.«rkeymergel/4».eq_def]) <;> simp [e]

theorem sched_empty (d o : Bool) (a : List (Term × Int)) (acc : List (List (Term × Int))) :
    sched d o [] (a :: acc) = sched (!d) o (a :: acc) [] := by
  cases d <;> cases o <;> simp only [sched, oT, pack_cons, pack_nil, Bool.not_false, Bool.not_true]
  all_goals first
    | conv => lhs; rw [Erlang.lists.«keymergel/4».eq_def]
    | conv => lhs; rw [Erlang.lists.«rkeymergel/4».eq_def]
  all_goals simp


/-! Ordering and permutation facts. -/

def ord (d : Bool) (a b : Term × Int) : Prop :=
  match d with
  | false => a.2 ≤ b.2
  | true => b.2 ≤ a.2

theorem ord_trans (d : Bool) {a b c : Term × Int} (ab : ord d a b) (bc : ord d b c) : ord d a c := by
  cases d <;> simp only [ord] at * <;> omega

theorem sel_ord (d : Bool) (a b : Term × Int) :
    (sel d a b → ord d a b) ∧ (¬ sel d a b → ord d b a) := by
  cases d <;> simp only [sel, ord, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not,
    ] <;> omega

theorem ord_not (d : Bool) (a b : Term × Int) : ord (!d) a b ↔ ord d b a := by
  cases d <;> rfl

theorem pairwise_reverse_not (d : Bool) {xs : List (Term × Int)} (sorted : xs.Pairwise (ord d)) :
    xs.reverse.Pairwise (ord (!d)) := by
  simpa only [List.pairwise_reverse, ord_not] using sorted

theorem merge_sorted (d : Bool) (xs ys : List (Term × Int))
    (left : xs.Pairwise (ord d)) (right : ys.Pairwise (ord d)) :
    (List.merge xs ys (sel d)).Pairwise (ord d) := by
  induction xs generalizing ys with
  | nil => simpa using right
  | cons x xs ih =>
    induction ys with
    | nil => simpa using left
    | cons y ys ihy =>
      rw [List.cons_merge_cons]
      by_cases selected : sel d x y
      · rw [ite_eq_left selected]
        apply List.pairwise_cons.mpr
        refine ⟨?_, ih (y :: ys) (List.pairwise_cons.mp left).2 right⟩
        intro z member
        rcases List.mem_merge.mp member with member | member
        · exact (List.pairwise_cons.mp left).1 z member
        · rcases List.mem_cons.mp member with rfl | member
          · exact (sel_ord d x z).1 selected
          · exact ord_trans d ((sel_ord d x y).1 selected) ((List.pairwise_cons.mp right).1 z member)
      · rw [ite_eq_right selected]
        apply List.pairwise_cons.mpr
        refine ⟨?_, ihy (List.pairwise_cons.mp right).2⟩
        intro z member
        rcases List.mem_merge.mp member with member | member
        · rcases List.mem_cons.mp member with rfl | member
          · exact (sel_ord d z y).2 selected
          · exact ord_trans d ((sel_ord d x y).2 selected) ((List.pairwise_cons.mp left).1 z member)
        · exact (List.pairwise_cons.mp right).1 z member

/-- Equality of entries, decided classically; used only to count multiplicities. -/
noncomputable abbrev entryBEq : BEq (Term × Int) :=
  @instBEqOfDecidableEq _ fun x y => Classical.propDecidable (x = y)

theorem perm_of_count {l₁ l₂ : List (Term × Int)}
    (h : ∀ a, @List.count _ entryBEq a l₁ = @List.count _ entryBEq a l₂) : l₁.Perm l₂ :=
  letI : DecidableEq (Term × Int) := fun x y => Classical.propDecidable (x = y)
  (@List.perm_iff_count _ instBEqOfDecidableEq _ l₁ l₂).mpr h

theorem count_perm {l₁ l₂ : List (Term × Int)} (p : l₁.Perm l₂) (a : Term × Int) :
    @List.count _ entryBEq a l₁ = @List.count _ entryBEq a l₂ :=
  @List.Perm.count_eq _ entryBEq _ _ p a

/-- Prove `l₁.Perm l₂` by comparing multiplicities, optionally given a permutation of a sublist. -/
scoped syntax "perm_count" (" using " term)? : tactic

scoped macro_rules
  | `(tactic| perm_count) =>
    `(tactic| (
      apply perm_of_count
      intro a
      simp only [List.count_cons, List.count_append, List.count_nil, List.count_reverse,
        List.flatten_cons, List.flatten_nil, List.flatten_append, List.append_assoc,
        List.cons_append, List.nil_append, List.append_nil]
      all_goals omega))
  | `(tactic| perm_count using $p) =>
    `(tactic| (
      apply perm_of_count
      intro a
      have := count_perm $p a
      simp only [List.count_cons, List.count_append, List.count_nil, List.count_reverse,
        List.flatten_cons, List.flatten_nil, List.flatten_append, List.append_assoc,
        List.cons_append, List.nil_append, List.append_nil] at *
      all_goals omega))

theorem three_perm (d o : Bool) (a b c : List (Term × Int)) : (three d o a b c).Perm (a ++ b ++ c) := by
  have m (a b c : List (Term × Int)) : (merged d a b c).reverse.Perm (a ++ b ++ c) :=
    (List.reverse_perm _).trans
      ((List.merge_perm_append _).trans ((List.merge_perm_append _).append_right c))
  unfold three
  split
  · exact m a b c
  · perm_count using m c b a

theorem two_perm (d o : Bool) (a b : List (Term × Int)) : (two d o a b).Perm (a ++ b) := by
  have m (a b : List (Term × Int)) : (List.merge a b (sel d)).reverse.Perm (a ++ b) :=
    (List.reverse_perm _).trans (List.merge_perm_append _)
  unfold two
  split
  · exact m a b
  · perm_count using m b a

theorem three_sorted (d o : Bool) (a b c : List (Term × Int)) (sa : a.Pairwise (ord d))
    (sb : b.Pairwise (ord d)) (sc : c.Pairwise (ord d)) : (three d o a b c).Pairwise (ord (!d)) := by
  unfold three merged
  split
  · exact pairwise_reverse_not d (merge_sorted d _ _ (merge_sorted d _ _ sa sb) sc)
  · exact pairwise_reverse_not d (merge_sorted d _ _ (merge_sorted d _ _ sc sb) sa)

theorem two_sorted (d o : Bool) (a b : List (Term × Int)) (sa : a.Pairwise (ord d))
    (sb : b.Pairwise (ord d)) : (two d o a b).Pairwise (ord (!d)) := by
  unfold two
  split
  · exact pairwise_reverse_not d (merge_sorted d _ _ sa sb)
  · exact pairwise_reverse_not d (merge_sorted d _ _ sb sa)

theorem ne_nil_of_perm {l₁ l₂ : List (Term × Int)} (p : l₁.Perm l₂) (h : l₂ ≠ []) : l₁ ≠ [] := by
  intro empty
  subst empty
  exact h (List.Perm.nil_eq p).symm

/-- `computation` returns a key-sorted permutation of `input`. -/
def Good (input : List (Term × Int)) (computation : Except Exception Term) : Prop :=
  ∃ out, computation = .ok (enc out) ∧ out.Perm input ∧ out.Pairwise (ord false)

theorem Good.transfer {next input : List (Term × Int)} {computation : Except Exception Term}
    (good : Good next computation) (p : next.Perm input) : Good input computation := by
  obtain ⟨out, returned, q, sorted⟩ := good
  exact ⟨out, returned, q.trans p, sorted⟩

def RunsGood (d : Bool) (runs : List (List (Term × Int))) : Prop :=
  ∀ run ∈ runs, run ≠ [] ∧ run.Pairwise (ord d)

theorem runsGood_cons (d : Bool) (run : List (Term × Int)) (runs : List (List (Term × Int))) :
    RunsGood d (run :: runs) ↔ (run ≠ [] ∧ run.Pairwise (ord d)) ∧ RunsGood d runs := by
  simp [RunsGood]

theorem runsGood_nil (d : Bool) : RunsGood d [] := by simp [RunsGood]

/-- Strictly decreases on every scheduler transition, including the switches between passes. -/
def schedWeight (d : Bool) (runs acc : List (List (Term × Int))) : Nat :=
  4 * (runs.length + acc.length) + (if acc.isEmpty then 0 else 2) + (if d then 1 else 0)

theorem scheduler (o : Bool) (n : Nat) : ∀ (d : Bool) (runs acc : List (List (Term × Int))),
    schedWeight d runs acc = n → RunsGood d runs → RunsGood (!d) acc → (runs ≠ [] ∨ acc ≠ []) →
    Good (runs.flatten ++ acc.flatten) (sched d o runs acc) := by
  induction n using Nat.strongRecOn with
  | ind n ih =>
    intro d runs acc size valid saved nonempty
    rcases runs with _ | ⟨r1, _ | ⟨r2, _ | ⟨r3, rest⟩⟩⟩
    · cases acc with
      | nil => simp at nonempty
      | cons a acc =>
        rw [sched_empty]
        have child := ih _ (by simp [schedWeight] at size ⊢; cases d <;> simp at size ⊢ <;> omega)
          (!d) (a :: acc) [] rfl saved (by simpa using runsGood_nil d) (Or.inl (by simp))
        simpa using child
    · obtain ⟨v1, -⟩ := (runsGood_cons d r1 []).mp valid
      obtain ⟨x, xs, rfl⟩ := List.exists_cons_of_ne_nil v1.1
      cases acc with
      | nil =>
        cases d
        · rw [sched_leaf]
          exact ⟨x :: xs, rfl, by simp, v1.2⟩
        · rw [sched_one_desc]
          have child := ih _ (by simp [schedWeight] at size ⊢ <;> omega) false [(x :: xs).reverse] []
            rfl ((runsGood_cons _ _ _).mpr ⟨⟨by simp, pairwise_reverse_not true v1.2⟩,
              runsGood_nil _⟩) (runsGood_nil _) (Or.inl (by simp))
          exact child.transfer (by perm_count)
      | cons a acc =>
        rw [sched_one]
        have child := ih _ (by simp [schedWeight] at size ⊢; cases d <;> simp at size ⊢ <;> omega)
          (!d) ((x :: xs).reverse :: a :: acc) []
          rfl ((runsGood_cons _ _ _).mpr ⟨⟨by simp, pairwise_reverse_not d v1.2⟩, saved⟩)
          (runsGood_nil _) (Or.inl (by simp))
        exact child.transfer (by perm_count)
    · obtain ⟨v1, v2, -⟩ : _ ∧ _ ∧ _ := by
        simpa only [runsGood_cons] using valid
      obtain ⟨x, xs, rfl⟩ := List.exists_cons_of_ne_nil v1.1
      obtain ⟨y, ys, rfl⟩ := List.exists_cons_of_ne_nil v2.1
      rw [sched_two]
      have merged := two_perm d o (x :: xs) (y :: ys)
      have child := ih _ (by simp [schedWeight] at size ⊢; split at size <;> omega) d []
        (two d o (x :: xs) (y :: ys) :: acc) rfl (runsGood_nil _)
        ((runsGood_cons _ _ _).mpr ⟨⟨ne_nil_of_perm merged (by simp),
          two_sorted d o _ _ v1.2 v2.2⟩, saved⟩) (Or.inr (by simp))
      exact child.transfer (by perm_count using merged)
    · obtain ⟨v1, v2, v3, vrest⟩ : _ ∧ _ ∧ _ ∧ _ := by
        simpa only [runsGood_cons] using valid
      obtain ⟨x, xs, rfl⟩ := List.exists_cons_of_ne_nil v1.1
      obtain ⟨y, ys, rfl⟩ := List.exists_cons_of_ne_nil v2.1
      obtain ⟨z, zs, rfl⟩ := List.exists_cons_of_ne_nil v3.1
      rw [sched_three]
      have merged := three_perm d o (x :: xs) (y :: ys) (z :: zs)
      have child := ih _ (by simp [schedWeight] at size ⊢; split at size <;> omega) d rest
        (three d o (x :: xs) (y :: ys) (z :: zs) :: acc) rfl vrest
        ((runsGood_cons _ _ _).mpr ⟨⟨ne_nil_of_perm merged (by simp),
          three_sorted d o _ _ _ v1.2 v2.2 v3.2⟩, saved⟩) (Or.inr (by simp))
      exact child.transfer (by perm_count using merged)

end Day01.Keysort
