# frozen_string_literal: true

require_relative '../../../step/token'

module Engine
  module Game
    module G18India
      module Step
        class Token < Engine::Step::Token
          def actions(entity)
            return %w[pass] if waiting_for_private_track?(entity)

            super
          end

          def help
            return super unless waiting_for_private_track?(current_entity)

            names = private_track_abilities(current_entity).map { |ability| ability.owner.name }.join(' or ')
            "No station can be placed yet. #{names} may lay track first."
          end

          def can_place_token?(entity)
            super || @game.abilities(entity, :token)
          end

          def waiting_for_private_track?(entity)
            return false if entity != current_entity || @round.tokened

            tokens = available_tokens(entity)
            return false if tokens.empty? || min_token_price(tokens) > buying_power(entity)

            !private_track_abilities(entity).empty? && !can_place_token?(entity)
          end

          def private_track_abilities(entity)
            Array(@game.abilities(entity, :tile_lay))
          end
        end
      end
    end
  end
end
