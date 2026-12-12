# frozen_string_literal: true

require_relative '../meta'

module Engine
  module Game
    module G1861
      module Meta
        include Game::Meta

        DEV_STAGE = :production
        DEPENDS_ON = '1867'

        GAME_SUBTITLE = 'The Railways of the Russian Empire'
        GAME_DESIGNER = 'Ian D. Wilson'
        GAME_INFO_URL = 'https://github.com/tobymao/18xx/wiki/1861'
        GAME_LOCATION = 'Russia'
        GAME_PUBLISHER = :grand_trunk_games
        GAME_RULES_URL = 'https://boardgamegeek.com/filepage/212807/18611867-rulebook'
        GAME_TITLE = '1861'

        PLAYER_RANGE = [2, 6].freeze
        OPTIONAL_RULES = [
          {
            sym: :column_market,
            short_name: 'Column Stock Market',
            desc: 'Play with the Column (1D) Stock Market from 1867 rather than the default Grid (2D) Stock Market',
          },
          {
            sym: :rsr_exports_instead_of_operating,
            short_name: 'RSR Exports Trains',
            desc: 'The RSR does not operate and has no treasury. Instead, the next available train is exported ' \
                  'at the end of each OR set while the RSR would operate (phases 4-7)',
          },
          {
            sym: :first_six_train_ends_game,
            short_name: 'First 6-Train Ends Game',
            desc: 'The game end is triggered by the purchase of the first 6-train rather than the first 8-train. ' \
                  'Finish the current OR, then play two more ORs with a stock round in the usual sequence',
          },
          {
            sym: :phase_8_train_upgrades,
            short_name: 'Phase 8 Train Upgrades',
            desc: 'In phase 8, a corporation may trade in a train towards the purchase of an 8, 2+2 or 5+5E train, ' \
                  'as in 1867',
          },
        ].freeze
      end
    end
  end
end
