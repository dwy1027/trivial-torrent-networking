Build exit code: 0

```text
cc -std=c99 -g3 -O0 -Wall -pedantic -Wextra -Wshadow -Wpointer-arith -Wcast-qual -Wcast-align -Wstrict-prototypes -Wmissing-prototypes -Wconversion -Wno-overlength-strings -D_POSIX_SOURCE=1 -D_POSIX_C_SOURCE=200809L -D_FILE_OFFSET_BITS=64 src/ttorrent.c src/file_io.c src/logger.c -o bin/ttorrent -lssl -lcrypto
```

`make test` also succeeded: the same sources compiled with `-Werror`, and `test_script.sh` passed argument checks plus local transfers for 3500-byte, 70000-byte, 65536-byte, dotted-path, and 16777217-byte payloads.
