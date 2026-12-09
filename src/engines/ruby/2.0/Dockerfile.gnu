# strip-tags: gnu

# Debian 11 (bullseye)
FROM public.ecr.aws/docker/library/debian:11

# A few RUN actions in Dockerfiles are subject to uncontrollable outside
# variability: an identical command would be the same from `docker build`'s
# point of view but does not indicate the result would be identical at
# different points in time.
#
# This causes two possible issues:
#
# - one wants to capture a new state and so wants the identical
#   non-reproducible command to produce a new result. This could be achieved
#   with --no-cache but this affects every single operation in a Dockerfile
# - one wants to identify a specific state and leverage caching at that
#   specific state.
#
# To that end a BUILD_ARG is introduced to capture an arbitrary identifier of
# that state (typically time) that is introduced in non-reproducible commands
# to make them appear different to Docker.
#
# Of course it only works when caching data is available: two independent
# builds with the same value and no cache shared would produce different
# results.
ARG REPRO_RUN_STAMP=0

# Disable retries before bootstrapping TLS to mitigate CVE-2026-109518.
# Keep them disabled on bullseye, whose archived APT is unpatched.
RUN echo 'Acquire::Retries "0";' > /etc/apt/apt.conf.d/80-retries

# `apt-get update` is uncontrolled and fetches whatever is today's index.
# For the sake of reproducibility subsequent steps (including in dependent
# images) should not do `apt-get update`, instead this base image should be
# updated by changing the `REPRO_RUN_STAMP`.
#
# Debian 11 (bullseye) reached EOL: the live and security pools are gone and
# their Release files are past their Valid-Until. Packages now live on
# archive.debian.org, the permanent home for EOL releases; point apt there
# and skip the validity check. The switch persists in the image, so
# `apt-get install` keeps working in dependent images as well.
RUN true "${REPRO_RUN_STAMP}" && \
    sed -i 's|deb.debian.org|archive.debian.org|g' /etc/apt/sources.list && \
    echo 'Acquire::Check-Valid-Until "false";' > /etc/apt/apt.conf.d/99no-check-valid-until && \
    apt-get update && \
    apt-get install -y ca-certificates --no-install-recommends && \
    find /etc/apt -type f \( -name '*.list' -o -name '*.sources' \) \
        -exec sed -i 's|http://|https://|g' {} + && \
    apt-get update

# Install locale and timezone support first
RUN apt-get install -y locales tzdata --no-install-recommends

# Ensure sane locale (Uncomment `en_US.UTF-8` from `/etc/locale.gen` before running `locale-gen`)
RUN sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen && locale-gen

# Ensure consistent timezone
RUN ln -sf /usr/share/zoneinfo/Etc/UTC /etc/localtime

# Skip installing gem documentation
COPY <<GEMRC /usr/local/etc/gemrc
install: --no-document
update: --no-document
GEMRC

ENV LANG="en_US.UTF-8"                                                                      \
    LANGUAGE="en_US:en"                                                                     \
    RUBY_MAJOR="2.0"                                                                        \
    RUBY_VERSION="2.0.0-p648"                                                               \
    RUBY_DOWNLOAD_SHA256="22fe97739110ba9171b13fc4dcd1a92e767f16769de3593ee41ef1283d218402"

# - Compile Ruby with `--disable-shared`
# - Update gem version

RUN <<SHELL
set -eux

apt-get install -y \
    curl \
    gcc \
    g++ \
    make \
    autoconf \
    autotools-dev \
    bison \
    patch \
    libc6-dev \
    pkg-config \
    build-essential \
    git \
    xz-utils \
    zlib1g-dev \
    libyaml-dev \
    libgdbm-dev \
    libreadline-dev \
    libncurses5-dev \
    libffi-dev \
    libmariadb-dev \
    libmariadb-dev-compat \
    libpq-dev \
    libsqlite3-dev \
    --no-install-recommends

# Ruby 2.0 needs OpenSSL 1.0.x; Debian 11 ships OpenSSL 1.1.x which is incompatible
OPENSSL_VERSION='1.0.2u'
OPENSSL_SHA256='ecd0c6ffb493dd06707d38b14bb4d8c2288bb7033735606569d8f90f89669d16'

curl -L -o openssl.tar.gz "https://www.openssl.org/source/openssl-${OPENSSL_VERSION}.tar.gz"
echo "$OPENSSL_SHA256 *openssl.tar.gz" | sha256sum --check --strict
mkdir -p /usr/src/openssl
tar -xzf openssl.tar.gz -C /usr/src/openssl --strip-components=1
rm openssl.tar.gz

cd /usr/src/openssl

./config \
    --prefix=/usr/local/ssl \
    --openssldir=/usr/local/ssl \
    shared \
    zlib
make
make install

echo "/usr/local/ssl/lib" > /etc/ld.so.conf.d/openssl.conf
ldconfig

# point OpenSSL to system CA certificates so SSL verification works
rmdir /usr/local/ssl/certs
ln -s /etc/ssl/certs /usr/local/ssl/certs

cd /
rm -r /usr/src/openssl

curl -o ruby.tar.xz "https://cache.ruby-lang.org/pub/ruby/${RUBY_MAJOR%-rc}/ruby-$RUBY_VERSION.tar.xz"
echo "$RUBY_DOWNLOAD_SHA256 *ruby.tar.xz" | sha256sum --check --strict
mkdir -p /usr/src/ruby
tar -xJf ruby.tar.xz -C /usr/src/ruby --strip-components=1
rm ruby.tar.xz

cd /usr/src/ruby

# hack in "ENABLE_PATH_CHECK" disabling to suppress:
#   warning: Insecure world writable dir
{
    echo '#define ENABLE_PATH_CHECK 0'
    echo
    cat file.c
} > file.c.new
mv file.c.new file.c

# The bundled GNU configuration scripts predate AArch64.
cp /usr/share/misc/config.guess /usr/share/misc/config.sub tool/

# Backport Ruby 2.1's receiver-local library-directory lookup for extconf.rb.
patch -p1 <<'PATCH'
--- a/lib/mkmf.rb
+++ b/lib/mkmf.rb
@@ -1672,1 +1672,1 @@
-    $arg_config.last[1] ||= "${#{target}-dir}/#{@libdir_basename}"
+    $arg_config.last[1] ||= "${#{target}-dir}/#{_libdir_basename}"
@@ -1689,1 +1689,1 @@
-      ldirs.concat(defaults.collect {|d| "#{d}/#{@libdir_basename}"})
+      ldirs.concat(defaults.collect {|d| "#{d}/#{_libdir_basename}"})
@@ -2375,2 +2375,0 @@
-    @libdir_basename = config["libdir"] && config["libdir"][/\A\$\(exec_prefix\)\/(.*)/, 1] or "lib"
-
@@ -2401,1 +2399,6 @@
+  def _libdir_basename
+    @libdir_basename ||= config_string("libdir") {|name| name[/\A\$\(exec_prefix\)\/(.*)/, 1]} || "lib"
+  end
+  private :_libdir_basename
+
   def MAIN_DOES_NOTHING(*refs)
PATCH

autoconf

gnuArch="$(gcc -dumpmachine)"
./configure \
    --build="$gnuArch" \
    --disable-install-doc \
    --disable-shared \
    --with-openssl-dir=/usr/local/ssl
# parallel make causes race conditions in old Ruby's extension build system so we don't use `-j $(nproc)`
make
make install

cd /
rm -r /usr/src/ruby

# verify ruby is not installed via apt
if dpkg -l ruby 2>/dev/null | grep -q '^ii'; then exit 1; fi

# update gem version
gem update --system 2.7.11
gem install bundler --version 1.17.3 --force

# rough smoke test
ruby --version
gem --version
bundle --version

# Note: --auto-remove is deliberately NOT used because runtime libraries
# (libyaml, libffi, libssl, etc.) were auto-installed as dependencies of
# -dev packages and apt has no way to know that Ruby needs them at runtime.
compiler_packages="$(dpkg-query -W -f='${Package}\n' | grep -E '^(gcc|g\+\+|cpp)(-[0-9]+)?(-[a-z0-9-]+-linux-gnu)?$')"
apt-get purge -y \
    $compiler_packages make autoconf autotools-dev bison patch build-essential xz-utils \
    libc6-dev zlib1g-dev libyaml-dev libgdbm-dev libreadline-dev \
    libncurses5-dev libncurses-dev libffi-dev libssl-dev
SHELL

# don't create ".bundle" in all our apps
ENV GEM_HOME=/usr/local/bundle
ENV BUNDLE_SILENCE_ROOT_WARNING=1 \
    BUNDLE_APP_CONFIG="$GEM_HOME"
ENV PATH=$GEM_HOME/bin:$PATH

# adjust permissions of a few directories for running "gem install" as an arbitrary user
RUN mkdir -p "$GEM_HOME" && chmod 1777 "$GEM_HOME"

CMD [ "irb" ]
