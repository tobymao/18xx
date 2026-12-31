# frozen_string_literal: true

require_relative '../../g_1817/step/acquire'
require_relative 'scrap_train_module'
module Engine
  module Game
    module G18USA
      module Step
        class Acquire < G1817::Step::Acquire
          include ScrapTrainModule

          def actions(entity)
            actions = super
            if entity == @buyer && can_scrap_train?(entity)
              actions << 'pass' if actions.empty?
              actions << 'scrap_train'
            end
            actions
          end

          def pass_description
            return 'Pass (Scrap Pullman)' if @buyer && !can_take_loan?(@buyer) && !can_payoff?(@buyer)

            super
          end

          def process_acquire(buyer)
            @passed_scrap_trains = false
            super
          end

          def remove_duplicate_tokens(surviving, others)
            cities = surviving.tokens.filter_map(&:city)
            super
            cities.each { |city| @game.remove_extra_slot!(city) }
          end

          def process_bank_liquidate(acquired_corp)
            cities = acquired_corp.tokens.filter_map(&:city)
            super
            cities.each { |city| @game.remove_extra_slot!(city) }
          end

          def process_scrap_train(action)
            super
            acquire_post_loan if @buyer && !can_take_loan?(@buyer)
          end

          def process_pass(action)
            @passed_scrap_trains = true if @buyer
            if @buyer && !can_take_loan?(@buyer) && !can_payoff?(@buyer)
              @game.log << "#{@buyer.name} passes scrapping pullman"
              acquire_post_loan
            else
              super
            end
          end

          def acquire_post_loan
            # Handled by discard train step if over the train limit
            return if can_scrap_train?(@buyer) && @game.num_corp_trains(@buyer) <= @game.train_limit(@buyer)

            super
          end

          # This version is needed to reference @passed_scrap_trains
          def can_scrap_train?(entity)
            true if entity.corporation? && !@passed_scrap_trains && entity.trains.find { |t| @game.pullman_train?(t) }
          end

          def max_bid_for_corporation(corporation, acquired_corp)
            super + (@game.owns_p15?(acquired_corp) ? @game.loan_value : 0)
          end
        end
      end
    end
  end
end
