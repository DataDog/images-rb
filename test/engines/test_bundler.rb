# ruby-version-min: 1.8.7
# rubocop:disable Style/FileWrite

require "bundler"
require "fileutils"
require "minitest/autorun"
require "tmpdir"

class TestBundler < Minitest::Test
  def test_packaged_gem
    Dir.mktmpdir("bundler-gem") do |dir|
      FileUtils.mkdir_p(File.join(dir, "lib"))
      File.open(File.join(dir, "lib", "dep.rb"), "w") { |file| file.puts("DEP_VERSION = '0.1.0'") }
      File.open(File.join(dir, "dep.gemspec"), "w") do |file|
        file.write(<<-RUBY)
          Gem::Specification.new do |s|
            s.name = "dep"
            s.version = "0.1.0"
            s.summary = "dep"
            s.authors = ["dep"]
            s.files = ["lib/dep.rb"]
          end
        RUBY
      end

      assert_command("cd #{dir} && gem build dep.gemspec")
      assert_command("gem install #{dir}/dep-0.1.0.gem --local --no-document --install-dir #{dir}/gems")
      assert_command("GEM_HOME=#{dir}/gems GEM_PATH=#{dir}/gems ruby -rrubygems -e 'require \"dep\"; abort unless DEP_VERSION == \"0.1.0\"'")

      FileUtils.mkdir_p(File.join(dir, "vendor", "cache"))
      FileUtils.cp(File.join(dir, "dep-0.1.0.gem"), File.join(dir, "vendor", "cache"))
      File.open(File.join(dir, "Gemfile"), "w") do |file|
        file.puts('source "https://rubygems.org"')
        file.puts('gem "dep", "0.1.0"')
      end

      # A separate bundle path proves installation from the cached archive.
      env = "BUNDLE_GEMFILE=#{dir}/Gemfile BUNDLE_PATH=#{dir}/bundle"

      assert_command("cd #{dir} && #{env} bundle install --local")
      assert_command("cd #{dir} && #{env} bundle exec ruby -e 'require \"dep\"; abort unless DEP_VERSION == \"0.1.0\"'")
    end
  end

  private

  def assert_command(command)
    cleaner = Bundler.respond_to?(:with_unbundled_env) ? :with_unbundled_env : :with_clean_env
    # Clear it in the shell: JRuby 9.2 on musl can retain the parent's RUBYOPT.
    output = Bundler.send(cleaner) { `export RUBYOPT=; #{command} 2>&1` }

    assert_predicate($?, :success?, "#{command}\n#{output}")
  end
end
# rubocop:enable Style/FileWrite
