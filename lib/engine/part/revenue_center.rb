# frozen_string_literal: true

require_relative 'node'

module Engine
  module Part
    class RevenueCenter < Node
      attr_accessor :groups, :revenue
      attr_reader :hide, :revenue_to_render, :visit_cost, :route, :loc, :rows

      PHASES = %i[yellow green brown gray diesel].freeze

      def initialize(revenue, **opts)
        super()
        @revenue = parse_revenue(revenue, opts[:format])
        @groups = (opts[:groups] || '').split('|')
        @hide = opts[:hide]
        @visit_cost = (opts[:visit_cost] || 1).to_i
        @loc = opts[:loc]
        @rows = (opts[:rows] || 1).to_i
        @route = (opts[:route] || :mandatory).to_sym
        @routable = [true, '1', 'true'].include?(opts[:routable])
        @revisitable = opts[:revisitable] || false
      end

      def routable?
        @routable
      end

      def revisitable?
        @revisitable
      end

      # number, or something like "yellow_30|green_40|brown_50|gray_70|diesel_90"
      def parse_revenue(revenue, format = nil)
        @revenue =
          if revenue.include?('|')
            # rubocop:disable Style/MapToHash
            rev = revenue
              .split('|')
              .map { |s| s.split('_') }
              .to_h { |c, r| [c.to_sym, r.to_i] }
            # rubocop:enable Style/MapToHash
            @revenue_to_render = rev
            @revenue_to_render =
              if format
                rev.transform_values { |r| format % r }
              else
                rev
              end
            rev
          else
            @revenue_to_render =
              if format
                format % revenue.to_i
              else
                revenue.to_i
              end
            self.class::PHASES.to_h { |phase| [phase, revenue.to_i] }
          end
        tile&.revenue_changed
        @revenue
      end

      def max_revenue
        @revenue.values.max
      end

      def route_revenue(phase, train)
        revenue_multiplier(train) * route_base_revenue(phase, train)
      end

      def route_base_revenue(phase, train)
        return (@revenue[:diesel]) if train.name.upcase == 'D' && @revenue[:diesel]

        # use the latest phase with revenue
        tiles = phase.tiles
        index = tiles.size - 1
        while index >= 0
          revenue = @revenue[tiles[index]]
          return revenue if revenue

          index -= 1
        end
        0
      end

      def revenue_multiplier(train)
        distance = train.distance
        base_multiplier = train.multiplier || 1

        return base_multiplier if distance.is_a?(Numeric)

        row = distance.index do |h|
          h['nodes'].include?(type)
        end
        return base_multiplier unless row

        distance[row].fetch('multiplier', base_multiplier)
      end

      def uniq_revenues
        @uniq_revenues ||= revenue.values.uniq
      end
    end
  end
end
