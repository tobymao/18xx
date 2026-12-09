# Auto-router fixture positions

`fixture_positions.rb` records the two slowest `AutoRouter#path` calls from the
last operating round of each 18USA, 1837 and 1880 fixture. `run_fixture_positions.rb`
replays them from the fixture JSON and reports path time and route counts.

```sh
ruby -Ilib bench/run_fixture_positions.rb
ruby -Ilib bench/run_fixture_positions.rb 1880 231580
```

Each scenario is identified by `<fixture>/<corporation>`. The runner exits
non-zero when a scenario's route counts differ from the recorded value. Scenarios
whose baseline hit `path_timeout` have no expected route counts.

The positions were found by loading each fixture at the start of its last
operating round, then timing `AutoRouter#path` for every corporation with
trains. The recorded `baseline_ms` values come from MRI.
