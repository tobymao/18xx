# frozen_string_literal: true

require_relative 'base'
require_relative '../route'
require_relative '../action/run_routes'

module Engine
  module Step
    class Route < Base
      ACTIONS = %w[run_routes].freeze

      def actions(entity)
        return [] unless entity == current_entity
        return [] if !entity.operator? || @game.route_trains(entity).empty? || !@game.can_run_route?(entity)

        ACTIONS
      end

      def description
        'Run Routes'
      end

      def help
        return super unless current_entity.receivership?

        "#{current_entity.name} is in receivership (it has no president). Most of its "\
          'actions are automated, but it must have a player manually run its trains. '\
          "Please enter the best route you see for #{current_entity.name}."
      end

      def process_run_routes(action)
        entity = action.entity
        @round.routes = action.routes
        @round.extra_revenue = action.extra_revenue
        trains = {}
        abilities = []

        @round.routes.each do |route|
          train = route.train
          raise GameError, "Cannot run another corporation's train. refresh" if train.owner && @game.train_owner(train) != entity
          raise GameError, 'Cannot run train twice' if trains[train]
          raise GameError, 'Cannot run train that operated' if train.operated

          trains[train] = true
          revenue = @game.format_revenue_currency(route.revenue)
          @log << "#{entity.name} runs a #{train.name} train for #{revenue}: #{route.revenue_str}"
          abilities.concat(route.abilities) if route.abilities
        end
        log_extra_revenue(entity, action.extra_revenue)
        pass!

        abilities.uniq.each { |type| @game.abilities(action.entity, type, time: 'route')&.use! }
      end

      def run_and_pay_actions(entity, program)
        return unless actions(entity).include?('run_routes')

        routes = rebuild_last_run(entity)
        return [disable_run_and_pay(program, 'the previous run is no longer valid')] unless valid_routes?(routes)

        extra_revenue = @game.extra_revenue(entity, routes)
        revenue = @game.routes_revenue(routes) + extra_revenue
        return [disable_run_and_pay(program, 'the previous run now earns less')] if revenue < entity.last_operating_info.revenue

        [Action::RunRoutes.new(
          entity,
          routes: routes,
          extra_revenue: extra_revenue,
          subsidy: @game.routes_subsidy(routes),
        )]
      end

      def rebuild_last_run(entity)
        operating_info = entity.last_operating_info
        routes = []
        entity.last_run_trains.each do |train|
          routes << Engine::Route.new(
            @game,
            @game.phase,
            train,
            connection_hexes: operating_info.routes[train],
            routes: routes,
            halts: operating_info.halts[train],
            nodes: operating_info.nodes[train],
          )
        end
        routes
      end

      def valid_routes?(routes)
        return false if routes.any? { |route| route.connection_data.empty? }

        routes.each(&:revenue)
        true
      rescue GameError
        false
      end

      def log_extra_revenue(entity, extra_revenue)
        return unless extra_revenue&.nonzero?

        revenue_str = @game.format_revenue_currency(extra_revenue)
        @log << "#{entity.name} receives #{revenue_str} additional revenue"
      end

      def conversion?
        false
      end

      def available_hex(entity, hex)
        @game.graph_for_entity(entity).reachable_hexes(entity)[hex]
      end

      def round_state
        {
          routes: [],
        }
      end
    end
  end
end
