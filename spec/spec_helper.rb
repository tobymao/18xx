# frozen_string_literal: true

require 'fileutils'
require 'snabberb/component'

require_relative '../lib/engine'
require_relative 'fixture_cache'
require_relative 'matchers'

Engine::Logger.set_level(Logger::FATAL)

ASSETS_LOCK_PATH = File.expand_path('../tmp/assets.lock', __dir__)
FileUtils.mkdir_p(File.dirname(ASSETS_LOCK_PATH))
ASSETS_LOCK_MUTEX = Mutex.new

module SerializeAssetsBuilds
  def combine(...)
    with_assets_lock { super }
  end

  def context(...)
    with_assets_lock { super }
  end

  private

  def with_assets_lock
    return yield if Thread.current[:assets_lock_held]

    ASSETS_LOCK_MUTEX.synchronize do
      File.open(ASSETS_LOCK_PATH, File::RDWR | File::CREAT) do |file|
        file.flock(File::LOCK_EX)
        Thread.current[:assets_lock_held] = true
        yield
      ensure
        Thread.current[:assets_lock_held] = false
      end
    end
  end
end

RSpec.configure do |config|
  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = '.rspec_status'

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end

  config.before(:suite) { Assets.prepend(SerializeAssetsBuilds) if defined?(Assets) }
end

FIXTURES_DIR = File.join(File.dirname(__FILE__), '..', 'public', 'fixtures')

def fixture_at_action(*, **)
  FixtureCache.instance.fixture_at_action(*, **)
end
