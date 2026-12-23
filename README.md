# trivial-torrent-networking

C client and server for a simplified torrent-style file transfer protocol over TCP. A peer reads a `.ttorrent` metainfo file, then either downloads missing blocks or serves the blocks it already has.

## English summary

This repository contains a Linux C implementation of a coursework “Trivial Torrent” protocol. The client connects to peers listed in a metainfo file and requests missing 64 KiB blocks. The server listens on a TCP port and answers block requests with a non-blocking `poll()` loop. File hashing and metainfo parsing come from the supplied `file_io` helpers and OpenSSL.

## What it does

- **Client:** `bin/ttorrent file.ttorrent` loads the metainfo file, creates or checks the output file with the same basename, and downloads missing blocks from the listed peers.
- **Server:** `bin/ttorrent -l PORT file.ttorrent` loads the same kind of metainfo file and serves available blocks to connecting clients.

Each protocol message starts with a 13-byte header: a 4-byte magic number, a 1-byte message code, and an 8-byte block number. A successful response is followed by the raw block bytes.

## Technology

- C99
- POSIX TCP sockets
- `poll()` for the multi-client server
- OpenSSL SHA-256 (`libssl` / `libcrypto`)
- `make`

`src/file_io.c`, `src/file_io.h`, `src/logger.c`, and `src/logger.h` are supplied course scaffolding. `src/ttorrent.c` is the client/server implementation. The original assignment text is kept in `COURSE_README.md`.

## Build

On Linux, install a C compiler, `make`, and the OpenSSL development headers (`libssl-dev` on Debian/Ubuntu).

```bash
make
```

This writes the executable to `bin/ttorrent`.

## Run

Place the payload next to its metainfo file, using the metainfo name without the `.ttorrent` suffix. For example, `payload.ttorrent` refers to `payload`.

Start a server:

```bash
bin/ttorrent -l 8080 payload.ttorrent
```

Download from another directory whose metainfo file lists that peer:

```bash
bin/ttorrent payload.ttorrent
```

A metainfo file is a text file with optional `#` comment lines, then:

1. SHA-256 of the whole file, in hexadecimal
2. File size in bytes
3. Peer count
4. One SHA-256 hash per block
5. One `host:port` peer per line

## Test

```bash
make test
```

`make test` rebuilds with `-Werror` and runs `test_script.sh`. The script checks argument validation, a client error when no peer is reachable, and local transfers for a small file, a two-block file, an exact 64 KiB file, a path that contains a `.` in a directory name, and a 257-block file whose last request uses block number 256.

The original course `make test` target depended on fixtures, a reference binary, and `test_script.sh`, none of which were included in this repository. Those course fixtures are still omitted; the script in this tree is a local substitute.

## Status

Implemented:

- Command-line parsing for client and server modes
- Client download of missing blocks from listed peers
- Non-blocking server using `poll()`
- Local `make test` checks described above

Known limitations:

- The original course reference binary, sample torrents, and GitLab CI setup are not included.
- End-to-end behaviour against the course reference implementation has not been checked.
- The server handles one request at a time per client and does not retry partial `send()` / `recv()` calls.
- An incomplete download now returns a non-zero exit status; earlier revisions always returned 0 from `main`.

## Provenance

This is recovered UAB academic coursework and includes supplied scaffolding. No license file is added, because the repository contains third-party course material.
