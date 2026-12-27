# frozen_string_literal: true

module Engine
  module Game
    module VirtualHexes
      def hex_neighbor(hex, edge)
        return hex.neighbors[edge] if hex.neighbors[edge] || @virtual_hexes.include?(hex)

        neighbor = super
        neighbor unless @virtual_hexes.include?(neighbor)
      end

      private

      def init_hexes(companies, corporations)
        hexes = super
        @virtual_hexes = self.class::VIRTUAL_HEXES.map do |id, config|
          raise GameError, "Duplicate hex #{id}" if hexes.any? { |hex| hex.id == id }

          tile = Tile.from_code(id, :gray, config.fetch(:tile),
                                preprinted: true, revisitable_nodes: self.class::REVISITABLE_NODES)
          hex = Hex.new(id, layout: layout, axes: axes, tile: tile, location_name: location_name(id), empty: true)
          hex.ignore_for_axes = true
          hex
        end
        hexes + @virtual_hexes
      end

      def connect_hexes
        super(@hexes - @virtual_hexes)
        @virtual_hexes.each do |hex|
          self.class::VIRTUAL_HEXES.fetch(hex.id).fetch(:neighbors).each do |edge, id|
            neighbor = hex_by_id(id)
            raise GameError, "Invalid connection #{hex.id}:#{edge}" if !neighbor || !hex.tile.exits.include?(edge)

            hex.connect_edge(edge, neighbor)
          end
        end
      end
    end
  end
end
