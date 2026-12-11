# frozen_string_literal: true

require 'view/game/g_1892_ct/auction_slots'
require 'view/game/round/stock'

module View
  module Game
    module G1892CT
      class StockRound < View::Game::Round::Stock
        def render_bank
          h(:div, [super, render_bom])
        end

        def render_corporations
          [h(AuctionSlots), *super]
        end

        def render_bom
          bom = @game.bom
          input = render_input(bom)
          children = [h(Corporation, corporation: bom, interactive: input)]
          children << input if input && @selected_corporation == bom
          h(:div, { style: { display: 'inline-block', verticalAlign: 'top', marginBottom: '1rem' } }, children)
        end
      end
    end
  end
end
