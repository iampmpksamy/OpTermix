#!/usr/bin/env python3
"""Independent Authenticode cross-check, Python standard library only.

Reads the bytes of a PE file (never runs it). Prints:
- the Authenticode PE digest computed here,
- the digest inside SpcIndirectDataContent,
- SHA-256 of the SpcIndirectDataContent value and the signed messageDigest attribute,
- the DER of the signed attributes (as SET) and of the timestamp token parts, written to files
  so that openssl can check the RSA signatures and chains.
Also writes every certificate of the signature (sig-cert-<n>.der) and of the timestamp token
(tsa-cert-<n>.der) to <out-dir>. Written for the M11 final validation (2026-12-11) and run there
against the 0.1.23 and 0.1.22 Windows files; it only reads the file.
For an unsigned PE (a rebuild) it prints only the Authenticode PE digest, which must equal the
signed digest of the published file when the build is reproducible.
Usage: python3 -I authenticode_check.py <pe-file> <out-dir>
"""
import hashlib
import os
import struct
import sys


def tlv(buf, pos):
    """Return (tag, header_len, length, value_start, end) of the DER element at pos."""
    tag = buf[pos]
    l0 = buf[pos + 1]
    if l0 < 0x80:
        return tag, 2, l0, pos + 2, pos + 2 + l0
    n = l0 & 0x7F
    length = int.from_bytes(buf[pos + 2:pos + 2 + n], "big")
    return tag, 2 + n, length, pos + 2 + n, pos + 2 + n + length


def children(buf, start, end):
    out = []
    p = start
    while p < end:
        t = tlv(buf, p)
        out.append((p,) + t)
        p = t[4]
    return out


def oid_str(b):
    first = b[0]
    parts = [first // 40, first % 40]
    v = 0
    for x in b[1:]:
        v = (v << 7) | (x & 0x7F)
        if not x & 0x80:
            parts.append(v)
            v = 0
    return ".".join(map(str, parts))


def dump_certs(buf, sd_items, out, prefix):
    sets = [x for x in sd_items if x[1] == 0xA0]
    if not sets:
        return
    n = 0
    for c in children(buf, sets[0][4], sets[0][5]):
        if c[1] == 0x30:  # X.509 certificates only; skip attribute certificates
            open(os.path.join(out, "%s-%d.der" % (prefix, n)), "wb").write(buf[c[0]:c[5]])
            n += 1


def pe_digest(data):
    e_lfanew = struct.unpack_from("<I", data, 0x3C)[0]
    assert data[e_lfanew:e_lfanew + 4] == b"PE\0\0", "not a PE file"
    opt = e_lfanew + 24
    magic = struct.unpack_from("<H", data, opt)[0]
    assert magic in (0x10B, 0x20B)
    checksum_off = opt + 64
    dd = opt + (96 if magic == 0x10B else 112)
    sec_entry = dd + 4 * 8
    cert_off, cert_size = struct.unpack_from("<II", data, sec_entry)
    if cert_size == 0:  # unsigned file (a rebuild): hash up to the end of the file
        cert_off = len(data)
    assert cert_off + cert_size == len(data), "certificate table is not at end of file"
    h = hashlib.sha256()
    h.update(data[:checksum_off])
    h.update(data[checksum_off + 4:sec_entry])
    h.update(data[sec_entry + 8:cert_off])
    return h.hexdigest(), magic, cert_off, cert_size


def main():
    path, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    data = open(path, "rb").read()
    print("file sha256        :", hashlib.sha256(data).hexdigest())
    digest, magic, cert_off, cert_size = pe_digest(data)
    print("PE magic           : 0x%x" % magic)
    print("cert table         : offset 0x%x size %d" % (cert_off, cert_size))
    print("computed PE digest :", digest)
    if cert_size == 0:
        print("UNSIGNED: no certificate table; only the PE digest is printed")
        return
    wlen, wrev, wtype = struct.unpack_from("<IHH", data, cert_off)
    print("WIN_CERTIFICATE    : length %d revision 0x%x type 0x%x" % (wlen, wrev, wtype))
    p7 = data[cert_off + 8:cert_off + wlen]
    open(os.path.join(out, "sig.p7"), "wb").write(p7)
    # ContentInfo SEQUENCE { contentType, [0] SignedData }
    _, _, _, _, cs, ce = (0,) + tlv(p7, 0)
    ci = children(p7, cs, ce)
    sd_wrap = ci[1]
    sd = children(p7, sd_wrap[4], sd_wrap[5])[0]
    sd_items = children(p7, sd[4], sd[5])
    # version, digestAlgorithms, encapContentInfo, [0] certificates, signerInfos
    dump_certs(p7, sd_items, out, "sig-cert")
    encap = sd_items[2]
    enc_items = children(p7, encap[4], encap[5])
    print("content type       :", oid_str(p7[enc_items[0][4]:enc_items[0][5]]))
    econt_wrap = enc_items[1]
    spc = children(p7, econt_wrap[4], econt_wrap[5])[0]  # SpcIndirectDataContent SEQUENCE
    spc_value = p7[spc[4]:spc[5]]  # Authenticode hashes the value without tag and length
    spc_items = children(p7, spc[4], spc[5])
    dig_info = spc_items[1]
    di = children(p7, dig_info[4], dig_info[5])
    alg = children(p7, di[0][4], di[0][5])[0]
    print("indirect digest alg:", oid_str(p7[alg[4]:alg[5]]))
    signed_pe_digest = p7[di[1][4]:di[1][5]].hex()
    print("signed PE digest   :", signed_pe_digest)
    print("PE DIGEST MATCH    :", signed_pe_digest == digest)
    spc_hash = hashlib.sha256(spc_value).hexdigest()
    print("sha256(SpcIndirect):", spc_hash)
    signer_infos = sd_items[-1]
    si = children(p7, signer_infos[4], signer_infos[5])[0]
    si_items = children(p7, si[4], si[5])
    # version, sid, digestAlgorithm, [0] signedAttrs, signatureAlgorithm, signature, [1] unsigned
    sattrs = [x for x in si_items if x[1] == 0xA0][0]
    sig = [x for x in si_items if x[1] == 0x04][0]
    unsigned = [x for x in si_items if x[1] == 0xA1]
    msg_digest = None
    for attr in children(p7, sattrs[4], sattrs[5]):
        a = children(p7, attr[4], attr[5])
        if oid_str(p7[a[0][4]:a[0][5]]) == "1.2.840.113549.1.9.4":
            v = children(p7, a[1][4], a[1][5])[0]
            msg_digest = p7[v[4]:v[5]].hex()
    print("messageDigest attr :", msg_digest)
    print("SPC DIGEST MATCH   :", msg_digest == spc_hash)
    sattr_der = b"\x31" + p7[sattrs[0] + 1:sattrs[5]]
    open(os.path.join(out, "signed-attrs.der"), "wb").write(sattr_der)
    print("sha256(signedAttrs):", hashlib.sha256(sattr_der).hexdigest())
    sig_bytes = p7[sig[4]:sig[5]]
    open(os.path.join(out, "signature.bin"), "wb").write(sig_bytes)
    sig_hash = hashlib.sha256(sig_bytes).hexdigest()
    print("sha256(signature)  :", sig_hash)
    if unsigned:
        for attr in children(p7, unsigned[0][4], unsigned[0][5]):
            a = children(p7, attr[4], attr[5])
            oid = oid_str(p7[a[0][4]:a[0][5]])
            print("unsigned attribute :", oid)
            if oid == "1.3.6.1.4.1.311.3.3.1":
                tok = children(p7, a[1][4], a[1][5])[0]
                tok_der = p7[tok[0]:tok[5]]
                open(os.path.join(out, "timestamp-token.p7"), "wb").write(tok_der)
                walk_timestamp(tok_der, out, sig_hash)


def walk_timestamp(t, out, sig_hash):
    _, _, _, cs, ce = tlv(t, 0)
    ci = children(t, cs, ce)
    sd = children(t, ci[1][4], ci[1][5])[0]
    sd_items = children(t, sd[4], sd[5])
    dump_certs(t, sd_items, out, "tsa-cert")
    encap = sd_items[2]
    enc_items = children(t, encap[4], encap[5])
    econt = children(t, enc_items[1][4], enc_items[1][5])[0]  # OCTET STRING with TSTInfo
    tst = t[econt[4]:econt[5]]
    tst_hash = hashlib.sha256(tst).hexdigest()
    _, _, _, ts, te = tlv(tst, 0)
    items = children(tst, ts, te)
    imprint = children(tst, items[2][4], items[2][5])
    imp_hash = tst[imprint[1][4]:imprint[1][5]].hex()
    gen_time = tst[items[4][4]:items[4][5]].decode()
    print("TST genTime        :", gen_time)
    print("TST messageImprint :", imp_hash)
    print("TIMESTAMP COVERS SIGNATURE:", imp_hash == sig_hash)
    si = children(t, sd_items[-1][4], sd_items[-1][5])[0]
    si_items = children(t, si[4], si[5])
    sattrs = [x for x in si_items if x[1] == 0xA0][0]
    sig = [x for x in si_items if x[1] == 0x04][0]
    md = None
    for attr in children(t, sattrs[4], sattrs[5]):
        a = children(t, attr[4], attr[5])
        if oid_str(t[a[0][4]:a[0][5]]) == "1.2.840.113549.1.9.4":
            v = children(t, a[1][4], a[1][5])[0]
            md = t[v[4]:v[5]].hex()
    print("TSA messageDigest  :", md)
    print("TSA DIGEST MATCH   :", md == tst_hash)
    open(os.path.join(out, "tsa-signed-attrs.der"), "wb").write(b"\x31" + t[sattrs[0] + 1:sattrs[5]])
    open(os.path.join(out, "tsa-signature.bin"), "wb").write(t[sig[4]:sig[5]])


if __name__ == "__main__":
    main()
