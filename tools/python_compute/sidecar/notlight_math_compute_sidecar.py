#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""NotLight Math Compute sidecar.

Protocol v1 is deliberately small and language-neutral: NotLight sends Math
Contract v1 JSON, this process constructs SymPy objects explicitly, performs one
of the allow-listed operations, then returns a structured result.  Raw user text
is never evaluated or parsed as Python/SymPy source.
"""
from __future__ import annotations

import argparse
import json
import math
import re
import socket
import sys
from typing import Any, Callable

PROTOCOL_VERSION = 1
WIRE_SCHEMA = "notlight.math-compute-wire"
WIRE_VERSION = 1
ROOT_DEGREE_ENCODING = "v1-sqrt-arithmetic-indexed-root"
SIDECAR_BUILD_ID = "v40_51-odd-root-arithmetic-wire"
MATH_SCHEMA = "notlight.math"
MATH_VERSION = 1
DOMAIN_REAL = "real"
MAX_INPUT_BYTES = 256 * 1024
MAX_OUTPUT_BYTES = 512 * 1024
MAX_NODES = 1024
MAX_DEPTH = 48
MAX_EXPRESSIONS = 16
MAX_NUMBER_LENGTH = 128
MAX_SYMBOL_LENGTH = 32
MAX_ROOT_DEGREE = 64
MAX_DETAIL_LENGTH = 8192
SUPPORTED_OPERATIONS = frozenset({"simplify", "solve", "factor", "expand", "evaluate"})
ALLOWED_FUNCTIONS = frozenset({"sqrt", "sin", "cos", "tan", "cot", "sec", "csc", "asin", "acos", "atan", "acot", "log", "lg", "ln", "exp", "abs", "sign", "factorial", "binomial", "root", "min", "max"})
ALLOWED_RELATIONS = frozenset({"eq", "lt", "le", "gt", "ge", "ne"})
ALLOWED_LOGIC = frozenset({"and", "or"})
ALLOWED_CONSTANTS = frozenset({"pi", "e"})
NUMBER_RE = re.compile(r"^(?:\d+(?:\.\d*)?|\.\d+)$")
SYMBOL_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_]{0,31}$")


def configure_text_streams() -> None:
    """Keep the JSONL protocol UTF-8 on Windows redirected pipes too."""
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="strict", newline="\n")
    if hasattr(sys.stderr, "reconfigure"):
        sys.stderr.reconfigure(encoding="utf-8", errors="replace", newline="\n")


configure_text_streams()


class ProtocolError(Exception):
    def __init__(self, code: str, detail: str) -> None:
        super().__init__(detail)
        self.code = code
        self.detail = detail[:MAX_DETAIL_LENGTH]


def _blocked_network(*_args: Any, **_kwargs: Any) -> Any:
    raise OSError("network_disabled")


def disable_network() -> None:
    # Computation is intentionally offline.  Keep this guard inside the child
    # process too, so future SymPy passengers cannot accidentally create an
    # ambient networking dependency.
    socket.create_connection = _blocked_network  # type: ignore[assignment]
    socket.getaddrinfo = _blocked_network  # type: ignore[assignment]
    original_socket = socket.socket

    class OfflineSocket(original_socket):  # type: ignore[misc, valid-type]
        def connect(self, *_args: Any, **_kwargs: Any) -> Any:
            return _blocked_network()

        def connect_ex(self, *_args: Any, **_kwargs: Any) -> int:
            raise OSError("network_disabled")

    socket.socket = OfflineSocket  # type: ignore[assignment]


disable_network()

# Import only after the network guard is active.
import mpmath as mp  # noqa: E402
import sympy as sp  # noqa: E402
from sympy.core.function import AppliedUndef  # noqa: E402
from sympy.core.relational import (  # noqa: E402
    Equality,
    GreaterThan,
    LessThan,
    StrictGreaterThan,
    StrictLessThan,
    Unequality,
)
from sympy.sets.sets import FiniteSet  # noqa: E402


def _safe_symbol(name: Any) -> str:
    value = str(name)
    if len(value) > MAX_SYMBOL_LENGTH or SYMBOL_RE.fullmatch(value) is None:
        raise ProtocolError("invalid_math_contract", "Invalid symbol name.")
    return value


def _safe_number(value: Any) -> str:
    text = str(value)
    if len(text) > MAX_NUMBER_LENGTH or NUMBER_RE.fullmatch(text) is None:
        raise ProtocolError("invalid_math_contract", "Invalid numeric literal.")
    return text


def _wire_root_degree(value: Any) -> int:
    # First-class NODE_ROOT is still accepted from compatible v1 peers. The
    # current Godot provider normally lowers roots to the legacy function spelling
    # before JSON, but exact integer/float/string acceptance keeps the ingress
    # tolerant to every previously shipped v1 root-degree representation.
    if isinstance(value, bool):
        raise ProtocolError("invalid_math_contract", "Root degree must be an integer from 2 to 64.")
    if isinstance(value, int):
        degree = value
    elif isinstance(value, float) and math.isfinite(value) and value.is_integer():
        degree = int(value)
    elif isinstance(value, str) and value.isdigit():
        degree = int(value)
    else:
        raise ProtocolError("invalid_math_contract", "Root degree must be an integer from 2 to 64.")
    if not 2 <= degree <= MAX_ROOT_DEGREE:
        raise ProtocolError("invalid_math_contract", "Root degree must be an integer from 2 to 64.")
    return degree


def _function_arity_allowed(name: str, count: int) -> bool:
    if name == "log":
        return count in {1, 2}
    if name in {"binomial", "root"}:
        return count == 2
    if name in {"min", "max"}:
        return 2 <= count <= 16
    return count == 1


def _validate_math_document(document: Any) -> dict[str, Any]:
    if not isinstance(document, dict):
        raise ProtocolError("invalid_math_contract", "Math payload must be an object.")
    if document.get("schema") != MATH_SCHEMA or document.get("version") != MATH_VERSION:
        raise ProtocolError("invalid_math_contract", "Unsupported Math Contract schema/version.")
    if document.get("domain", DOMAIN_REAL) != DOMAIN_REAL:
        raise ProtocolError("unsupported_domain", "Math Contract v1 supports the real domain only.")
    expressions = document.get("expressions")
    if not isinstance(expressions, list) or not 1 <= len(expressions) <= MAX_EXPRESSIONS:
        raise ProtocolError("invalid_math_contract", "Math document must contain 1..16 expressions.")
    budget = [MAX_NODES]
    for node in expressions:
        _validate_node(node, 0, budget)
    return document


def _validate_node(node: Any, depth: int, budget: list[int]) -> None:
    if depth > MAX_DEPTH or budget[0] <= 0 or not isinstance(node, dict):
        raise ProtocolError("invalid_math_contract", "Math expression exceeds contract limits.")
    budget[0] -= 1
    kind = node.get("type")
    if kind == "number":
        _safe_number(node.get("value", ""))
        return
    if kind == "symbol":
        _safe_symbol(node.get("name", ""))
        return
    if kind == "constant":
        if node.get("name") not in ALLOWED_CONSTANTS:
            raise ProtocolError("invalid_math_contract", "Unsupported constant.")
        return
    if kind in {"add", "mul"}:
        args = node.get("args")
        if not isinstance(args, list) or not 2 <= len(args) <= 64:
            raise ProtocolError("invalid_math_contract", "add/mul requires 2..64 arguments.")
        for child in args:
            _validate_node(child, depth + 1, budget)
        return
    if kind == "div":
        _validate_node(node.get("numerator"), depth + 1, budget)
        _validate_node(node.get("denominator"), depth + 1, budget)
        return
    if kind == "pow":
        _validate_node(node.get("base"), depth + 1, budget)
        _validate_node(node.get("exponent"), depth + 1, budget)
        return
    if kind == "root":
        degree = _wire_root_degree(node.get("degree"))
        node["degree"] = degree
        _validate_node(node.get("radicand"), depth + 1, budget)
        return
    if kind == "neg":
        _validate_node(node.get("arg"), depth + 1, budget)
        return
    if kind == "function":
        name = str(node.get("name", ""))
        if name not in ALLOWED_FUNCTIONS:
            raise ProtocolError("invalid_math_contract", f"Unsupported function: {name}.")
        args = node.get("args")
        if not isinstance(args, list) or not _function_arity_allowed(name, len(args)):
            raise ProtocolError("invalid_math_contract", "Invalid function arity.")
        if name == "root":
            degree_node = args[1]
            if not isinstance(degree_node, dict) or degree_node.get("type") != "number":
                raise ProtocolError("invalid_math_contract", "Legacy root degree must be an integer literal.")
            degree_text = _safe_number(degree_node.get("value", ""))
            if not degree_text.isdigit() or not 2 <= int(degree_text) <= MAX_ROOT_DEGREE:
                raise ProtocolError("invalid_math_contract", "Root degree must be an integer from 2 to 64.")
        for child in args:
            _validate_node(child, depth + 1, budget)
        return
    if kind == "call":
        name = _safe_symbol(node.get("name", ""))
        if name.lower() not in {"f", "g", "h"}:
            raise ProtocolError("invalid_math_contract", "Unsupported named function call.")
        args = node.get("args")
        if not isinstance(args, list) or not 1 <= len(args) <= 4:
            raise ProtocolError("invalid_math_contract", "Named call requires 1..4 arguments.")
        for child in args:
            _validate_node(child, depth + 1, budget)
        return
    if kind == "relation":
        if node.get("op") not in ALLOWED_RELATIONS:
            raise ProtocolError("invalid_math_contract", "Unsupported relation.")
        _validate_node(node.get("left"), depth + 1, budget)
        _validate_node(node.get("right"), depth + 1, budget)
        return
    if kind == "logic":
        if node.get("op") not in ALLOWED_LOGIC:
            raise ProtocolError("invalid_math_contract", "Unsupported logic operator.")
        args = node.get("args")
        if not isinstance(args, list) or not 2 <= len(args) <= 16:
            raise ProtocolError("invalid_math_contract", "Logic node requires 2..16 arguments.")
        for child in args:
            _validate_node(child, depth + 1, budget)
        return
    raise ProtocolError("invalid_math_contract", "Unsupported Math Contract node type.")


def _to_sympy(node: dict[str, Any]) -> sp.Basic:
    kind = node["type"]
    if kind == "number":
        text = _safe_number(node["value"])
        return sp.Rational(text) if "." in text else sp.Integer(text)
    if kind == "symbol":
        return sp.Symbol(_safe_symbol(node["name"]), real=True)
    if kind == "constant":
        return sp.pi if node["name"] == "pi" else sp.E
    if kind == "add":
        return sp.Add(*(_to_sympy(child) for child in node["args"]))
    if kind == "mul":
        return sp.Mul(*(_to_sympy(child) for child in node["args"]))
    if kind == "div":
        return _to_sympy(node["numerator"]) / _to_sympy(node["denominator"])
    if kind == "pow":
        return sp.Pow(_to_sympy(node["base"]), _to_sympy(node["exponent"]))
    if kind == "root":
        degree = int(node["degree"])
        radicand_node = node["radicand"]
        # Real school-math identity, kept explicit instead of relying on
        # provider-specific principal-branch simplification:
        #   odd n:  root(a^n, n) = a
        #   even n: root(a^n, n) = |a|
        if isinstance(radicand_node, dict) and radicand_node.get("type") == "pow":
            exponent_node = radicand_node.get("exponent")
            if isinstance(exponent_node, dict) and exponent_node.get("type") == "number":
                exponent_text = str(exponent_node.get("value", ""))
                if exponent_text.lstrip("-").isdigit() and int(exponent_text) == degree:
                    base = _to_sympy(radicand_node["base"])
                    return base if degree % 2 == 1 else sp.Abs(base)
        radicand = _to_sympy(radicand_node)
        # Even school roots are principal non-negative roots. Keep them in
        # SymPy's ordinary rational-power representation (sqrt for degree 2)
        # instead of routing them through real_root(), whose main purpose is the
        # odd-root continuation to negative reals. This makes the overwhelmingly
        # common square-root path both simpler and more stable while candidate
        # verification still enforces the original real-domain equation.
        if degree == 2:
            return sp.sqrt(radicand)
        if degree % 2 == 0:
            return sp.Pow(radicand, sp.Rational(1, degree))
        return sp.real_root(radicand, degree)
    if kind == "neg":
        return -_to_sympy(node["arg"])
    if kind == "function":
        args = [_to_sympy(child) for child in node["args"]]
        name = node["name"]
        if name == "sqrt":
            return sp.sqrt(args[0])
        if name == "root":
            degree = args[1]
            if degree.is_Integer and degree != 0:
                degree_value = int(degree)
                if degree_value == 2:
                    return sp.sqrt(args[0])
                if degree_value % 2 == 0:
                    return sp.Pow(args[0], sp.Rational(1, degree_value))
                return sp.real_root(args[0], degree_value)
            return sp.Pow(args[0], sp.Integer(1) / degree)
        if name in {"log", "ln"}:
            return sp.log(*args)
        if name == "lg":
            return sp.log(args[0], 10)
        functions: dict[str, Callable[..., sp.Basic]] = {
            "sin": sp.sin,
            "cos": sp.cos,
            "tan": sp.tan,
            "cot": sp.cot,
            "sec": sp.sec,
            "csc": sp.csc,
            "asin": sp.asin,
            "acos": sp.acos,
            "atan": sp.atan,
            "acot": sp.acot,
            "exp": sp.exp,
            "abs": sp.Abs,
            "sign": sp.sign,
            "factorial": sp.factorial,
            "binomial": sp.binomial,
            "min": sp.Min,
            "max": sp.Max,
        }
        return functions[name](*args)
    if kind == "call":
        name = _safe_symbol(node["name"])
        if name.lower() not in {"f", "g", "h"}:
            raise ProtocolError("invalid_math_contract", "Unsupported named function call.")
        function = sp.Function(name)
        return function(*(_to_sympy(child) for child in node["args"]))
    if kind == "relation":
        left = _to_sympy(node["left"])
        right = _to_sympy(node["right"])
        relations: dict[str, Callable[[sp.Basic, sp.Basic], sp.Basic]] = {
            "eq": lambda a, b: sp.Eq(a, b, evaluate=False),
            "lt": lambda a, b: sp.Lt(a, b, evaluate=False),
            "le": lambda a, b: sp.Le(a, b, evaluate=False),
            "gt": lambda a, b: sp.Gt(a, b, evaluate=False),
            "ge": lambda a, b: sp.Ge(a, b, evaluate=False),
            "ne": lambda a, b: sp.Ne(a, b, evaluate=False),
        }
        return relations[node["op"]](left, right)
    if kind == "logic":
        args = [_to_sympy(child) for child in node["args"]]
        return sp.And(*args) if node["op"] == "and" else sp.Or(*args)
    raise ProtocolError("invalid_math_contract", "Unsupported Math Contract node type.")


def _number_ast(value: sp.Rational) -> dict[str, Any]:
    if value < 0:
        return {"type": "neg", "arg": _number_ast(-value)}
    if value.q == 1:
        return {"type": "number", "value": str(value.p)}
    return {
        "type": "div",
        "numerator": {"type": "number", "value": str(value.p)},
        "denominator": {"type": "number", "value": str(value.q)},
    }


def _real_root_from_sympy(value: sp.Basic, depth: int) -> dict[str, Any] | None:
    # Preserve real-root intent instead of leaking SymPy's internal odd-root
    # spelling `Abs(x)**(1/n)*sign(x)` into the NotLight contract. The contract
    # domain is real, so a 1/n power is represented as an explicit real root.
    if isinstance(value, sp.Pow) and isinstance(value.exp, sp.Rational) and value.exp.p == 1:
        degree = int(value.exp.q)
        if 2 <= degree <= MAX_ROOT_DEGREE:
            return {"type": "root", "radicand": _from_sympy(value.base, depth + 1), "degree": degree}
    if isinstance(value, sp.Mul) and len(value.args) == 2:
        sign_factor: sp.Basic | None = None
        root_factor: sp.Basic | None = None
        for factor in value.args:
            if factor.func == sp.sign and len(factor.args) == 1:
                sign_factor = factor
            elif isinstance(factor, sp.Pow) and isinstance(factor.exp, sp.Rational) and factor.exp.p == 1:
                root_factor = factor
        if sign_factor is not None and root_factor is not None and root_factor.func == sp.Pow:
            degree = int(root_factor.exp.q)
            if degree % 2 == 1 and 3 <= degree <= MAX_ROOT_DEGREE and root_factor.base.func == sp.Abs:
                radicand = sign_factor.args[0]
                if len(root_factor.base.args) == 1 and root_factor.base.args[0] == radicand:
                    return {"type": "root", "radicand": _from_sympy(radicand, depth + 1), "degree": degree}
    return None


def _from_sympy(value: sp.Basic, depth: int = 0) -> dict[str, Any]:
    if depth > MAX_DEPTH:
        raise ProtocolError("result_too_complex", "Computation result exceeds Math Contract depth.")
    if isinstance(value, sp.Integer):
        return _number_ast(value)
    if isinstance(value, sp.Rational):
        return _number_ast(value)
    if isinstance(value, sp.Symbol):
        return {"type": "symbol", "name": _safe_symbol(value.name)}
    if isinstance(value, AppliedUndef):
        call_name = _safe_symbol(value.func.__name__)
        if call_name.lower() not in {"f", "g", "h"}:
            raise ProtocolError("unsupported_result", "Result contains an unsupported named function.")
        return {
            "type": "call",
            "name": call_name,
            "args": [_from_sympy(arg, depth + 1) for arg in value.args],
        }
    if value == sp.pi:
        return {"type": "constant", "name": "pi"}
    if value == sp.E:
        return {"type": "constant", "name": "e"}
    if isinstance(value, Equality):
        return _relation_ast("eq", value, depth)
    if isinstance(value, Unequality):
        return _relation_ast("ne", value, depth)
    if isinstance(value, StrictLessThan):
        return _relation_ast("lt", value, depth)
    if isinstance(value, LessThan):
        return _relation_ast("le", value, depth)
    if isinstance(value, StrictGreaterThan):
        return _relation_ast("gt", value, depth)
    if isinstance(value, GreaterThan):
        return _relation_ast("ge", value, depth)
    if value.func == sp.And:
        return {"type": "logic", "op": "and", "args": [_from_sympy(arg, depth + 1) for arg in value.args]}
    if value.func == sp.Or:
        return {"type": "logic", "op": "or", "args": [_from_sympy(arg, depth + 1) for arg in value.args]}
    root_ast = _real_root_from_sympy(value, depth)
    if root_ast is not None:
        return root_ast
    if isinstance(value, sp.Add):
        args = [_from_sympy(arg, depth + 1) for arg in value.args]
        return {"type": "add", "args": args}
    if isinstance(value, sp.Mul):
        args = [_from_sympy(arg, depth + 1) for arg in value.args]
        return {"type": "mul", "args": args}
    if isinstance(value, sp.Pow):
        return {
            "type": "pow",
            "base": _from_sympy(value.base, depth + 1),
            "exponent": _from_sympy(value.exp, depth + 1),
        }
    function_names: dict[Any, str] = {
        sp.sin: "sin", sp.cos: "cos", sp.tan: "tan", sp.cot: "cot", sp.sec: "sec", sp.csc: "csc",
        sp.asin: "asin", sp.acos: "acos", sp.atan: "atan", sp.acot: "acot",
        sp.log: "ln", sp.exp: "exp", sp.Abs: "abs", sp.sign: "sign",
        sp.factorial: "factorial", sp.binomial: "binomial", sp.Min: "min", sp.Max: "max",
    }
    if value.func in function_names and 1 <= len(value.args) <= 16:
        return {
            "type": "function",
            "name": function_names[value.func],
            "args": [_from_sympy(arg, depth + 1) for arg in value.args],
        }
    raise ProtocolError("unsupported_result", f"SymPy result is outside Math Contract v1: {type(value).__name__}")


def _relation_ast(op: str, value: Any, depth: int) -> dict[str, Any]:
    return {
        "type": "relation",
        "op": op,
        "left": _from_sympy(value.lhs, depth + 1),
        "right": _from_sympy(value.rhs, depth + 1),
    }


def _collect_symbols(node: dict[str, Any], names: set[str]) -> None:
    kind = node["type"]
    if kind == "symbol":
        names.add(node["name"])
        return
    if kind in {"add", "mul", "function", "call", "logic"}:
        for child in node.get("args", []):
            _collect_symbols(child, names)
    elif kind == "div":
        _collect_symbols(node["numerator"], names)
        _collect_symbols(node["denominator"], names)
    elif kind == "pow":
        _collect_symbols(node["base"], names)
        _collect_symbols(node["exponent"], names)
    elif kind == "root":
        _collect_symbols(node["radicand"], names)
    elif kind == "neg":
        _collect_symbols(node["arg"], names)
    elif kind == "relation":
        _collect_symbols(node["left"], names)
        _collect_symbols(node["right"], names)


def _math_document(expressions: list[dict[str, Any]]) -> dict[str, Any]:
    names: set[str] = set()
    for expression in expressions:
        _collect_symbols(expression, names)
    document = {
        "schema": MATH_SCHEMA,
        "version": MATH_VERSION,
        "domain": DOMAIN_REAL,
        "expressions": expressions,
        "symbols": sorted(names),
    }
    _validate_math_document(document)
    return document


def _transform_relation(value: sp.Basic, transform: Callable[[sp.Basic], sp.Basic]) -> sp.Basic:
    if isinstance(value, Equality):
        return sp.Eq(transform(value.lhs), transform(value.rhs), evaluate=False)
    if isinstance(value, Unequality):
        return sp.Ne(transform(value.lhs), transform(value.rhs), evaluate=False)
    if isinstance(value, StrictLessThan):
        return sp.Lt(transform(value.lhs), transform(value.rhs), evaluate=False)
    if isinstance(value, LessThan):
        return sp.Le(transform(value.lhs), transform(value.rhs), evaluate=False)
    if isinstance(value, StrictGreaterThan):
        return sp.Gt(transform(value.lhs), transform(value.rhs), evaluate=False)
    if isinstance(value, GreaterThan):
        return sp.Ge(transform(value.lhs), transform(value.rhs), evaluate=False)
    return transform(value)


def _ast_contains_type(node: dict[str, Any], kind: str) -> bool:
    if node.get("type") == kind:
        return True
    for key in ("arg", "numerator", "denominator", "base", "exponent", "radicand", "left", "right"):
        child = node.get(key)
        if isinstance(child, dict) and _ast_contains_type(child, kind):
            return True
    args = node.get("args")
    if isinstance(args, list):
        return any(isinstance(child, dict) and _ast_contains_type(child, kind) for child in args)
    return False


def _presentation_sympy_from_ast(node: dict[str, Any]) -> sp.Basic:
    """Build a display-only SymPy tree without changing Math Contract semantics."""
    kind = node["type"]
    if kind == "number":
        text = _safe_number(node["value"])
        return sp.Rational(text) if "." in text else sp.Integer(text)
    if kind == "symbol":
        return sp.Symbol(_safe_symbol(node["name"]), real=True)
    if kind == "constant":
        return sp.pi if node["name"] == "pi" else sp.E
    if kind == "add":
        return sp.Add(*(_presentation_sympy_from_ast(child) for child in node["args"]))
    if kind == "mul":
        return sp.Mul(*(_presentation_sympy_from_ast(child) for child in node["args"]))
    if kind == "div":
        numerator = _presentation_sympy_from_ast(node["numerator"])
        denominator = _presentation_sympy_from_ast(node["denominator"])
        return numerator / denominator
    if kind == "pow":
        return sp.Pow(_presentation_sympy_from_ast(node["base"]), _presentation_sympy_from_ast(node["exponent"]))
    if kind == "root":
        degree = int(node["degree"])
        return sp.Pow(_presentation_sympy_from_ast(node["radicand"]), sp.Rational(1, degree), evaluate=False)
    if kind == "neg":
        return -_presentation_sympy_from_ast(node["arg"])
    if kind == "function":
        name = node["name"]
        args = [_presentation_sympy_from_ast(child) for child in node["args"]]
        if name == "root":
            degree = int(str(node["args"][1]["value"]))
            return sp.Pow(args[0], sp.Rational(1, degree), evaluate=False)
        if name in {"log", "ln"}:
            return sp.log(*args, evaluate=False)
        if name == "lg":
            return sp.log(args[0], 10, evaluate=False)
        functions: dict[str, Callable[..., sp.Basic]] = {
            "sqrt": lambda a: sp.Pow(a, sp.Rational(1, 2), evaluate=False),
            "sin": sp.sin, "cos": sp.cos, "tan": sp.tan, "cot": sp.cot,
            "sec": sp.sec, "csc": sp.csc, "asin": sp.asin, "acos": sp.acos,
            "atan": sp.atan, "acot": sp.acot, "exp": sp.exp, "abs": sp.Abs,
            "sign": sp.sign, "factorial": sp.factorial, "binomial": sp.binomial,
            "min": sp.Min, "max": sp.Max,
        }
        return functions[name](*args)
    if kind == "call":
        function = sp.Function(_safe_symbol(node["name"]))
        return function(*(_presentation_sympy_from_ast(child) for child in node["args"]))
    if kind == "relation":
        left = _presentation_sympy_from_ast(node["left"])
        right = _presentation_sympy_from_ast(node["right"])
        relations: dict[str, Callable[[sp.Basic, sp.Basic], sp.Basic]] = {
            "eq": lambda a, b: sp.Eq(a, b, evaluate=False),
            "lt": lambda a, b: sp.Lt(a, b, evaluate=False),
            "le": lambda a, b: sp.Le(a, b, evaluate=False),
            "gt": lambda a, b: sp.Gt(a, b, evaluate=False),
            "ge": lambda a, b: sp.Ge(a, b, evaluate=False),
            "ne": lambda a, b: sp.Ne(a, b, evaluate=False),
        }
        return relations[node["op"]](left, right)
    if kind == "logic":
        args = [_presentation_sympy_from_ast(child) for child in node["args"]]
        return sp.And(*args, evaluate=False) if node["op"] == "and" else sp.Or(*args, evaluate=False)
    raise ProtocolError("invalid_math_contract", "Unsupported Math Contract node type for presentation.")


def _result_runtime() -> dict[str, Any]:
    return {
        "provider": "sympy",
        "protocol_version": PROTOCOL_VERSION,
        "sidecar_build": SIDECAR_BUILD_ID,
        "root_wire": ROOT_DEGREE_ENCODING,
        "python": f"{sys.version_info.major}.{sys.version_info.minor}.{sys.version_info.micro}",
        "sympy": sp.__version__,
        "mpmath": mp.__version__,
    }


def _plain_expression(expression: sp.Basic) -> str:
    if isinstance(expression, Equality):
        return f"{expression.lhs} = {expression.rhs}"
    if isinstance(expression, Unequality):
        return f"{expression.lhs} != {expression.rhs}"
    if isinstance(expression, StrictLessThan):
        return f"{expression.lhs} < {expression.rhs}"
    if isinstance(expression, LessThan):
        return f"{expression.lhs} <= {expression.rhs}"
    if isinstance(expression, StrictGreaterThan):
        return f"{expression.lhs} > {expression.rhs}"
    if isinstance(expression, GreaterThan):
        return f"{expression.lhs} >= {expression.rhs}"
    return str(expression)


def _ensure_real_values(values: list[sp.Basic], *, code: str = "outside_real_domain") -> None:
    for value in values:
        if value.has(sp.zoo, sp.nan, sp.oo, -sp.oo):
            raise ProtocolError(code, "The result is undefined in the real school-math domain.")
        if value.is_real is False:
            raise ProtocolError(code, "The result is outside the real school-math domain.")


def _contains_undefined_function(value: sp.Basic) -> bool:
    return bool(value.atoms(AppliedUndef))


def _success(request_id: str, operation: str, result_kind: str, expressions: list[sp.Basic], *, extra: dict[str, Any] | None = None) -> dict[str, Any]:
    ast_expressions = [_from_sympy(expression) for expression in expressions]
    document = _math_document(ast_expressions)
    presentation_expressions = [
        _presentation_sympy_from_ast(ast) if _ast_contains_type(ast, "root") else expression
        for ast, expression in zip(ast_expressions, expressions, strict=True)
    ]
    latex_lines = [sp.latex(expression) for expression in presentation_expressions]
    plain_lines = [_plain_expression(expression) for expression in presentation_expressions]
    latex = latex_lines[0] if len(latex_lines) == 1 else r"\begin{aligned}" + r" \\ ".join(latex_lines) + r"\end{aligned}"
    payload: dict[str, Any] = {
        "type": "result",
        "protocol_version": PROTOCOL_VERSION,
        "request_id": request_id,
        "operation": operation,
        "ok": True,
        "result_kind": result_kind,
        "math": document,
        "representations": {"latex": latex, "plain": "\n".join(plain_lines)},
        "runtime": _result_runtime(),
    }
    if extra:
        payload.update(extra)
    return payload


def _special_solve_success(request_id: str, operation: str, result_kind: str, symbols: list[str], latex: str, plain: str) -> dict[str, Any]:
    return {
        "type": "result",
        "protocol_version": PROTOCOL_VERSION,
        "request_id": request_id,
        "operation": operation,
        "ok": True,
        "result_kind": result_kind,
        "math": {},
        "solutions": {"schema": "notlight.math.solutions", "version": 1, "kind": result_kind, "symbols": symbols, "branches": []},
        "representations": {"latex": latex, "plain": plain},
        "runtime": _result_runtime(),
    }


def _periodic_solution_families(
    request_id: str,
    operation: str,
    symbol: sp.Symbol,
    solution_set: sp.Set,
) -> dict[str, Any] | None:
    """Represent common school trigonometric families without leaking provider objects."""
    raw_parts: tuple[sp.Set, ...]
    if isinstance(solution_set, sp.Union):
        raw_parts = tuple(solution_set.args)
    else:
        raw_parts = (solution_set,)
    if not 1 <= len(raw_parts) <= 8:
        return None

    parameter_name = "n" if symbol.name != "n" else "k"
    parameter = sp.Symbol(parameter_name, integer=True)
    families: list[dict[str, Any]] = []
    for part in raw_parts:
        if not isinstance(part, sp.ImageSet):
            return None
        if len(part.lamda.variables) != 1 or tuple(part.base_sets) != (sp.S.Integers,):
            return None
        source_parameter = part.lamda.variables[0]
        value = part.lamda.expr.xreplace({source_parameter: parameter})
        if value.free_symbols - {parameter}:
            return None
        families.append({
            "parameter": parameter_name,
            "parameter_domain": "integers",
            "value": _from_sympy(value),
        })

    latex_lines: list[str] = []
    plain_lines: list[str] = []
    for family in families:
        value_ast = family["value"]
        value = _to_sympy(value_ast)
        parameter_text = str(family["parameter"])
        latex_lines.append(rf"{sp.latex(symbol)} = {sp.latex(value)}, \quad {parameter_text} \in \mathbb{{Z}}")
        plain_lines.append(f"{symbol.name} = {value}, {parameter_text} ∈ ℤ")
    latex = latex_lines[0] if len(latex_lines) == 1 else r"\begin{aligned}" + r" \\ ".join(latex_lines) + r"\end{aligned}"
    result = _special_solve_success(
        request_id,
        operation,
        "periodic_families",
        [symbol.name],
        latex,
        "\n".join(plain_lines),
    )
    result["solutions"] = {
        "schema": "notlight.math.solutions",
        "version": 1,
        "kind": "periodic_families",
        "symbols": [symbol.name],
        "families": families,
        "branches": [],
    }
    return result


def _finite_single_solutions(request_id: str, operation: str, symbol: sp.Symbol, values: list[sp.Basic]) -> dict[str, Any]:
    _ensure_real_values(values, code="outside_real_domain")
    equations = [sp.Eq(symbol, value, evaluate=False) for value in values]
    result = _success(request_id, operation, "finite_solutions", equations)
    result["solutions"] = {
        "schema": "notlight.math.solutions",
        "version": 1,
        "kind": "finite_solutions",
        "symbols": [symbol.name],
        "branches": [
            {"assignments": [{"symbol": symbol.name, "value": _from_sympy(value)}]}
            for value in values
        ],
    }
    return result


def _school_system_latex(equations: list[sp.Basic], parameters: list[sp.Symbol] | None = None) -> str:
    """Compact renderer-facing LaTeX for a school equation system.

    Use MiTeX's native `cases` environment as the one canonical presentation.
    The mathematical brace is therefore owned and sized by MiTeX/Typst; NotLight
    never injects a replacement SVG path or a synthetic invisible right delimiter.
    """
    rows: list[str] = []
    for equation in equations:
        if isinstance(equation, Equality):
            rows.append(rf"{sp.latex(equation.lhs)} & = {sp.latex(equation.rhs)}")
        elif isinstance(equation, Unequality):
            rows.append(rf"{sp.latex(equation.lhs)} & \ne {sp.latex(equation.rhs)}")
        else:
            rows.append(sp.latex(equation))
    for parameter in parameters or []:
        rows.append(rf"{sp.latex(parameter)} & \in \mathbb{{R}}")
    if not rows:
        return r"\varnothing"
    return r"\begin{cases}" + r" \\ ".join(rows) + r"\end{cases}"


def _finite_system_solutions(request_id: str, operation: str, symbols: list[sp.Symbol], tuples: list[tuple[sp.Basic, ...]]) -> dict[str, Any]:
    symbol_set = set(symbols)
    parameter_symbols = sorted(
        set().union(*(value.free_symbols.intersection(symbol_set) for values in tuples for value in values)),
        key=lambda item: item.name,
    ) if tuples else []
    is_parametric = bool(parameter_symbols)
    branches: list[dict[str, Any]] = []
    branch_conditions: list[sp.Basic] = []
    single_branch_equations: list[sp.Basic] = []
    for values in tuples:
        _ensure_real_values(list(values), code="outside_real_domain")
        assignments: list[dict[str, Any]] = []
        equations: list[sp.Basic] = []
        for symbol, value in zip(symbols, values, strict=True):
            if symbol in parameter_symbols and value == symbol:
                continue
            assignments.append({"symbol": symbol.name, "value": _from_sympy(value)})
            equations.append(sp.Eq(symbol, value, evaluate=False))
        branch_payload: dict[str, Any] = {"assignments": assignments}
        if is_parametric:
            branch_payload["parameters"] = [
                {"symbol": parameter.name, "domain": DOMAIN_REAL}
                for parameter in parameter_symbols
            ]
        branches.append(branch_payload)
        if equations:
            branch_conditions.append(equations[0] if len(equations) == 1 else sp.And(*equations))
        else:
            branch_conditions.append(sp.true)
        if len(tuples) == 1:
            single_branch_equations = equations
    if not branch_conditions:
        return _special_solve_success(request_id, operation, "empty_set", [symbol.name for symbol in symbols], r"\varnothing", "∅")
    combined = branch_conditions[0] if len(branch_conditions) == 1 else sp.Or(*branch_conditions)
    result_kind = "parametric_system_family" if is_parametric else "finite_system_solutions"
    if combined == sp.true:
        result = _special_solve_success(
            request_id,
            operation,
            result_kind,
            [symbol.name for symbol in symbols],
            r"\mathbb{R}^{%d}" % len(symbols),
            f"ℝ^{len(symbols)}",
        )
    else:
        result = _success(request_id, operation, result_kind, [combined])
    if len(tuples) == 1:
        latex_parts = [sp.latex(equation) for equation in single_branch_equations]
        plain_parts = [_plain_expression(equation) for equation in single_branch_equations]
        for parameter in parameter_symbols:
            latex_parts.append(rf"{sp.latex(parameter)} \in \mathbb{{R}}")
            plain_parts.append(f"{parameter.name} ∈ ℝ")
        if latex_parts:
            result["representations"] = {
                "latex": _school_system_latex(single_branch_equations, parameter_symbols),
                "plain": "\n".join(plain_parts),
            }
    result["solutions"] = {
        "schema": "notlight.math.solutions",
        "version": 1,
        "kind": result_kind,
        "symbols": [symbol.name for symbol in symbols],
        "parameters": [
            {"symbol": parameter.name, "domain": DOMAIN_REAL}
            for parameter in parameter_symbols
        ],
        "branches": branches,
    }
    return result


def _flatten_relation_conditions(expressions: list[sp.Basic]) -> list[sp.Basic]:
    relation_types = (Equality, Unequality, StrictLessThan, LessThan, StrictGreaterThan, GreaterThan)
    flattened: list[sp.Basic] = []

    def visit(expression: sp.Basic) -> None:
        if isinstance(expression, relation_types):
            flattened.append(expression)
            return
        if expression.func == sp.And:
            for child in expression.args:
                visit(child)
            return
        raise ProtocolError("solve_requires_conjunction", "Solve accepts relations and conjunctions of school-math relations.")

    for expression in expressions:
        visit(expression)
    return flattened


def _school_interval_representation(condition: sp.Basic, symbol: sp.Symbol) -> tuple[str, str] | None:
    if condition.func != sp.And or len(condition.args) != 2:
        return None
    lower: tuple[sp.Basic, bool] | None = None
    upper: tuple[sp.Basic, bool] | None = None
    for relation in condition.args:
        if not isinstance(relation, (StrictLessThan, LessThan, StrictGreaterThan, GreaterThan)):
            return None
        if relation.lhs == symbol and symbol not in relation.rhs.free_symbols:
            if isinstance(relation, (StrictGreaterThan, GreaterThan)):
                lower = (relation.rhs, isinstance(relation, GreaterThan))
            else:
                upper = (relation.rhs, isinstance(relation, LessThan))
        elif relation.rhs == symbol and symbol not in relation.lhs.free_symbols:
            if isinstance(relation, (StrictLessThan, LessThan)):
                lower = (relation.lhs, isinstance(relation, LessThan))
            else:
                upper = (relation.lhs, isinstance(relation, GreaterThan))
        else:
            return None
    if lower is None or upper is None:
        return None
    lower_value, lower_inclusive = lower
    upper_value, upper_inclusive = upper
    plain_left = "<=" if lower_inclusive else "<"
    plain_right = "<=" if upper_inclusive else "<"
    latex_left = r"\leq" if lower_inclusive else "<"
    latex_right = r"\leq" if upper_inclusive else "<"
    plain = f"{lower_value} {plain_left} {symbol} {plain_right} {upper_value}"
    latex = rf"{sp.latex(lower_value)} {latex_left} {sp.latex(symbol)} {latex_right} {sp.latex(upper_value)}"
    return latex, plain


def _solve_condition(request_id: str, operation: str, relations: list[sp.Basic], symbol: sp.Symbol) -> dict[str, Any]:
    try:
        reduced = sp.reduce_inequalities(relations, symbol)
    except (NotImplementedError, ValueError) as error:
        raise ProtocolError("unsupported_solution_set", "This school-math inequality is not supported by the current SymPy adapter.") from error
    if reduced == sp.false:
        return _special_solve_success(request_id, operation, "empty_set", [symbol.name], r"\varnothing", "∅")
    if reduced == sp.true:
        return _special_solve_success(request_id, operation, "all_reals", [symbol.name], rf"{sp.latex(symbol)} \in \mathbb{{R}}", f"{symbol.name} ∈ ℝ")
    result = _success(request_id, operation, "condition", [reduced])
    interval_representation = _school_interval_representation(reduced, symbol)
    if interval_representation is not None:
        result["representations"] = {"latex": interval_representation[0], "plain": interval_representation[1]}
    result["solutions"] = {
        "schema": "notlight.math.solutions",
        "version": 1,
        "kind": "condition",
        "symbols": [symbol.name],
        "condition": _from_sympy(reduced),
        "branches": [],
    }
    return result


def _transform_with_contract_fallback(expression: sp.Basic, transform: Callable[[sp.Basic], sp.Basic]) -> sp.Basic:
    transformed = transform(expression)
    try:
        _from_sympy(transformed)
        return transformed
    except ProtocolError as error:
        if error.code not in {"unsupported_result", "result_too_complex"}:
            raise
    # A provider rewrite is not allowed to make an otherwise valid NotLight
    # expression unrepresentable. Returning the original semantic expression is
    # safer than surfacing a provider-specific Piecewise/sign rewrite.
    _from_sympy(expression)
    return expression


def _rewrite_odd_root_inequality(node: dict[str, Any]) -> dict[str, Any]:
    if node.get("type") != "relation" or node.get("op") not in {"lt", "le", "gt", "ge"}:
        return node
    left = node.get("left")
    right = node.get("right")
    if not isinstance(left, dict) or not isinstance(right, dict):
        return node
    if left.get("type") == "root":
        degree = int(left.get("degree", 0))
        if degree >= 3 and degree % 2 == 1:
            return {
                "type": "relation", "op": node["op"],
                "left": left["radicand"],
                "right": {"type": "pow", "base": right, "exponent": {"type": "number", "value": str(degree)}},
            }
    if right.get("type") == "root":
        degree = int(right.get("degree", 0))
        if degree >= 3 and degree % 2 == 1:
            return {
                "type": "relation", "op": node["op"],
                "left": {"type": "pow", "base": left, "exponent": {"type": "number", "value": str(degree)}},
                "right": right["radicand"],
            }
    return node




def _unit_fraction_denominator(node: Any) -> int | None:
    """Return n for the exact Math Contract fraction 1/n, otherwise None."""
    if not isinstance(node, dict) or node.get("type") != "div":
        return None
    numerator = node.get("numerator")
    denominator = node.get("denominator")
    if not isinstance(numerator, dict) or not isinstance(denominator, dict):
        return None
    if numerator.get("type") != "number" or str(numerator.get("value", "")) != "1":
        return None
    if denominator.get("type") != "number":
        return None
    text = str(denominator.get("value", ""))
    if not text.isdigit():
        return None
    degree = int(text)
    return degree if 3 <= degree <= MAX_ROOT_DEGREE else None


def _single_function_argument(node: Any, name: str) -> dict[str, Any] | None:
    if not isinstance(node, dict) or node.get("type") != "function" or node.get("name") != name:
        return None
    args = node.get("args")
    if not isinstance(args, list) or len(args) != 1 or not isinstance(args[0], dict):
        return None
    return args[0]


def _canonicalize_indexed_root_core_wire_ast(node: dict[str, Any]) -> dict[str, Any]:
    """Restore indexed-root transport carriers to first-class root semantics.

    v51 deliberately needs no named helper function for indexed roots. Even roots
    travel as a**(1/n). Odd roots travel as the arithmetic carrier

        a / (a**(n - 1))**(1/n)

    which uses only the baseline div/pow/number node vocabulary. The carrier is
    recognized here after validation but before SymPy conversion, so zero keeps
    the exact school-root meaning instead of exposing the carrier's removable
    singularity. The short-lived v50 sign(a)*abs(a)**(1/n) spelling remains
    accepted for durable/backward-compatible requests.
    """
    result = dict(node)
    for key in ("arg", "numerator", "denominator", "base", "exponent", "radicand", "left", "right"):
        child = result.get(key)
        if isinstance(child, dict):
            result[key] = _canonicalize_indexed_root_core_wire_ast(child)
    args = result.get("args")
    if isinstance(args, list):
        result["args"] = [
            _canonicalize_indexed_root_core_wire_ast(child) if isinstance(child, dict) else child
            for child in args
        ]

    if result.get("type") == "pow":
        degree = _unit_fraction_denominator(result.get("exponent"))
        base = result.get("base")
        if degree is not None and degree % 2 == 0 and isinstance(base, dict):
            return {"type": "root", "radicand": base, "degree": degree}
        return result

    # v51 odd-root arithmetic carrier:
    #   a / (a**(n - 1))**(1/n)
    if result.get("type") == "div":
        radicand = result.get("numerator")
        denominator = result.get("denominator")
        if isinstance(radicand, dict) and isinstance(denominator, dict) and denominator.get("type") == "pow":
            degree = _unit_fraction_denominator(denominator.get("exponent"))
            even_power = denominator.get("base")
            if degree is not None and degree % 2 == 1 and isinstance(even_power, dict) and even_power.get("type") == "pow":
                even_power_base = even_power.get("base")
                even_power_exponent = even_power.get("exponent")
                if (
                    even_power_base == radicand
                    and isinstance(even_power_exponent, dict)
                    and even_power_exponent.get("type") == "number"
                    and str(even_power_exponent.get("value", "")) == str(degree - 1)
                ):
                    return {"type": "root", "radicand": radicand, "degree": degree}
        return result

    # Backward compatibility for v50's sign/abs carrier.
    if result.get("type") != "mul":
        return result
    mul_args = result.get("args")
    if not isinstance(mul_args, list) or len(mul_args) != 2:
        return result

    for sign_candidate, power_candidate in ((mul_args[0], mul_args[1]), (mul_args[1], mul_args[0])):
        radicand = _single_function_argument(sign_candidate, "sign")
        if radicand is None or not isinstance(power_candidate, dict) or power_candidate.get("type") != "pow":
            continue
        abs_radicand = _single_function_argument(power_candidate.get("base"), "abs")
        degree = _unit_fraction_denominator(power_candidate.get("exponent"))
        if abs_radicand == radicand and degree is not None and degree % 2 == 1:
            return {"type": "root", "radicand": radicand, "degree": degree}
    return result

def _canonicalize_legacy_root_wire_ast(node: dict[str, Any]) -> dict[str, Any]:
    """Canonicalize legacy v1 root function calls to first-class roots.

    Current NotLight deliberately uses these stable v1 function spellings on the
    process boundary for compatibility, while keeping first-class NODE_ROOT inside
    the application. Canonicalize immediately after validation so every solver and
    result path still sees one semantic root node.
    """
    result = dict(node)
    for key in ("arg", "numerator", "denominator", "base", "exponent", "radicand", "left", "right"):
        child = result.get(key)
        if isinstance(child, dict):
            result[key] = _canonicalize_legacy_root_wire_ast(child)
    args = result.get("args")
    if isinstance(args, list):
        result["args"] = [_canonicalize_legacy_root_wire_ast(child) if isinstance(child, dict) else child for child in args]
    if result.get("type") != "function":
        return result
    name = result.get("name")
    args = result.get("args")
    if name == "sqrt" and isinstance(args, list) and len(args) == 1 and isinstance(args[0], dict):
        return {"type": "root", "radicand": args[0], "degree": 2}
    if name == "root" and isinstance(args, list) and len(args) == 2 and isinstance(args[0], dict) and isinstance(args[1], dict):
        degree_node = args[1]
        if degree_node.get("type") == "number":
            degree_text = str(degree_node.get("value", ""))
            if degree_text.isdigit() and 2 <= int(degree_text) <= MAX_ROOT_DEGREE:
                return {"type": "root", "radicand": args[0], "degree": int(degree_text)}
    return result


def _canonicalize_school_root_ast(node: dict[str, Any]) -> dict[str, Any]:
    """Return an equivalent real-domain AST with school-canonical root identities.

    This runs before SymPy conversion so the Math Contract, not provider rewrite
    heuristics, owns identities such as odd/even n-th roots of exact n-th powers.
    """
    kind = node.get("type")
    result = dict(node)
    for key in ("arg", "numerator", "denominator", "base", "exponent", "radicand", "left", "right"):
        child = result.get(key)
        if isinstance(child, dict):
            result[key] = _canonicalize_school_root_ast(child)
    args = result.get("args")
    if isinstance(args, list):
        result["args"] = [_canonicalize_school_root_ast(child) if isinstance(child, dict) else child for child in args]
    if kind != "root":
        return result
    degree = int(result.get("degree", 0))
    radicand = result.get("radicand")
    if not isinstance(radicand, dict) or radicand.get("type") != "pow":
        return result
    exponent = radicand.get("exponent")
    if not isinstance(exponent, dict) or exponent.get("type") != "number":
        return result
    exponent_text = str(exponent.get("value", ""))
    if not exponent_text.isdigit():
        return result
    exponent_value = int(exponent_text)
    if exponent_value <= 0 or exponent_value % degree != 0:
        return result
    quotient = exponent_value // degree
    base = radicand.get("base")
    if not isinstance(base, dict):
        return result
    reduced: dict[str, Any] = base if quotient == 1 else {
        "type": "pow",
        "base": base,
        "exponent": {"type": "number", "value": str(quotient)},
    }
    # In the real school domain: odd roots preserve sign; even roots return the
    # principal non-negative value. This generalizes √[n]{a^n} and also keeps
    # higher exact multiples canonical, e.g. √[4]{x^8} = x^2 after simplify.
    if degree % 2 == 1:
        return reduced
    return {"type": "function", "name": "abs", "args": [reduced]}


def _verify_equality_candidate(relation: Equality, symbol: sp.Symbol, value: sp.Basic) -> bool:
    """Verify an algebraicized radical candidate against the original equality."""
    try:
        lhs = sp.simplify(relation.lhs.subs(symbol, value))
        rhs = sp.simplify(relation.rhs.subs(symbol, value))
    except (TypeError, ValueError, ZeroDivisionError):
        return False
    if lhs.has(sp.zoo, sp.nan, sp.oo, -sp.oo) or rhs.has(sp.zoo, sp.nan, sp.oo, -sp.oo):
        return False
    if lhs.is_real is False or rhs.is_real is False:
        return False
    difference = sp.simplify(lhs - rhs)
    return bool(difference == 0 or difference.is_zero is True)


def _verify_system_candidate(relations: list[sp.Basic], symbols: list[sp.Symbol], values: tuple[sp.Basic, ...]) -> bool:
    substitutions = dict(zip(symbols, values, strict=True))
    for relation in relations:
        if not isinstance(relation, Equality):
            return False
        try:
            lhs = sp.simplify(relation.lhs.subs(substitutions))
            rhs = sp.simplify(relation.rhs.subs(substitutions))
        except (TypeError, ValueError, ZeroDivisionError):
            return False
        if lhs.has(sp.zoo, sp.nan, sp.oo, -sp.oo) or rhs.has(sp.zoo, sp.nan, sp.oo, -sp.oo):
            return False
        if lhs.is_real is False or rhs.is_real is False:
            return False
        difference = sp.simplify(lhs - rhs)
        if not (difference == 0 or difference.is_zero is True):
            return False
    return True


def _direct_root_algebraic_expression(node: dict[str, Any]) -> sp.Basic | None:
    """Algebraic candidate equation for a direct real-root equality.

    The returned expression is only a candidate generator.  Every solution is
    verified against the original equality before it is exposed to NotLight.
    """
    if node.get("type") != "relation" or node.get("op") != "eq":
        return None
    left = node.get("left")
    right = node.get("right")
    if not isinstance(left, dict) or not isinstance(right, dict):
        return None
    left_is_root = left.get("type") == "root"
    right_is_root = right.get("type") == "root"
    if not left_is_root and not right_is_root:
        return None
    if left_is_root and right_is_root and int(left.get("degree", 0)) == int(right.get("degree", -1)):
        return _to_sympy(left["radicand"]) - _to_sympy(right["radicand"])
    if left_is_root:
        degree = int(left["degree"])
        return _to_sympy(left["radicand"]) - sp.Pow(_to_sympy(right), degree)
    degree = int(right["degree"])
    return _to_sympy(right["radicand"]) - sp.Pow(_to_sympy(left), degree)


def _direct_root_equation_solution_set(node: dict[str, Any], symbol: sp.Symbol) -> sp.Set | None:
    """Solve a direct n-th-root equality by algebraicization + exact verification.

    SymPy's internal spelling for real odd roots contains Abs/sign and its solveset
    behaviour can vary by expression shape.  School math has a simpler contract:
    if an equality directly places a real n-th root on one side, raise the other
    side to n, solve the algebraic equation, then verify every candidate in the
    original real-root equality.  Verification removes all extraneous even-root
    candidates and also protects rational/domain edge cases.
    """
    if node.get("type") != "relation" or node.get("op") != "eq":
        return None
    left = node.get("left")
    right = node.get("right")
    if not isinstance(left, dict) or not isinstance(right, dict):
        return None
    left_is_root = left.get("type") == "root"
    right_is_root = right.get("type") == "root"
    if not left_is_root and not right_is_root:
        return None
    original = _to_sympy(node)
    if not isinstance(original, Equality):
        return None

    candidate_expression = _direct_root_algebraic_expression(node)
    if candidate_expression is None:
        return None
    try:
        candidates = sp.solveset(candidate_expression, symbol, domain=sp.S.Reals)
    except (NotImplementedError, ValueError):
        return None
    if candidates == sp.S.EmptySet:
        return sp.S.EmptySet
    if not isinstance(candidates, FiniteSet):
        return None
    verified = [value for value in candidates if _verify_equality_candidate(original, symbol, value)]
    return FiniteSet(*verified) if verified else sp.S.EmptySet


def _verified_radical_solve_fallback(node: dict[str, Any], symbol: sp.Symbol) -> sp.Set | None:
    """Fallback for school radical equations that SymPy solveset leaves symbolic.

    The Math Contract owns real-root semantics. We therefore let SymPy generate
    bounded algebraic candidates, but every candidate is checked against the
    original real-root equality before it can cross the process boundary.
    """
    if node.get("type") != "relation" or node.get("op") != "eq" or not _ast_contains_type(node, "root"):
        return None
    original = _to_sympy(node)
    if not isinstance(original, Equality):
        return None
    try:
        raw = sp.solve(original, symbol, check=False)
    except (NotImplementedError, ValueError, TypeError):
        return None
    if not isinstance(raw, list) or len(raw) > 64:
        return None
    candidates: list[sp.Basic] = []
    for value in raw:
        if isinstance(value, dict):
            value = value.get(symbol)
        if not isinstance(value, sp.Basic) or value.free_symbols:
            continue
        if _verify_equality_candidate(original, symbol, value):
            candidates.append(sp.simplify(value))
    if not raw:
        return sp.S.EmptySet
    if not candidates:
        return sp.S.EmptySet
    return FiniteSet(*candidates)

def _validate_wire_envelope(request: dict[str, Any]) -> None:
    wire = request.get("wire")
    if wire is None:
        # Canonical protocol-v1 requests carry Math Contract directly. Root degree
        # is an integer Math Contract field, not a separate transport dialect.
        return
    if not isinstance(wire, dict):
        raise ProtocolError("invalid_protocol", "Math compute wire descriptor must be an object.")
    if wire.get("schema") != WIRE_SCHEMA or wire.get("version") != WIRE_VERSION:
        raise ProtocolError("invalid_protocol", "Unsupported Math Compute wire schema/version.")
    # Accept the short-lived v47 decimal-string descriptor for compatibility.
    # _wire_root_degree() canonicalizes both representations before validation.
    if wire.get("root_degree") not in {"decimal-string", ROOT_DEGREE_ENCODING}:
        raise ProtocolError("invalid_protocol", "Unsupported root-degree wire encoding.")


def _compute(request: dict[str, Any]) -> dict[str, Any]:
    if request.get("type") != "request" or request.get("protocol_version") != PROTOCOL_VERSION:
        raise ProtocolError("invalid_protocol", "Unsupported request envelope.")
    _validate_wire_envelope(request)
    request_id = str(request.get("request_id", "")).strip()
    if not request_id or len(request_id) > 128:
        raise ProtocolError("invalid_request", "request_id is required.")
    operation = str(request.get("operation", "")).strip().lower()
    if operation not in SUPPORTED_OPERATIONS:
        raise ProtocolError("unsupported_operation", "Unsupported math computation operation.")
    document = _validate_math_document(request.get("math"))
    source_nodes: list[dict[str, Any]] = [
        _canonicalize_school_root_ast(
            _canonicalize_legacy_root_wire_ast(_canonicalize_indexed_root_core_wire_ast(node))
        )
        for node in document["expressions"]
    ]
    compute_nodes = [_rewrite_odd_root_inequality(node) for node in source_nodes] if operation == "solve" else source_nodes
    expressions = [_to_sympy(node) for node in compute_nodes]

    if operation == "solve":
        if not expressions:
            raise ProtocolError("solve_requires_relation", "Solve requires one relation or a system of relations.")
        relations = _flatten_relation_conditions(expressions)
        if not relations:
            raise ProtocolError("solve_requires_relation", "Solve requires one relation or a system of relations.")
        free_symbols = sorted(set().union(*(expression.free_symbols for expression in relations)), key=lambda item: item.name)
        free_names = [symbol.name for symbol in free_symbols]
        requested_symbol = str(request.get("symbol", "")).strip()

        if len(relations) == 1:
            relation = relations[0]
            if requested_symbol:
                requested_symbol = _safe_symbol(requested_symbol)
                if requested_symbol not in free_names:
                    raise ProtocolError("solve_symbol_missing", "Requested unknown is not present in the relation.")
                symbol = next(item for item in free_symbols if item.name == requested_symbol)
            elif len(free_symbols) == 1:
                symbol = free_symbols[0]
            else:
                raise ProtocolError("solve_requires_one_unknown", "A single relation requires exactly one unknown unless NotLight explicitly selects one.")
            if isinstance(relation, Equality):
                direct_root_set = _direct_root_equation_solution_set(source_nodes[0], symbol)
                solution_set = direct_root_set if direct_root_set is not None else sp.solveset(relation.lhs - relation.rhs, symbol, domain=sp.S.Reals)
                if not isinstance(solution_set, FiniteSet) and solution_set not in {sp.S.EmptySet, sp.S.Reals}:
                    radical_fallback = _verified_radical_solve_fallback(source_nodes[0], symbol)
                    if radical_fallback is not None:
                        solution_set = radical_fallback
                if solution_set == sp.S.EmptySet:
                    return _special_solve_success(request_id, operation, "empty_set", [symbol.name], r"\varnothing", "∅")
                if solution_set == sp.S.Reals:
                    return _special_solve_success(request_id, operation, "all_reals", [symbol.name], rf"{sp.latex(symbol)} \in \mathbb{{R}}", f"{symbol.name} ∈ ℝ")
                if isinstance(solution_set, FiniteSet):
                    values = list(solution_set)
                    source_relation = _to_sympy(source_nodes[0])
                    if isinstance(source_relation, Equality):
                        values = [value for value in values if _verify_equality_candidate(source_relation, symbol, value)]
                    if len(values) > 32:
                        raise ProtocolError("result_too_complex", "Solve result contains too many roots for the bounded contract.")
                    if not values:
                        return _special_solve_success(request_id, operation, "empty_set", [symbol.name], r"\varnothing", "∅")
                    return _finite_single_solutions(request_id, operation, symbol, values)
                periodic_result = _periodic_solution_families(request_id, operation, symbol, solution_set)
                if periodic_result is not None:
                    return periodic_result
                raise ProtocolError("unsupported_solution_set", f"Current Solve cannot represent {type(solution_set).__name__} yet.")
            return _solve_condition(request_id, operation, [relation], symbol)

        # Multiple relations are a first-class school-math system.  Equality
        # systems may contain several unknowns; inequality/mixed systems are
        # currently supported when they reduce to one real unknown.
        if len(free_symbols) == 1:
            return _solve_condition(request_id, operation, relations, free_symbols[0])
        if not all(isinstance(expression, Equality) for expression in relations):
            raise ProtocolError("unsupported_multivariable_inequality_system", "Multi-variable inequality systems are outside the current compute adapter.")
        if not 1 <= len(free_symbols) <= 8:
            raise ProtocolError("solve_system_size", "Equation systems support 1..8 unknowns in the bounded school-math compute contract.")
        if len(relations) > 16:
            raise ProtocolError("solve_system_size", "Equation system exceeds the expression limit.")
        equations: list[sp.Basic] = []
        for source_node, relation in zip(source_nodes, relations, strict=True):
            root_candidate = _direct_root_algebraic_expression(source_node)
            equations.append(root_candidate if root_candidate is not None else relation.lhs - relation.rhs)
        try:
            solution_set = sp.nonlinsolve(equations, free_symbols)
        except (NotImplementedError, ValueError) as error:
            raise ProtocolError("unsupported_solution_set", "This equation system is not supported by the current SymPy adapter.") from error
        if solution_set == sp.S.EmptySet:
            return _special_solve_success(request_id, operation, "empty_set", free_names, r"\varnothing", "∅")
        if not isinstance(solution_set, FiniteSet):
            raise ProtocolError("unsupported_solution_family", f"Current system Solve cannot represent {type(solution_set).__name__} yet.")
        tuples: list[tuple[sp.Basic, ...]] = []
        for raw_solution in solution_set:
            if isinstance(raw_solution, sp.Tuple):
                values = tuple(raw_solution)
            elif len(free_symbols) == 1:
                values = (raw_solution,)
            else:
                raise ProtocolError("unsupported_solution_family", "Unexpected system solution shape.")
            if len(values) != len(free_symbols):
                raise ProtocolError("unsupported_solution_family", "Incomplete system solution is not representable yet.")
            if _verify_system_candidate(relations, free_symbols, values):
                tuples.append(values)
        if len(tuples) > 32:
            raise ProtocolError("result_too_complex", "System Solve returned too many solution branches.")
        return _finite_system_solutions(request_id, operation, free_symbols, tuples)

    if operation == "evaluate":
        if len(expressions) != 1 or isinstance(expressions[0], (Equality, Unequality, StrictLessThan, LessThan, StrictGreaterThan, GreaterThan)):
            raise ProtocolError("evaluate_requires_expression", "Evaluate requires exactly one expression.")
        if expressions[0].free_symbols:
            raise ProtocolError("evaluate_requires_constant_expression", "Evaluate requires an expression without unknowns.")
        if _contains_undefined_function(expressions[0]):
            raise ProtocolError("evaluate_requires_known_expression", "Evaluate cannot assign a value to an undefined named function.")
        evaluated = sp.simplify(expressions[0])
        _ensure_real_values([evaluated])
        return _success(request_id, operation, "expression", [evaluated])

    transforms: dict[str, Callable[[sp.Basic], sp.Basic]] = {
        "simplify": sp.simplify,
        "factor": sp.factor,
        "expand": sp.expand,
    }
    transform = transforms[operation]
    transformed = [
        _transform_relation(expression, lambda value: _transform_with_contract_fallback(value, transform))
        for expression in expressions
    ]
    return _success(request_id, operation, "document", transformed)


def _current_wire_descriptor() -> dict[str, Any]:
    return {
        "schema": WIRE_SCHEMA,
        "version": WIRE_VERSION,
        "root_degree": ROOT_DEGREE_ENCODING,
    }


def _root_transport_smoke_requests() -> list[tuple[dict[str, Any], str]]:
    """Exact GUI regressions in the compatibility representation Godot sends.

    The historical failure was precisely at this boundary: GUI requests carried a
    first-class `type = "root"` node (and later a named `root` function) to peers
    that did not accept those additions. Startup smoke therefore uses the exact
    v51 wire vocabulary: function("sqrt") for square roots and function-free core
    arithmetic carriers for indexed roots.
    """
    x = {"type": "symbol", "name": "x"}
    sqrt_x_plus_one = {
        "type": "function",
        "name": "sqrt",
        "args": [{"type": "add", "args": [x, {"type": "number", "value": "1"}]}],
    }
    sqrt_x_minus_two = {
        "type": "function",
        "name": "sqrt",
        "args": [{
            "type": "add",
            "args": [x, {"type": "neg", "arg": {"type": "number", "value": "2"}}],
        }],
    }
    cube_radicand = {"type": "neg", "arg": {"type": "number", "value": "216"}}
    cube_root_minus_216 = {
        "type": "div",
        "numerator": cube_radicand,
        "denominator": {
            "type": "pow",
            "base": {
                "type": "pow",
                "base": cube_radicand,
                "exponent": {"type": "number", "value": "2"},
            },
            "exponent": {
                "type": "div",
                "numerator": {"type": "number", "value": "1"},
                "denominator": {"type": "number", "value": "3"},
            },
        },
    }
    return [
        ({
            "type": "request",
            "protocol_version": PROTOCOL_VERSION,
            "request_id": "startup-root-simple",
            "operation": "solve",
            "math": _math_document([{
                "type": "relation", "op": "eq",
                "left": sqrt_x_plus_one,
                "right": {"type": "number", "value": "3"},
            }]),
            "symbol": "x",
        }, "x = 8"),
        ({
            "type": "request",
            "protocol_version": PROTOCOL_VERSION,
            "request_id": "startup-root-multi",
            "operation": "solve",
            "math": _math_document([{
                "type": "relation", "op": "eq",
                "left": {"type": "add", "args": [sqrt_x_plus_one, sqrt_x_minus_two]},
                "right": {"type": "number", "value": "3"},
            }]),
            "symbol": "x",
        }, "x = 3"),
        ({
            "type": "request",
            "protocol_version": PROTOCOL_VERSION,
            "request_id": "startup-root-cube-evaluate",
            "operation": "evaluate",
            "math": _math_document([cube_root_minus_216]),
            "symbol": "",
        }, "-6"),
    ]


def _run_root_transport_smoke() -> None:
    for raw_request, expected_plain in _root_transport_smoke_requests():
        # Exercise the same UTF-8 JSON data model as --serve rather than calling
        # _compute with hand-owned Python objects only.
        encoded_request = json.dumps(raw_request, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        request = json.loads(encoded_request.decode("utf-8"))
        result = _compute(request)
        encoded_result = json.dumps(result, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        decoded_result = json.loads(encoded_result.decode("utf-8"))
        actual_plain = decoded_result.get("representations", {}).get("plain", "")
        if not decoded_result.get("ok") or actual_plain != expected_plain:
            raise RuntimeError(
                f"root transport smoke failed for {raw_request['request_id']}: "
                f"expected {expected_plain!r}, got {actual_plain!r}"
            )
        runtime = decoded_result.get("runtime", {})
        if (
            runtime.get("sidecar_build") != SIDECAR_BUILD_ID
            or runtime.get("root_wire") != ROOT_DEGREE_ENCODING
        ):
            raise RuntimeError("root transport smoke returned the wrong sidecar/wire identity")


def _error_payload(request: Any, error: ProtocolError) -> dict[str, Any]:
    request_id = str(request.get("request_id", "")) if isinstance(request, dict) else ""
    operation = str(request.get("operation", "")) if isinstance(request, dict) else ""
    return {
        "type": "result",
        "protocol_version": PROTOCOL_VERSION,
        "request_id": request_id,
        "operation": operation,
        "ok": False,
        "error_code": error.code,
        "detail": error.detail,
        "runtime": _result_runtime(),
    }


def _write_event(payload: dict[str, Any]) -> None:
    encoded = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
    if len(encoded.encode("utf-8")) > MAX_OUTPUT_BYTES:
        encoded = json.dumps(_error_payload(payload, ProtocolError("result_too_large", "Result exceeds the sidecar output limit.")), ensure_ascii=False, separators=(",", ":"))
    sys.stdout.write(encoded + "\n")
    sys.stdout.flush()


def _serve() -> int:
    try:
        _run_root_transport_smoke()
    except Exception as error:
        print(f"compute_startup_root_smoke_failed: {type(error).__name__}: {error}", file=sys.stderr, flush=True)
        return 5
    _write_event({"type": "ready", "protocol_version": PROTOCOL_VERSION, "runtime": _result_runtime(), "network": "disabled"})
    for raw_line in sys.stdin.buffer:
        if len(raw_line) > MAX_INPUT_BYTES:
            _write_event(_error_payload({}, ProtocolError("request_too_large", "Request exceeds the sidecar input limit.")))
            continue
        try:
            request = json.loads(raw_line.decode("utf-8"))
            if not isinstance(request, dict):
                raise ProtocolError("invalid_protocol", "Request must be a JSON object.")
            _write_event(_compute(request))
        except ProtocolError as error:
            _write_event(_error_payload(locals().get("request", {}), error))
        except (json.JSONDecodeError, UnicodeDecodeError):
            _write_event(_error_payload({}, ProtocolError("invalid_json", "Request is not valid UTF-8 JSON.")))
        except Exception as error:  # defensive process boundary; no traceback crosses protocol
            print(f"compute_internal_error: {type(error).__name__}: {error}", file=sys.stderr, flush=True)
            _write_event(_error_payload(locals().get("request", {}), ProtocolError("internal_error", "The local computation backend failed.")))
    return 0


def _self_test() -> int:
    if sp.__version__ != "1.14.0":
        print(json.dumps({"ok": False, "error": "unexpected_sympy_version", "actual": sp.__version__}))
        return 2
    if mp.__version__ != "1.3.0":
        print(json.dumps({"ok": False, "error": "unexpected_mpmath_version", "actual": mp.__version__}))
        return 2
    try:
        _run_root_transport_smoke()
    except Exception as error:
        print(json.dumps({"ok": False, "error": "root_transport_smoke_failed", "detail": str(error)}, ensure_ascii=False))
        return 3
    x = {"type": "symbol", "name": "x"}
    equation = {
        "type": "relation", "op": "eq",
        "left": {"type": "add", "args": [{"type": "mul", "args": [{"type": "number", "value": "2"}, x]}, {"type": "number", "value": "5"}]},
        "right": {"type": "number", "value": "17"},
    }
    request = {
        "type": "request", "protocol_version": PROTOCOL_VERSION, "request_id": "self-test",
        "operation": "solve", "math": _math_document([equation]), "symbol": "x",
    }
    result = _compute(request)
    if not result.get("ok") or "x = 6" not in result.get("representations", {}).get("plain", ""):
        print(json.dumps({"ok": False, "error": "solve_smoke_failed", "result": result}, ensure_ascii=False))
        return 3
    root_request = {
        "type": "request", "protocol_version": PROTOCOL_VERSION, "request_id": "self-test-root",
        "operation": "solve",
        "math": _math_document([{
            "type": "relation", "op": "eq",
            "left": {"type": "root", "radicand": x, "degree": 3},
            "right": {"type": "neg", "arg": {"type": "number", "value": "2"}},
        }]),
        "symbol": "x",
    }
    root_result = _compute(root_request)
    if not root_result.get("ok") or root_result.get("representations", {}).get("plain", "") != "x = -8":
        print(json.dumps({"ok": False, "error": "root_solve_smoke_failed", "result": root_result}, ensure_ascii=False))
        return 3
    # Legacy-wire compatibility smoke: older Formula/runtime builds encoded roots
    # as an allow-listed root(...) function call. Keep accepting that spelling at
    # the sidecar boundary even though current Godot sends first-class NODE_ROOT.
    wire_root_request = {
        "type": "request", "protocol_version": PROTOCOL_VERSION, "request_id": "self-test-wire-root",
        "operation": "solve",
        "math": _math_document([{
            "type": "relation", "op": "eq",
            "left": {"type": "function", "name": "root", "args": [x, {"type": "number", "value": "3"}]},
            "right": {"type": "neg", "arg": {"type": "number", "value": "2"}},
        }]),
        "symbol": "x",
    }
    wire_root_result = _compute(wire_root_request)
    if not wire_root_result.get("ok") or wire_root_result.get("representations", {}).get("plain", "") != "x = -8":
        print(json.dumps({"ok": False, "error": "wire_root_solve_smoke_failed", "result": wire_root_result}, ensure_ascii=False))
        return 3
    even_root_request = {
        "type": "request", "protocol_version": PROTOCOL_VERSION, "request_id": "self-test-even-root",
        "operation": "solve",
        "math": _math_document([{
            "type": "relation", "op": "eq",
            "left": {"type": "root", "radicand": {"type": "add", "args": [x, {"type": "number", "value": "1"}]}, "degree": 2},
            "right": {"type": "number", "value": "3"},
        }]),
        "symbol": "x",
    }
    even_root_result = _compute(even_root_request)
    if not even_root_result.get("ok") or even_root_result.get("representations", {}).get("plain", "") != "x = 8":
        print(json.dumps({"ok": False, "error": "sqrt_solve_smoke_failed", "result": even_root_result}, ensure_ascii=False))
        return 3
    multi_root_request = {
        "type": "request", "protocol_version": PROTOCOL_VERSION, "request_id": "self-test-multi-root",
        "operation": "solve",
        "math": _math_document([{
            "type": "relation", "op": "eq",
            "left": {
                "type": "add",
                "args": [
                    {"type": "root", "radicand": {"type": "add", "args": [x, {"type": "number", "value": "1"}]}, "degree": 2},
                    {"type": "root", "radicand": {"type": "add", "args": [x, {"type": "neg", "arg": {"type": "number", "value": "2"}}]}, "degree": 2},
                ],
            },
            "right": {"type": "number", "value": "3"},
        }]),
        "symbol": "x",
    }
    multi_root_result = _compute(multi_root_request)
    if not multi_root_result.get("ok") or multi_root_result.get("representations", {}).get("plain", "") != "x = 3":
        print(json.dumps({"ok": False, "error": "multi_root_solve_smoke_failed", "result": multi_root_result}, ensure_ascii=False))
        return 3
    fourth_root_request = {
        "type": "request", "protocol_version": PROTOCOL_VERSION, "request_id": "self-test-fourth-root",
        "operation": "solve",
        "math": _math_document([{
            "type": "relation", "op": "eq",
            "left": {"type": "root", "radicand": x, "degree": 4},
            "right": {"type": "number", "value": "2"},
        }]),
        "symbol": "x",
    }
    fourth_root_result = _compute(fourth_root_request)
    if not fourth_root_result.get("ok") or fourth_root_result.get("representations", {}).get("plain", "") != "x = 16":
        print(json.dumps({"ok": False, "error": "fourth_root_solve_smoke_failed", "result": fourth_root_result}, ensure_ascii=False))
        return 3
    root_power_request = {
        "type": "request", "protocol_version": PROTOCOL_VERSION, "request_id": "self-test-root-power",
        "operation": "simplify",
        "math": _math_document([{
            "type": "root",
            "radicand": {"type": "pow", "base": x, "exponent": {"type": "number", "value": "3"}},
            "degree": 3,
        }]),
        "symbol": "",
    }
    root_power_result = _compute(root_power_request)
    if not root_power_result.get("ok") or root_power_result.get("representations", {}).get("plain", "") != "x":
        print(json.dumps({"ok": False, "error": "root_power_simplify_smoke_failed", "result": root_power_result}, ensure_ascii=False))
        return 3
    # Wire-roundtrip root smoke: JSON peers can represent integral number fields
    # as floats. These are the exact closed-root cases used in manual Godot tests.
    for index, (radicand, degree, expected) in enumerate([
        ({"type": "number", "value": "196"}, 2.0, "14"),
        ({"type": "neg", "arg": {"type": "number", "value": "216"}}, 3.0, "-6"),
        ({"type": "number", "value": "81"}, 4.0, "3"),
    ]):
        closed_root_result = _compute({
            "type": "request", "protocol_version": PROTOCOL_VERSION,
            "request_id": f"self-test-closed-root-{index}", "operation": "evaluate",
            "math": {
                "schema": MATH_SCHEMA, "version": float(MATH_VERSION), "domain": DOMAIN_REAL,
                "expressions": [{"type": "root", "radicand": radicand, "degree": degree}],
            },
            "symbol": "",
        })
        if not closed_root_result.get("ok") or closed_root_result.get("representations", {}).get("plain", "") != expected:
            print(json.dumps({"ok": False, "error": "closed_root_wire_smoke_failed", "result": closed_root_result}, ensure_ascii=False))
            return 3

    y = {"type": "symbol", "name": "y"}
    system_request = {
        "type": "request", "protocol_version": PROTOCOL_VERSION, "request_id": "self-test-system",
        "operation": "solve",
        "math": _math_document([
            {"type": "relation", "op": "eq", "left": {"type": "add", "args": [x, y]}, "right": {"type": "number", "value": "3"}},
            {"type": "relation", "op": "eq", "left": {"type": "add", "args": [x, {"type": "neg", "arg": y}]}, "right": {"type": "number", "value": "1"}},
        ]),
        "symbol": "",
    }
    system_result = _compute(system_request)
    if not system_result.get("ok") or system_result.get("result_kind") != "finite_system_solutions":
        print(json.dumps({"ok": False, "error": "system_smoke_failed", "result": system_result}, ensure_ascii=False))
        return 3
    network_blocked = False
    try:
        socket.create_connection(("127.0.0.1", 9), timeout=0.001)
    except OSError as error:
        network_blocked = "network_disabled" in str(error)
    if not network_blocked:
        print(json.dumps({"ok": False, "error": "network_guard_failed"}))
        return 4
    print(json.dumps({"ok": True, "protocol_version": PROTOCOL_VERSION, "runtime": _result_runtime(), "network": "disabled"}, separators=(",", ":")))
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument("--serve", action="store_true")
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--protocol-version", type=int, default=PROTOCOL_VERSION)
    args = parser.parse_args()
    if args.protocol_version != PROTOCOL_VERSION:
        print("unsupported_protocol_version", file=sys.stderr)
        return 64
    if args.self_test:
        return _self_test()
    if args.serve:
        return _serve()
    print("notlight_math_compute_sidecar requires --serve or --self-test", file=sys.stderr)
    return 64


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except KeyboardInterrupt:
        raise SystemExit(130)
