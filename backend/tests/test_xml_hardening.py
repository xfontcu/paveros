"""defusedxml must reject XXE / entity expansion and still parse valid XML (bandit B314)."""
import pytest
import defusedxml.ElementTree as ET
from defusedxml import DefusedXmlException

XXE = b"""<?xml version="1.0"?>
<!DOCTYPE r [<!ENTITY x SYSTEM "file:///etc/passwd">]>
<r>&x;</r>"""

BILLION_LAUGHS = b"""<?xml version="1.0"?>
<!DOCTYPE lolz [
 <!ENTITY lol "lol">
 <!ENTITY lol1 "&lol;&lol;&lol;&lol;&lol;&lol;&lol;&lol;&lol;&lol;">
 <!ENTITY lol2 "&lol1;&lol1;&lol1;&lol1;&lol1;&lol1;&lol1;&lol1;&lol1;&lol1;">
 <!ENTITY lol3 "&lol2;&lol2;&lol2;&lol2;&lol2;&lol2;&lol2;&lol2;&lol2;&lol2;">
]>
<lolz>&lol3;</lolz>"""


def test_rejects_external_entity():
    with pytest.raises(DefusedXmlException):
        ET.fromstring(XXE)


def test_rejects_exponential_expansion():
    with pytest.raises(DefusedXmlException):
        ET.fromstring(BILLION_LAUGHS)


def test_valid_xml_parses():
    root = ET.fromstring(b"<a><b n='1'>hi</b></a>")
    assert root.find("b").get("n") == "1"
    assert root.find("b").text == "hi"


def test_parse_error_still_catchable():
    with pytest.raises(ET.ParseError):
        ET.fromstring("<a><b></a>")
