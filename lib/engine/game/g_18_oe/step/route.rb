# frozen_string_literal: true

require_relative '../../../action/run_routes'
require_relative '../../../step/route'
require_relative 'skip_auto_action'

module Engine
  module Game
    module G18OE
      module Step
        class Route < Engine::Step::Route
          include SkipAutoAction

          ORIENT_EXPRESS_HELP = '2+2, 3 and 4 trains may be combined into one train to make an Orient Express run. '\
                                'A combined train must run an Orient Express route; use Undo to cancel a combination.'
          SEA_HELP = 'Click a city or town across the sea to add a crossing; each sea zone and ferry distance counts '\
                     "against the train's city limit, less 1 per port token on the route (2 from Phase 7)."
          POOL_HELP = " Port authorities and Minor H reduce the railroad's total, shared by its trains; "\
                      'the trains earning most use it first.'

          ADD_ON_CHOICE_SEPARATOR = ':'

          def actions(entity)
            return [] if @game.repeat_last_revenue?(entity)
            return [] unless entity == current_entity
            return %w[run_routes] if @game.national?(entity)
            return [] if !entity.operator? || @game.route_trains(entity).empty?
            return %w[skip] if !@game.loading && !@game.can_run_route?(entity)

            actions = ACTIONS
            actions += %w[double_head_trains] if combining_offered?(entity)
            actions += %w[choose] if @game.train_add_ons(entity).any? { |type| !add_on_choices(entity, type).empty? }
            actions += %w[skip] if @game.loading
            actions
          end

          def auto_actions(entity)
            return super unless @game.national?(entity)

            revenue = @game.national_revenue(entity)
            [Engine::Action::RunRoutes.new(entity, routes: [], extra_revenue: revenue.total,
                                                   extra_revenue_parts: revenue.parts)]
          end

          def combining_offered?(entity)
            return false if @game.double_head_candidates(entity).size < 2

            @game.loading || @game.orient_express_reachable?(entity)
          end

          def choice_name
            'Attach to a train'
          end

          def choices
            @game.train_add_ons(current_entity).flat_map do |type|
              name = @game.train_add_on_name(type)
              add_on_choices(current_entity, type).map do |train|
                ["#{type}#{ADD_ON_CHOICE_SEPARATOR}#{train.id}", "Attach #{name} to #{train.name} train"]
              end
            end.to_h
          end

          def add_on_choices(entity, type)
            current = @game.add_on_train(type)
            @game.route_trains(entity).reject { |train| train.operated || train == current }
          end

          def process_choose(action)
            entity = action.entity
            type_key, train_id = action.choice.split(ADD_ON_CHOICE_SEPARATOR, 2)
            type = @game.train_add_ons(entity).find { |t| t.to_s == type_key }
            raise GameError, 'Cannot attach that' unless type

            name = @game.train_add_on_name(type)
            train = add_on_choices(entity, type).find { |t| t.id == train_id }
            raise GameError, "Cannot attach the #{name} to that train" unless train

            @log << "#{entity.name} attaches the #{name} to the #{train.name} train"
            attach_add_on!(train, type)
          end

          def log_skip(entity)
            return if @game.repeat_last_revenue?(entity)

            super
          end

          def log_extra_revenue(entity, extra_revenue)
            return if @game.national?(entity)

            super
          end

          def help
            base_help = super
            extra = []
            extra << ORIENT_EXPRESS_HELP if current_entity.type == :major && @game.non_permanent_trains?
            extra << sea_help if @game.sea_connectivityable?(current_entity)
            return base_help if extra.empty?

            Array(base_help).reject(&:empty?) + extra
          end

          def sea_help
            pool = !@game.port_authorities(current_entity).empty? || @game.minor_h_reduction?(current_entity)
            pool ? SEA_HELP + POOL_HELP : SEA_HELP
          end

          def round_state
            super.merge(combined_trains: {}, orient_express_revenue: nil, add_on_trains: {})
          end

          def double_head_trains_title
            'Combine trains'
          end

          def double_head_trains_description
            'Combine two or more non-permanent trains (levels 2, 3 and 4) into one train to make an Orient Express run. '\
              'A combined train must run an Orient Express route. Use Undo to cancel a combination.'
          end

          def setup
            super
            detach_add_ons!
            @round.combined_trains = {}
            @round.orient_express_revenue = nil
            @round.add_on_trains = {}
          end

          def process_run_routes(action)
            log_national_revenue(action) if @game.national?(action.entity)
            @game.check_sea_pool_coverage!(action.routes)
            super
            @round.orient_express_revenue = @game.orient_express_train_revenue(@round.routes)
            detach_add_ons!
            @round.add_on_trains = {}
            remove_combined_trains!
          end

          def process_double_head_trains(action)
            corporation = action.entity
            trains = action.trains
            candidates = @game.double_head_candidates(corporation)

            raise GameError, 'Cannot combine fewer than 2 trains' if trains.size < 2
            raise GameError, 'Cannot combine the same train twice' if trains.uniq.size != trains.size

            trains.each do |train|
              raise GameError, "Cannot combine train #{train.id}" unless candidates.include?(train)
            end

            carried = @round.add_on_trains.keys.select { |type| trains.include?(@round.add_on_trains[type]) }
            carried.each do |type|
              previous = @round.add_on_trains.delete(type)
              refresh_add_on_train!(previous)
            end

            trains.each { |train| train.operated = true }

            train = combined_train!(trains)
            train.owner = corporation
            corporation.trains << train
            @round.combined_trains[train] = trains
            carried.each { |type| attach_add_on!(train, type) }

            @log << "#{corporation.name} combines #{trains.map(&:name).sort.join(', ')} into "\
                    "#{an(train.distance[1]['pay'])} #{train.name} train for the Orient Express"
          end

          def an(number)
            case number
            when 8, 11, 18
              'an'
            else
              'a'
            end
          end

          private

          def log_national_revenue(action)
            entity = action.entity
            parts = action.extra_revenue_parts
            cities = parts['cities']
            towns = parts['towns']
            revenue = @game.national_revenue(entity)
            city_capacity = revenue.city_capacity
            town_capacity = revenue.town_capacity
            filler_cities = city_capacity - cities['linked'] - cities['unlinked']
            filler_towns = town_capacity - towns['linked'] - towns['unlinked']
            @log << "#{entity.name} runs as a national (capacity #{city_capacity} cities, "\
                    "#{revenue.doubled_capacity} doubled, #{town_capacity} towns): "\
                    "cities #{@game.format_currency(cities['revenue'])} (#{cities['linked']} linked, "\
                    "#{cities['unlinked']} unlinked, #{filler_cities} at "\
                    "#{@game.format_currency(@game.national_filler_city_revenue)}), "\
                    "towns #{@game.format_currency(towns['revenue'])} (#{towns['linked']} linked, "\
                    "#{towns['unlinked']} unlinked, #{filler_towns} at "\
                    "#{@game.format_currency(@game.national_filler_town_revenue)}), "\
                    "Pullman #{@game.format_currency(parts['pullman'])}"
          end

          def attach_add_on!(train, type)
            save_original_train!(train)
            previous = @round.add_on_trains[type]
            @round.add_on_trains[type] = train
            refresh_add_on_train!(previous) if previous && previous != train
            refresh_add_on_train!(train)
          end

          def save_original_train!(train)
            @attached_originals ||= {}
            @attached_originals[train] ||= { name: train.name, distance: train.distance }
          end

          def refresh_add_on_train!(train)
            original = (@attached_originals ||= {})[train]
            return unless original

            types = @round.add_on_trains.keys.select { |type| @round.add_on_trains[type] == train }
            if types.empty?
              train.name = original[:name]
              train.distance = original[:distance]
              @attached_originals.delete(train)
              return
            end

            name = original[:name]
            distance = original[:distance]
            if types.include?(:one_plus_one_marker)
              name = one_plus_one_train_name(name)
              distance = one_plus_one_distance(distance)
            end
            name = "#{name}#{@game.pullman_suffix}" if types.include?(:pullman)
            train.name = name
            train.distance = distance
          end

          def detach_add_ons!
            (@attached_originals || {}).each do |train, original|
              train.name = original[:name]
              train.distance = original[:distance]
            end
            @attached_originals = {}
          end

          def one_plus_one_train_name(name)
            if (match = name.match(/\A(\d+)\+(\d+)(C?)\z/))
              "#{match[1].to_i + 1}+#{match[2].to_i + 1}#{match[3]}"
            elsif (match = name.match(/\A(\d+)D\z/))
              "#{match[1].to_i + 1}D+1"
            elsif (match = name.match(/\A(\d+)\z/))
              "#{match[1].to_i + 1}+1"
            else
              name
            end
          end

          def one_plus_one_distance(distance)
            return distance if distance.is_a?(Numeric)

            distance.map do |row|
              extended = row.dup
              if row['nodes'].include?('city')
                extended['visit'] = (row['visit'] || row['pay']) + 1
                extended['pay'] = row['pay'] + 1
              elsif row['nodes'] == ['town']
                extended['pay'] = row['pay'] + 1
              end
              extended
            end
          end

          def remove_combined_trains!
            @round.combined_trains.each_key do |train|
              @game.remove_train(train)
              train.owner = nil
            end
          end

          def combined_train!(trains)
            sym = trains.map(&:id).sort.join('_')

            if (train = @game.train_by_id("#{sym}-0"))
              train.operated = false
              train.rusted = false
            else
              cities, towns = trains.map { |component| @game.distance(component) }.transpose.map(&:sum)
              distance = [
                { 'nodes' => ['town'], 'pay' => towns, 'visit' => 99 },
                { 'nodes' => %w[city offboard town], 'pay' => cities, 'visit' => cities },
              ]
              level = trains.map(&:level).max
              train = G18OE::Train.new(name: sym, distance: distance, price: 0, level: level)
              train.name = "#{cities}+#{towns}C"

              @game.depot.add_train(train)
              @game.update_trains_cache
              @game.remove_train(train)
            end

            train.reserved = true
            train
          end
        end
      end
    end
  end
end
