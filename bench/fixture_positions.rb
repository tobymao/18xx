# frozen_string_literal: true

module AutorouterFixturePositions
  Scenario = Struct.new(
    :key,
    :title,
    :fixture,
    :action,
    :corporation,
    :trains,
    :path_timeout,
    :expected_routes,
    :baseline_ms,
    :baseline_timed_out,
    keyword_init: true
  )

  # Two slowest auto-router path calls from the last operating round of each
  # fixture. Positions were found by loading the fixture at the last operating
  # round start and timing AutoRouter#path for every corporation with trains.
  # expected_routes is nil when the baseline run hit path_timeout.
  SCENARIOS = [
    Scenario.new(
      key: '18USA/109372/UP',
      title: '18USA',
      fixture: '18USA/109372.json',
      action: 1488,
      corporation: 'UP',
      trains: ['6'],
      path_timeout: 10,
      expected_routes: nil,
      baseline_ms: 10_051.2,
      baseline_timed_out: true
    ),
    Scenario.new(
      key: '18USA/109372/B&O',
      title: '18USA',
      fixture: '18USA/109372.json',
      action: 1488,
      corporation: 'B&O',
      trains: %w[6 8],
      path_timeout: 10,
      expected_routes: nil,
      baseline_ms: 10_031.8,
      baseline_timed_out: true
    ),
    Scenario.new(
      key: '18USA/110327/C&O',
      title: '18USA',
      fixture: '18USA/110327.json',
      action: 831,
      corporation: 'C&O',
      trains: %w[3 4],
      path_timeout: 10,
      expected_routes: { '3' => 59, '4' => 139 },
      baseline_ms: 65.4,
      baseline_timed_out: false
    ),
    Scenario.new(
      key: '18USA/110327/IC',
      title: '18USA',
      fixture: '18USA/110327.json',
      action: 831,
      corporation: 'IC',
      trains: %w[3 4],
      path_timeout: 10,
      expected_routes: { '3' => 41, '4' => 104 },
      baseline_ms: 58.6,
      baseline_timed_out: false
    ),
    Scenario.new(
      key: '18USA/game_end_bankrupt/SP',
      title: '18USA',
      fixture: '18USA/18USA_game_end_bankrupt.json',
      action: 785,
      corporation: 'SP',
      trains: ['2', '2+'],
      path_timeout: 10,
      expected_routes: { '2' => 4, '2+' => 4 },
      baseline_ms: 1.6,
      baseline_timed_out: false
    ),
    Scenario.new(
      key: '18USA/game_end_bankrupt/IC',
      title: '18USA',
      fixture: '18USA/18USA_game_end_bankrupt.json',
      action: 785,
      corporation: 'IC',
      trains: ['2'],
      path_timeout: 10,
      expected_routes: { '2' => 4 },
      baseline_ms: 1.5,
      baseline_timed_out: false
    ),
    Scenario.new(
      key: '1837/game_end_bank/UG',
      title: '1837',
      fixture: '1837/1837_game_end_bank.json',
      action: 1104,
      corporation: 'UG',
      trains: ['4G'],
      path_timeout: 60,
      expected_routes: nil,
      baseline_ms: 248_868.0,
      baseline_timed_out: true
    ),
    Scenario.new(
      key: '1837/game_end_bank/TR',
      title: '1837',
      fixture: '1837/1837_game_end_bank.json',
      action: 1104,
      corporation: 'TR',
      trains: ['3G'],
      path_timeout: 60,
      expected_routes: nil,
      baseline_ms: 102_873.9,
      baseline_timed_out: true
    ),
    Scenario.new(
      key: '1837/231580/CL',
      title: '1837',
      fixture: '1837/231580.json',
      action: 1042,
      corporation: 'CL',
      trains: %w[3G 4],
      path_timeout: 60,
      expected_routes: { '3G' => 94, '4' => 183 },
      baseline_ms: 6_184.6,
      baseline_timed_out: false
    ),
    Scenario.new(
      key: '1837/231580/TI',
      title: '1837',
      fixture: '1837/231580.json',
      action: 1042,
      corporation: 'TI',
      trains: ['2G', '3+1'],
      path_timeout: 60,
      expected_routes: { '2G' => 34, '3+1' => 175 },
      baseline_ms: 6_073.6,
      baseline_timed_out: false
    ),
    Scenario.new(
      key: '1837/244148/TI',
      title: '1837',
      fixture: '1837/244148.json',
      action: 1120,
      corporation: 'TI',
      trains: ['4G'],
      path_timeout: 60,
      expected_routes: nil,
      baseline_ms: 340_157.3,
      baseline_timed_out: true
    ),
    Scenario.new(
      key: '1837/244148/BK',
      title: '1837',
      fixture: '1837/244148.json',
      action: 1120,
      corporation: 'BK',
      trains: %w[4 3G],
      path_timeout: 60,
      expected_routes: nil,
      baseline_ms: 128_421.0,
      baseline_timed_out: true
    ),
    Scenario.new(
      key: '1837/244293/TR',
      title: '1837',
      fixture: '1837/244293.json',
      action: 1164,
      corporation: 'TR',
      trains: ['3G'],
      path_timeout: 60,
      expected_routes: nil,
      baseline_ms: 65_664.5,
      baseline_timed_out: true
    ),
    Scenario.new(
      key: '1837/244293/UG',
      title: '1837',
      fixture: '1837/244293.json',
      action: 1164,
      corporation: 'UG',
      trains: ['3+1', '4', '4G'],
      path_timeout: 60,
      expected_routes: nil,
      baseline_ms: 62_600.9,
      baseline_timed_out: true
    ),
    Scenario.new(
      key: '1880/1/HKR',
      title: '1880',
      fixture: '1880/1.json',
      action: 823,
      corporation: 'HKR',
      trains: ['6E'],
      path_timeout: 30,
      expected_routes: { '6E' => 3596 },
      baseline_ms: 1_422.9,
      baseline_timed_out: false
    ),
    Scenario.new(
      key: '1880/1/NJR',
      title: '1880',
      fixture: '1880/1.json',
      action: 823,
      corporation: 'NJR',
      trains: ['8E'],
      path_timeout: 30,
      expected_routes: { '8E' => 673 },
      baseline_ms: 209.3,
      baseline_timed_out: false
    ),
  ].freeze
end
