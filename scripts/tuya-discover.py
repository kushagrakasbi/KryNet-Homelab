#!/usr/bin/env python3
"""Map Tuya/SmartLife devices to their LAN addresses without the app or the router.

Tuya devices broadcast {"ip":..., "gwId":..., "version":...} on UDP 6667 every few
seconds, encrypted with a constant key -- so this works *before* any local-key
migration, and `gwId` joins directly onto HA's core.device_registry identifiers.

🔴 Run this ON LEGION (the HA host, host-networked and on the LAN), not from the work laptop; the laptop
cannot even ARP some of these devices and will report them down. It also fixes the "No route to host" ARP trap
after an HA host move: the UDP 6667 broadcast makes the devices answer ARP again.

    scp scripts/tuya-discover.py legion:/tmp/ && ssh legion 'python3 /tmp/tuya-discover.py'

Join the output against HA to get names:

    ssh legion 'docker exec homeassistant python3 -c "
    import json
    for d in json.load(open(\"/config/.storage/core.device_registry\"))[\"data\"][\"devices\"]:
        for i in d.get(\"identifiers\") or []:
            if i and i[0] in (\"tuya\",\"tuya_local\"):
                print(i[1], d.get(\"name_by_user\") or d.get(\"name\"))"'

A device that is online in HA but never appears here is most likely on protocol 3.4/3.5
(different framing, handled below) or simply not broadcasting -- do not conclude it is
offline without checking TCP 6668 as well.
"""
import argparse
import hashlib
import json
import socket
import struct
import time

from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes

UDP_KEY = hashlib.md5(b"yGAdlopoPVldABfn").digest()
VERSION_PREFIXES = (b"3.1", b"3.2", b"3.3", b"3.4", b"3.5")
GCM_PREFIX = b"\x00\x00\x66\x99"


def _decrypt_gcm(blob):
    """Protocol 3.5 framing: 0x00006699 prefix, 12-byte nonce, 16-byte tag, header as AAD."""
    length = struct.unpack(">IHIII", blob[:18])[4]
    payload = blob[18:18 + length]
    nonce, ciphertext, tag = payload[:12], payload[12:-16], payload[-16:]
    dec = Cipher(algorithms.AES(UDP_KEY), modes.GCM(nonce, tag)).decryptor()
    dec.authenticate_additional_data(blob[4:18])
    return dec.update(ciphertext) + dec.finalize()


def _decrypt_ecb(blob):
    body = blob[20:-8]
    for prefix in VERSION_PREFIXES:
        if body.startswith(prefix):
            body = body[15:]
            break
    if len(body) % 16:
        return None
    dec = Cipher(algorithms.AES(UDP_KEY), modes.ECB()).decryptor()
    out = dec.update(body) + dec.finalize()
    return out[: -out[-1]] if out and out[-1] <= 16 else out


def discover(seconds):
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    sock.bind(("", 6667))
    sock.settimeout(2)

    found = {}
    deadline = time.time() + seconds
    while time.time() < deadline:
        try:
            data, addr = sock.recvfrom(4096)
        except socket.timeout:
            continue
        try:
            raw = _decrypt_gcm(data) if data[:4] == GCM_PREFIX else _decrypt_ecb(data)
            info = json.loads(raw.decode())
        except Exception:
            continue
        found[info.get("ip", addr[0])] = info
    return found


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("-t", "--seconds", type=int, default=45,
                    help="listen duration; devices announce every ~5s (default 45)")
    args = ap.parse_args()

    devices = discover(args.seconds)
    for ip in sorted(devices, key=lambda x: [int(o) for o in x.split(".")]):
        d = devices[ip]
        print("%-15s %-24s ver=%-4s active=%s" % (ip, d.get("gwId"), d.get("version"), d.get("active")))
    print("discovered:", len(devices))
