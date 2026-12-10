# ruby-version-min: 1.8.7
# rubocop:disable Style/FileWrite

require "minitest/autorun"

class TestGit < Minitest::Test
  def setup
    skip "image has no Git" unless system("git --version > /dev/null 2>&1")

    require "fileutils"
    require "tmpdir"
  end

  def test_bundler_git_source
    Dir.mktmpdir("git-source") do |dir|
      dep = File.join(dir, "dep")
      FileUtils.mkdir_p(File.join(dep, "lib"))
      File.open(File.join(dep, "lib", "dep.rb"), "w") { |file| file.puts("DEP_VERSION = '0.1.0'") }
      File.open(File.join(dep, "dep.gemspec"), "w") do |file|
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

      assert_command("cd #{dep} && git init -q && git add . && git -c user.name=dep -c user.email=dep@example.com commit -q -m dep")

      app = File.join(dir, "app")
      FileUtils.mkdir_p(app)
      File.open(File.join(app, "Gemfile"), "w") { |file| file.puts("gem \"dep\", :git => #{dep.inspect}") }

      # Bundler 4 runs Git as `git -C <dir>`, which needs Git 1.8.5 or later.
      assert_command("cd #{app} && BUNDLE_GEMFILE=#{app}/Gemfile BUNDLE_PATH=#{dir}/bundle bundle install")
      assert_command("cd #{app} && BUNDLE_GEMFILE=#{app}/Gemfile BUNDLE_PATH=#{dir}/bundle bundle exec ruby -e 'require \"dep\"; abort unless DEP_VERSION == \"0.1.0\"'")
    end
  end

  private

  def assert_command(command)
    output = unbundled { `#{command} 2>&1` }

    assert_predicate($?, :success?, "#{command}\n#{output}")
  end

  # Leave the test bundle's environment, such as `RUBYOPT`.
  def unbundled(&block)
    return yield unless defined?(Bundler)

    cleaner = Bundler.respond_to?(:with_unbundled_env) ? :with_unbundled_env : :with_clean_env
    Bundler.send(cleaner, &block)
  end
end
# rubocop:enable Style/FileWrite
