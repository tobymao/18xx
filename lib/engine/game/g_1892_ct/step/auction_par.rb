# frozen_string_literal: true

require_relative '../../../step/base'
require_relative '../../../step/auctioner'

module Engine
  module Game
    module G1892CT
      module Step
        class AuctionPar < Engine::Step::Base
          include Engine::Step::Auctioner

          ACTIONS = %w[par].freeze

          def setup
            setup_auction
          end

          def available
            []
          end

          def auctioning; end

          def committed_cash(player, _show_hidden = false)
            @game.committed_cash(player)
          end

          def description
            'Choose Par Price'
          end

          def active?
            !!pending_item
          end

          def current_entity
            pending_item&.high_bidder
          end

          def active_entities
            [current_entity].compact
          end

          def actions(entity)
            return [] unless entity == current_entity

            ACTIONS
          end

          def pending_item
            @game.pending_presidents_shares.first
          end

          def par_corporations(entity)
            entity == current_entity ? [pending_item.target] : []
          end

          def ipo_type(_corporation)
            :par
          end

          def get_par_prices(_entity, corporation)
            @game.auction_par_prices(corporation, pending_item.price)
          end

          def process_par(action)
            item = pending_item
            raise GameError, "#{action.corporation.name} is not awaiting a par price" if action.corporation != item.target
            unless get_par_prices(action.entity, action.corporation).include?(action.share_price)
              raise GameError, "Cannot par #{action.corporation.name} at #{@game.format_currency(action.share_price.price)}"
            end

            @game.start_corporation!(item, action.share_price)
          end
        end
      end
    end
  end
end
