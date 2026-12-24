# frozen_string_literal: true

module Engine
  module Game
    module G18OE
      module Scenario
        RED_ZONE_PORTS = {}.freeze
        EXTRA_HEXES = [].freeze
        BALKAN_ZONES = [].freeze
        RELOCATED_REGIONALS = {}.freeze

        def setup
          super
          zones = self.class::TRACK_RIGHTS_ZONES
          @minor_available_regions = self.class::MINOR_TRACK_RIGHTS_CHITS.select { |zone, _| zones.include?(zone) }
        end

        def game_trains
          level_8 = self.class::LEVEL_8_CARD_UNDER
          with_unlimited_level_7_event(G18OE::Game::TRAINS.map do |train|
            scenario = train.merge(num: self.class::TRAIN_COUNTS.fetch(train[:name], train[:num]))
            scenario[:events] = scenario_train_events(train[:events]) if train[:events]
            train[:name] == '7+7' ? scenario.merge(events: [{ 'type' => 'level_8_available', 'when' => level_8 }]) : scenario
          end)
        end

        def scenario_train_events(events)
          return events if self.class::OPENING_PACKET.flatten.include?('D')

          events.reject { |event| event['type'] == 'minor_d_token' }
        end

        def concessions?
          @optional_rules.include?(:concessions)
        end

        def starting_cash
          concessions? ? self.class::STARTING_CASH_WITH_CONCESSIONS.fetch(players.size) : super
        end

        def aggressive_game?
          two_player?
        end

        def game_companies
          packet = self.class::OPENING_PACKET
          rows = packet.each_with_index.flat_map { |syms, index| syms.map { |sym| [sym, index + 1] } }
          rows.concat(concession_rows(packet.size + 1)) if concessions?
          companies = rows.map { |sym, row| base_company(sym).merge(auction_row: row) }
          companies << base_company('MAIL') if packet.flatten.include?('K')
          companies
        end

        def game_corporations
          packet = self.class::OPENING_PACKET.flatten
          zones = self.class::TRACK_RIGHTS_ZONES
          selected = G18OE::Entities::CORPORATIONS.select do |corporation|
            if corporation[:type] == 'minor'
              packet.include?(corporation[:sym])
            else
              corporation[:type] == 'regional' && zones.include?(self.class::CORPORATIONS_TRACK_RIGHTS[corporation[:sym]])
            end
          end
          selected.map { |corporation| scenario_corporation(corporation) }
        end

        def game_tiles
          @scenario_tiles ||= begin
            on_map = map_metropolis_letters
            super.reject do |name, tile|
              metropolis_tile_name?(name) && !label_letters(tile['code']).intersect?(on_map)
            end
          end
        end

        def game_hexes
          @scenario_hexes ||= scenario_hexes
        end

        def location_name(coord)
          self.class::RED_ZONE_TILES[coord] || super
        end

        def ports
          @ports ||= begin
            red_zone = self.class::RED_ZONE_TILES
            kept = self.class::PORTS.to_h do |hex_id, exits|
              [hex_id, red_zone.key?(hex_id) ? red_zone_ferries(exits) : exits]
            end
            kept = kept.reject { |_, exits| exits.empty? }
            merge_exit_ports(merge_exit_ports(kept, red_zone_tile_ports), red_zone_ports)
          end
        end

        def extra_hexes
          self.class::EXTRA_HEXES
        end

        def balkan_zones
          self.class::BALKAN_ZONES
        end

        def out_of_play_edge?(hex, edge)
          return false if hex.all_neighbors[edge]
          return false if hex.tile.borders.any? { |border| border.edge == edge && border.type == :impassable }

          base_land_coords.include?(hex_neighbor_coords(hex.id)[edge])
        end

        def can_run_to?(entity, hex)
          entity.type == :major || !majors_track_rights_restricted? || !extra_hexes.include?(hex.id)
        end

        def check_other(route)
          super
          entity = route.corporation
          route.visited_stops.each do |stop|
            next if can_run_to?(entity, stop.hex)

            raise GameError, "#{entity.name} cannot run to #{location_name(stop.hex.id)} before track rights are released"
          end
        end

        private

        def map_metropolis_letters
          metropolis = self.class::TILES.select { |name, _| metropolis_tile_name?(name) }
                           .flat_map { |_, tile| label_letters(tile['code']) }
          on_map = game_hexes.except(:red).values.flat_map(&:values).flat_map { |code| label_letters(code) }
          metropolis & on_map
        end

        def label_letters(code)
          code[/label=(\w+)/, 1].to_s.chars
        end

        def base_land_coords
          @base_land_coords ||= G18OE::Map::HEXES.except(:red, :blue)
            .flat_map { |_, groups| groups.flat_map(&:first) }.to_h { |coord| [coord, true] }
        end

        def scenario_hexes
          land = self.class::TRACK_RIGHTS_ZONES.flat_map { |zone| self.class::NATIONAL_REGION_HEXES[zone] } + extra_hexes
          land += balkan_zones.flat_map { |zone| G18OE::Map::BALKAN_REGION_HEXES.fetch(zone) }
          columns = self.class::MAP_BOARDS.map { |board| G18OE::Map::MAP_BOARD_COLUMNS[board] }
          on_board = ->(coord) { columns.any? { |range| range.include?(hex_column(coord)) } }
          entries = G18OE::Map::HEXES.flat_map do |color, groups|
            groups.flat_map { |coords, code| coords.map { |coord| [color, coord, code] } }
          end
          kept = entries.select { |color, coord, _| land.include?(coord) || (color == :blue && on_board.call(coord)) }
          kept_coords = kept.map { |_, coord, _| coord }
          reds = entries.select do |color, coord, _|
            color == :red && !kept_coords.include?(coord) && on_board.call(coord) &&
              hex_neighbor_coords(coord).values.any? { |neighbor| kept_coords.include?(neighbor) }
          end
          red_zone = self.class::RED_ZONE_TILES
          result = (kept + reds).select { |_, coord, _| !red_zone.key?(coord) }
          bordered = result.to_h { |_, coord, _| [coord, true] }
          result = result.map { |color, coord, code| [color, coord, without_unmatched_borders(coord, code, bordered)] }
          result.concat(red_zone.map { |coord, name| red_zone_entry(coord, name) })
          result.group_by(&:first).transform_values do |rows|
            rows.group_by { |row| row[2] }.to_h { |code, group| [group.map { |row| row[1] }, code] }
          end
        end

        def red_zone_ferries(exits)
          exits.filter_map do |exit, entry|
            ferries = entry[:ferries]
            [exit, { ferries: ferries }] if ferries
          end.to_h
        end

        def merge_exit_ports(base, extra)
          base.merge(extra) { |_, exits, added| exits.merge(added) { |_, entry, more| entry.merge(more) } }
        end

        def red_zone_ports
          self.class::RED_ZONE_PORTS
        end

        def red_zone_tile_ports
          self.class::RED_ZONE_TILES.filter_map do |coord, name|
            tile = G18OE::Map::SCENARIO_RED_ZONE_TILES.fetch(name)
            [coord, { 0 => { port: tile[:port], sea_zones: tile[:sea_zones] } }] if tile[:port]
          end.to_h
        end

        def red_zone_entry(coord, name)
          tile = G18OE::Map::SCENARIO_RED_ZONE_TILES.fetch(name)
          tile[:code] ? [tile[:color], coord, tile[:code]] : [:red, coord, red_zone_code(tile)]
        end

        def red_zone_code(tile)
          paths = (0..5).map { |edge| "path=a:#{edge},b:_0" }.join(';')
          "offboard=revenue:#{tile[:revenue]};#{paths};label=#{tile[:label]}"
        end

        def hex_column(coord)
          coord.match(Engine::Hex::COORD_NUMBER)[1].to_i
        end

        def hex_neighbor_coords(coord)
          row = Engine::Hex::LETTERS.index(coord.match(Engine::Hex::COORD_LETTER)[1])
          column = hex_column(coord)
          Engine::Hex::DIRECTIONS[:pointy].each_with_object({}) do |((dx, dy), edge), neighbors|
            letter = row + dy
            neighbors[edge] = "#{Engine::Hex::LETTERS[letter]}#{column + dx}" if letter >= 0 && Engine::Hex::LETTERS[letter]
          end
        end

        def without_unmatched_borders(coord, code, bordered)
          neighbors = hex_neighbor_coords(coord)
          red_zone = self.class::RED_ZONE_TILES
          code.split(';').reject do |part|
            edge = part[/\Aborder=edge:(\d)/, 1]
            across = neighbors[edge.to_i] if edge
            edge && !bordered[across] && (!part.include?('type:impassable') || red_zone.key?(across))
          end.join(';')
        end

        def concession_rows(first_row)
          first, *rest = self.class::SCENARIO_CONCESSIONS
          [[first, first_row]] + rest.each_slice(2).with_index.flat_map do |syms, index|
            syms.map { |sym| [sym, first_row + 1 + index] }
          end
        end

        def base_company(sym)
          G18OE::Entities::COMPANIES.find { |company| company[:sym] == sym }
        end

        def scenario_corporation(corporation)
          corporation = with_scenario_zone_discounts(corporation) if %w[E F].include?(corporation[:sym])
          home = self.class::RELOCATED_REGIONALS[corporation[:sym]]
          home ? corporation.merge(coordinates: home) : corporation
        end

        def with_scenario_zone_discounts(corporation)
          zones = zone_discount_text(self.class::ZONE_DISCOUNT_ZONES)
          base_zones = zone_discount_text(G18OE::Game::ZONE_DISCOUNT_ZONES)
          return corporation if zones == base_zones

          corporation.merge(abilities: corporation[:abilities].map do |ability|
            ability.merge(description: ability[:description].sub(base_zones, zones))
          end)
        end

        def zone_discount_text(zones)
          labels = zones.map { |zone| track_rights_zone_name(zone).split(', ').join('/') }
          "#{labels[0...-1].join(', ')} or #{labels.last}"
        end
      end
    end
  end
end
