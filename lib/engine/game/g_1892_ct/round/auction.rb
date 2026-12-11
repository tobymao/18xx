# frozen_string_literal: true

require_relative '../../../round/auction'

module Engine
  module Game
    module G1892CT
      module Round
        class Auction < Engine::Round::Auction
          def self.short_name
            'AR'
          end

          def setup
            @game.start_auction_round!
            super
          end

          def g1892ct_view
            :auction_round
          end
        end
      end
    end
  end
end
