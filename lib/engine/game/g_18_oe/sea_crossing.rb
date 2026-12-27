# frozen_string_literal: true

module Engine
  module Game
    module G18OE
      FerryLeg = Struct.new(:units, :nodes, :sea) do
        def areas
          nil
        end
      end

      class SeaCrossing
        attr_reader :kind, :from, :to, :nodes, :units, :hexes

        def initialize(kind:, from:, to:, nodes:, units:, hexes:, game:)
          @kind = kind
          @from = from
          @to = to
          @nodes = nodes
          @units = units
          @hexes = hexes
          @game = game
        end

        def areas
          return if @kind == :ferry

          @areas ||= @game.sea_crossing_areas(@from, @to, @units)
        end

        def sea_hex?(hex)
          !!@game.sea_zone(hex.id)
        end

        def sea
          return unless @kind == :ferry

          @hexes.filter_map { |hex| @game.sea_zone(hex.id) }.map { |zone| @game.sea(zone) }.first
        end

        def channel_passage_cost
          @game.sea_channel_passage_cost
        end

        def id
          [@kind.to_s, @from[0], @from[1].to_s, @to[0], @to[1].to_s]
        end

        def path?
          false
        end

        def ferry_paths
          return [] unless @kind == :ferry

          from_hex, to_hex = @hexes
          paths = []
          seen = {}
          stack = from_hex.tile.paths.select { |path| @game.ferry_track?(path) }
          until stack.empty?
            path = stack.pop
            next if seen[path]

            seen[path] = true
            paths << path
            next if path.hex == to_hex

            path.exits.each do |exit|
              neighbor = path.hex.all_neighbors[exit]
              next unless neighbor

              other_exit = path.hex.invert(exit)
              neighbor.tile.paths.each do |other|
                next unless @game.ferry_track?(other)
                next unless other.exits.include?(other_exit)

                stack << other
              end
            end
          end
          paths
        end

        def chain
          { nodes: @nodes, paths: [], hexes: [], id: id, crossing: self }
        end
      end
    end
  end
end
