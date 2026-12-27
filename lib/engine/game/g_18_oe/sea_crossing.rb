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

          @ferry_paths ||= begin
            from_hex, to_hex = @hexes
            path = from_hex.tile.paths.find { |p| @game.ferry_track?(p) }
            previous = nil
            paths = []
            until path.nil?
              paths << path
              break if path.hex == to_hex

              current = path
              path = current.exits.filter_map do |exit|
                neighbor = current.hex.all_neighbors[exit]
                next unless neighbor

                neighbor.tile.paths.find do |other|
                  other != previous && @game.ferry_track?(other) &&
                    other.exits.include?(current.hex.invert(exit))
                end
              end.first
              previous = current
            end
            [@from, @to].each do |id, exit|
              next unless exit.is_a?(Integer)

              paths.concat(@game.hex_by_id(id).paths[exit])
            end
            paths
          end
        end

        def chain
          { nodes: @nodes, paths: [], hexes: [], id: id, crossing: self }
        end
      end
    end
  end
end
