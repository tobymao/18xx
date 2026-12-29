# frozen_string_literal: true

module Engine
  module Game
    module G18OE
      module Scenario
        RED_ZONE_PORTS = {}.freeze
        EXTRA_HEXES = [].freeze
        BALKAN_ZONES = [].freeze
        RELOCATED_REGIONALS = {}.freeze
        PORT_ICONS = { public: 'public_port', private: 'private_port' }.freeze
        DEAD_END_ICON = 'dead_end'
        OFFSHORE_DOCKS_ICON = 'offshore_docks'
        OFFSHORE_TERMINAL_ICON = 'offshore_terminal'
        OFFSHORE_ARROW_PREFIX = 'offshore_arrow_'
        FERRY_ICON_PREFIX = 'ferry_'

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

        def map_faded_hexes
          mark_hidden_map_visuals!
          @map_faded_hexes ||= scenario_faded_hexes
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

        def scenario_present_coords
          @scenario_present_coords ||= begin
            coords = {}
            game_hexes.each_value do |groups|
              groups.each_key do |hex_coords|
                Array(hex_coords).each { |coord| coords[coord] = true }
              end
            end
            coords
          end
        end

        def scenario_faded_hexes
          present = scenario_present_coords
          boards = self.class::MAP_BOARDS.map { |board| G18OE::Map::MAP_BOARD_COLUMNS.fetch(board) }
          result = []
          G18OE::Map::HEXES.each do |color, groups|
            next if color == :red || color == :blue

            groups.each do |coords, code|
              coords.each do |coord|
                next unless boards.any? { |range| range.include?(hex_column(coord)) }
                next if present[coord]

                result << faded_map_hex(coord, color, code)
              end
            end
          end
          result
        end

        def faded_map_hex(coord, color, code)
          tile = preprinted_map_tile(coord, color, code)
          tile.icons.each { |icon| icon.hidden = true if port_visual_icon?(icon.name) }
          tile.paths.each { |path| path.hidden = true if path.color == G18OE::Map::FERRY_TRACK_COLOR }
          Engine::Hex.new(coord, layout: layout, axes: axes, tile: tile, location_name: location_name(coord),
                                 hide_location_name: self.class::HEXES_HIDE_LOCATION_NAMES[coord])
        end

        def preprinted_map_tile(coord, color, code)
          Engine::Tile.for(code, preprinted: true, index: 0,
                                 reservation_blocks: self.class::TILE_RESERVATION_BLOCKS_OTHERS,
                                 revisitable_nodes: self.class::REVISITABLE_NODES)
        rescue Engine::GameError
          Engine::Tile.from_code(coord, color, code, preprinted: true, index: 0,
                                                     reservation_blocks: self.class::TILE_RESERVATION_BLOCKS_OTHERS,
                                                     revisitable_nodes: self.class::REVISITABLE_NODES)
        end

        def mark_hidden_map_visuals!
          return if @map_visuals_hidden

          @map_visuals_hidden = true
          present = scenario_present_coords
          hex_for = hexes.to_h { |hex| [hex.id, hex] }
          mark_hidden_ports!(hex_for, present)
          mark_hidden_ferries!(hex_for, present)
        end

        def mark_hidden_ports!(hex_for, present)
          scenario_ports = ports
          G18OE::Map::PORTS.each do |coord, exits|
            red_zone_tile = self.class::RED_ZONE_TILES.key?(coord)
            red_zone_port = red_zone_tile && present[coord] && port_coord_active?(scenario_ports, coord)
            exits.each do |exit, entry|
              active = red_zone_tile ? red_zone_port : present[coord] && port_exit_active?(scenario_ports, coord, exit)
              if exit == :offshore
                hide_offshore_visuals!(hex_for, coord, entry[:hex], active)
              elsif entry[:port] || entry[:dead_end]
                hide_port_visuals!(hex_for, coord, exit, entry, active)
              end
            end
          end
        end

        def port_coord_active?(scenario_ports, coord)
          exits = scenario_ports[coord]
          return false unless exits

          exits.values.any? { |entry| entry[:port] || entry[:dead_end] }
        end

        def port_exit_active?(scenario_ports, coord, exit)
          entry = scenario_ports.dig(coord, exit)
          !!entry && (entry[:port] || entry[:dead_end])
        end

        def port_icon_name(entry)
          return DEAD_END_ICON if entry[:dead_end]

          PORT_ICONS[entry[:port]]
        end

        def port_icon_touches?(loc, edge)
          corner = loc.to_s[/\A(\d)\.5\z/, 1]
          return false unless corner

          c = corner.to_i
          c == edge || (c + 1) % 6 == edge
        end

        def hide_port_visuals!(hex_for, coord, exit, entry, active)
          name = port_icon_name(entry)
          return unless name

          sea_coord = hex_neighbor_coords(coord)[exit]
          back_edge = Engine::Hex.invert(exit)
          sea_hex = hex_for[sea_coord]
          if sea_hex && !active
            sea_hex.tile.icons.each do |icon|
              icon.hidden = true if icon.name == name && port_icon_touches?(icon.loc, back_edge)
            end
            sea_hex.tile.paths.each do |path|
              path.hidden = true if path.terminal && path.edges.any? { |edge| edge.num == back_edge }
            end
          end
          own_hex = hex_for[coord]
          return if active || own_hex.nil? || own_hex.tile.color != :blue

          own_hex.tile.icons.each { |icon| icon.hidden = true if icon.name == name }
        end

        def hide_offshore_visuals!(hex_for, coord, sea_coord, active)
          return if active

          own_hex = hex_for[coord]
          own_hex&.tile&.icons&.each { |icon| icon.hidden = true if icon.name == OFFSHORE_DOCKS_ICON }
          sea_hex = hex_for[sea_coord]
          return unless sea_hex

          sea_hex.tile.icons.each do |icon|
            icon.hidden = true if offshore_port_icon?(icon.name)
          end
        end

        def offshore_port_icon?(name)
          name == OFFSHORE_TERMINAL_ICON || name == PORT_ICONS[:public] ||
            name == PORT_ICONS[:private] || name == DEAD_END_ICON ||
            name.start_with?(OFFSHORE_ARROW_PREFIX)
        end

        def port_visual_icon?(name)
          offshore_port_icon?(name) || name == OFFSHORE_DOCKS_ICON || name.start_with?(FERRY_ICON_PREFIX)
        end

        def full_ferry_links
          @full_ferry_links ||= begin
            links = []
            seen = {}
            G18OE::Map::PORTS.each do |coord, exits|
              exits.each do |exit, entry|
                next unless entry[:ferries]

                entry[:ferries].each do |ferry|
                  other = ferry[:hex]
                  other_exit = ferry[:exit]
                  key = [[coord, exit.to_s], [other, other_exit.to_s]].sort.join('|')
                  next if seen[key]

                  seen[key] = true
                  from_anchor = exit == :offshore ? G18OE::Map::PORTS[coord][:offshore][:hex] : coord
                  to_anchor = other_exit == :offshore ? G18OE::Map::PORTS[other][:offshore][:hex] : other
                  links << { anchors: [from_anchor, to_anchor], ports: [coord, other] }
                end
              end
            end
            links
          end
        end

        def ferry_paths_connect?(path, other)
          return true if !path.junction.nil? && path.junction.equal?(other.junction)
          return true if path.nodes.intersect?(other.nodes)

          path.edges.any? { |edge| other.edges.any? { |other_edge| other_edge.num == edge.num } }
        end

        def ferry_visual_components
          @ferry_visual_components ||= begin
            ferry_hexes = {}
            G18OE::Map::HEXES.each do |color, groups|
              groups.each do |coords, code|
                next unless code.include?(G18OE::Map::FERRY_TRACK_COLOR)

                coords.each do |coord|
                  tile = Engine::Tile.from_code(coord, color, code, preprinted: true)
                  paths = tile.paths.select { |path| path.color == G18OE::Map::FERRY_TRACK_COLOR }
                  ferry_hexes[coord] = paths unless paths.empty?
                end
              end
            end

            nodes = []
            node_index = {}
            ferry_hexes.each do |coord, paths|
              paths.each_with_index do |path, index|
                node_index[[coord, index]] = nodes.size
                nodes << { coord: coord, path: path, index: index }
              end
            end

            adjacency = Array.new(nodes.size) { [] }
            boundary = Array.new(nodes.size) { [] }
            nodes.each_with_index do |node, node_id|
              coord = node[:coord]
              path = node[:path]
              neighbors = hex_neighbor_coords(coord)
              ferry_hexes[coord].each_with_index do |other, other_index|
                next if other.equal?(path)

                next unless ferry_paths_connect?(path, other)

                other_id = node_index[[coord, other_index]]
                adjacency[node_id] << other_id
                adjacency[other_id] << node_id
              end
              path.edges.each do |edge|
                edge_num = edge.num
                neighbor_coord = neighbors[edge_num]
                connected = false
                if neighbor_coord && ferry_hexes[neighbor_coord]
                  inverse = Engine::Hex.invert(edge_num)
                  ferry_hexes[neighbor_coord].each_with_index do |other, other_index|
                    next unless other.edges.any? { |other_edge| other_edge.num == inverse }

                    connected = true
                    other_id = node_index[[neighbor_coord, other_index]]
                    adjacency[node_id] << other_id
                    adjacency[other_id] << node_id
                  end
                end
                boundary[node_id] << neighbor_coord if !connected && neighbor_coord
              end
            end

            links = full_ferry_links
            seen = Array.new(nodes.size, false)
            result = []
            nodes.each_index do |start|
              next if seen[start]

              stack = [start]
              seen[start] = true
              members = []
              until stack.empty?
                current = stack.pop
                members << current
                adjacency[current].each do |other|
                  next if seen[other]

                  seen[other] = true
                  stack << other
                end
              end

              component_nodes = members.map { |member| [nodes[member][:coord], nodes[member][:index]] }
              component_hexes = {}
              component_nodes.each { |coord, _| component_hexes[coord] = true }
              component_boundary = {}
              members.each do |member|
                boundary[member].each do |coord|
                  component_boundary[coord] = true unless component_hexes[coord]
                end
              end
              component_links = links.select do |link|
                link[:anchors].all? { |coord| component_hexes[coord] || component_boundary[coord] }
              end
              result << { nodes: component_nodes, hexes: component_hexes, links: component_links }
            end
            result
          end
        end

        def mark_hidden_ferries!(hex_for, present)
          ferry_visual_components.each do |component|
            next if component[:links].any? { |link| present[link[:ports][0]] && present[link[:ports][1]] }

            component[:nodes].each do |coord, index|
              hex = hex_for[coord]
              next unless hex

              path = hex.tile.paths.select { |p| p.color == G18OE::Map::FERRY_TRACK_COLOR }[index]
              path.hidden = true if path
            end
            component[:hexes].each_key do |coord|
              hex = hex_for[coord]
              next unless hex

              hex.tile.icons.each do |icon|
                icon.hidden = true if icon.name.start_with?(FERRY_ICON_PREFIX)
              end
            end
          end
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
          home = self.class::RELOCATED_REGIONALS[corporation[:sym]]
          home ? corporation.merge(coordinates: home) : corporation
        end
      end
    end
  end
end
