# frozen_string_literal: true

require_relative '../../../step/base'
require_relative '../../../step/emergency_money'

module Engine
  module Game
    module G1892CT
      module Step
        class CollectInterest < Engine::Step::Base
          include Engine::Step::EmergencyMoney

          def setup
            @debtors = @round.entities.reject { |player| player.loans.empty? }
            @owed = nil
            @waiting = false
          end

          def description
            'Pay Interest'
          end

          def round_state
            { interest_collected: false }
          end

          def active_entities
            @waiting ? [@debtors.first] : []
          end

          def actions(entity)
            return [] if !@waiting || entity != @debtors.first

            actions = []
            actions << 'sell_shares' if can_sell_any?(entity)
            actions << 'choose' if @game.can_take_emergency_loan?(entity)
            actions
          end

          def needed_cash(_entity)
            @owed
          end

          def available_cash(entity)
            entity.cash
          end

          def interest_owed
            @owed
          end

          def choice_name
            'Emergency loan'
          end

          def choices
            { 'loan' => "Take a loan (#{@game.format_currency(@game.loan_value)})" }
          end

          def process_choose(action)
            player = action.entity
            raise GameError, "#{player.name} cannot take a loan" unless @game.can_take_emergency_loan?(player)

            @game.take_loans!(player, 1)
            collect_interest!
          end

          def process_sell_shares(action)
            super
            collect_interest!
          end

          def sellable_bundle?(bundle)
            return super unless bundle.corporation == @game.bom

            @game.share_pool.fit_in_bank?(bundle)
          end

          def can_sell_any?(player)
            @game.corporations.any? do |corporation|
              @game.bundles_for_corporation(player, corporation).any? { |bundle| can_sell?(player, bundle) }
            end
          end

          def collect_interest!
            until @debtors.empty?
              player = @debtors.first
              @owed ||= start_collection(player)
              @waiting = player.cash < @owed && emergency_options?(player)
              return if @waiting

              if player.cash >= @owed
                @game.pay_interest!(player, @owed)
              else
                @game.bankrupt_on_interest!(player, @owed)
              end
              @debtors.shift
              @owed = nil
            end

            @round.interest_collected = true
            @game.pay_bom_dividend!
            pass!
          end

          private

          def start_collection(player)
            owed = @game.player_interest_owed(player)
            @log << "#{player.name} owes #{@game.format_currency(owed)} interest "\
                    "(#{@game.interest_description(player)})"
            if player.cash < owed
              @log << "#{player.name} must raise #{@game.format_currency(owed - player.cash)} "\
                      'by selling shares or taking loans'
            end
            owed
          end

          def emergency_options?(player)
            can_sell_any?(player) || @game.can_take_emergency_loan?(player)
          end
        end
      end
    end
  end
end
