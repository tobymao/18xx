# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G1892CT
      module Step
        class RepayLoans < Engine::Step::Base
          def setup
            @index = 0
            @consecutive_passes = 0
            @turn_acted = false
          end

          def description
            'Repay Loans'
          end

          def pass_description
            @turn_acted ? 'Done (Repay Loans)' : 'Pass (Repay Loans)'
          end

          def active_entities
            player = current_player
            player ? [player] : []
          end

          def actions(entity)
            return [] unless entity == current_player

            actions = []
            actions << 'sell_shares' if can_sell_any?(entity)
            actions << 'choose' if max_repayable(entity).positive?
            actions << 'pass'
            actions
          end

          def choice_name
            'Repay loans'
          end

          def choices
            (1..max_repayable(current_entity)).to_h do |count|
              [count.to_s, "Repay #{count} loan#{count == 1 ? '' : 's'} "\
                           "(#{@game.format_currency(count * @game.loan_value)})"]
            end
          end

          def process_choose(action)
            player = action.entity
            count = action.choice.to_i
            raise GameError, "#{player.name} cannot repay #{action.choice} loans" unless choices.include?(count.to_s)

            @game.repay_loans!(player, count)
            @turn_acted = true
            end_turn!(player) if player.loans.empty?
          end

          def process_sell_shares(action)
            bundle = action.bundle
            raise GameError, "Cannot sell shares of #{bundle.corporation.name}" unless can_sell?(action.entity, bundle)

            @game.sell_shares_and_change_price(bundle)
            @turn_acted = true
          end

          def process_pass(action)
            player = action.entity
            log_pass(player) unless @turn_acted
            end_turn!(player)
          end

          def end_turn!(player)
            @consecutive_passes = @turn_acted ? 0 : @consecutive_passes + 1
            @turn_acted = false
            @index = @round.entities.index(player) + 1
            pass! unless current_player
          end

          def can_sell?(entity, bundle)
            entity == bundle.owner &&
              @game.check_sale_timing(entity, bundle) &&
              @game.can_dump_bundle?(entity, bundle) &&
              @game.share_pool.fit_in_bank?(bundle)
          end

          def can_sell_any?(player)
            @game.corporations.any? do |corporation|
              @game.bundles_for_corporation(player, corporation).any? { |bundle| can_sell?(player, bundle) }
            end
          end

          def max_repayable(player)
            [player.loans.size, (player.cash.to_f / @game.loan_value).floor].min
          end

          def current_player
            return unless @round.interest_collected

            borrowers = @round.entities.reject { |player| player.loans.empty? }
            return if borrowers.empty? || @consecutive_passes >= borrowers.size

            players = @round.entities
            Array.new(players.size) { |offset| players[(@index + offset) % players.size] }
              .find { |player| !player.loans.empty? }
          end
        end
      end
    end
  end
end
