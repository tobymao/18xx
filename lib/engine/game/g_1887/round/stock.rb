# frozen_string_literal: true

require_relative '../../g_1822/round/stock'

module Engine
  module Game
    module G1887
      module Round
        class Stock < G1822::Round::Stock
          def setup
            @game.return_super_pass!
            super
          end

          def finish_round
            # Privates nobody bid on leave the game
            unbid = @game.bidbox_privates.reject { |c| highest_bid(c) }
            super
            unbid.each { |company| @game.remove_unbid_private!(company) }
            @game.return_super_pass!
          end
        end
      end
    end
  end
end
