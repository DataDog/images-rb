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

## RubyGems and Bundler

CRuby 3.2 and newer, and JRuby 10.0 and 10.1, pin RubyGems and Bundler to
4.1.2. Older runtimes retain the latest compatible releases.

TruffleRuby 40.0 and 40.1 pin Bundler to 4.1.2 but retain their bundled
RubyGems, 4.0.6 and 4.0.20 respectively. TruffleRuby disables
`gem update --system` because replacing its RubyGems is not fully supported;
the command warns but exits successfully without updating.

Image tests exercise gem packaging, installation, and activation, and
Bundler installation and execution from cached archives and Git sources.

## AddressSanitizer

CRuby 3.4, 4.0, and 4.1 have ASan builds for `x86_64` and `aarch64`. For each
series, these tags identify the same glibc-based image, shown here for 3.4:

- `3.4-asan`
- `3.4-asan-clang`
- `3.4-asan-gnu`
- `3.4-asan-gnu-clang`

`Dockerfile.asan` builds Ruby, OpenSSL, and libyaml with Clang 19 and ASan.
YJIT is enabled in every series, and ZJIT from Ruby 4.0, as in the other GNU
images.
The image retains Clang, native-extension build dependencies, debug information,
and `llvm-symbolizer`. Use a `-clang` alias to depend explicitly on the compiler.
Other system libraries and JIT-generated code are not ASan-instrumented.
M:N threading is disabled following [CRuby's ASan guidance][ruby-asan].

Ruby's build configuration passes instrumentation flags to `mkmf` extensions.
Build native gems from source in this image rather than reusing ordinary native
gem binaries or a bundle cache from another image:

```sh
bundle config set force_ruby_platform true
bundle install
bundle exec rake test
```

Extensions using custom build systems, including Rust extensions, need their
own ASan configuration. ASan runs without the compiler once everything
has been built; it remains installed here for native-gem development and CI.

Leak detection follows Ruby's default of being disabled. To enable it:

```sh
RUBY_FREE_AT_EXIT=1 ASAN_OPTIONS=detect_leaks=1 bundle exec rake test
```

Projects can supply their own `LSAN_OPTIONS=suppressions=/path/to/lsan.supp`.
Run containers with `--cap-add=SYS_PTRACE` when enabling leak detection so
LeakSanitizer can inspect other threads.
The image does not install project-specific suppressions. Musl variants are
not currently provided.

[ruby-asan]: https://github.com/ruby/ruby/blob/master/doc/contributing/building_ruby.md#building-with-address-sanitizer

## APT hardening

GNU engine images use HTTPS for APT repositories, with certificate and package
signature verification enabled. CA certificates are bootstrapped with download
retries disabled to mitigate [CVE-2026-109518][apt-cve]. Supported releases upgrade
APT before restoring retries; Debian 11 keeps retries disabled because its
archived APT is unpatched. Compiler variants inherit these settings.

[apt-cve]: https://security-tracker.debian.org/tracker/CVE-2026-109518
