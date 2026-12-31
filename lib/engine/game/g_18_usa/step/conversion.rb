# frozen_string_literal: true

require_relative '../../g_1817/step/conversion'
require_relative 'scrap_train_module'
module Engine
  module Game
    module G18USA
      module Step
        class Conversion < G1817::Step::Conversion
          include ScrapTrainModule

          def actions(entity)
            actions = super
            return actions if actions.empty?

            actions << 'scrap_train' if can_scrap_train?(entity)
            actions
          end

          def remove_duplicate_tokens(surviving, others)
            cities = surviving.tokens.filter_map(&:city)
            super
            cities.each { |city| @game.remove_extra_slot!(city) }
          end
        end
      end
    end
  end
end
