# frozen_string_literal: true

require_relative '../../graph'

module Engine
  module Game
    module G1860
      class Graph < Engine::Graph
        def walk_token(node, links: false, corporation: nil, **opts, &block)
          return super unless links
          return if node.halt?

          tokened_out = tokened_out_cities(corporation) - [node]

          node.walk(**opts) do |path, visited_paths, visited|
            next :abort if tokened_out.count { |city| visited[city] } > 1
            next if ends_at_halt?(path, visited)

            yield path, visited_paths, visited
          end
        end

        private

        def tokened_out_cities(corporation)
          cities = @game.hexes.flat_map { |hex| hex.tile.cities }
          cities.select { |city| @game.custom_blocks?(city, corporation) }
        end

        def ends_at_halt?(path, visited)
          nodes = path.nodes
          index = 0
          index += 1 while index < nodes.size && visited[nodes[index]]
          index < nodes.size && nodes[index].halt?
        end
      end
    end
  end
end
