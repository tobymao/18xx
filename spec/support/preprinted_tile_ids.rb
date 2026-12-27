# frozen_string_literal: true

require_relative '../../lib/engine'
require 'json'

module PreprintedTileIds
  SNAPSHOT_PATH = File.expand_path('../lib/engine/game/preprinted_tile_ids.json', __dir__)
  VARIANT_ONLY_TITLES = ['18ZOO'].freeze

  module_function

  def load_snapshot
    return {} unless File.exist?(SNAPSHOT_PATH)

    JSON.parse(File.read(SNAPSHOT_PATH))
  end

  def write_snapshot(snapshot)
    ordered = snapshot.sort.to_h
    File.write(SNAPSHOT_PATH, "#{JSON.pretty_generate(ordered)}\n")
  end

  def required_titles
    Engine::GAME_METAS
      .select { |meta| meta::DEV_STAGE != :prealpha && !VARIANT_ONLY_TITLES.include?(meta.title) }
      .map(&:title)
      .sort
  end

  def configurations_for_title(title)
    meta = Engine::GAME_METAS.find { |m| m.title == title }
    raise ArgumentError, "Unknown title #{title.inspect}" unless meta

    configs = {}
    seen = {}
    (1..12).each do |count|
      game = build_game(title, count, [])
      next unless game
      next unless game.optional_rules.empty?

      encoded = encode_game(game)
      next if seen[encoded]

      seen[encoded] = true
      configs[count.to_s] = encoded
    end

    extra_rules_for(title).each do |rules|
      expected = rules.map(&:to_sym).sort
      (1..12).each do |count|
        game = build_game(title, count, expected)
        next unless game
        next unless game.optional_rules.map(&:to_sym).sort == expected

        configs["#{count}|#{expected.join(',')}"] = encode_game(game)
        break
      end
    end

    raise ArgumentError, "No playable map configuration for title #{title.inspect}" if configs.empty?

    configs.sort_by { |label, _| config_sort_key(label) }.to_h
  end

  def build_game(title, count, rules)
    klass = Engine.game_by_title(title)
    return unless klass

    klass.new(Array.new(count) { |index| "p#{index}" }, seed: 1, optional_rules: rules)
  rescue StandardError
    nil
  end

  def encode_game(game)
    entries = {}
    game.hexes.select { |hex| hex.tile.preprinted }.each do |hex|
      tile = hex.tile
      cities = tile.cities.map(&:index)
      next if tile.id == "#{hex.id}-0" && cities.empty?

      entries[hex.id] = { tile_id: tile.id, cities: cities }
    end
    encode_entries(entries)
  end

  def encode_entries(entries)
    layers = {}
    named = []
    entries.sort_by { |coord, _| coord }.each do |coord, info|
      tile_id = info[:tile_id]
      marker = info[:cities].empty? ? '' : "[#{info[:cities].join(',')}]"
      prefix = "#{coord}-"
      suffix = tile_id.delete_prefix(prefix) if tile_id.start_with?(prefix)
      if suffix&.match?(/\A\d+\z/)
        index = suffix.to_i
        next if index.zero? && info[:cities].empty?

        (layers[index] ||= []) << "#{coord}#{marker}"
      else
        named << "#{coord}=#{tile_id}#{marker}"
      end
    end
    parts = layers.keys.sort.map { |index| "#{index}:#{layers[index].join(' ')}" }
    parts << "!:#{named.join(' ')}" unless named.empty?
    parts.join('|')
  end

  def decode_entries(encoded)
    entries = {}
    encoded.to_s.split('|').each do |layer|
      kind, body = layer.split(':', 2)
      if body.nil? && layer.start_with?('!')
        kind = '!'
        body = layer[1..]
      end
      next if body.nil?

      if kind == '!'
        body.split.each do |token|
          match = /\A([^=]+)=([^\[]+)(?:\[([0-9,]*)\])?\z/.match(token)
          raise ArgumentError, "Bad preprinted id token #{token.inspect}" unless match

          coord = match[1]
          entries[coord] = { tile_id: match[2], cities: parse_indices(match[3]) }
        end
      else
        index = Integer(kind)
        body.split.each do |token|
          match = /\A([^\[]+)(?:\[([0-9,]*)\])?\z/.match(token)
          raise ArgumentError, "Bad preprinted id token #{token.inspect}" unless match

          coord = match[1]
          entries[coord] = { tile_id: "#{coord}-#{index}", cities: parse_indices(match[2]) }
        end
      end
    end
    entries
  end

  def parse_indices(value)
    return [] if value.nil? || value.empty?

    value.split(',').map(&:to_i)
  end

  def compare_title_configurations(title, expected_configs)
    details = []
    expected_configs.sort_by { |label, _| config_sort_key(label) }.each do |label, expected|
      players, rules = parse_config_label(label)
      game = build_game(title, players, rules)
      unless game
        details << "  config #{label.inspect}: could not build game"
        next
      end
      actual = encode_game(game)
      next if expected == actual

      lines = compare_entries(decode_entries(expected), decode_entries(actual))
      if lines.empty?
        details << "  config #{label.inspect}: preprinted ids differ, but no changed hex could be named"
      else
        details << "  config #{label.inspect}:"
        details.concat(lines.map { |line| "    #{line}" })
      end
    end
    details
  end

  def parse_config_label(label)
    players, rules = label.split('|', 2)
    [players.to_i, rules.to_s.empty? ? [] : rules.split(',').map(&:to_sym)]
  end

  def compare_entries(expected, actual)
    lines = []
    (expected.keys | actual.keys).sort.each do |coord|
      old_info = expected[coord] || { tile_id: "#{coord}-0", cities: [] }
      new_info = actual[coord] || { tile_id: "#{coord}-0", cities: [] }
      next if old_info == new_info

      old_tile_id = old_info[:tile_id]
      new_tile_id = new_info[:tile_id]
      old_city_ids = old_info[:cities].map { |index| "#{old_tile_id}-#{index}" }
      new_city_ids = new_info[:cities].map { |index| "#{new_tile_id}-#{index}" }
      parts = []
      parts << "old id #{old_tile_id.inspect} -> new id #{new_tile_id.inspect}" if old_tile_id != new_tile_id
      parts << "old city ids #{old_city_ids.inspect} -> new city ids #{new_city_ids.inspect}" if old_city_ids != new_city_ids
      lines << "hex #{coord}: #{parts.join('; ')}"
    end
    lines
  end

  def config_sort_key(label)
    players, rules = label.split('|', 2)
    [players.to_i, rules.to_s]
  end

  def add_command(title)
    "bundle exec ruby scripts/update_preprinted_tile_ids.rb #{title.inspect}"
  end

  def missing_title_message(title)
    <<~MESSAGE.chomp
      Missing preprinted tile ids for title #{title.inspect}. Saved games would break if this title is played without its ids recorded. Add them with:
        #{add_command(title)}
    MESSAGE
  end

  def changed_title_message(title, details)
    <<~MESSAGE.chomp
      Preprinted tile ids changed for title #{title.inspect}. Saved games that refer to these ids would break. Reordering or regrouping HEXES entries changes them:
      #{details.join("\n")}
      If this map change is intended, update only this title in the list with:
        #{add_command(title)}
      Otherwise restore the old hex order/grouping.
    MESSAGE
  end

  def extra_rules_for(title)
    @extra_rules ||= begin
      rules = [
        ['1824', [:goods_time]],
        ['1840', [:three_player_small]],
        ['1841', [:version_1]],
        ['1841', [:lite]],
        ['1841', %i[lite version_1]],
        ['1860', [:two_player_map]],
        ['1860', [:original_game]],
        ['1880 Romania', [:kingdom_of_romania]],
        ['1880 Romania', [:transylvania]],
        ['1888', [:north]],
        ['1888', [:east]],
        ['1893', [:optional_existing_track]],
        ['18AL', [:LN_home_city_moved]],
        ['18GA', [:cotton_port]],
        ['18GB', [:two_player_ew]],
        ['18GB', [:four_player_alt]],
        ['18MEX', [:baja_variant]],
        ['18Rhl', [:ratingen_variant]],
      ]
      %w[A B C D E F].each do |suffix|
        zoo_title = "18ZOO - Map #{suffix}"
        rules << [zoo_title, [:base_2]]
        rules << [zoo_title, [:base_3]]
        rules << [zoo_title, %i[base_2 base_3]]
      end
      Engine::Game::GSystem18::Meta::OPTIONAL_RULES
        .map { |rule| rule[:sym] }
        .select { |sym| sym.to_s.start_with?('map_') }
        .each { |sym| rules << ['System18', [sym]] }
      variants_1825.each { |combination| rules << ['1825', combination] }
      rules
    end
    @extra_rules.filter_map { |rule_title, rule_list| rule_list if rule_title == title }
  end

  def variants_1825
    variants = []
    units = [
      [:unit_1, [1]],
      [:unit_2, [2]],
      [:unit_3, [3]],
      [:unit_12, [1, 2]],
      [:unit_23, [2, 3]],
      [:unit_123, [1, 2, 3]],
    ]
    units.each do |unit, used|
      regional_sets =
        if used.include?(1)
          (0..7).map do |mask|
            %i[r1 r2 r3].each_with_index.select { |_, index| mask[index] == 1 }.map(&:first)
          end
        else
          [[]]
        end
      regional_sets.each do |regionals|
        db2_options = used.include?(1) ? [false, true] : [false]
        db3_options = used.include?(3) ? [false, true] : [false]
        unit4_options = used.include?(3) ? [false, true] : [false]
        db2_options.each do |db2|
          db3_options.each do |db3|
            unit4_options.each do |unit4|
              rules = [unit] + regionals
              rules << :db2 if db2
              rules << :db3 if db3
              rules << :unit_4 if unit4
              variants << rules.sort
            end
          end
        end
      end
    end
    variants.uniq
  end
end
