# hash63.bzl

An (almost) drop-in replacement for Starlark's builtin `hash()`, with a few differences:
* output length is 63 bits instead of 32 bits: among 100,000 distinct strings, the chance of a collision drops from 69% to about 1 in 2 billion;
* output is always non-negative;
* several strings can be passed at once, which are hashed as a sequence rather than as their concatenation;
* `hash63()` passes [SMHasher3](https://gitlab.com/fwojcik/smhasher3), including its extra tests;
* about 50x slower than `hash()`, but 5–60x faster than Starlark versions of common hash functions in the BCR, taking only a few microseconds for a typical target label.

Just like `hash()`, this is *NOT* a cryptographic hash function. Collisions are trivial to construct on purpose and, while rare on non-adversarial inputs, should be considered when uniqueness is important.

## Usage

Requires Bazel 7 or later. Add the dependency to your `MODULE.bazel`, replacing `VERSION` with the release version:

```starlark
bazel_dep(name = "hash63.bzl", version = "VERSION")
```

Then use it in a `.bzl` file:

```starlark
load("@hash63.bzl", "hash63")

h = hash63("Hello, world!")  # 6405423744951426120

# Unlike "a" + "bc" and "ab" + "c", hash63("a", "bc") and hash63("ab", "c") differ.
h = hash63("Hello", ", world!")  # 207888268614941612
```
