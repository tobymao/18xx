# frozen_string_literal: true

module Engine
  module Game
    module G18Mag
      module Step
        module BuyableTrains
          def buyable_trains(entity)
            depot_trains = @depot.upcoming.group_by(&:name).map { |_k, v| v.first }
            other_trains = @depot.other_trains(entity)
            depot_trains.reject! { |t| entity.cash < t.min_price(ability: train_discount_ability(entity)) }
            other_trains = [] if entity.cash < @game.class::TRAIN_PRICE_MIN

            depot_trains + other_trains
          end

          def train_discount_ability(entity)
            entity.owner.companies.flat_map do |c|
              Array(@game.abilities(c, :train_discount, time: ability_timing))
            end
          end
        end
      end
    end
  end
end
