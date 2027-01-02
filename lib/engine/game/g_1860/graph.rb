# frozen_string_literal: true

require_relative '../../graph'

module Engine
  module Game
    module G1860
      class Graph < Engine::Graph
        def walk_token(node, links: false, corporation: nil, **opts, &block)
          return super unless links
          return if node.halt?

          tokened_out = @game.tokened_out_cities(corporation)
          re_enter_hexes = @game.option_re_enter_hexes?

          node.walk(**opts) do |path, visited_paths, visited|
            next :abort if bypasses_two_cities?(node, visited, tokened_out)
            next :abort if !re_enter_hexes && re_enters_hex?(visited_paths.keys)
            next if ends_at_halt?(path, visited)

            yield path, visited_paths, visited
          end
        end

        private

        def bypasses_two_cities?(start, visited, tokened_out)
          bypassed = 0
          nodes = visited.keys
          index = 0
          while index < nodes.size
            node = nodes[index]
            bypassed += 1 if node != start && tokened_out[node]
            index += 1
          end
          bypassed > 1
        end

        def re_enters_hex?(paths)
          hex = paths[-1].hex
          index = paths.size - 2
          index -= 1 while index >= 0 && paths[index].hex == hex
          index -= 1 while index >= 0 && paths[index].hex != hex
          index >= 0
        end

        def ends_at_halt?(path, visited)
          last = path.nodes.find { |node| !visited[node] }
          last ? last.halt? : false
        end
      end
    end
  end
end
