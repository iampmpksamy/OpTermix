#!/usr/bin/env python3
"""Tests only: SQL that fills legacy.names (scripts/m13/sql/legacy-views.sql) from the event names in gateway/src/store/audit.rs."""
import re, sys
s = open(sys.argv[1]).read(); s = s[s.index("const NAMES"):]; s = s[:s.index("];")]
print("INSERT INTO legacy.names VALUES " + ", ".join("('%s', '%s')" % p for p in re.findall(r'\("([a-z_]+)", "([a-z_.]+)"\)', s)) + ";")
