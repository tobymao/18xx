# frozen_string_literal: true

require_relative 'base'
require_relative '../route'

module Engine
  module Action
    class RunRoutes < Base
      attr_reader :routes, :extra_revenue, :subsidy, :extra_revenue_parts

      REQUIRED_ARGS = %i[routes].freeze

      def initialize(entity, routes:, extra_revenue: 0, subsidy: 0, extra_revenue_parts: nil)
        super(entity)
        @routes = routes
        @extra_revenue = extra_revenue
        @subsidy = subsidy
        @extra_revenue_parts = extra_revenue_parts
      end

      def self.h_to_args(h, game)
        routes = []

        h['routes'].each do |route|
          opts = {
            connection_hexes: route['connections'],
            hexes: route['hexes']&.map { |id| game.hex_by_id(id) },
            revenue: route['revenue'],
            revenue_str: route['revenue_str'],
            subsidy: route['subsidy'],
            halts: route['halts'],
            abilities: route['abilities'],
            nodes: route['nodes'],
          }.select { |_, v| v }

          routes << Route.new(
            game,
            game.phase,
            game.train_by_id(route['train']),
            routes: routes,
            **opts,
          )
        end

        {
          routes: routes,
          extra_revenue: h['extra_revenue'],
          subsidy: h['subsidy'],
          extra_revenue_parts: h['extra_revenue_parts'],
        }
      end

      def args_to_h
        routes = @routes.map do |route|
          {
            'train' => route.train.id,
            'connections' => route.connection_hexes,
            'hexes' => route.hexes.map(&:id),
            'revenue' => route.revenue,
            'revenue_str' => route.revenue_str,
            'subsidy' => route.subsidy,
            'halts' => route.halts,
            'abilities' => route.abilities,
            'nodes' => route.node_signatures,
          }.select { |_, v| v }
        end

        {
          'routes' => routes,
          'extra_revenue' => extra_revenue,
          'subsidy' => subsidy,
          'extra_revenue_parts' => extra_revenue_parts,
        }
      end
    end
  end
end
