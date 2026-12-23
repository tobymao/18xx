# frozen_string_literal: true

require_relative 'base'

module Engine
  module Step
    module ShareBuying
      def buy_shares(entity, shares, exchange: nil, exchange_price: nil, swap: nil,
                     allow_president_change: true, borrow_from: nil, silent: nil,
                     discounter: nil)
        check_legal_buy(entity,
                        shares,
                        exchange: exchange,
                        swap: swap,
                        allow_president_change: allow_president_change)

        president = shares.corporation.owner if @round.stock?
        @game.share_pool.buy_shares(entity,
                                    shares,
                                    exchange: exchange,
                                    exchange_price: exchange_price,
                                    swap: swap,
                                    borrow_from: borrow_from,
                                    allow_president_change: allow_president_change,
                                    silent: silent,
                                    discounter: discounter)
        disable_lost_presidency_programs(shares.corporation, president, entity) if president

        maybe_place_home_token(shares.corporation)
      end

      def disable_lost_presidency_programs(corporation, president, actor)
        return unless president&.player?
        return unless corporation.owner&.player?
        return unless actor.player?
        return if corporation.owner == president || actor == president

        programs = @game.programmed_actions[president]
        return if programs.empty?

        program_step = @round.steps.find { |step| step.is_a?(Engine::Step::Program) }
        reason = "#{actor.name} bought on corporation #{corporation.name} and is unsecure"
        programs.dup.each do |program|
          next if !program.is_a?(Action::ProgramBuyShares) && !program.is_a?(Action::ProgramSharePass)
          next if program.is_a?(Action::ProgramSharePass) && program.unconditional

          program_step.process_program_disable(
            Action::ProgramDisable.new(president, reason: reason, original_type: program.type)
          )
        end
      end

      def check_legal_buy(entity, shares, exchange: nil, swap: nil, allow_president_change: true)
        raise GameError, "Cannot buy a share of #{shares&.corporation&.name}" if
            !can_buy?(entity, shares.to_bundle) && !swap
      end

      def maybe_place_home_token(corporation)
        if (@game.class::HOME_TOKEN_TIMING == :float && corporation.floated?) ||
            (@game.class::HOME_TOKEN_TIMING == :par && corporation.ipoed)
          @game.place_home_token(corporation)
        end
      end

      def can_gain?(entity, bundle, exchange: false)
        return false if !bundle || !entity
        return false if bundle.owner.player? && !@game.can_gain_from_player?(entity, bundle)

        corporation = bundle.corporation

        corporation.holding_ok?(entity, bundle.common_percent) &&
          (!corporation.counts_for_limit || exchange || @game.num_certs(entity) < @game.cert_limit(entity))
      end

      def swap_buy(_player, _corporation, _ipo_or_pool_share); end

      def swap_sell(_player, _corporation, _bundle, _pool_share); end
    end
  end
end
