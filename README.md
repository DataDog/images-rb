# Container images for Ruby

A central place to define, build, and reuse container images for Ruby: engine
images for building and testing, and service images for test suites. Builds
aim for efficient layering, cacheability, and (a form of) reproducibility and
auditability.

All images should support `aarch64` and `x86_64`. When possible and relevant,
there should be `glibc`- and `musl`-based variants.

## Images

- [Ruby engines](docs/engines.md) (`src/engines`): CRuby, JRuby, and
  TruffleRuby.
- Services (`src/services`): known, fixed behaviour for test suites, such as
  the [Starburst service](docs/starburst.md).

Engine tags act as a contract:

- If you expect a compiler, use `-gcc` or `-clang` tags; images without this do not guarantee presence of a compiler.
- If you expect a certain libc (variant or version), use the appropriate `-musl`, `-gnu` (glibc), or `-centos` (old glibc) tags.
- "Naked" version tags give you that specific runtime, but assume no specific Linux distribution, libc version or variant, and no compiler.

## Maintenance

- [Updating engine releases](docs/engine-updates.md)
- [Base-image mirrors](docs/mirrors.md)
