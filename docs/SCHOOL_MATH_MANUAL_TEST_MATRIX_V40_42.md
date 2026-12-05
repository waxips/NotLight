# NotLight v40.42 — manual school-math compute matrix

This matrix is intended for manual verification in the Formula Editor / Board compute UI on Godot 4.4.1.
It deliberately uses notation from ordinary Ukrainian-school algebra/trigonometry rather than university calculus.

Rules for checking:

- use the action named in the **Action** column;
- an algebraically equivalent ordering is acceptable unless a canonical display is stated explicitly;
- periodic trigonometric answers may reorder equivalent families, but must retain the integer parameter `n ∈ ℤ`;
- systems may reorder assignments, but every branch must be mathematically equivalent;
- the source Formula itself must remain unchanged until Player 1 explicitly applies/places a result.

| # | Source to paste | Action | Expected mathematical result |
|---:|---|---|---|
| 1 | `\\frac{3}{4}+\\frac{5}{6}` | Evaluate | `19/12` |
| 2 | `\\sqrt{144}` | Evaluate | `12` |
| 3 | `\\sqrt[3]{-125}` | Evaluate | `-5` |
| 4 | `\\sqrt[4]{81}` | Evaluate | `3` |
| 5 | `\\sqrt[5]{32}` | Evaluate | `2` |
| 6 | `\\sin 30^{\\circ}` | Evaluate | `1/2` |
| 7 | `\\cos 60^{\\circ}` | Evaluate | `1/2` |
| 8 | `\\tan 45^{\\circ}` | Evaluate | `1` |
| 9 | `\\log_{2}32` | Evaluate | `5` |
| 10 | `\\lg 1000` | Evaluate | `3` |
| 11 | `C_{10}^{3}` | Evaluate | `120` |
| 12 | `A_{6}^{2}` | Evaluate | `30` |
| 13 | `7!` | Evaluate | `5040` |
| 14 | `\\sqrt{x^{2}}` | Simplify | `|x|` |
| 15 | `\\sqrt[3]{x^{3}}` | Simplify | `x` |
| 16 | `\\sin^{2}x+\\cos^{2}x` | Simplify | `1` |
| 17 | `(x+3)(x-4)` | Expand | `x^2-x-12` |
| 18 | `(x-2)^{3}` | Expand | `x^3-6x^2+12x-8` |
| 19 | `2x^{2}+7x+3` | Factor | `(2x+1)(x+3)` |
| 20 | `x^{3}-6x^{2}+11x-6` | Factor | `(x-1)(x-2)(x-3)` |
| 21 | `2x+3x-x` | Simplify | `4x` |
| 22 | `x+2=10` | Solve | `x=8` |
| 23 | `3(2x-1)=15` | Solve | `x=3` |
| 24 | `x^{2}+3x-10=0` | Solve | `x=-5`, `x=2` |
| 25 | `x^{2}-6x+9=0` | Solve | `x=3` |
| 26 | `x^{3}-6x^{2}+11x-6=0` | Solve | `x=1`, `x=2`, `x=3` |
| 27 | `\\frac{x+1}{x-2}=3` | Solve | `x=7/2` |
| 28 | `\\frac{2}{x}=4` | Solve | `x=1/2` |
| 29 | `\\left|2x-3\\right|=5` | Solve | `x=-1`, `x=4` |
| 30 | `\\sqrt{x+1}=3` | Solve | `x=8` |
| 31 | `\\sqrt[3]{x}=-2` | Solve | `x=-8` |
| 32 | `\\sqrt[3]{2x-1}=3` | Solve | `x=14` |
| 33 | `\\sqrt[4]{x}=2` | Solve | `x=16` |
| 34 | `\\sqrt{x^{2}}=3` | Solve | `x=-3`, `x=3` |
| 35 | `2^{x}=8` | Solve | `x=3` |
| 36 | `3^{x}=\\frac{1}{9}` | Solve | `x=-2` |
| 37 | `\\log_{2}x=3` | Solve | `x=8` |
| 38 | `\\log_{3}(x-1)=2` | Solve | `x=10` |
| 39 | `\\ln x=0` | Solve | `x=1` |
| 40 | `3x-5>7` | Solve | `x>4` |
| 41 | `x^{2}-5x+6\\le0` | Solve | `2 <= x <= 3` |
| 42 | `\\left|x-2\\right|<3` | Solve | `-1 < x < 5` |
| 43 | `\\frac{x-1}{x+2}>0` | Solve | `x<-2` or `x>1` |
| 44 | `\\sqrt[3]{x}<2` | Solve | `x<8` |
| 45 | `\\sqrt{x}\\le3` | Solve | `0 <= x <= 9` |
| 46 | `\\left\\{\\begin{aligned}x+y&=3\\\\x-y&=1\\end{aligned}\\right.` | Solve | `x=2`, `y=1` |
| 47 | `\\left\\{\\begin{aligned}x+y&=5\\\\x\\cdot y&=6\\end{aligned}\\right.` | Solve | `(x,y)=(2,3)` or `(3,2)` |
| 48 | `\\left\\{\\begin{aligned}x+y+z&=6\\\\x-y+z&=2\\\\x+y-z&=0\\end{aligned}\\right.` | Solve | `x=1`, `y=2`, `z=3` |
| 49 | `\\sin x=\\frac{1}{2}` | Solve | `x=pi/6+2pi*n` or `x=5pi/6+2pi*n`, `n ∈ Z` |
| 50 | `\\tan x=1` | Solve | `x=pi/4+pi*n`, `n ∈ Z` |

## Useful fail-closed probes

These are *not* expected to compute in v40.42; they are correctness probes ensuring NotLight does not invent semantics:

- `\\sin^{-1}x=1/2` — ambiguous inverse-trigonometric convention;
- `\\int_0^1 x^2\\,dx` — calculus is outside Math Contract v1 executable scope;
- `AB=5` — geometry-like uppercase adjacency must not become `A*B`;
- `f(x)=\\begin{cases}x&x>0\\\\-x&x\\le0\\end{cases}` — piecewise function has no typed node yet;
- `\\mathrm{cm}` — units/prose are not silently converted to multiplied variables.
