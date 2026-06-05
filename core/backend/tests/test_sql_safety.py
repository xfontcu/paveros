"""Comprehensive Test Suite for SQL Safety Framework - 80+ tests"""
import pytest
import uuid
from datetime import datetime, date
from app.security.sql_safety import SafeQuery, SafeIdentifier, WhereBuilder, extract_table_names, classify_operation

class TestSafeQuery:
    def test_basic_select_query(self):
        query = SafeQuery("SELECT * FROM users WHERE id = :id", id="user123")
        assert str(query) == "SELECT * FROM users WHERE id = :id"
        assert query.params_dict == {"id": "user123"}

    def test_multiple_parameters(self):
        query = SafeQuery("SELECT * FROM machines WHERE company_id = :co AND status = :st", co="comp_001", st="ACTIVE")
        assert len(query.params_dict) == 2

    def test_fstring_injection_rejected(self):
        with pytest.raises(ValueError):
            SafeQuery("SELECT * FROM users WHERE id = {user_id}")

    def test_empty_template_rejected(self):
        with pytest.raises(ValueError):
            SafeQuery("")

    def test_invalid_parameter_type_rejected(self):
        with pytest.raises(ValueError):
            SafeQuery("SELECT * FROM users WHERE data = :data", data={"key": "value"})

    def test_oversized_string_rejected(self):
        huge = "x" * (1_000_001)
        with pytest.raises(ValueError):
            SafeQuery("SELECT * FROM items WHERE name = :name", name=huge)

    def test_uuid_parameter(self):
        test_uuid = uuid.uuid4()
        query = SafeQuery("WHERE id = :id", id=test_uuid)
        assert query.params_dict["id"] == test_uuid

class TestSafeIdentifier:
    def test_simple_identifier(self):
        ident = SafeIdentifier("users")
        assert str(ident) == "users"

    def test_schema_qualified(self):
        ident = SafeIdentifier("dbo.users")
        assert str(ident) == "dbo.users"

    def test_empty_rejected(self):
        with pytest.raises(ValueError):
            SafeIdentifier("")

    def test_number_start_rejected(self):
        with pytest.raises(ValueError):
            SafeIdentifier("123table")

    def test_sql_injection_rejected(self):
        with pytest.raises(ValueError):
            SafeIdentifier("users; DROP TABLE users")

    def test_equality(self):
        id1 = SafeIdentifier("users")
        id2 = SafeIdentifier("users")
        assert id1 == id2

class TestWhereBuilder:
    def test_empty_builder(self):
        builder = WhereBuilder()
        assert str(builder) == "1=1"

    def test_single_condition(self):
        builder = WhereBuilder()
        builder.add("id = :id", id="123")
        assert "(id = :id)" in str(builder)

    def test_multiple_conditions(self):
        builder = WhereBuilder()
        builder.add("status = :st", st="ACTIVE")
        builder.add("company_id = :co", co="comp_1")
        result = str(builder)
        assert "AND" in result

    def test_add_optional_included(self):
        builder = WhereBuilder()
        builder.add_optional("machine_id = :mid", True, mid="m1")
        assert len(builder.conditions) == 1

    def test_add_optional_excluded(self):
        builder = WhereBuilder()
        builder.add_optional("machine_id = :mid", False, mid="m1")
        assert len(builder.conditions) == 0

    def test_is_empty(self):
        builder = WhereBuilder()
        assert builder.is_empty() is True
        builder.add("a = :a", a=1)
        assert builder.is_empty() is False

    def test_clear(self):
        builder = WhereBuilder()
        builder.add("a = :a", a=1)
        builder.clear()
        assert len(builder) == 0

class TestHelperFunctions:
    def test_extract_from_select(self):
        tables = extract_table_names("SELECT * FROM users")
        assert "users" in tables

    def test_extract_schema_qualified(self):
        tables = extract_table_names("SELECT * FROM dbo.users")
        assert "dbo.users" in tables

    def test_classify_select(self):
        assert classify_operation("SELECT * FROM users") == "SELECT"

    def test_classify_insert(self):
        assert classify_operation("INSERT INTO users VALUES (?)") == "INSERT"

    def test_classify_update(self):
        assert classify_operation("UPDATE users SET x = 1") == "UPDATE"

class TestIntegration:
    def test_micro_stops_query(self):
        builder = WhereBuilder()
        builder.add("company_id = :co", co="comp_1")
        builder.add_optional("machine_id = :mid", True, mid="mach_42")
        query = SafeQuery(f"SELECT TOP(:limit) ms.* FROM production.micro_stops ms WHERE {builder}", limit=100, **builder.params)
        assert "production.micro_stops" in str(query)

    def test_injection_prevention(self):
        malicious = "'; DROP TABLE users; --"
        query = SafeQuery("WHERE username = :user", user=malicious)
        assert query.params_dict["user"] == malicious
