# frozen_string_literal: true

require_relative '../../../step/base'
require_relative 'minor_exchange'

module Engine
  module Game
    module G18EU
      module Step
        class FinalExchange < Engine::Step::Base
          include MinorExchange

          def actions(entity)
            player = entity.minor? ? entity.owner : entity
            return [] if player != current_entity || !@game.owns_any_minor?(player)

            choice_available?(entity) ? %w[choose buy_shares] : %w[buy_shares]
          end

          def description
            'Exchange Connected Minors for a Share'
          end

          def log_skip(entity)
            @log << "#{entity.name} has no valid actions and passes"
          end

          def round_state
            { pending_acquisition: nil }
          end

          def process_buy_shares(action)
            exchange_minor(action.entity, action.bundle)
            pass!
          end

          def process_choose(action)
            entity = action.entity
            minor = discardable_minors(entity).find { |m| m.id == action.choice }
            raise GameError, "#{entity.name} cannot discard Minor #{action.choice}" unless minor

            @log << "#{entity.name} discards Minor #{minor.name}"
            merge_minor!(minor, nil, @game.bank)
            pass!
          end

          def choices
            discardable_minors(current_entity).to_h { |minor| [minor.id, minor.name] }
          end

          def choice_available?(entity)
            entity == current_entity && !discardable_minors(entity).empty?
          end

          def choice_name
            'Discard Minor'
          end

          def discardable_minors(entity)
            @game.minors.select { |minor| minor.owner == entity && can_discard?(minor) }
          end

          def exchange_minor(minor, bundle)
            corporation = bundle.corporation
            source = bundle.owner
            unless can_gain?(minor.owner, bundle, exchange: true)
              raise GameError, "#{minor.name} cannot be exchanged for #{corporation.name}"
            end

            exchange_share(minor, corporation, source)
            merge_minor!(minor, corporation, source)
          end

          def can_discard?(minor)
            return true if @game.loading

            connected = connected_corporations(minor)
            return true if connected.empty?

            connected.any? { |c| !exchange?(c) }
          end

          def can_gain?(_entity, bundle, exchange: false)
            return false unless exchange

            return false unless bundle.corporation.ipoed

            # must take treasury shares if they exist.
            return false if (bundle.owner == @game.share_pool) && bundle.corporation.num_ipo_shares.positive?

            true
          end

          def buy_shares(entity, shares, exchange: nil, swap: nil, allow_president_change: true, borrow_from: nil)
            raise GameError, "Cannot buy a share of #{shares&.corporation&.name}" unless exchange

            @game.share_pool.buy_shares(entity,
                                        shares,
                                        exchange: exchange,
                                        swap: swap,
                                        allow_president_change: allow_president_change)
          end

          def can_buy?(_entity, _bundle)
            false
          end

          def can_buy_multiple?(_entity, _corporation, _owner)
            false
          end

          def can_sell_any?(_entity)
            false
          end

          def can_ipo_any?(_entity)
            false
          end

          def purchasable_companies(_entity)
            []
          end

          def ipo_type(_entity)
            :par
          end
        end
      end
    end
  end
end
