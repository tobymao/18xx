# frozen_string_literal: true

require 'game_manager'

module View
  module Game
    module Refetchable
      def refetch_game
        store['connection'].get(GameManager.url(store['game_data'])) do |new_data|
          next if new_data['error'] || new_data['id'] != store['game_data']['id']

          store(:game_data, new_data, skip: true)
          clear_selection
          store(:game, store['game'].clone(new_data['actions']))
        end
      end

      def clear_selection
        store(:selected_company, nil, skip: true)
        store(:selected_corporation, nil, skip: true)
        store(:tile_selector, nil, skip: true)
      end
    end
  end
end
