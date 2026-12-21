# frozen_string_literal: true

require_relative '../../depot'

module Engine
  module Game
    module G18OE
      class Depot < Engine::Depot
        def min_depot_train(entity = @game.round.current_operator)
          trains = depot_trains.reject { |train| train.rusted || @game.extra_train?(train) }
          trains = trains.reject { |train| train.name == @game.reserved_train_name } if @game.fulfilled_train_obligation?(entity)
          trains.min_by(&:price)
        end

        def min_depot_price(entity = @game.round.current_operator)
          return 0 unless (train = min_depot_train(entity))

          train.min_price(ability: @game.abilities(entity, :train_discount))
        end

        def rusted_trains
          @discarded.select(&:rusted)
        end

        def other_trains(corporation)
          super.reject { |train| @game.swift_metropolitan_train?(train) }
        end

        def delete_from_upcoming(train, exported: false)
          index = @upcoming.index(train)
          super
          return if exported || !index || !@game.level_7_train?(train)
          return if @upcoming.any? { |upcoming| @game.level_7_train?(upcoming) }

          insert_train(@game.spare_level_7_train(index: next_clone_index(train)), index)
          @game.update_trains_cache
        end

        def available_upcoming_trains
          general, reserved = @upcoming.partition { |train| train.name != @game.reserved_train_name }
          trains = [general.first, *general.select { |train| @game.phase.available?(train.available_on) }, *reserved]
          trains.compact.uniq(&:name)
        end
      end
    end
  end
end
