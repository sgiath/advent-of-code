module
public import Erlang.lists
@[expose] public section

/-! Models of the merges of `:lists.keysort/2` on `{value, key}` tuples with integer keys: the
two-way and three-way merges produce `List.merge` results into a reversed accumulator. -/

namespace Day01.Keysort
open Lynx

/-- A `{value, key}` tuple with an integer key, as `:lists.keysort(2, _)` sees it. -/
def entry (pair : Term × Int) : Term := .tuple #[pair.1, .integer pair.2]

def enc (xs : List (Term × Int)) : Term := Term.list (xs.map entry)

@[simp] theorem enc_nil : enc [] = .nil := rfl
@[simp] theorem enc_cons (x : Term × Int) (xs : List (Term × Int)) :
    enc (x :: xs) = .cons (entry x) (enc xs) := rfl

theorem element_entry (p : Term × Int) :
    Erlang.erlang.«element/2» (.integer 2) (entry p) = .ok (.integer p.2) := rfl

theorem reverse_list (xs ys : List Term) :
    Erlang.lists.«reverse/2» (Term.list xs) (Term.list ys) = .ok (Term.list (xs.reverse ++ ys)) := by
  induction xs generalizing ys with
  | nil => rfl
  | cons x xs ih => simpa [Erlang.lists.«reverse/2»] using ih (x :: ys)

theorem reverse_enc (xs ys : List (Term × Int)) :
    Erlang.lists.«reverse/2» (enc xs) (enc ys) = .ok (enc (xs.reverse ++ ys)) := by
  simpa [enc, List.map_reverse] using reverse_list (xs.map entry) (ys.map entry)

def sel (d : Bool) (a b : Term × Int) : Bool :=
  match d with
  | false => decide (a.2 ≤ b.2)
  | true => !decide (a.2 ≤ b.2)

def first (d : Bool) (xs : List (Term × Int)) (h : Term × Int) (ys acc : List (Term × Int)) :
    Except Exception Term :=
  match d with
  | false => Erlang.lists.«keymerge2_1/6» (.integer 2) (enc xs) (.integer h.2) (entry h) (enc ys) (enc acc)
  | true => Erlang.lists.«rkeymerge2_1/6» (.integer 2) (enc xs) (.integer h.2) (entry h) (enc ys) (enc acc)

def second (d : Bool) (xs : List (Term × Int)) (prev : Term × Int) (ys acc : List (Term × Int))
    (h : Term × Int) : Except Exception Term :=
  match d with
  | false => Erlang.lists.«keymerge2_2/7» (.integer 2) (enc xs) (.integer h.2) (entry prev) (enc ys) (enc acc) (entry h)
  | true => Erlang.lists.«rkeymerge2_2/7» (.integer 2) (.integer h.2) (enc xs) (entry prev) (enc ys) (enc acc) (entry h)

theorem first_nil (d : Bool) (h : Term × Int) (ys acc : List (Term × Int)) :
    first d [] h ys acc = .ok (enc ((h :: ys).reverse ++ acc)) := by
  cases d <;> simp only [first]
  · rw [Erlang.lists.«keymerge2_1/6».eq_def]; simpa using reverse_enc ys (h :: acc)
  · rw [Erlang.lists.«rkeymerge2_1/6».eq_def]; simpa using reverse_enc ys (h :: acc)

theorem second_nil (d : Bool) (xs : List (Term × Int)) (prev h : Term × Int) (acc : List (Term × Int)) :
    second d xs prev [] acc h = .ok (enc ((h :: xs).reverse ++ prev :: acc)) := by
  cases d <;> simp only [second]
  · rw [Erlang.lists.«keymerge2_2/7».eq_def]; simpa using reverse_enc xs (h :: prev :: acc)
  · rw [Erlang.lists.«rkeymerge2_2/7».eq_def]; simpa using reverse_enc xs (h :: prev :: acc)

theorem first_cons (d : Bool) (x h : Term × Int) (xs ys acc : List (Term × Int)) :
    first d (x :: xs) h ys acc =
      if sel d x h then first d xs h ys (x :: acc) else second d xs h ys acc x := by
  cases d <;> simp only [first, second, sel]
  · rw [Erlang.lists.«keymerge2_1/6».eq_def]
    by_cases c : x.2 ≤ h.2 <;> simp [c, element_entry]
  · rw [Erlang.lists.«rkeymerge2_1/6».eq_def]
    by_cases c : x.2 ≤ h.2 <;> simp [c, element_entry]

theorem second_cons (d : Bool) (prev h y : Term × Int) (xs ys acc : List (Term × Int)) :
    second d xs prev (y :: ys) acc h =
      if sel d h y then first d xs y ys (h :: prev :: acc) else second d xs y ys (prev :: acc) h := by
  cases d <;> simp only [first, second, sel]
  · rw [Erlang.lists.«keymerge2_2/7».eq_def]
    by_cases c : h.2 ≤ y.2 <;> simp [c, element_entry]
  · rw [Erlang.lists.«rkeymerge2_2/7».eq_def]
    by_cases c : h.2 ≤ y.2 <;> simp [c, element_entry]


theorem merge2_model (d : Bool) (n : Nat) (xs ys : List (Term × Int))
    (length : xs.length + ys.length = n) :
    (∀ h acc, first d xs h ys acc =
      .ok (enc ((List.merge xs (h :: ys) (sel d)).reverse ++ acc))) ∧
    (∀ prev h acc, second d xs prev ys acc h =
      .ok (enc ((List.merge (h :: xs) ys (sel d)).reverse ++ prev :: acc))) := by
  induction n using Nat.strongRecOn generalizing xs ys with
  | ind n ih =>
    constructor
    · intro h acc
      cases xs with
      | nil => simpa using first_nil d h ys acc
      | cons x xs =>
        have smaller : xs.length + ys.length < n := by simp at length; omega
        rw [first_cons]
        by_cases choice : sel d x h
        · simpa [choice, List.cons_merge_cons, List.reverse_cons, List.append_assoc] using
            (ih _ smaller xs ys rfl).1 h (x :: acc)
        · simpa [choice, List.cons_merge_cons, List.reverse_cons, List.append_assoc] using
            (ih _ smaller xs ys rfl).2 h x acc
    · intro prev h acc
      cases ys with
      | nil => simpa using second_nil d xs prev h acc
      | cons y ys =>
        have smaller : xs.length + ys.length < n := by simp at length; omega
        rw [second_cons]
        by_cases choice : sel d h y
        · simpa [choice, List.cons_merge_cons, List.reverse_cons, List.append_assoc] using
            (ih _ smaller xs ys rfl).1 y (h :: prev :: acc)
        · simpa [choice, List.cons_merge_cons, List.reverse_cons, List.append_assoc] using
            (ih _ smaller xs ys rfl).2 y h (prev :: acc)

/-! Three-way merges. `D` is a pass-through argument of the OTP code with no effect. -/

def f1 (d : Bool) (xs acc : List (Term × Int)) (D : Term) (h2 : Term × Int) (ys : List (Term × Int))
    (h3 : Term × Int) (zs : List (Term × Int)) : Except Exception Term :=
  match d with
  | false => Erlang.lists.«keymerge3_1/10» (.integer 2) (enc xs) (enc acc) D (.integer h2.2) (entry h2)
      (enc ys) (.integer h3.2) (entry h3) (enc zs)
  | true => Erlang.lists.«rkeymerge3_1/10» (.integer 2) (enc xs) (enc acc) D (.integer h2.2) (entry h2)
      (enc ys) (.integer h3.2) (entry h3) (enc zs)

def f2 (d : Bool) (xs : List (Term × Int)) (h1 : Term × Int) (acc : List (Term × Int)) (D : Term)
    (ys : List (Term × Int)) (h3 : Term × Int) (zs : List (Term × Int)) : Except Exception Term :=
  match d with
  | false => Erlang.lists.«keymerge3_2/10» (.integer 2) (.integer h1.2) (entry h1) (enc xs) (enc ys)
      (enc acc) D (.integer h3.2) (entry h3) (enc zs)
  | true => Erlang.lists.«rkeymerge3_2/10» (.integer 2) (.integer h1.2) (entry h1) (enc xs) (enc ys)
      (enc acc) D (.integer h3.2) (entry h3) (enc zs)

def f12 (d : Bool) (xs : List (Term × Int)) (h1 h2 : Term × Int) (ys acc zs : List (Term × Int)) :
    Except Exception Term :=
  match d with
  | false => Erlang.lists.«keymerge3_12_3/9» (.integer 2) (.integer h1.2) (entry h1) (enc xs)
      (.integer h2.2) (entry h2) (enc ys) (enc zs) (enc acc)
  | true => Erlang.lists.«rkeymerge3_21_3/9» (.integer 2) (.integer h1.2) (entry h1) (enc xs)
      (.integer h2.2) (entry h2) (enc ys) (enc zs) (enc acc)

def f21 (d : Bool) (xs : List (Term × Int)) (h1 h2 : Term × Int) (ys acc zs : List (Term × Int)) :
    Except Exception Term :=
  match d with
  | false => Erlang.lists.«keymerge3_21_3/9» (.integer 2) (.integer h1.2) (entry h1) (enc xs)
      (.integer h2.2) (entry h2) (enc ys) (enc zs) (enc acc)
  | true => Erlang.lists.«rkeymerge3_12_3/9» (.integer 2) (.integer h1.2) (entry h1) (enc xs)
      (.integer h2.2) (entry h2) (enc ys) (enc zs) (enc acc)

theorem f1_nil (d : Bool) (acc : List (Term × Int)) (D : Term) (h2 h3 : Term × Int)
    (ys zs : List (Term × Int)) :
    f1 d [] acc D h2 ys h3 zs =
      if sel d h2 h3 then first d ys h3 zs (h2 :: acc) else second d ys h3 zs acc h2 := by
  cases d <;> simp only [f1, first, second, sel]
  · rw [Erlang.lists.«keymerge3_1/10».eq_def]
    by_cases c : h2.2 ≤ h3.2 <;> simp [c]
  · rw [Erlang.lists.«rkeymerge3_1/10».eq_def]
    by_cases c : h2.2 ≤ h3.2 <;> simp [c]

theorem f2_nil (d : Bool) (xs : List (Term × Int)) (h1 : Term × Int) (acc : List (Term × Int))
    (D : Term) (h3 : Term × Int) (zs : List (Term × Int)) :
    f2 d xs h1 acc D [] h3 zs =
      if sel d h1 h3 then first d xs h3 zs (h1 :: acc) else second d xs h3 zs acc h1 := by
  cases d <;> simp only [f2, first, second, sel]
  · rw [Erlang.lists.«keymerge3_2/10».eq_def]
    by_cases c : h1.2 ≤ h3.2 <;> simp [c]
  · rw [Erlang.lists.«rkeymerge3_2/10».eq_def]
    by_cases c : h1.2 ≤ h3.2 <;> simp [c]

theorem f12_nil (d : Bool) (xs : List (Term × Int)) (h1 h2 : Term × Int) (ys acc : List (Term × Int)) :
    f12 d xs h1 h2 ys acc [] = first d xs h2 ys (h1 :: acc) := by
  cases d <;> simp only [f12, first]
  · rw [Erlang.lists.«keymerge3_12_3/9».eq_def]; rfl
  · rw [Erlang.lists.«rkeymerge3_21_3/9».eq_def]; rfl

theorem f21_nil (d : Bool) (xs : List (Term × Int)) (h1 h2 : Term × Int) (ys acc : List (Term × Int)) :
    f21 d xs h1 h2 ys acc [] = second d xs h2 ys acc h1 := by
  cases d <;> simp only [f21, second]
  · rw [Erlang.lists.«keymerge3_21_3/9».eq_def]; rfl
  · rw [Erlang.lists.«rkeymerge3_12_3/9».eq_def]; rfl

theorem f1_cons (d : Bool) (x : Term × Int) (xs acc : List (Term × Int)) (D : Term) (h2 : Term × Int)
    (ys : List (Term × Int)) (h3 : Term × Int) (zs : List (Term × Int)) :
    f1 d (x :: xs) acc D h2 ys h3 zs =
      if sel d x h2 then
        if sel d x h3 then f1 d xs (x :: acc) D h2 ys h3 zs else f12 d xs x h2 ys (h3 :: acc) zs
      else
        if sel d h2 h3 then f2 d xs x (h2 :: acc) (enc ys) ys h3 zs
        else f21 d xs x h2 ys (h3 :: acc) zs := by
  cases d <;> simp only [f1, f2, f12, f21, sel]
  · rw [Erlang.lists.«keymerge3_1/10».eq_def]
    by_cases a : x.2 ≤ h2.2 <;> by_cases b : x.2 ≤ h3.2 <;> by_cases c : h2.2 ≤ h3.2 <;>
      simp [a, b, c, element_entry]
  · rw [Erlang.lists.«rkeymerge3_1/10».eq_def]
    by_cases a : x.2 ≤ h2.2 <;> by_cases b : x.2 ≤ h3.2 <;> by_cases c : h2.2 ≤ h3.2 <;>
      simp [a, b, c, element_entry]

theorem f2_cons (d : Bool) (xs : List (Term × Int)) (h1 : Term × Int) (acc : List (Term × Int))
    (D : Term) (h2 : Term × Int) (ys : List (Term × Int)) (h3 : Term × Int) (zs : List (Term × Int)) :
    f2 d xs h1 acc D (h2 :: ys) h3 zs =
      if sel d h1 h2 then
        if sel d h1 h3 then f1 d xs (h1 :: acc) (enc xs) h2 ys h3 zs
        else f12 d xs h1 h2 ys (h3 :: acc) zs
      else
        if sel d h2 h3 then f2 d xs h1 (h2 :: acc) D ys h3 zs
        else f21 d xs h1 h2 ys (h3 :: acc) zs := by
  cases d <;> simp only [f1, f2, f12, f21, sel]
  · rw [Erlang.lists.«keymerge3_2/10».eq_def]
    by_cases a : h1.2 ≤ h2.2 <;> by_cases b : h1.2 ≤ h3.2 <;> by_cases c : h2.2 ≤ h3.2 <;>
      simp [a, b, c, element_entry]
  · rw [Erlang.lists.«rkeymerge3_2/10».eq_def]
    by_cases a : h1.2 ≤ h2.2 <;> by_cases b : h1.2 ≤ h3.2 <;> by_cases c : h2.2 ≤ h3.2 <;>
      simp [a, b, c, element_entry]

theorem f12_cons (d : Bool) (xs : List (Term × Int)) (h1 h2 : Term × Int) (ys acc : List (Term × Int))
    (h3 : Term × Int) (zs : List (Term × Int)) :
    f12 d xs h1 h2 ys acc (h3 :: zs) =
      if sel d h1 h3 then f1 d xs (h1 :: acc) (enc xs) h2 ys h3 zs
      else f12 d xs h1 h2 ys (h3 :: acc) zs := by
  cases d <;> simp only [f1, f12, sel]
  · rw [Erlang.lists.«keymerge3_12_3/9».eq_def]
    by_cases c : h1.2 ≤ h3.2 <;> simp [c, element_entry]
  · rw [Erlang.lists.«rkeymerge3_21_3/9».eq_def]
    by_cases c : h1.2 ≤ h3.2 <;> simp [c, element_entry]

theorem f21_cons (d : Bool) (xs : List (Term × Int)) (h1 h2 : Term × Int) (ys acc : List (Term × Int))
    (h3 : Term × Int) (zs : List (Term × Int)) :
    f21 d xs h1 h2 ys acc (h3 :: zs) =
      if sel d h2 h3 then f2 d xs h1 (h2 :: acc) (enc ys) ys h3 zs
      else f21 d xs h1 h2 ys (h3 :: acc) zs := by
  cases d <;> simp only [f2, f21, sel]
  · rw [Erlang.lists.«keymerge3_21_3/9».eq_def]
    by_cases c : h2.2 ≤ h3.2 <;> simp [c, element_entry]
  · rw [Erlang.lists.«rkeymerge3_12_3/9».eq_def]
    by_cases c : h2.2 ≤ h3.2 <;> simp [c, element_entry]


def merged (d : Bool) (xs ys zs : List (Term × Int)) : List (Term × Int) :=
  List.merge (List.merge xs ys (sel d)) zs (sel d)

/-- The four cached-head transitions shared by `f1` and `f2`. -/
theorem four_way (d : Bool) (x h2 h3 : Term × Int) (xs ys zs acc : List (Term × Int))
    (A B C E : Except Exception Term)
    (hA : A = .ok (enc ((merged d xs (h2 :: ys) (h3 :: zs)).reverse ++ x :: acc)))
    (hB : sel d x h2 → B = .ok (enc ((merged d (x :: xs) (h2 :: ys) zs).reverse ++ h3 :: acc)))
    (hC : C = .ok (enc ((merged d (x :: xs) ys (h3 :: zs)).reverse ++ h2 :: acc)))
    (hE : ¬ sel d x h2 → E = .ok (enc ((merged d (x :: xs) (h2 :: ys) zs).reverse ++ h3 :: acc))) :
    (if sel d x h2 then (if sel d x h3 then A else B) else (if sel d h2 h3 then C else E)) =
      .ok (enc ((merged d (x :: xs) (h2 :: ys) (h3 :: zs)).reverse ++ acc)) := by
  by_cases xy : sel d x h2 <;> by_cases xz : sel d x h3 <;> by_cases yz : sel d h2 h3 <;>
    simp only [xy, xz, yz, ite_true, ite_false, Bool.false_eq_true, true_implies] at hB hE ⊢
  all_goals first | rw [hA] | rw [hB] | rw [hC] | rw [hE]
  all_goals simp [merged, xy, xz, yz, List.reverse_cons, List.append_assoc]


theorem three_model (d : Bool) (n : Nat) :
    (∀ xs ys zs : List (Term × Int), xs.length + ys.length + zs.length = n → ∀ acc D h2 h3,
      f1 d xs acc D h2 ys h3 zs =
        .ok (enc ((merged d xs (h2 :: ys) (h3 :: zs)).reverse ++ acc))) ∧
    (∀ xs ys zs : List (Term × Int), xs.length + ys.length + zs.length = n → ∀ h1 acc D h3,
      f2 d xs h1 acc D ys h3 zs =
        .ok (enc ((merged d (h1 :: xs) ys (h3 :: zs)).reverse ++ acc))) ∧
    (∀ xs ys zs : List (Term × Int), xs.length + ys.length + zs.length = n → ∀ h1 h2 acc,
      sel d h1 h2 → f12 d xs h1 h2 ys acc zs =
        .ok (enc ((merged d (h1 :: xs) (h2 :: ys) zs).reverse ++ acc))) ∧
    (∀ xs ys zs : List (Term × Int), xs.length + ys.length + zs.length = n → ∀ h1 h2 acc,
      ¬ sel d h1 h2 → f21 d xs h1 h2 ys acc zs =
        .ok (enc ((merged d (h1 :: xs) (h2 :: ys) zs).reverse ++ acc))) := by
  induction n using Nat.strongRecOn with
  | ind n ih =>
    -- Both lists of the two-way tail merge are already reflected in `merged`.
    have tail1 (ys zs : List (Term × Int)) (h2 h3 : Term × Int) (acc : List (Term × Int))
        (choice : sel d h2 h3) :
        first d ys h3 zs (h2 :: acc) =
          .ok (enc ((merged d [] (h2 :: ys) (h3 :: zs)).reverse ++ acc)) := by
      simpa [merged, List.cons_merge_cons, choice, List.reverse_cons, List.append_assoc] using
        (merge2_model d _ ys zs rfl).1 h3 (h2 :: acc)
    have tail2 (ys zs : List (Term × Int)) (h2 h3 : Term × Int) (acc : List (Term × Int))
        (choice : ¬ sel d h2 h3) :
        second d ys h3 zs acc h2 =
          .ok (enc ((merged d [] (h2 :: ys) (h3 :: zs)).reverse ++ acc)) := by
      simpa [merged, List.cons_merge_cons, choice, List.reverse_cons, List.append_assoc] using
        (merge2_model d _ ys zs rfl).2 h3 h2 acc
    have nilCase (ys zs : List (Term × Int)) (h2 h3 : Term × Int) (acc : List (Term × Int)) :
        (if sel d h2 h3 then first d ys h3 zs (h2 :: acc) else second d ys h3 zs acc h2) =
          .ok (enc ((merged d [] (h2 :: ys) (h3 :: zs)).reverse ++ acc)) := by
      by_cases choice : sel d h2 h3
      · rw [ite_eq_left choice]; exact tail1 ys zs h2 h3 acc choice
      · rw [ite_eq_right choice]; exact tail2 ys zs h2 h3 acc choice
    have step (x h2 h3 : Term × Int) (xs ys zs acc : List (Term × Int))
        (length : xs.length + ys.length + zs.length < n) (D D' : Term) :
        (if sel d x h2 then
          (if sel d x h3 then f1 d xs (x :: acc) D h2 ys h3 zs else f12 d xs x h2 ys (h3 :: acc) zs)
        else
          (if sel d h2 h3 then f2 d xs x (h2 :: acc) D' ys h3 zs
          else f21 d xs x h2 ys (h3 :: acc) zs)) =
          .ok (enc ((merged d (x :: xs) (h2 :: ys) (h3 :: zs)).reverse ++ acc)) := by
      have previous := ih _ length
      apply four_way
      · exact previous.1 xs ys zs rfl (x :: acc) D h2 h3
      · exact fun choice => previous.2.2.1 xs ys zs rfl x h2 (h3 :: acc) choice
      · exact previous.2.1 xs ys zs rfl x (h2 :: acc) D' h3
      · exact fun choice => previous.2.2.2 xs ys zs rfl x h2 (h3 :: acc) choice
    refine ⟨?_, ?_, ?_, ?_⟩
    · intro xs ys zs length acc D h2 h3
      cases xs with
      | nil => rw [f1_nil]; exact nilCase ys zs h2 h3 acc
      | cons x xs =>
        rw [f1_cons]
        exact step x h2 h3 xs ys zs acc (by simp at length; omega) D (enc ys)
    · intro xs ys zs length h1 acc D h3
      cases ys with
      | nil =>
        rw [f2_nil]
        have := nilCase xs zs h1 h3 acc
        simpa [merged] using this
      | cons h2 ys =>
        rw [f2_cons]
        exact step h1 h2 h3 xs ys zs acc (by simp at length; omega) (enc xs) D
    · intro xs ys zs length h1 h2 acc selected
      cases zs with
      | nil =>
        rw [f12_nil]
        simpa [merged, List.cons_merge_cons, selected, List.reverse_cons, List.append_assoc] using
          (merge2_model d _ xs ys rfl).1 h2 (h1 :: acc)
      | cons h3 zs =>
        have previous := ih (xs.length + ys.length + zs.length) (by simp at length; omega)
        rw [f12_cons]
        by_cases choice : sel d h1 h3
        · rw [ite_eq_left choice]
          simpa [merged, List.cons_merge_cons, selected, choice, List.reverse_cons,
            List.append_assoc] using previous.1 xs ys zs rfl (h1 :: acc) (enc xs) h2 h3
        · rw [ite_eq_right choice]
          simpa [merged, List.cons_merge_cons, selected, choice, List.reverse_cons,
            List.append_assoc] using previous.2.2.1 xs ys zs rfl h1 h2 (h3 :: acc) selected
    · intro xs ys zs length h1 h2 acc selected
      cases zs with
      | nil =>
        rw [f21_nil]
        simpa [merged, List.cons_merge_cons, selected, List.reverse_cons, List.append_assoc] using
          (merge2_model d _ xs ys rfl).2 h2 h1 acc
      | cons h3 zs =>
        have previous := ih (xs.length + ys.length + zs.length) (by simp at length; omega)
        rw [f21_cons]
        by_cases choice : sel d h2 h3
        · rw [ite_eq_left choice]
          simpa [merged, List.cons_merge_cons, selected, choice, List.reverse_cons,
            List.append_assoc] using previous.2.1 xs ys zs rfl h1 (h2 :: acc) (enc ys) h3
        · rw [ite_eq_right choice]
          simpa [merged, List.cons_merge_cons, selected, choice, List.reverse_cons,
            List.append_assoc] using previous.2.2.2 xs ys zs rfl h1 h2 (h3 :: acc) selected

end Day01.Keysort
