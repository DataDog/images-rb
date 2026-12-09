# ruby-version-min: 1.8.7

require "minitest/autorun"
require "rbconfig"

# A missing toolchain or unmatched architecture still builds Ruby, only without
# the JIT, so expectations follow the engine, version, and CPU, not the binary.
class TestJit < Minitest::Test
  def setup
    skip "CRuby images only" unless ENV["IMAGE_ENGINE"] == "ruby"
  end

  def test_yjit
    skip "no YJIT for Ruby #{RUBY_VERSION} on #{cpu}" unless yjit?

    run_ruby('abort "YJIT unavailable" unless RubyVM::YJIT.enabled?', "--yjit")
  end

  def test_zjit
    skip "no ZJIT for Ruby #{RUBY_VERSION}" unless since?("4.0")

    run_ruby('abort "ZJIT unavailable" unless RubyVM::ZJIT.enabled?', "--zjit")
  end

  private

  # Ruby 3.1 builds its C YJIT on x86_64 only; Rust YJIT adds aarch64 in 3.2.
  def yjit?
    return true if since?("3.2")

    since?("3.1") && cpu == "x86_64"
  end

  def since?(version)
    Gem::Version.new(RUBY_VERSION) >= Gem::Version.new(version)
  end

  def cpu
    RbConfig::CONFIG["host_cpu"]
  end

  def run_ruby(source, option)
    require "open3"

    args = [RbConfig.ruby, option, "-e", source]
    # Probe the image's Ruby, not one primed by the test bundle.
    output, status = defined?(Bundler) ? Bundler.with_unbundled_env { Open3.capture2e(*args) } : Open3.capture2e(*args)

    assert_predicate(status, :success?, "#{status}: #{output}")
  end
end
