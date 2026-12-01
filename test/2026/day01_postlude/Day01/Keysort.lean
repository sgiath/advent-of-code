module
public import Day01.Keysort.Runs
@[expose] public section

/-! `:lists.keysort(2, entries)` on `{value, key}` tuples with integer keys returns a permutation of
the entries ordered by key. -/

namespace Day01.Keysort
open Lynx

/-! Run building. `start` extends the current run `y :: x :: r` (stored reversed); `pending` also
holds one element `s` that fitted neither end of the run. -/

def start (d : Bool) (x y : Term × Int) (xs r : List (Term × Int)) (runs : List (List (Term × Int))) :
    Except Exception Term :=
  match d with
  | false => Erlang.lists.«keysplit_1/8» (.integer 2) (entry x) (.integer x.2) (entry y) (.integer y.2)
      (enc xs) (enc r) (pack runs)
  | true => Erlang.lists.«keysplit_2/8» (.integer 2) (entry x) (.integer x.2) (entry y) (.integer y.2)
      (enc xs) (enc r) (pack runs)

def pending (d : Bool) (x y : Term × Int) (xs r : List (Term × Int)) (runs : List (List (Term × Int)))
    (s : Term × Int) : Except Exception Term :=
  match d with
  | false => Erlang.lists.«keysplit_1_1/10» (.integer 2) (entry x) (.integer x.2) (entry y)
      (.integer y.2) (.integer s.2) (enc r) (pack runs) (entry s) (enc xs)
  | true => Erlang.lists.«keysplit_2_1/10» (.integer 2) (entry x) (.integer x.2) (entry y)
      (.integer y.2) (.integer s.2) (enc r) (pack runs) (entry s) (enc xs)

theorem start_nil (d : Bool) (x y : Term × Int) (r : List (Term × Int))
    (runs : List (List (Term × Int))) :
    start d x y [] r runs = sched (!d) d ((y :: x :: r) :: runs) [] := by
  cases d <;> simp only [start, sched, oT, Bool.not_false, Bool.not_true, pack_cons, pack_nil, enc_cons,
    enc_nil]
  · rw [Erlang.lists.«keysplit_1/8».eq_def]
  · rw [Erlang.lists.«keysplit_2/8».eq_def]

theorem pending_nil (d : Bool) (x y : Term × Int) (r : List (Term × Int))
    (runs : List (List (Term × Int))) (s : Term × Int) :
    pending d x y [] r runs s = sched (!d) d ([s] :: (y :: x :: r) :: runs) [] := by
  cases d <;> simp only [pending, sched, oT, Bool.not_false, Bool.not_true, pack_cons, pack_nil,
    enc_cons, enc_nil]
  · rw [Erlang.lists.«keysplit_1_1/10».eq_def]
  · rw [Erlang.lists.«keysplit_2_1/10».eq_def]

theorem eq_cons_nil (a b : Term) :
    Erlang.erlang.«==/2» (.cons a b) .nil = .ok (.atom "false") := by
  simp only [Erlang.erlang.«==/2», Term.fuel, Nat.add_one, Term.equal]
  simp [Term.Compare.equalStep]

theorem start_cons (d : Bool) (x y z : Term × Int) (xs r : List (Term × Int))
    (runs : List (List (Term × Int))) :
    start d x y (z :: xs) r runs =
      if sel d y z then start d y z xs (x :: r) runs
      else if sel d x z then start d z y xs (x :: r) runs
      else if r.isEmpty then start d x y xs [z] runs
      else pending d x y xs r runs z := by
  cases d <;> cases r <;> simp only [start, pending, sel]
  all_goals first
    | rw [Erlang.lists.«keysplit_1/8».eq_def]
    | rw [Erlang.lists.«keysplit_2/8».eq_def]
  all_goals by_cases a : y.2 ≤ z.2 <;> by_cases b : x.2 ≤ z.2 <;>
    simp [a, b, element_entry, eq_cons_nil, Int.not_le.symm]

theorem pending_cons (d : Bool) (x y z s : Term × Int) (xs r : List (Term × Int))
    (runs : List (List (Term × Int))) :
    pending d x y (z :: xs) r runs s =
      if sel d y z then pending d y z xs (x :: r) runs s
      else if sel d x z then pending d z y xs (x :: r) runs s
      else if sel d s z then start d s z xs [] ((y :: x :: r) :: runs)
      else start d z s xs [] ((y :: x :: r) :: runs) := by
  cases d <;> simp only [start, pending, sel]
  · rw [Erlang.lists.«keysplit_1_1/10».eq_def]
    by_cases a : y.2 ≤ z.2 <;> by_cases b : x.2 ≤ z.2 <;> by_cases c : s.2 ≤ z.2 <;>
      simp [a, b, c, element_entry]
  · rw [Erlang.lists.«keysplit_2_1/10».eq_def]
    by_cases a : y.2 ≤ z.2 <;> by_cases b : x.2 ≤ z.2 <;> by_cases c : s.2 ≤ z.2 <;>
      simp [a, b, c, element_entry, Int.not_le.symm]


theorem pairwise_prepend (d : Bool) {a b : Term × Int} {tail : List (Term × Int)}
    (first : ord d a b) (rest : (b :: tail).Pairwise (ord d)) : (a :: b :: tail).Pairwise (ord d) := by
  apply List.pairwise_cons.mpr
  refine ⟨?_, rest⟩
  intro item member
  rcases List.mem_cons.mp member with rfl | member
  · exact first
  · exact ord_trans d first ((List.pairwise_cons.mp rest).1 item member)

/-- A selected pair is ordered in the run direction `!d` once prepended to the reversed run. -/
theorem sel_run (d : Bool) (a b : Term × Int) :
    (sel d a b → ord (!d) b a) ∧ (¬ sel d a b → ord (!d) a b) := by
  simpa only [ord_not] using sel_ord d a b

theorem start_finish (d : Bool) (x y : Term × Int) (r : List (Term × Int))
    (runs : List (List (Term × Int))) (sorted : (y :: x :: r).Pairwise (ord (!d)))
    (saved : RunsGood (!d) runs) :
    Good ([x, y] ++ r ++ runs.flatten) (start d x y [] r runs) := by
  rw [start_nil]
  have checked := scheduler d _ (!d) ((y :: x :: r) :: runs) [] rfl
    ((runsGood_cons _ _ _).mpr ⟨⟨by simp, sorted⟩, saved⟩) (runsGood_nil _) (Or.inl (by simp))
  exact checked.transfer (by perm_count)

theorem pending_finish (d : Bool) (x y s : Term × Int) (r : List (Term × Int))
    (runs : List (List (Term × Int))) (sorted : (y :: x :: r).Pairwise (ord (!d)))
    (saved : RunsGood (!d) runs) :
    Good ([s, x, y] ++ r ++ runs.flatten) (pending d x y [] r runs s) := by
  rw [pending_nil]
  have checked := scheduler d _ (!d) ([s] :: (y :: x :: r) :: runs) [] rfl
    ((runsGood_cons _ _ _).mpr ⟨⟨by simp, by simp⟩,
      (runsGood_cons _ _ _).mpr ⟨⟨by simp, sorted⟩, saved⟩⟩) (runsGood_nil _) (Or.inl (by simp))
  exact checked.transfer (by perm_count)

/-- Run building keeps the current run sorted and the completed runs valid. -/
theorem split_model (d : Bool) (n : Nat) (xs : List (Term × Int)) (length : xs.length = n) :
    (∀ x y r runs, (y :: x :: r).Pairwise (ord (!d)) → RunsGood (!d) runs →
      Good ([x, y] ++ xs ++ r ++ runs.flatten) (start d x y xs r runs)) ∧
    (∀ x y r runs s, (y :: x :: r).Pairwise (ord (!d)) → RunsGood (!d) runs →
      Good ([s, x, y] ++ xs ++ r ++ runs.flatten) (pending d x y xs r runs s)) := by
  induction n using Nat.strongRecOn generalizing xs with
  | ind n ih =>
    cases xs with
    | nil =>
      exact ⟨fun x y r runs sorted saved => by simpa using start_finish d x y r runs sorted saved,
        fun x y r runs s sorted saved => by simpa using pending_finish d x y s r runs sorted saved⟩
    | cons z xs =>
      have previous := ih xs.length (by simp at length; omega) xs rfl
      constructor
      · intro x y r runs sorted saved
        rw [start_cons]
        by_cases yz : sel d y z
        · rw [ite_eq_left yz]
          exact (previous.1 y z (x :: r) runs (pairwise_prepend _ ((sel_run d y z).1 yz) sorted)
            saved).transfer (by perm_count)
        · rw [ite_eq_right yz]
          by_cases xz : sel d x z
          · rw [ite_eq_left xz]
            have zx := pairwise_prepend _ ((sel_run d x z).1 xz) (List.pairwise_cons.mp sorted).2
            exact (previous.1 z y (x :: r) runs (pairwise_prepend _ ((sel_run d y z).2 yz) zx)
              saved).transfer (by perm_count)
          · rw [ite_eq_right xz]
            cases r with
            | nil =>
              rw [ite_eq_left (by rfl)]
              have xzSorted : [x, z].Pairwise (ord (!d)) :=
                pairwise_prepend _ ((sel_run d x z).2 xz) (List.pairwise_singleton _ _)
              have yx : ord (!d) y x := (List.pairwise_cons.mp sorted).1 x (by simp)
              exact (previous.1 x y [z] runs (pairwise_prepend _ yx xzSorted) saved).transfer
                (by perm_count)
            | cons a r =>
              rw [ite_eq_right (by simp)]
              exact (previous.2 x y (a :: r) runs z sorted saved).transfer (by perm_count)
      · intro x y r runs s sorted saved
        rw [pending_cons]
        by_cases yz : sel d y z
        · rw [ite_eq_left yz]
          exact (previous.2 y z (x :: r) runs s
            (pairwise_prepend _ ((sel_run d y z).1 yz) sorted) saved).transfer (by perm_count)
        · rw [ite_eq_right yz]
          by_cases xz : sel d x z
          · rw [ite_eq_left xz]
            have zx := pairwise_prepend _ ((sel_run d x z).1 xz) (List.pairwise_cons.mp sorted).2
            exact (previous.2 z y (x :: r) runs s
              (pairwise_prepend _ ((sel_run d y z).2 yz) zx) saved).transfer (by perm_count)
          · rw [ite_eq_right xz]
            have savedRun := (runsGood_cons (!d) _ runs).mpr ⟨⟨by simp, sorted⟩, saved⟩
            by_cases sz : sel d s z
            · rw [ite_eq_left sz]
              exact (previous.1 s z [] ((y :: x :: r) :: runs)
                (pairwise_prepend _ ((sel_run d s z).1 sz) (List.pairwise_singleton _ _))
                savedRun).transfer (by perm_count)
            · rw [ite_eq_right sz]
              exact (previous.1 z s [] ((y :: x :: r) :: runs)
                (pairwise_prepend _ ((sel_run d s z).2 sz) (List.pairwise_singleton _ _))
                savedRun).transfer (by perm_count)


/-! `keysort_1/5` collects a prefix of equal keys before choosing a run direction. -/

def initial (x : Term × Int) (xs r : List (Term × Int)) : Except Exception Term :=
  Erlang.lists.«keysort_1/5» (.integer 2) (entry x) (.integer x.2) (enc xs) (enc r)

theorem reverse1_enc (r : List (Term × Int)) : Erlang.lists.«reverse/1» (enc r) = .ok (enc r.reverse) := by
  match r with
  | [] => rfl
  | [a] => rfl
  | [a, b] => rfl
  | a :: b :: c :: r =>
    have e := reverse_enc (c :: r) [b, a]
    simp only [enc_cons, enc_nil] at e
    simp [Erlang.lists.«reverse/1», e]

theorem initial_nil (x : Term × Int) (r : List (Term × Int)) :
    initial x [] r = .ok (enc (r.reverse ++ [x])) := by
  have e := reverse_enc r [x]
  simp only [enc_cons, enc_nil] at e
  simp only [initial]
  rw [Erlang.lists.«keysort_1/5».eq_def]
  simpa using e

theorem initial_cons (x y : Term × Int) (xs r : List (Term × Int)) :
    initial x (y :: xs) r =
      if x.2 < y.2 then start false x y xs r []
      else if y.2 < x.2 then start true x y xs [] [r.reverse]
      else initial y xs (x :: r) := by
  simp only [initial, start]
  rw [Erlang.lists.«keysort_1/5».eq_def]
  by_cases a : x.2 < y.2 <;> by_cases b : y.2 < x.2 <;>
    simp [a, b, element_entry, reverse1_enc]

theorem initial_model (n : Nat) (xs : List (Term × Int)) (length : xs.length = n) :
    ∀ x r, r ≠ [] → (x :: r).Pairwise (ord true) → Good ((x :: xs) ++ r) (initial x xs r) := by
  induction n using Nat.strongRecOn generalizing xs with
  | ind n ih =>
    intro x r nonempty sorted
    cases xs with
    | nil =>
      refine ⟨r.reverse ++ [x], initial_nil x r, by perm_count, ?_⟩
      simpa using pairwise_reverse_not true sorted
    | cons y xs =>
      rw [initial_cons]
      by_cases lt : x.2 < y.2
      · rw [ite_eq_left lt]
        have runSorted := pairwise_prepend (d := true) (a := y) (by simp only [ord]; omega) sorted
        exact ((split_model false _ xs rfl).1 x y r [] runSorted (runsGood_nil _)).transfer
          (by perm_count)
      · rw [ite_eq_right lt]
        by_cases gt : y.2 < x.2
        · rw [ite_eq_left gt]
          have runSorted : [y, x].Pairwise (ord false) :=
            pairwise_prepend (d := false) (by simp only [ord]; omega) (List.pairwise_singleton _ _)
          have saved := (runsGood_cons false r.reverse []).mpr
            ⟨⟨by simpa using nonempty, pairwise_reverse_not true (List.pairwise_cons.mp sorted).2⟩,
              runsGood_nil _⟩
          exact ((split_model true _ xs rfl).1 x y [] [r.reverse] runSorted saved).transfer
            (by perm_count)
        · rw [ite_eq_right gt]
          have prefixSorted := pairwise_prepend (d := true) (a := y) (by simp only [ord]; omega) sorted
          exact (ih xs.length (by simp at length; omega) xs rfl y (x :: r) (by simp)
            prefixSorted).transfer (by perm_count)

/-! The entry clauses of `keysort/2`. -/

theorem and_true_true : Erlang.erlang.«and/2» (.atom "true") (.atom "true") = .ok (.atom "true") := rfl

theorem keysort_short (x y z : Term × Int) :
    Good [x, y, z] (Erlang.lists.«keysort/2» (.integer 2) (enc [x, y, z])) := by
  rw [Erlang.lists.«keysort/2».eq_def]
  by_cases xy : x.2 ≤ y.2 <;> by_cases yz : y.2 ≤ z.2 <;> by_cases xz : x.2 ≤ z.2 <;>
    simp [xy, yz, xz, element_entry, and_true_true]
  all_goals first
    | (exfalso; omega)
    | exact ⟨[x, y, z], by simp, by perm_count, by simp [ord]; omega⟩
    | exact ⟨[x, z, y], by simp, by perm_count, by simp [ord]; omega⟩
    | exact ⟨[z, x, y], by simp, by perm_count, by simp [ord]; omega⟩
    | exact ⟨[y, x, z], by simp, by perm_count, by simp [ord]; omega⟩
    | exact ⟨[y, z, x], by simp, by perm_count, by simp [ord]; omega⟩
    | exact ⟨[z, y, x], by simp, by perm_count, by simp [ord]; omega⟩


theorem keysort_many (x y z w : Term × Int) (xs : List (Term × Int)) :
    Good (x :: y :: z :: w :: xs)
      (Erlang.lists.«keysort/2» (.integer 2) (enc (x :: y :: z :: w :: xs))) := by
  have ascending := (split_model false _ (z :: w :: xs) rfl).1 x y [] []
  have descending := (split_model true _ (z :: w :: xs) rfl).1 x y [] []
  have equal := initial_model _ (z :: w :: xs) rfl y [x] (by simp)
  simp only [start, initial, enc_cons, enc_nil, pack_nil] at ascending descending equal
  rw [Erlang.lists.«keysort/2».eq_def]
  by_cases xy : x.2 ≤ y.2
  · simp [xy, element_entry, and_true_true]
    -- `x == y` only chooses between two equally valid run builders.
    have same : Erlang.erlang.«==/2» (entry x) (entry y) = .ok (.atom "true") ∨
        Erlang.erlang.«==/2» (entry x) (entry y) = .ok (.atom "false") := by
      unfold Erlang.erlang.«==/2»; split <;> simp
    rcases same with same | same <;> rw [same] <;> simp
    · exact (equal (by simp [ord]; omega)).transfer (by perm_count)
    · simpa using ascending (by simp [ord]; omega) (runsGood_nil _)
  · simp [xy, element_entry, and_true_true]
    simpa using descending (by simp [ord]; omega) (runsGood_nil _)

theorem keysort_good (pairs : List (Term × Int)) :
    Good pairs (Erlang.lists.«keysort/2» (.integer 2) (enc pairs)) := by
  match pairs with
  | [] =>
    refine ⟨[], ?_, by simp, by simp⟩
    rw [Erlang.lists.«keysort/2».eq_def]
    simp [and_true_true]
  | [x] =>
    refine ⟨[x], ?_, by simp, by simp⟩
    rw [Erlang.lists.«keysort/2».eq_def]
    simp [and_true_true]
  | [x, y] =>
    rw [Erlang.lists.«keysort/2».eq_def]
    by_cases xy : x.2 ≤ y.2 <;> simp [xy, element_entry, and_true_true]
    · exact ⟨[x, y], by simp, by perm_count, by simp [ord]; omega⟩
    · exact ⟨[y, x], by simp, by perm_count, by simp [ord]; omega⟩
  | [x, y, z] => exact keysort_short x y z
  | x :: y :: z :: w :: xs => exact keysort_many x y z w xs

theorem keysort_entries (pairs : List (Term × Int)) :
    ∃ sorted : List (Term × Int),
      Erlang.lists.«keysort/2» (.integer 2) (Term.list (pairs.map entry)) =
        .ok (Term.list (sorted.map entry)) ∧
      sorted.Perm pairs ∧ sorted.Pairwise (fun a b => a.2 ≤ b.2) := by
  obtain ⟨sorted, returned, permutation, ordered⟩ := keysort_good pairs
  exact ⟨sorted, returned, permutation, ordered⟩

end Day01.Keysort
