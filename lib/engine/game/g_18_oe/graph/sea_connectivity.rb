# frozen_string_literal: true

module Engine
  module Game
    module G18OE
      class SeaConnectivity
        SEA_ZONE_WATER_DISTANCE = 2

        attr_reader :anchors

        def initialize(game, corporation)
          @game = game
          @corporation = corporation
          track_cities = game.hexes.flat_map { |hex| hex.tile.cities }.select { |city| game.city_tokened_by?(city, corporation) }
          @token_cities = track_cities - game.pass_through_cities(corporation)
          @token_hex_ids = @token_cities.map { |city| city.hex.id }.uniq
          @track_hex_ids = track_cities.map { |city| city.hex.id }.uniq
          @parent = {}
          @island_ids = {}
          @lille = game.lille_city
          build_islands!
          @track_islands = track_cities.flat_map { |city| city.paths.map { |path| island_of(path) } }.compact
          build_anchors!
          build_edges!
          starts = start_nodes
          @costs = reduced_seas.empty? ? shortest_costs(starts) : reduced_costs(starts)
          @reachable_anchors = reachable_nodes(starts)
        end

        def usable?(hex_id, exit)
          data = @anchors[[hex_id, exit]]
          return false unless data
          return true unless data[:port]

          @game.port_usable?(hex_id, exit, @corporation)
        end

        def ferry_links(hex_id, exit)
          @game.ferry_links(hex_id, exit)
        end

        def island_of(path)
          @island_ids[path]
        end

        def anchor_island_ids(hex_id, exit)
          hex = @game.hex_by_id(hex_id)
          paths = if exit == :offshore
                    hex.tile.cities.reject { |city| city.blocks?(@corporation) }.flat_map(&:paths)
                  else
                    hex.paths[exit] || []
                  end
          paths.map { |path| island_of(path) }.compact.uniq
        end

        def hex_cost(hex)
          return 0 if @token_hex_ids.include?(hex.id)

          cheapest(island_costs(hex.tile.paths + neighbor_paths(hex, hex.neighbors.keys)))
        end

        def anchor_costs(hex)
          @anchors.each_with_object({}) do |((hex_id, exit), data), costs|
            next if hex_id != hex.id || !data[:port] || !usable?(hex_id, exit)

            costs[exit] = @costs[[hex_id, exit]] if @costs.key?([hex_id, exit])
          end
        end

        def tile_cost(hex, tile)
          return 0 if @track_hex_ids.include?(hex.id)

          paths = hex.tile.paths + neighbor_paths(hex, tile.exits)
          return 0 if paths.any? { |path| @track_islands.include?(island_of(path)) }

          anchors = @anchors.keys.select { |hex_id, exit| hex_id == hex.id && (exit == :offshore || tile.exits.include?(exit)) }
          cheapest(island_costs(paths) + anchors.map { |key| @costs[key] })
        end

        def city_cost(city)
          return 0 if @token_cities.include?(city)

          offshore = @costs[[city.hex.id, :offshore]] if @anchors.key?([city.hex.id, :offshore])
          cheapest(island_costs(city.paths) + [offshore])
        end

        def landings
          landing_anchors.each_with_object({}) do |(hex_id, exit), result|
            hex = @game.hex_by_id(hex_id)
            edges = exit == :offshore ? hex.neighbors.keys : [exit]
            edges.each { |edge| (result[hex] ||= {})[edge] = true }
          end
        end

        def landing_nodes
          landing_anchors.flat_map { |hex_id, exit| anchor_nodes(hex_id, exit) }.reject { |node| node.blocks?(@corporation) }.uniq
        end

        def landing_offboards
          landing_anchors.flat_map { |hex_id, exit| anchor_nodes(hex_id, exit) }.select(&:offboard?).uniq
        end

        def anchor_nodes(hex_id, exit)
          hex = @game.hex_by_id(hex_id)
          exit == :offshore ? hex.tile.cities : (hex.paths[exit] || []).flat_map(&:nodes)
        end

        private

        def landing_anchors
          @anchors.keys.select do |hex_id, exit|
            @anchors[[hex_id, exit]][:port] && usable?(hex_id, exit) && @reachable_anchors.key?([hex_id, exit])
          end
        end

        def neighbor_paths(hex, edges)
          edges.flat_map do |edge|
            neighbor = hex.neighbors[edge]
            neighbor ? neighbor.paths[hex.invert(edge)] || [] : []
          end
        end

        def island_costs(paths)
          paths.map { |path| island_of(path) }.compact.uniq.map { |id| @costs[id] }
        end

        def cheapest(costs)
          costs.compact.min
        end

        def build_edges!
          @edges = Hash.new { |hash, key| hash[key] = [] }
          @anchors.each do |(hex_id, exit), data|
            key = [hex_id, exit]
            anchor_island_ids(hex_id, exit).each { |id| link!(key, id, 0) }
            ferry_links(hex_id, exit).each do |other, distance|
              link!(key, other, distance, ferry_sea(key, other)) if @anchors.key?(other)
            end
            zone = data[:port] && usable?(hex_id, exit) && @game.port_sea_zone(hex_id, exit)
            next unless zone

            extra = (data[:sea_zones] || 1) - 1
            @edges[key] << [zone, SEA_ZONE_WATER_DISTANCE * (1 + extra), @game.sea(zone)]
            @edges[zone] << [key, SEA_ZONE_WATER_DISTANCE * extra]
          end
          @game.sea_zone_neighbors.each do |zone, others|
            others.each { |other| @edges[zone] << [other, SEA_ZONE_WATER_DISTANCE, @game.sea(other)] }
          end
          link_lille_ferry!
        end

        def link_lille_ferry!
          lille = @lille
          return unless lille
          return unless lille.blocks?(@corporation)

          ferry_paths, land_paths = lille.paths.partition { |path| @game.wcf_path?(path) }
          ferry_paths.each do |ferry_path|
            from = island_of(ferry_path)
            next unless from

            land_paths.each do |land_path|
              next unless @game.can_continue_through_lille?(ferry_path, land_path, @corporation)

              to = island_of(land_path)
              next unless to

              @edges[from] << [to, 0, nil, false, true]
              @edges[to] << [from, 0, nil, false, true]
            end
          end
        end

        def link!(first, second, weight, ferry_sea = nil)
          @edges[first] << [second, weight, ferry_sea, true]
          @edges[second] << [first, weight, ferry_sea, true]
        end

        def ferry_sea(first, second)
          zone = [first, second].map { |hex_id, exit| @game.port_sea_zone(hex_id, exit) }.compact.first
          zone && @game.sea(zone)
        end

        def reduced_seas
          @reduced_seas ||= @game.port_authorities(@corporation)
        end

        def reduced_costs(starts)
          reduction = @game.port_authority_reduction
          initial_allowances = Array.new(reduced_seas.size, reduction)
          best = { initial_allowances => starts.to_h { |node| [node, 0] } }
          settled = Hash.new { |hash, allowances| hash[allowances] = {} }
          loop do
            allowances = nil
            node = nil
            lowest = nil
            best.each do |available, costs|
              costs.each do |key, cost|
                next if settled[available][key] || (lowest && cost >= lowest)

                allowances = available
                node = key
                lowest = cost
              end
            end
            break unless node

            settled[allowances][node] = true
            @edges[node].each do |other, weight, sea, ferry|
              sea_index = reduced_seas.index(sea)
              available = sea_index ? allowances[sea_index] : 0
              steps = if available.zero?
                        [[weight, 0]]
                      elsif ferry
                        (0..[available, weight].min).map { |spent| [weight - spent, spent] }
                      else
                        [[weight, 0], [0, 1]]
                      end
              steps.each do |step_weight, spent|
                remaining = allowances
                if spent.positive?
                  remaining = allowances.dup
                  remaining[sea_index] -= spent
                end
                candidate = lowest + step_weight
                costs = (best[remaining] ||= {})
                known = costs[other]
                costs[other] = candidate if !settled[remaining][other] && (known.nil? || candidate < known)
              end
            end
          end
          best.values.each_with_object({}) do |costs, result|
            costs.each { |key, cost| result[key] = cost if !result.key?(key) || cost < result[key] }
          end
        end

        def start_nodes
          starts = @token_cities.flat_map { |city| city.paths.map { |path| island_of(path) } }.compact
          @token_cities.each do |city|
            hex_id = city.hex.id
            starts << [hex_id, :offshore] if @anchors.key?([hex_id, :offshore])
            city.paths.flat_map(&:exits).uniq.each { |exit| starts << [hex_id, exit] if @anchors.key?([hex_id, exit]) }
          end
          starts.uniq
        end

        def shortest_costs(starts)
          costs = starts.to_h { |node| [node, 0] }
          settled = {}
          while (node = costs.keys.reject { |key| settled[key] }.min_by { |key| costs[key] })
            settled[node] = true
            @edges[node].each do |other, weight|
              candidate = costs[node] + weight
              costs[other] = candidate if !settled[other] && (!costs.key?(other) || candidate < costs[other])
            end
          end
          costs
        end

        def reachable_nodes(starts)
          seen = starts.to_h { |node| [node, true] }
          queue = starts.dup
          index = 0
          while index < queue.size
            node = queue[index]
            index += 1
            @edges[node].each do |other, _weight, _sea, _ferry, lille|
              next if lille || seen[other]

              seen[other] = true
              queue << other
            end
          end
          seen
        end

        def build_islands!
          land_paths = @game.hexes.flat_map do |hex|
            hex.tile.paths.reject { |path| path.terminal? || (@game.sea_zone(hex.id) && path.nodes.empty?) }
          end
          land_paths.each { |path| @parent[path] = path }
          land_paths.each do |path|
            adjacent_paths(path).each { |other| union(path, other) if @parent.key?(other) }
          end
          ids = {}
          land_paths.each { |path| @island_ids[path] = (ids[find(path)] ||= ids.size) }
        end

        def adjacent_paths(path)
          adjacent = path.junction ? path.junction.paths.dup : []
          hex = path.hex
          path.exits.each do |edge|
            next unless (neighbor = hex.neighbors[edge])

            adjacent.concat(neighbor.paths[hex.invert(edge)])
          end
          path.nodes.each do |node|
            next if node.blocks?(@corporation)

            adjacent.concat(node_exits(node, path))
          end
          adjacent
        end

        def node_exits(node, path)
          return node.paths unless node == @lille

          node.paths.select { |other| @game.can_continue_through_lille?(path, other, @corporation) }
        end

        def build_anchors!
          @anchors = {}
          @game.ports.each do |hex_id, exits|
            next unless @game.hex_by_id(hex_id)

            exits.each do |exit, data|
              next if data[:dead_end]

              @anchors[[hex_id, exit]] = data
            end
          end
        end

        def find(path)
          while (parent = @parent[path]) != path
            @parent[path] = @parent[parent]
            path = parent
          end
          path
        end

        def union(first, second)
          root_first = find(first)
          root_second = find(second)
          @parent[root_second] = root_first unless root_first == root_second
        end
      end
    end
  end
end
