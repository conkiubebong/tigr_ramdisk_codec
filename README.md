# tigr_ramdisk_codec

Format detection, auto decompression and compression for Android ramdisks in pure Tigr: gzip, LZ4 legacy (0x184C2102) and LZ4 frame (0x184D2204).

See [the documentation](ramdisk_codec/docs/README.md).

## Install

```sh
daomai install tigr_ramdisk_codec
daomai install tigr_compression     # gzip; DaoMai 0.2.x does not install dependencies
daomai install tigr_deflate
daomai install tigr_base64
daomai install tigr_bytesutil
daomai install tigr_fs              # only for ramdisk_codec.files
daomai install tigr_win32
```

## Quick start

```python
from ramdisk_codec import detect, decompress_auto, compress

print(detect(data))
cpio: list[int] = decompress_auto(data, 268435456)
packed: list[int] = compress(cpio, "gzip", 9)
```

## Capabilities

- `detect` by magic: gzip, lz4 legacy, lz4 frame, xz, bzip2, lzma, zstd, cpio.
- gzip: all members, header flags, CRC-32/ISIZE, zero padding; compression through tigr_compression.
- LZ4 legacy and frame: decoder and encoder, checksums, linked blocks, skippable frames.
- Corrupt input raises `ValueError`.

Runtime: DaoMai/Tigr, Windows x64. xz, bzip2, lzma and zstd are only recognised, not decoded.

## Origin

Written from RFC 1951/1952 and the LZ4 specifications. See `ramdisk_codec/LICENSE-UPSTREAM`.