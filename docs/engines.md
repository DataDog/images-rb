# Ruby engine images

Directory: `src/engines`

- `ruby`: MRI, a.k.a. CRuby.
- `jruby`: based on Eclipse Temurin JDK builds.
- `truffleruby`: Community Native builds. The `40.0` series targets Ruby 4.0
  and provides glibc-based runtime, GCC, and Clang images for `x86_64` and
  `aarch64`.

Historical CRuby 1.8, 1.9, and 2.0 have GNU, CentOS, and musl recipes for
both architectures, including GCC and Clang variants. These preservation
builds retain their runtime versions with targeted compiler and libc
portability fixes.

## APT hardening

GNU engine images use HTTPS for APT repositories, with certificate and package
signature verification enabled. CA certificates are bootstrapped with download
retries disabled to mitigate [CVE-2026-109518][apt-cve]. Supported releases upgrade
APT before restoring retries; Debian 11 keeps retries disabled because its
archived APT is unpatched. Compiler variants inherit these settings.

[apt-cve]: https://security-tracker.debian.org/tracker/CVE-2026-109518
