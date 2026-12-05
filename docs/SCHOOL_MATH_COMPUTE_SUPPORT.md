# NotLight school-math compute support — v40.45

This document is the practical support boundary for the first NotLight local computation layer. The design target is **school mathematics**, especially the Ukrainian secondary-school/NMT-oriented range. It is not a claim that every possible school exercise is already executable, and it is intentionally not a university-mathematics CAS surface.

## One semantic pipeline

Formula input can arrive in two forms:

1. compact school notation (`x^2-5x+6<=0`, `|2x-3|=5`, `sin 2x=1`);
2. LaTeX used by the Formula renderer/OCR/editor (`x^{2}-5x+6\le0`, `\frac{x+1}{x-2}=3`, `\sqrt{x+1}=3`).

Both are compiled to the same **Math Contract v1 AST**. Only that AST crosses the Python boundary. Raw LaTeX/plain user text is never handed to `eval`, `sympify`, `parse_expr`, or another provider parser.

The source LaTeX remains the Formula presentation. Semantic compilation is additive: a Formula may still render even when a notation is outside the current executable subset.

## v40.45 root/editor and system-render invariants

- A Formula has one canonical root semantic identity. Legacy persisted `sqrt/root` function nodes are migrated to first-class `root(radicand, degree)` when Math Contract v1 is normalized.
- Board Formula computation and Formula Editor draft computation resolve semantics through the same `FormulaMathSemantics.record_with_resolved_semantics()` path.
- The process protocol deliberately serializes first-class roots through one JSON-stable v1 root representation with the degree encoded as a Math-number string; the sidecar canonicalizes this back to first-class root before any root-specific solving. This removes JSON integer/float storage differences from root behavior.
- Simultaneous systems use one presentation plan: supported system spellings normalize at render time to MiTeX 0.2.7's native `cases` environment; MiTeX/Typst renders the standard mathematical left brace and NotLight does not inject a replacement SVG path. `\right.`, a common bare `\right`, and an omitted invisible right delimiter normalize to the same presentation without changing Formula source or Math Contract.
- `cases` is claimed by the system renderer only when its alignment column actually begins with a relation, so piecewise-function notation remains fail-closed instead of being misclassified as a simultaneous system.

## Plain school notation currently recognized

- integers and decimal comma/dot;
- `+ - * / : ^`, implicit multiplication (`2x`, `(x+1)(x-1)`);
- Unicode `× · ÷ ≤ ≥ ≠`;
- superscript digits such as `x²`, `x³`, including a superscript minus sequence;
- `√x`, `∛x`, `∜x`, `²√x`, `³√x`, `⁴√x`, `sqrt(x)`, `root(x;3)`; radicals compile to a first-class real-root AST with degree `2..64`;
- `|x|`, `abs(x)`;
- `%` as an exact `/100` suffix;
- `sin`, `cos`, `tan`/`tg`, `cot`/`ctg`, `sec`, `csc`, inverse trig names;
- `ln`, `lg`, `log(value;base)`;
- `factorial`, postfix `!`, `binomial`, `min`, `max`;
- Greek names/symbols and constants `pi`, `π`, `e`;
- chained inequalities (`1<x<=4`);
- conjunction/disjunction (`∧`, `∨`, `&&`, `||`);
- multiline relation documents (school systems);
- bounded named school functions `f(x)`, `g(x)`, `h(x)` as typed calls.

Textbook one-argument notation such as `sin x` and `sin 2x` is accepted. Explicit multiplication/division terminates an unparenthesized function argument, avoiding broad greedy guessing.

To avoid silently converting geometry notation into algebra, multi-letter uppercase adjacency such as `AB` or `ABC` is not treated as implicit multiplication. Write `A*B` when a product of uppercase variables is intended. This keeps geometry-like uppercase adjacency presentation-only until geometry receives its own typed contract.

## LaTeX currently compiled to Math Contract

### Arithmetic/algebra

- braced powers: `x^{2}`, negative powers, grouped powers;
- safe indexed symbols such as `x_{1}`, `a_n`;
- implicit products and grouping;
- `\frac`, `\dfrac`, `\tfrac`, `\cfrac`;
- standard single-token TeX macro arguments (`\frac12`, `\frac\pi2`);
- `\sqrt{x}`, `\sqrt x`, and indexed integer roots such as `\sqrt[3]{x}`, `\sqrt[5]x`; symbolic/fractional root indices fail closed instead of changing real-root semantics;
- factorial and `\binom{n}{k}`;
- `C_{n}^{k}` → combinations and `A_{n}^{k}` → arrangements;
- exact repeating decimal notation such as `0,\overline{3}`;
- percentages (`50\%`).

### Operators/relations

- `\left` / `\right`;
- `\cdot`, `\cdotp`, `\times`, `\ast`;
- `\div`, `\colon`;
- `\le`, `\leq`, `\leqslant`, `\ge`, `\geq`, `\geqslant`;
- `\ne`, `\neq`, bounded `\not=`;
- `\land`, `\wedge`, `\lor`, `\vee`;
- absolute delimiters `|...|`, `\lvert...\rvert`, `\left|...\right|`.

### Functions

- `\sin`, `\cos`, `\tan`/`\tg`, `\cot`/`\ctg`, `\sec`, `\csc`;
- `\arcsin`, `\arccos`, `\arctan`/`\arctg`, `\arccot`/`\arcctg`;
- `\ln`, `\lg`, `\log`, `\log_{b}`;
- degree notation (`30^{\circ}`, literal `°`);
- `\operatorname{sgn}`, `\mathrm{sgn}` and plain `sgn(x)`/`sign(x)` as an explicit sign helper when it appears in exact symbolic algebra;
- common `\operatorname{...}` spellings;
- formatting wrappers such as `\mathrm`, `\mathbf`, `\mathit`, `\mathsf`, `\mathtt`, `\boldsymbol`, `\underline`, `\boxed` when the wrapped content has unambiguous math semantics.

Multi-letter prose/units such as `\mathrm{cm}` are **not** converted to `c*m`.

Ambiguous inverse-trigonometric shorthand such as `\sin^{-1}x` intentionally remains presentation-only: depending on convention it can mean either `arcsin(x)` or `1/sin(x)`. Use explicit `\arcsin x` for the inverse function or an explicit reciprocal for the latter.

### Systems

- multiline `aligned`, `gathered`, `split` documents;
- `cases` when it is itself a school system;
- `\left\{\begin{array}{...} ...` system forms;
- row alignment `&` and presentation-only row spacing are removed only inside these bounded system forms.

## Current executable operations

`Solve`, `Simplify`, `Factor`, `Expand`, and exact `Evaluate` all operate on Math Contract, not source strings.

### Solve currently covers

- one-variable equations: linear, quadratic and many higher polynomial forms;
- rational equations handled by the real-domain SymPy solver;
- radical equations in the real domain, with direct n-th-root equalities solved through algebraic candidate generation followed by exact substitution back into the original equation;
- absolute-value equations;
- exponential and logarithmic equations where SymPy returns a representable real solution;
- one-variable inequalities and conjunctions/systems of inequalities;
- equality systems up to the bounded contract limits, including finite nonlinear systems;
- dependent equation systems returned as structured parametric real families;
- common periodic one-variable trigonometric solutions, returned as structured families with an integer parameter and rendered as familiar school-style lines such as `x = π/6 + 2πn, n ∈ ℤ`;
- real roots of explicit integer degree `2..64`, including odd roots of negative values; direct even/odd root equations and root-bearing systems verify every candidate against the original real-root relation, while common odd-root inequalities are reduced through real monotonicity;
- school-canonical root identities over the real domain, including exact exponent multiples: odd `root(a^(kn),n)=a^k`; even `root(a^(kn),n)=|a^k|`. This keeps forms such as `√[3]{x^6}=x^2` and `√[4]{x^8}=x^2` in normal school notation instead of leaking provider-internal `Abs/sign` rewrites.

A single equation such as `ax+b=0` contains multiple free symbols and therefore needs an explicit target unknown. The backend contract accepts such a target, but the dedicated UI selector is still future work; NotLight does not guess.

### Exact Evaluate

Evaluate requires a closed expression and stays exact: `sin(pi/4)` yields `sqrt(2)/2`, not a floating approximation. Real-domain violations (for example `sqrt(-1)` or an even root of a negative number) return a structured domain error instead of leaking complex/infinite provider values into a real-only Math Contract.

### System rendering

For presentation only, supported school-system wrappers (`aligned`, `array`, and `cases`) are canonicalized to a two-column native `cases` environment with one real row per relation. MiTeX/Typst owns the standard mathematical left brace and its sizing; NotLight does not inject, stretch, or recolor a custom SVG path. This removes the previous hand-drawn brace replacement while also avoiding the synthetic `\left\{ ... \right.` wrapper that produced bad extension geometry. Source LaTeX and Math Contract remain unchanged; the renderer cache version is bumped so stale previews are not reused. Structured system results pass through the same presentation path.

## Deliberately presentation-only / future typed capabilities

The following are **not silently interpreted** today:

- arbitrary user TeX macros;
- `\pm` / `\mp` branch semantics;
- set-builder, interval and membership syntax as input AST;
- piecewise functions;
- matrices/vectors as typed objects;
- limits, derivatives, integrals, sums/products;
- geometry objects/relations (points, lines, angles, congruence, etc.);
- units of measurement;
- general sequence indices such as `a_{n+1}` as a typed sequence object;
- definitions shared across separate Formulas (`f(x)=...` in one object then `f(2)` in another);
- pedagogical solution strategies/step traces.

Matrix environments and piecewise `cases` attached to an existing expression explicitly fail closed. This is important: NotLight would rather keep a Formula render-only than flatten it into a mathematically different scalar expression.
