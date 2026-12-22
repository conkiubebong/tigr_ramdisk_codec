# Module map

## Capabilities

| Capability | Public API | Verified target |
| --- | --- | --- |
| Detect format by magic | `detect`, `FMT_*` | windows-x64 |
| Decompress by magic | `decompress_auto`, `decompress_detect` | windows-x64 |
| Compress | `compress(data, fmt, level)` | windows-x64 |
| gzip | `gzip_decompress` (members, padding), `gzip_compress` (via tigr_compression) | windows-x64 |
| LZ4 legacy (0x184C2102) | `lz4_legacy_decompress`, `lz4_legacy_compress` | windows-x64 |
| LZ4 frame (0x184D2204) | `lz4_frame_decompress`, `lz4_frame_compress` | windows-x64 |
| LZ4 raw block and XXH32 | `lz4_block_decompress`, `lz4_block_compress`, `xxh32` | windows-x64 |
| Files | `ramdisk_codec.files`: `detect_file`, `decompress_file`, `compress_file` | windows-x64 |

Public import: `ramdisk_codec`; install with `daomai install tigr_ramdisk_codec`.
Direct dependency: `tigr_compression` (gzip). `ramdisk_codec.files` also needs `tigr_fs` and `tigr_win32`.

## Not covered

xz, bzip2, lzma and zstd are recognised by `detect` but not decoded.