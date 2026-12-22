# ramdisk_codec

Compress and decompress Android ramdisks: gzip, LZ4 legacy and LZ4 frame, with detection by magic. Data are `list[int]` byte values.

## Contents

- [Quick start](quick-start.md)

## API

| Function | What it does |
| --- | --- |
| `detect(data) -> str` | `"gzip"`, `"lz4_legacy"`, `"lz4_frame"`, `"xz"`, `"bzip2"`, `"lzma"`, `"zstd"`, `"cpio"` (uncompressed) or `"unknown"` |
| `decompress_auto(data, max_output) -> list[int]` | decompress gzip, lz4 legacy or lz4 frame; a plain cpio is returned unchanged; others raise `ValueError` |
| `decompress_detect(data, max_output) -> (str, list[int])` | same, also returns the format name |
| `compress(data, fmt, level)` | `fmt` is `"gzip"` (level 0..9), `"lz4_legacy"` or `"lz4_frame"` (level 1..12) |
| `gzip_decompress(data, max_output)` | all members; header flags FEXTRA/FNAME/FCOMMENT/FHCRC, CRC-32 and ISIZE checked; trailing zero padding accepted, other trailing bytes rejected |
| `gzip_compress(data, level)` | one deterministic member (dynamic Huffman, hash chains), readable by gunzip |
| `lz4_legacy_decompress` / `lz4_legacy_compress(data, level)` | magic 0x184C2102, blocks of 8 MiB, as the Linux kernel reads them |
| `lz4_frame_decompress` / `lz4_frame_compress(data, level)` | block independence, block and content checksums, content size, skippable frames; the writer emits independent 4 MiB blocks with content size and checksum |
| `lz4_block_decompress` / `lz4_block_compress(data, level)` | raw block |
| `xxh32(data, start, end)` | XXH32 with seed 0 |
| `files.detect_file(path)`, `files.decompress_file(src, dst)`, `files.compress_file(src, dst, fmt, level)` | file helpers (need `tigr_fs`) |

LZ4 level 1 is a fast greedy scan; 2 to 12 search a hash chain, deeper as the level grows. Every error (bad magic, truncation, bad checksum, offset before the start, output over `max_output`) raises `ValueError`.

Speed on a 25 MB ramdisk (native build): gzip level 6 compress 4.3 s, decompress 1.4 s; lz4 level 1 compress 1.8 s, decompress 1.3 s.