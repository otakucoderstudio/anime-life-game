# geometry_sha256: the recipe

The definition lives here so it does not live only in `tools/collider_gate.py`. Anyone
computing this hash for a record can check their implementation against the worked
example below.

## What is hashed

Per primitive, in file order (mesh 0 primitive 0, then primitive 1, and so on):

1. the POSITION accessor's bytes, taken from the buffer view at
   `bin_start + bufferView.byteOffset + accessor.byteOffset`, `accessor.count * 12` bytes;
2. the index accessor's bytes, same addressing, `count * component_size` bytes
   (2 bytes for UNSIGNED_SHORT, 4 for UNSIGNED_INT);
3. a block for that primitive is `u64le(len(POSITION bytes)) + POSITION bytes +
   u64le(len(index bytes)) + index bytes`.

`geometry_sha256` is the SHA-256 of the concatenation of every primitive's block, in that
order. Nothing else is hashed: not the JSON chunk, not the BIN chunk header, not the rest
of the BIN chunk, not any other accessor (no NORMAL, TEXCOORD, COLOR).

## The convention that cost an hour: lengths, not offsets

The two numbers declared per primitive in the list form of `geometry_sha256` are the
POSITION byte **length** and the index byte **length**. They are not offsets.

A record that puts the index accessor's byteOffset in the first slot declares an offset
where the gate expects a length, and the pair check fails while the layout is in fact
identical. That is what happened to the H3 and H6 rebuilt-pair records on 2026-12-11:
67968 is the indices byteOffset in `et_house_3_int.glb`, 25488 is the POSITION byte
length, and both are true statements about the same file.

## Worked example: `et_house_3_int.glb`, 144008 bytes, 6 primitives

JSON chunk 6388 bytes; BIN data starts at byte 6416.

| prim | POSITION bytes | index bytes | block sha256 (first 16) |
| --- | --- | --- | --- |
| 0 | 25488 | 8496 | 71e5f5a676615851 |
| 1 | 16920 | 5640 | 2f0cd1610c75287c |
| 2 | 1296 | 432 | d25e85f08cca28f7 |
| 3 | 432 | 144 | f2dc58cbd64d8f4a |
| 4 | 864 | 288 | d0920b488f741145 |
| 5 | 864 | 288 | 13941feee03488ea |

`geometry_sha256 = 018c19aea7f8a9da4c7442641c398e419d3ca8e2e3b7d612d9dc008b5384b8f6`

Primitive 0's block alone hashes to `71e5f5a676615851...`, so an implementation can be
checked one primitive at a time before hashing the whole file.
