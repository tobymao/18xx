# frozen_string_literal: true

module Engine
  module Game
    module G18USA
      module Step
        module CheaterSlotModule
          def remove_duplicate_tokens(surviving, others)
            cities = others_tokens(others).filter_map(&:city)
            removed_cities = surviving.tokens.filter_map { |token| token.city if cities.include?(token.city) }
            super
            removed_cities.each { |city| remove_cheater_slot(city) }
            clear_graphs if removed_cities.any?
          end

          def process_remove_token(action)
            super
            remove_cheater_slot(action.city)
            clear_graphs
          end

          def process_choose(action)
            super
            clear_graphs
          end

          def process_bank_liquidate(acquired_corp)
            cities = acquired_corp.tokens.filter_map(&:city)
            super
            cities.each { |city| remove_cheater_slot(city) }
            clear_graphs
          end

          def move_tokens_to_surviving(surviving, others, price_for_new_token: 0, check_tokenable: true)
            tokens = super
            @game.jump_graph.clear_graph_for(surviving)
            tokens
          end

          private

          def remove_cheater_slot(city)
            return unless city.slots > city.normal_slots

            city.tokens.delete_at(city.tokens.index(nil))
          end

          def clear_graphs
            @game.clear_graph
            @game.jump_graph.clear
          end
        end
      end
    end
  end
end
