# strip-tags: gnu

FROM public.ecr.aws/docker/library/debian:13

ARG REPRO_RUN_STAMP=0

# Disable retries until APT is patched against CVE-2026-109518.
RUN echo 'Acquire::Retries "0";' > /etc/apt/apt.conf.d/80-retries

# Retain the package index for compiler layers; refresh it through REPRO_RUN_STAMP.
RUN true "${REPRO_RUN_STAMP}" && \
    apt-get update && \
    apt-get install -y ca-certificates --no-install-recommends && \
    find /etc/apt -type f \( -name '*.list' -o -name '*.sources' \) \
        -exec sed -i 's|http://|https://|g' {} + && \
    apt-get update && \
    apt-get install -y --only-upgrade apt && \
    dpkg --compare-versions "$(dpkg-query -W -f='${Version}' apt)" ge 3.0.4 && \
    echo 'Acquire::Retries "3";' > /etc/apt/apt.conf.d/80-retries
RUN apt-get install -y \
    curl \
    git \
    locales \
    tzdata \
    zlib1g \
    libstdc++6 \
    libmariadb3 \
    libpq5 \
    libsqlite3-0 \
    --no-install-recommends

RUN sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen && locale-gen
RUN ln -sf /usr/share/zoneinfo/Etc/UTC /etc/localtime
ENV LANG=en_US.UTF-8 \
    LANGUAGE=en_US:en \
    TRUFFLERUBY_VERSION=40.1.0

RUN <<SHELL
set -eux
case "$(uname -m)" in
    x86_64)
        arch=amd64
        sha256=887bb678d6e45386d4590baf5080ae076f70df9b8fd654ab8dbdead16589e060
        ;;
    aarch64)
        arch=aarch64
        sha256=2e83f1f846191dc2732c8f3a480cd63c4a5f5c0fc919444088fcca796deba67f
        ;;
    *) exit 1 ;;
esac
curl -fSL "https://github.com/truffleruby/truffleruby/releases/download/graal-${TRUFFLERUBY_VERSION}/truffleruby-community-${TRUFFLERUBY_VERSION}-linux-${arch}.tar.gz" -o /tmp/truffleruby.tar.gz
echo "$sha256 /tmp/truffleruby.tar.gz" | sha256sum -c -
mkdir -p /opt/truffleruby
tar -xzf /tmp/truffleruby.tar.gz --strip-components=1 -C /opt/truffleruby
rm /tmp/truffleruby.tar.gz
/opt/truffleruby/lib/truffle/post_install_hook.sh
SHELL

ENV PATH=/opt/truffleruby/bin:$PATH

# TruffleRuby does not support replacing its bundled RubyGems.
RUN gem install bundler:4.1.2 --no-document

COPY <<GEMRC /opt/truffleruby/etc/gemrc
install: --no-document
update: --no-document
GEMRC

# RubyGems retains the archive's build-time system configuration path.
ENV GEMRC=/opt/truffleruby/etc/gemrc \
    GEM_HOME=/usr/local/bundle
ENV BUNDLE_SILENCE_ROOT_WARNING=1 \
    BUNDLE_APP_CONFIG="$GEM_HOME"
ENV PATH=$GEM_HOME/bin:$PATH
RUN mkdir -p "$GEM_HOME" && chmod 1777 "$GEM_HOME"

CMD [ "irb" ]
