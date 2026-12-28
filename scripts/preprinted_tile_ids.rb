# frozen_string_literal: true

def tile_rows(title, klass, count, rules)
  game = klass.new(Array.new(count) { |index| "p#{index}" }, seed: 1, optional_rules: rules)
  game.hexes.select { |hex| hex.tile.preprinted }.map do |hex|
    tile = hex.tile
    [title, count, rules.join(','), hex.id, tile.id, tile.cities.map { |city| "#{tile.id}-#{city.index}" }.join(',')]
  end
rescue StandardError => e
  [[title, count, rules.join(','), '', "unbuildable: #{e.message.tr("\t\n", '  ')}", '']]
end

def rows(checkout)
  require File.join(checkout, 'lib', 'engine')
  Engine::GAME_METAS.reject { |meta| meta::DEV_STAGE == :prealpha }.flat_map do |meta|
    klass = Engine.game_by_title(meta.title)
    counts = (meta::PLAYER_RANGE.first..meta::PLAYER_RANGE.last).to_a
    rule_sets = [[]] + meta::OPTIONAL_RULES.map { |rule| [rule[:sym]] }
    counts.product(rule_sets).flat_map { |count, rules| tile_rows(meta.title, klass, count, rules) }
  end
end

def players(count, rules)
  rules.empty? ? "#{count} players" : "#{count} players, rule #{rules}"
end

def ids(value)
  tile, cities = value || ['none', '']
  cities.empty? ? tile : "#{tile} (cities #{cities})"
end

def compare(base_path, pr_path)
  base_rows = File.readlines(base_path, chomp: true).map { |line| line.split("\t", -1) }
  pr_rows = File.readlines(pr_path, chomp: true).map { |line| line.split("\t", -1) }
  titles = base_rows.map(&:first).uniq & pr_rows.map(&:first).uniq
  base = base_rows.group_by { |row| row.take(3) }
  pr = pr_rows.group_by { |row| row.take(3) }
  problems = []
  changes = Hash.new { |hash, key| hash[key] = [] }
  totals = Hash.new(0)
  base.each do |config, old_rows|
    next unless titles.include?(config.first)
    next if old_rows.any? { |row| row[3].empty? }

    new_rows = pr[config] || []
    name = "#{config.first} (#{players(*config.drop(1))})"
    if new_rows.empty?
      problems << "#{name}: missing in the new code"
    elsif (error = new_rows.find { |row| row[3].empty? })
      problems << "#{name}: could not be built in the new code (#{error[4]})"
    else
      old = old_rows.to_h { |row| [row[3], row[4..5]] }
      new = new_rows.to_h { |row| [row[3], row[4..5]] }
      (old.keys | new.keys).sort.each do |hex|
        totals[[config.first, hex]] += 1 if old.key?(hex)
        next if old[hex] == new[hex]

        changes[[config.first, hex, ids(old[hex]), ids(new[hex])]] << config.drop(1)
      end
    end
  end
  changes.each do |(title, hex, old, new), configs|
    shown = configs.size < totals[[title, hex]] ? " (#{configs.map { |count, rules| players(count, rules) }.join('; ')})" : ''
    problems << "#{title} #{hex}: #{old} is now #{new}#{shown}"
  end
  if problems.empty?
    puts "Preprinted tile ids are unchanged for #{titles.size} titles"
    return
  end
  puts 'Preprinted tile ids changed:'
  puts problems
  puts 'Saved games may stop loading, so keep the order of HEXES or pin the games.'
  exit 1
end

if ARGV.first == '--compare'
  compare(ARGV[1], ARGV[2])
else
  puts(rows(File.expand_path(ARGV.fetch(0))).map { |row| row.join("\t") })
end
