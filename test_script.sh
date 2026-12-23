#!/usr/bin/env bash
# Local checks for the trivial torrent client and server.
# Generates temporary payloads and metainfo files; no course fixtures are required.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
BIN="$ROOT/bin/ttorrent"
WORKDIR="$(mktemp -d "${TMPDIR:-/tmp}/ttorrent-test.XXXXXX")"
SERVER_PID=""

cleanup() {
	if [[ -n "${SERVER_PID}" ]] && kill -0 "${SERVER_PID}" 2>/dev/null; then
		kill "${SERVER_PID}" 2>/dev/null || true
		wait "${SERVER_PID}" 2>/dev/null || true
	fi
	rm -rf "${WORKDIR}"
}
trap cleanup EXIT

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

need_cmd() {
	command -v "$1" >/dev/null 2>&1 || fail "required command not found: $1"
}

need_cmd python3
need_cmd cmp

if [[ ! -x "${BIN}" ]]; then
	make -C "${ROOT}"
fi

pick_port() {
	python3 - <<'PY'
import socket
s = socket.socket()
s.bind(("127.0.0.1", 0))
print(s.getsockname()[1])
s.close()
PY
}

write_payload() {
	local path="$1"
	local size="$2"
	python3 - "$path" "$size" <<'PY'
import sys
path, size = sys.argv[1], int(sys.argv[2])
data = bytes([(i * 17 + 3) % 256 for i in range(size)])
with open(path, "wb") as f:
    f.write(data)
PY
}

write_metainfo() {
	local payload="$1"
	local meta="$2"
	local port="$3"
	python3 - "$payload" "$meta" "$port" <<'PY'
import hashlib, os, sys
payload, meta, port = sys.argv[1], sys.argv[2], sys.argv[3]
data = open(payload, "rb").read()
block = 0x10000
hashes = []
if len(data) == 0:
    raise SystemExit("empty payloads are not used in these tests")
for i in range(0, len(data), block):
    hashes.append(hashlib.sha256(data[i:i + block]).hexdigest())
lines = [
    "# generated test metainfo",
    hashlib.sha256(data).hexdigest(),
    str(len(data)),
    "1",
    *hashes,
    f"127.0.0.1:{port}",
    "",
]
with open(meta, "w", encoding="ascii") as f:
    f.write("\n".join(lines))
PY
}

wait_for_port() {
	local port="$1"
	local i
	for i in $(seq 1 50); do
		if python3 - "$port" <<'PY'
import socket, sys
port = int(sys.argv[1])
s = socket.socket()
s.settimeout(0.1)
try:
    s.connect(("127.0.0.1", port))
except OSError:
    sys.exit(1)
else:
    s.close()
    sys.exit(0)
PY
		then
			return 0
		fi
		sleep 0.05
	done
	return 1
}

run_transfer() {
	local label="$1"
	local size="$2"
	local base="$3"
	local dir="${WORKDIR}/${label}"
	local port
	port="$(pick_port)"

	mkdir -p "${dir}/server" "${dir}/client"
	write_payload "${dir}/server/${base}" "${size}"
	write_metainfo "${dir}/server/${base}" "${dir}/server/${base}.ttorrent" "${port}"
	cp "${dir}/server/${base}.ttorrent" "${dir}/client/${base}.ttorrent"

	"${BIN}" -l "${port}" "${dir}/server/${base}.ttorrent" >"${dir}/server.log" 2>&1 &
	SERVER_PID=$!
	wait_for_port "${port}" || {
		cat "${dir}/server.log" >&2
		fail "${label}: server did not start"
	}

	if ! "${BIN}" "${dir}/client/${base}.ttorrent" >"${dir}/client.log" 2>&1; then
		cat "${dir}/client.log" >&2
		fail "${label}: client exited with an error"
	fi

	kill "${SERVER_PID}" 2>/dev/null || true
	wait "${SERVER_PID}" 2>/dev/null || true
	SERVER_PID=""

	[[ -f "${dir}/client/${base}" ]] || fail "${label}: downloaded file was not created"
	cmp "${dir}/server/${base}" "${dir}/client/${base}" || fail "${label}: downloaded bytes differ"
	echo "PASS: ${label} (${size} bytes)"
}

echo "Checking command-line validation..."
if "${BIN}" >/dev/null 2>&1; then
	fail "expected failure when no arguments are given"
fi
if "${BIN}" -l >/dev/null 2>&1; then
	fail "expected failure for incomplete server arguments"
fi
echo "PASS: invalid arguments are rejected"

echo "Checking client failure when no peer is reachable..."
mkdir -p "${WORKDIR}/offline/client"
write_payload "${WORKDIR}/offline/payload-src" 128
write_metainfo "${WORKDIR}/offline/payload-src" "${WORKDIR}/offline/client/payload.ttorrent" 1
if "${BIN}" "${WORKDIR}/offline/client/payload.ttorrent" >/dev/null 2>&1; then
	fail "expected client failure when the listed peer is unavailable"
fi
echo "PASS: unreachable peer is reported as failure"

run_transfer "small" 3500 "payload"
run_transfer "two-blocks" 70000 "payload"
run_transfer "exact-block" 65536 "payload"
run_transfer "dotted-path" 2048 "payload"
# 257 blocks so the last request uses block number 256, which needs a correct
# 8-byte big-endian decode.
run_transfer "high-block-number" 16777217 "payload"

echo "All tests passed."
