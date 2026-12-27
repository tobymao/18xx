# frozen_string_literal: true

require_relative '../../graph'
require_relative 'graph/sea_connectivity'
require_relative 'graph/sea_link_walk'

module Engine
  module Game
    module G18OE
      class Graph < Engine::Graph
        include SeaLinkWalk

        def initialize(game, **opts)
          @sea_connectivityes = {}
          @corporation_ports = nil
          @usable_port_hexes = {}
          super
        end

        def clear
          super
          @routes.clear
          @sea_connectivityes.clear
          @corporation_ports = nil
          @usable_port_hexes.clear
        end

        def usable_port_hexes(corporation)
          @usable_port_hexes[corporation] ||= begin
            reachable = reachable_hexes(corporation)
            hexes = {}
            @game.ports.each do |hex_id, exits|
              hex = @game.hex_by_id(hex_id)
              next unless hex
              next unless reachable[hex]

              anchors = {}
              hex.tile.nodes.each do |node|
                @game.usable_ports(node, corporation).each { |anchor| anchors[anchor] = true }
              end
              exits.each do |exit, entry|
                next if entry[:dead_end] || !entry[:port] || !anchors[[hex_id, exit]]

                marker = @game.port_marker_hex(hex_id, exit)
                hexes[marker] = true if marker
              end
            end
            hexes
          end
        end

        def sea_connectivity(corporation)
          @sea_connectivityes[corporation] ||= SeaConnectivity.new(@game, corporation)
        end

        def extra_root_hexes(corporation)
          super.merge(sea_connectivity(corporation).landings) { |_, first, second| first.merge(second) }
        end

        def extra_root_nodes(corporation)
          super.merge(sea_connectivity(corporation).landing_nodes.to_h { |node| [node, true] })
        end

        def compute(corporation, **opts, &block)
          result = super
          reachable = @reachable_hexes[corporation]
          return result if opts[:one_token] || !reachable

          network = sea_connectivity(corporation)
          network.landing_stops.each { |node| reachable[node.hex] = true }
          network.landing_paths.each { |path| @connected_paths[corporation][path] = true }
          result
        end

        def walk_token(node, skip_paths:, corporation:, links: false, **, &block)
          ports = links && corporation ? corporation_ports(corporation) : []
          return walk_track(node, skip_paths: skip_paths, corporation: corporation, **, &block) if ports.empty?

          walk_with_sea_links(node, ports, skip_paths: skip_paths, corporation: corporation, **, &block)
        end

        def sea_route_available?(corporation)
          sea_connectivity(corporation).token_cities.any? do |city|
            other_stop = false
            walk_token(city, skip_paths: @game.graph_skip_paths(corporation), corporation: corporation,
                             links: true) do |path, _, _|
              other_stop ||= path.nodes.any? { |node| node != city }
              :abort if other_stop
            end
            other_stop
          end
        end

        def can_token?(corporation, **opts)
          super || !landing_tokenable_cities(corporation).empty?
        end

        def tokenable_cities(corporation)
          (super + landing_tokenable_cities(corporation)).uniq
        end

        private

        def walk_track(node, skip_paths:, corporation:, **opts, &block)
          lille = @game.lille_city
          if !lille || (@game.can_pass_through_lille_by_land?(corporation) && @game.can_use_lille_ferry?(corporation))
            return node.walk(skip_paths: skip_paths, corporation: corporation, **opts, &block)
          end

          walker = proc do |path, visited_paths, visited|
            result = yield(path, visited_paths, visited)
            next result unless path.nodes.include?(lille)

            if result != :abort && !visited[lille]
              closed = lille.paths.reject { |exit| @game.can_continue_through_lille?(path, exit, corporation) }
              ferry_arrival = @game.wcf_path?(path)
              lille.walk(**opts.merge(visited: ferry_arrival ? visited : visited.dup,
                                      visited_paths: ferry_arrival ? visited_paths : visited_paths.dup,
                                      corporation: corporation,
                                      skip_paths: (skip_paths || {}).merge(closed.to_h { |exit| [exit, true] }),
                                      counter: Hash.new(0)), &walker)
            end
            :abort
          end
          node.walk(skip_paths: skip_paths, corporation: corporation, **opts.merge(pruner: nil), &walker)
        end

        def landing_tokenable_cities(corporation)
          sea_connectivity(corporation).landing_nodes.select do |node|
            node.city? && node.tokenable?(corporation, free: true)
          end
        end
      end
    end
  end
end
