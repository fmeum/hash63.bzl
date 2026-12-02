"""Like `hash()`, but with 63-bit, non-negative output and fewer collisions."""

load("//:tables.bzl", "T0", "T1", "T2", "T3", "T4", "T5", "T6", "T7")

_M31 = 0x7FFFFFFF
_M32 = 0xFFFFFFFF
_M63 = 0x7FFFFFFFFFFFFFFF

_PADDING = ["\000" * ((8 - i) % 8) for i in range(8)]

# x * _POLY(x) + 1 is a primitive polynomial of degree 63 over GF(2).
_POLY = 0x68e4de381e7ea419

# The 32-bit halves of _C1 = 0x0c172e2814848e1b and _C2 = 0x386688c70a0f3a57. Both are odd, so multiplying by them
# modulo 2^63 is a bijection that can't add collisions. Both are wider than 32 bits, as a finalizer with a 31-bit _C1
# failed some of SMHasher3's tests, but have the top bit of each 32-bit half clear so that each half is below 2^31.
# Together with the finalizer's shifts, they were picked from 1,536 screened candidates for avalanche bias on par with
# MurmurHash3's fmix64.
_C1_LO = 0x14848e1b
_C1_HI = 0x0c172e28
_C2_LO = 0x0a0f3a57
_C2_HI = 0x386688c7

def _mix(h):
    """Mixes a 63-bit state with a nonlinear bijection, which is also hash63's finalizer."""

    # The multiplications modulo 2^63 never leave the signed 64-bit range. With h = hi * 2^32 + lo and
    # C = C_HI * 2^32 + C_LO, the hi * C_HI term is a multiple of 2^64 and drops out:
    #
    #   h * C = lo * C_LO + 2^32 * ((hi * C_LO + lo * C_HI) mod 2^31)   (mod 2^63)
    #
    # Each product is below 2^63, but the sum may not be. So the code instead subtracts
    # 2^32 * ((-hi * C_LO - lo * C_HI) mod 2^31), which is congruent modulo 2^63 and keeps the result within
    # (-2^63, 2^63). The final "& _M63" maps it to [0, 2^63).
    h ^= h >> 29
    l = h & _M32
    h = (l * _C1_LO - (((((h >> 32) * -_C1_LO) - ((l * _C1_HI) & _M31)) & _M31) << 32)) & _M63
    h ^= h >> 31
    l = h & _M32
    h = (l * _C2_LO - (((((h >> 32) * -_C2_LO) - ((l * _C2_HI) & _M31)) & _M31) << 32)) & _M63
    return h ^ (h >> 23)

def hash63(value):
    """Returns a 63-bit, non-negative hash of a string.

    This is *NOT* a cryptographic hash and collisions are trivial to construct on purpose. That said, they are very
    rare for non-adversarial inputs.

    Args:
      value: The string to hash.

    Returns:
      The hash as an int in [0, 2^63).
    """

    # Starlark's evaluation cost is roughly the same for every syntax node, whether it's a dict lookup or an XOR, so the
    # code below aims for as few nodes per byte as possible. All intermediate integers stay within the signed 64-bit
    # range, as Starlark switches to slow BigIntegers outside it.
    n = len(value)

    # Bazel's Starlark has no ord(), so bytes are taken as the one-byte strings from elems() and turned into numbers by
    # dict lookups in the tables. Padding to a multiple of 8 bytes saves a separate loop over the remainder. Mixing in
    # the length below distinguishes different-length inputs that have identical padded bytes.
    e = (value + _PADDING[n % 8]).elems()
    h = 0

    # Each iteration handles an 8-byte group in a single expression, with one table per byte position. The entries are
    # combined with XOR, which unlike + can't carry beyond 63 bits. The step that combines groups in GF(2^63) is a
    # conditional expression, which measured 2–3% faster than the branch-free "(h >> 1) ^ ((h & 1) * _POLY)". Indexing
    # e directly instead of slicing and unpacking isn't faster, even fully unrolled, and 16-byte groups only pay off on
    # inputs of several KiB.
    #
    # Up to 128 bytes, slicing out one group per iteration is fastest. For longer strings, zipping 8 strided slices
    # wins: it costs more up front, but less per group.
    #
    # Combining groups is linear over GF(2), so the same change to many groups cancels out if the changed groups
    # follow the pattern of a multiple of the degree-63 polynomial, independently of the tables. That takes at least
    # 64 groups, so longer strings are hashed in chunks of 63 groups, with a nonlinear mix in between.
    if n <= 128:
        for k in range(0, len(e), 8):
            a, b, c, d, f, g, i, j = e[k:k + 8]
            h = ((h >> 1) ^ _POLY if h & 1 else h >> 1) ^ T0[a] ^ T1[b] ^ T2[c] ^ T3[d] ^ T4[f] ^ T5[g] ^ T6[i] ^ T7[j]
    else:
        groups = zip(e[0::8], e[1::8], e[2::8], e[3::8], e[4::8], e[5::8], e[6::8], e[7::8])
        for k in range(0, len(groups), 63):
            if k:
                h = _mix(h)
            for a, b, c, d, f, g, i, j in groups[k:k + 63]:
                h = (((h >> 1) ^ _POLY if h & 1 else h >> 1) ^
                     T0[a] ^ T1[b] ^ T2[c] ^ T3[d] ^ T4[f] ^ T5[g] ^ T6[i] ^ T7[j])
    h ^= n

    # The same as _mix(h), but inlined, as calling it measured up to 3% slower for short strings.
    h ^= h >> 29
    l = h & _M32
    h = (l * _C1_LO - (((((h >> 32) * -_C1_LO) - ((l * _C1_HI) & _M31)) & _M31) << 32)) & _M63
    h ^= h >> 31
    l = h & _M32
    h = (l * _C2_LO - (((((h >> 32) * -_C2_LO) - ((l * _C2_HI) & _M31)) & _M31) << 32)) & _M63
    return h ^ (h >> 23)
