# frozen_string_literal: true

require 'json'
require 'engine'
require 'engine/auto_router'
require_relative 'fixture_positions'

Engine::Logger.set_level(Logger::FATAL)
$stdout.sync = true

fixture_root = File.expand_path('../public/fixtures', __dir__)
scenarios = AutorouterFixturePositions::SCENARIOS
scenarios = scenarios.select { |scenario| ARGV.any? { |arg| scenario.key.include?(arg) } } if ARGV.any?

failures = 0

scenarios.each do |scenario|
  data = JSON.parse(File.read(File.join(fixture_root, scenario.fixture)))
  game = Engine::Game.load(data, at_action: scenario.action).maybe_raise!
  corporation = game.corporation_by_id(scenario.corporation)
  route_trains = game.route_trains(corporation)
  trains = scenario.trains.map do |name|
    route_trains.find { |train| train.name == name } ||
      raise("missing train #{name} for #{corporation.id} in #{scenario.key}")
  end

  started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  train_routes, timed_out = Engine::AutoRouter.new(game).path(trains, corporation, path_timeout: scenario.path_timeout)
  elapsed_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round(1)
  routes = train_routes.to_h { |train, routes_for_train| [train.name, routes_for_train.size] }

  mismatch = nil
  if scenario.expected_routes && !timed_out && routes != scenario.expected_routes
    mismatch = { expected: scenario.expected_routes, actual: routes }
    failures += 1
  end

  puts JSON.generate(
    key: scenario.key,
    title: scenario.title,
    fixture: scenario.fixture,
    action: scenario.action,
    corporation: corporation.id,
    trains: trains.map(&:name),
    path_ms: elapsed_ms,
    timed_out: timed_out,
    routes: routes,
    baseline_ms: scenario.baseline_ms,
    baseline_timed_out: scenario.baseline_timed_out,
    mismatch: mismatch
  )
end

exit(failures.zero? ? 0 : 1)
