# frozen_string_literal: true

module Engine
  module Game
    module G18Cuba
      module FC
        FC_STATION_RENT = 20

        def fc_setup
          @fc = @corporations.find { |c| c.type == :national }
          @fc.ipoed = true
          par_corporation(@fc, @stock_market.market.first.first)
          @fc_exported_8plus = 0
          @fc_rent_revenue = 0
          train = train_by_id('1-0')
          buy_train(@fc, train, :free)
          # Never bought back (rule VII.16).
          train.buyable = false
          place_home_token(@fc)
        end

        def fc_rented_cities(route, corporation)
          visits = route.visited_stops
          return [] if corporation.type == :minor || visits.size <= 2

          blocked = visits[1..-2].select { |stop| stop.city? && stop.blocks?(corporation) }
          blocked.all? { |city| city.tokened_by?(@fc) } ? blocked : []
        end

        def fc_rent(route)
          rented = fc_rented_cities(route, route.corporation).size
          rented -= 1 if plus_train?(route.train)
          [rented, 0].max * self.class::FC_STATION_RENT
        end

        def pay_fc_rent!(entity, routes)
          rent = routes.sum { |route| fc_rent(route) }
          return unless rent.positive?

          charge_fc_rent!(entity, rent)
          @log << "#{entity.name} pays #{format_currency(rent)} FC station rent"
        end

        def charge_fc_rent!(entity, rent)
          entity.spend(rent, @bank)
          @fc_rent_revenue += rent / 2
        end

        def fc_blocking_cities(entity)
          token_graph_for_entity(entity).connected_nodes(entity).keys.select do |node|
            node.city? && node.blocks?(entity) && node.tokened_by?(@fc)
          end
        end

        def fc_rental_opens_city?(entity)
          !(@fc_bypass_graph.tokenable_cities(entity) - token_graph_for_entity(entity).tokenable_cities(entity)).empty?
        end

        def fc_rental_opens_hex?(entity)
          connected = graph_for_entity(entity).connected_hexes(entity)
          @fc_bypass_graph.connected_hexes(entity).any? do |hex, edges|
            !(edges - (connected[hex] || [])).empty?
          end
        end

        def fc_station_blocks?(entity)
          @fc.placed_tokens.any? { |token| token.city.blocks?(entity) }
        end

        def ignore_fc_token!(city)
          fc_token(city).type = :neutral
        end

        def fc_token(city)
          city.tokens.find { |token| token&.corporation == @fc }
        end

        def rent_fc_station!(entity, city)
          rent = self.class::FC_STATION_RENT
          charge_fc_rent!(entity, rent)
          ignore_fc_token!(city)
          clear_graph_for_entity(entity)
          @log << "#{entity.name} pays #{format_currency(rent)} FC station rent for #{city.hex.name}"
        end

        def end_fc_station_rentals!(entity)
          rented = @fc.placed_tokens.select { |token| token.type == :neutral }
          return if rented.empty?

          rented.each { |token| token.type = :normal }
          clear_graph_for_entity(entity)
        end

        def export_train_to_fc!
          train = depot.upcoming.find { |t| !wagon?(t) && t.track_type == :broad }
          return unless train

          # FC trains never rust and are never bought back (rules VII.15/16).
          train.rusts_on = nil
          train.obsolete_on = nil
          buy_train(@fc, train, :free)
          train.buyable = false
          @log << "-- Event: A #{train.name} train is exported to #{@fc.name} --"
          @phase.buying_train!(@fc, train, depot)
          # 4D is a variant of the 8+ card, so key on sym, not name (rule IX.1).
          @fc_exported_8plus += 1 if train.sym == '8+'
          # End directly: game_end_check would only fire an action later, after a new SR began (rule IX.1).
          end_game!(:second_eight_plus) if @fc_exported_8plus >= 2
        end

        def fc_city_revenue
          train = @fc.trains.last
          @fc.placed_tokens
             .map { |t| t.city.route_base_revenue(@phase, train) }
             .sort.reverse.first(train.distance).sum
        end

        def fc_revenue
          fc_city_revenue + unshipped_cubes_revenue + @fc_rent_revenue
        end

        def game_end_check_second_eight_plus?
          @fc_exported_8plus >= 2
        end
      end
    end
  end
end
