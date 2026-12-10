"""trim.py <in.log> <out.log>: keep summary lines and failure blocks; redact host paths and non-loopback IPv4."""
import re, sys
src, dst = sys.argv[1], sys.argv[2]
S = "<scratch>"
A = "<repo>"
keep = re.compile(r"(^# id=|^test result|^running \d+ tests?|\.\.\. FAILED|\.\.\. ignored|panicked at|^failures:|^error(\[|:)|^warning: unused|^\s*(PASS|FAIL|SKIP|KNOWN|PENDING|INFO|OBSERVED)\b|^(not )?ok \d+|^# (tests|suites|pass|fail|cancelled|skipped|todo|duration_ms)|\b\d+ (passed|failed|skipped|flaky|did not run)\b|^\s*\d+ (pass|fail)\b|Ran \d+ tests?|^(OK|FAILED)( \(|$)|BUILD (SUCCESSFUL|FAILED)|heavy\.sh:|WATCHDOG|name-check:|Test Files|Tests\s+\d|=== |^\s*✘|^\s*\[\w+\] .*›.*(failed|skipped)|^Known upstream|New failures|tests completed|Summary|results?:|^ERROR|^FAIL:|^ERROR:|Error:|refused|REFUSED)", re.I)
lines = open(src, errors="replace").read().splitlines()
out, i, n = [], 0, len(lines)
while i < n:
    l = lines[i]
    if re.match(r"^---- .* stdout ----$", l) or re.match(r"^(FAIL|ERROR): test", l) or re.match(r"^\s*\d+\) \[", l) or "(fail)" in l:
        block = lines[i:i + 40]
        out.extend(block); out.append("[...]" if len(block) == 40 else ""); i += len(block); continue
    if keep.search(l):
        out.append(l)
    i += 1
txt = "\n".join(out) + "\n"
txt = txt.replace(S, "<scratch>").replace(A, "<repo>").replace("<home>", "~")
txt = re.sub(r"\b(?!127\.0\.0\.1\b)(?!0\.0\.0\.0\b)(\d{1,3}\.){3}\d{1,3}\b", lambda m: m.group(0) if re.fullmatch(r"\d+\.\d+\.\d+\.\d+", m.group(0)) and m.group(0).split(".")[0] in ("0",) else "<ip>", txt)
txt = re.sub(r"\x1b\[[0-9;]*m", "", txt)
if len(txt) > 190_000: txt = txt[:190_000] + "\n[trimmed at 190 KB]\n"
open(dst, "w").write(txt)
