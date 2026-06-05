"""Tests unitarios para app/core/safe_query.py — sin dependencias externas."""
import pytest
from app.core.safe_query import (
    safe_identifier,
    safe_qualified,
    safe_order_by,
    safe_limit,
    in_clause,
    like_escape,
)


# ── safe_identifier ──────────────────────────────────────────────────────────
def test_safe_identifier_valid():
    assert safe_identifier("my_col") == "my_col"
    assert safe_identifier("_underscore_start") == "_underscore_start"
    assert safe_identifier("Col123") == "Col123"


@pytest.mark.parametrize("bad", [
    "1starts_with_digit", "with space", "with-dash", "with;semicolon",
    "with'quote", 'with"dquote', "with`backtick", "", None,
    "a" * 129,  # demasiado largo
])
def test_safe_identifier_rejects_injection(bad):
    with pytest.raises(ValueError):
        safe_identifier(bad)


# ── safe_qualified ───────────────────────────────────────────────────────────
def test_safe_qualified():
    assert safe_qualified("dbo", "table") == "[dbo].[table]"
    assert safe_qualified("schema", "table", "col") == "[schema].[table].[col]"


def test_safe_qualified_rejects_bad_part():
    with pytest.raises(ValueError):
        safe_qualified("dbo", "tbl; DROP TABLE x")


# ── safe_order_by ────────────────────────────────────────────────────────────
def test_safe_order_by_basic():
    assert safe_order_by("name") == "[name] ASC"
    assert safe_order_by("created_at", "DESC") == "[created_at] DESC"
    assert safe_order_by("created_at", "desc") == "[created_at] DESC"


def test_safe_order_by_allowlist_rejects():
    with pytest.raises(ValueError):
        safe_order_by("password_hash", allowed_cols=["name", "email"])


def test_safe_order_by_rejects_bad_direction():
    with pytest.raises(ValueError):
        safe_order_by("name", "BLAH")
    with pytest.raises(ValueError):
        safe_order_by("name", "ASC; DROP TABLE x")


# ── safe_limit ───────────────────────────────────────────────────────────────
def test_safe_limit_valid():
    assert safe_limit(10) == 10
    assert safe_limit("25") == 25
    assert safe_limit(99999, max_value=1000) == 1000


def test_safe_limit_rejects():
    with pytest.raises(ValueError):
        safe_limit(-1)
    with pytest.raises(ValueError):
        safe_limit("not a number")


# ── in_clause ────────────────────────────────────────────────────────────────
def test_in_clause_basic():
    placeholders, vals = in_clause([1, 2, 3])
    assert placeholders == "?, ?, ?"
    assert vals == [1, 2, 3]


def test_in_clause_empty():
    placeholders, vals = in_clause([])
    assert placeholders == "NULL"
    assert vals == []


# ── like_escape ──────────────────────────────────────────────────────────────
def test_like_escape():
    assert like_escape("normal") == "normal"
    assert like_escape("50%") == "50\\%"
    assert like_escape("a_b") == "a\\_b"
    assert like_escape("100%_match") == "100\\%\\_match"
    assert like_escape(None) == ""
    # backslash debe ser doble-escapado primero
    assert like_escape("back\\slash") == "back\\\\slash"
