# Quick start

```python
import tigrfs_windows as fs
from ramdisk_codec import decompress_detect, compress

packed: list[int] = fs.read_range("ramdisk.img", 0, fs.file_size("ramdisk.img"))
fmt: str = ""
cpio: list[int] = []
fmt, cpio = decompress_detect(packed, 268435456)
# ... edit the cpio with tigr_cpio ...
fs.write_file("ramdisk.new", compress(cpio, fmt, 9))
```

Cut the ramdisk out of boot.img with `tigr_bootimg`. Repack with the same format that `decompress_detect` reported. For `"cpio"` (an uncompressed ramdisk) keep the data as is.