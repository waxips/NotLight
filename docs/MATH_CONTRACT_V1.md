# NotLight Math Contract v1

## Purpose and scope

Math Contract v1 is the canonical semantic boundary for school-level mathematics inside NotLight. It is designed around **Player 1** and the complete secondary-school mathematics range relevant to the Ukrainian curriculum, with Russian and Belarusian school mathematics as neighboring compatible scope. It is not intended to become an unrestricted computer-algebra language or to promise arbitrary university mathematics.

The practical curriculum target includes the families that occur across the school course and NMT/ZNO-oriented preparation: numbers and expressions; equations, inequalities and their systems; functions; powers, roots, logarithms and trigonometry; elementary combinatorics/probability/statistics calculations; and formulas used in planimetry/stereometry. School-level "beginnings of analysis" can be added as explicit typed capabilities when NotLight reaches that stage; they must not appear accidentally merely because SymPy can do them.

The contract belongs to NotLight, not to Python or SymPy. LaTeX is a presentation, SymPy is the first computation provider, and Python is the first runtime substrate. None of them is the durable data language of Formula.

This version deliberately separates two ideas:

1. **School-math semantic scope** — the data model must not be architecturally limited to a single linear equation.
2. **Current executable compute pass** — only operations that have explicit, tested semantics are exposed. Unsupported shapes fail closed instead of invoking a broad CAS guess.

## Formula model

A Formula may contain two independent layers:

- `source_latex`: always the renderable presentation source;
- `math`: optional Math Contract v1 semantic data.

A Formula without `math` remains a valid Formula and can be rendered/edited. Compute Actions are available only when the semantic document satisfies their preconditions. Arbitrary LaTeX is therefore not silently guessed into executable mathematics.

For compatibility with formulas created before Math Contract v1, the interaction layer may **derive semantic data on demand** from `source_latex` when the source is unambiguously accepted by either the strict plain-school parser or the bounded school-LaTeX adapter. This includes ordinary input such as `x + 2 = 10` and common Formula/OCR LaTeX such as `x^{2} + 3x - 10 = 0` or `-4x + \left(-4\right) \cdot 2 = -20`. This is a transient compatibility hydration: it does not mutate Board persistence merely because the Formula was selected. New/edited recognized formulas persist their semantic `math` document normally.

## Document

Canonical document shape:

```json
{
  "schema": "notlight.math",
  "version": 1,
  "domain": "real",
  "expressions": [
    { "type": "..." }
  ],
  "symbols": ["x"]
}
```

`symbols` is derived metadata. Consumers must derive/validate symbols from the AST rather than trusting caller-supplied symbol lists.

The document contains **1..16 semantic expressions**. Multiple relations are a first-class representation for school systems, for example two equations in two unknowns or a one-variable system of inequalities. The current domain is real numbers because that matches the default school-math use case and prevents accidental expansion into complex-analysis semantics.

## AST vocabulary

The bounded v1 language contains:

- `number` — canonical decimal/integer literal (`.` is the stored decimal separator even when the UI accepts `,`);
- `symbol` — a safe symbolic identifier;
- `constant` — `pi`, `e`;
- `add` — two or more terms;
- `mul` — two or more factors;
- `div` — numerator/denominator;
- `pow` — ordinary exponentiation;
- `root` — a first-class **real n-th root** with an explicit integer degree `2..64`; this keeps school radical semantics distinct from provider-specific complex power branches;
- `neg` — unary minus;
- `function` — allow-listed known school-math function with validated arity;
- `call` — bounded named school function application (`f(x)`, `g(x)`, `h(x)`), distinct from multiplication and from known built-ins;
- `relation` — `eq`, `lt`, `le`, `gt`, `ge`, `ne`;
- `logic` — bounded `and` / `or`, primarily for structured inequality/system results.

Allow-listed function vocabulary currently contains:

- elementary functions: `sqrt`/legacy `root` (accepted for backward compatibility), `abs`, `sign`, `exp`; new parser output uses the first-class `root` node for radicals;
- trigonometry: `sin`, `cos`, `tan`, `cot`, `sec`, `csc`, `asin`, `acos`, `atan`, `acot`;
- logarithms: `ln`, `lg`, `log` (`log(value, base)` is represented with two arguments);
- school combinatorics/numeric helpers: `factorial`, `binomial`, `min`, `max`.

The contract is bounded by node count, depth, expression count, symbol length, number-literal length and function arity. Runtime/provider layers may add stricter transport/time/output bounds, but may not silently widen the semantic language while claiming protocol v1.

## Plain-school-math input

The existing Formula editor remains a normal LaTeX editor, but its strict plain-math path can create semantic Math Contract data. Current conveniences include:

- implicit multiplication (`2x`, `2(x+1)`);
- textbook one-argument function notation such as `sin x`, `sin 2x`, `sqrt x`;
- bounded named function calls `f(x)`, `g(x)`, `h(x)` as typed `call` nodes rather than accidental products;
- Unicode school operators (`×`, `·`, `÷`, `≤`, `≥`, `≠`), Greek symbols and superscript digits; Unicode radical glyphs `√`, `∛`, `∜` and common clipboard spellings `²√`, `³√`, `⁴√`;
- absolute-value bars (`|2x-3|`), percentage suffixes and `∧` / `∨` relation logic;
- `:` as division;
- decimal comma canonicalization (`1,5` -> semantic `1.5`);
- multiline relations, which naturally create a system document;
- chained school inequalities (`1 < x < 3`), compiled semantically as an `and` of adjacent relations rather than a nested/boolean comparison;
- semicolon-separated multi-argument functions where comma is ambiguous as a decimal separator (`log(8; 2)`, `binomial(5; 2)`).

Parser syntax is an input surface, not the contract itself. Future school notation may be added without changing the Python boundary as long as it compiles to the same semantic nodes.

## Bounded school-LaTeX input

Formula/OCR content is often genuine LaTeX rather than compact input syntax. Before treating such a Formula as presentation-only, NotLight now runs a separate **school-LaTeX -> Math Contract** adapter. The adapter preserves the original LaTeX as the render source and compiles only an allow-listed mathematical subset to the same semantic AST used by plain input. Python never receives LaTeX text.

The current adapter covers common school notation including:

- braced powers/subscripts (`x^{2}`, `x_{1}`), implicit products and ordinary grouping;
- `\frac`, `\dfrac`, `\tfrac`, `\cfrac`, including safe single-token TeX arguments such as `\frac12`;
- `\sqrt` with braced or single-token radicands and bounded integer root indices (`\sqrt[3]{x}`, `\sqrt[5]x`); radicals compile to the first-class real `root` AST node; factorial and `\binom`;
- `\left` / `\right`, `\cdot`, `\cdotp`, `\times`, `\ast`, `\div`, `\colon`;
- `\le`, `\ge`, `\ne` and their common variants;
- absolute values (`|x|`, `\left|x\right|`, `\lvert x\rvert`);
- `\sin`, `\cos`, `\tan`/`\tg`, `\cot`/`\ctg`, inverse trigonometric names, degree notation and `pi`;
- `\ln`, `\lg`, `\log_{b}`;
- common `\operatorname{...}` forms and bounded presentation wrappers (`\mathrm`, `\mathbf`, `\mathit`, `\boxed`, etc.) when their contents are mathematically unambiguous;
- exact repeating decimals such as `0,\overline{3}`;
- Ukrainian-school combinatorics forms `C_{n}^{k}` and `A_{n}^{k}` in addition to `\binom{n}{k}`;
- `\land` / `\wedge` and `\lor` / `\vee` relation logic;
- aligned/cases/array-style multiline equation systems, compiled as multiple Math Contract expressions.

This is deliberately **not a general TeX execution layer**. Unsupported constructs remain valid Formula presentation but receive no invented semantic AST. In particular, arbitrary macros, set-builder/interval TeX, piecewise-function semantics, matrices, limits, derivatives and integrals are not silently guessed in this pass. Matrix/table environments and piecewise `cases` attached to an existing expression explicitly fail closed so they cannot be flattened into a different scalar problem. Those require explicit typed Math Contract capabilities rather than a permissive parser.

The Formula Editor computes the **current unsaved draft**, not only the last durable Board record. For a recognized draft, the primary operation is exposed directly below the source editor and the remaining operations are available from the same computation family. Applying a computation result inside the editor changes only the draft; the normal Save/Insert path remains the durable commit boundary.

The Pie control language mirrors the same capability without overcrowding its root: Formula computation is one `Compute` family (`Solve`, `Simplify`, `Factor`, `Expand`, `Evaluate`), while OCR/reference/handwriting entry points share a separate `Input & recognition` family in the Formula Editor. Both Pie and buttons resolve to the same semantic Actions and the same handler owner.

A Board computation result is itself a foreground interaction surface. While its transient result panel is visible, global Pie input belongs to that result rather than to the selected source Formula. The result Pie exposes the same actions as the panel (`Place nearby`, `Replace source` when semantically appropriate, `Copy LaTeX`, `Close`; `Cancel` while a request is pending). The Board's cursor-driven spatial navigation is suspended while this foreground result surface is open.

### Presentation normalization is not semantic mutation

The renderer has one deliberately narrow school-system normalization. For an explicit school-system wrapper (`\left\{...\right.` or a standalone system `cases`), the presentation layer canonicalizes the real relation rows to MiTeX 0.2.7's native `cases` environment. MiTeX/Typst renders the standard mathematical left brace and owns its sizing; NotLight does not synthesize or post-process an SVG brace. This removes the previous custom brace path and avoids relying on a synthetic `\left\{ ... \right.` delimiter pair for simultaneous systems. The original Formula source and Math Contract are untouched, and the formula render cache contract is versioned so old previews are invalidated. Piecewise-like `cases` rows are not claimed by this system renderer unless their alignment clearly begins with a relation sign.

## Operation semantics

### Simplify

Accepts a valid expression/relation document. Relations keep their operator while their sides are simplified. The operation is a useful algebraic transformation, not a promise of a universally unique notion of "simplest".

### Factor

Accepts a valid expression/relation document and performs algebraic factorization. Relations preserve their operator.

### Expand

Accepts a valid expression/relation document and performs algebraic expansion. Relations preserve their operator.

### Evaluate

Accepts exactly one expression with no free symbols. Produces an **exact symbolic value**, not a floating approximation. Example: `sin(pi/4)` becomes `sqrt(2)/2`; `log(8; 2)` becomes `3`; `binomial(5; 2)` becomes `10`.

Numeric approximation is deliberately a separate future Action rather than an implicit mode switch.

### Solve

`Solve` means "solve the selected school-math relation/system over the reals". The current tested adapter supports:

- one equation in one unknown;
- one inequality in one unknown;
- a one-variable system of relations/inequalities;
- a bounded system of equality equations with up to 8 unknowns and up to 16 equations, including nonlinear systems when SymPy returns a finite explicit solution family;
- dependent equation systems when SymPy returns a bounded explicit parametric real family (for example `x = 1-y`, `y ∈ ℝ`);
- common periodic one-variable trigonometric solution families returned as explicit parameterized families with an integer parameter (`n ∈ ℤ`); the user-facing representation is school-style solution lines rather than SymPy `ImageSet` notation;
- real square/n-th-root equations with explicit degree `2..64`, including odd roots of negative values; direct root equalities are algebraicized only as a **candidate generator** and every candidate is then checked against the original real-root equality, which removes extraneous even-root solutions and avoids depending on provider-specific `Abs/sign` rewrites;
- root-bearing equality systems use the same candidate-generation + exact-verification rule before branches are exposed;
- odd-root inequalities are reduced using the monotonic real-root identity instead of depending on SymPy's internal `Abs/sign` representation;
- canonical real-root/power identities are owned by the adapter (`root(a^n,n)=a` for odd `n`, `|a|` for even `n`) rather than delegated to provider branch conventions.

A single relation with several free symbols remains ambiguous unless NotLight explicitly supplies the target unknown; the UI therefore does not guess. Multi-variable inequality systems and exotic symbolic solution sets still fail closed with structured error codes until a dedicated school-level representation is designed. Undefined named calls (`f(x)` without a definition) may participate in algebraic Simplify/Factor/Expand, but Solve/Evaluate are not advertised for them because that would invent missing mathematics.

This is an implementation boundary, **not the mathematical scope ceiling of NotLight**.

## Structured solve results

Every Solve response may include a separate typed payload:

```json
{
  "schema": "notlight.math.solutions",
  "version": 1,
  "kind": "finite_system_solutions",
  "symbols": ["x", "y"],
  "branches": [
    {
      "assignments": [
        {"symbol": "x", "value": {"type": "number", "value": "2"}},
        {"symbol": "y", "value": {"type": "number", "value": "1"}}
      ]
    }
  ]
}
```

Canonical mathematical results remain structured. LaTeX/plain strings are representations for rendering/copying, not the source of truth. One-variable inequality results use a structured `condition` Math AST; finite equation systems use structured assignment branches; periodic trigonometric answers use `periodic_families`, each containing an explicit integer parameter and a Math AST value expression.

## Runtime boundary

The runtime contract is:

`NotLight Math Contract -> MathComputationService -> provider -> private Python sidecar -> SymPy -> structured result -> NotLight`

Invariants:

- no dependency on system Python, PATH, registry or user site-packages;
- Formula OCR's private Python is not reused;
- raw user text is never evaluated as Python/SymPy source;
- AST nodes are converted through explicit allow-listed constructors;
- networking is disabled inside the compute sidecar;
- input/output/time are bounded;
- cancellation may kill/restart the sidecar without mutating durable Board state;
- Python/SymPy details do not leak into Formula UI or semantic Action ownership;
- successful computation stays transient until Player 1 explicitly places/replaces a Formula through the existing command/Undo path.

## Non-goals of this pass

This implementation does **not** attempt to provide:

- arbitrary/general-purpose LaTeX-to-semantic parsing beyond the bounded school-LaTeX adapter;
- solution strategies/pedagogical step traces;
- a Python IDE/notebook or user package environment;
- automatic solving of every mathematical object visible on a Board;
- unrestricted university mathematics merely because the backend library supports it;
- every school topic in one giant first patch.

The contract is intentionally prepared for the full school-math world, while compute capabilities are added in explicit tested slices. The current milestone succeeds when Player 1 can select a semantic Formula or multiline school system, invoke the same Action from UI/Pie, compute it locally through the separate Python/SymPy runtime, receive a structured result, and deliberately place/replace it in NotLight.
