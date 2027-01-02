# frozen_string_literal: true

require_relative '../meta'

module Engine
  module Game
    module G22Mars
      module Meta
        include Game::Meta

        DEV_STAGE = :prealpha
        PROTOTYPE = true

        GAME_DESIGNER = 'Jonas Jones'
        GAME_LOCATION = 'Mars'
        GAME_RULES_URL = 'https://docs.google.com/document/d/1o731hF2ZQk5jso4ntnRVvDZCck2Cb6U-VGVc1Tfdpos/edit'
        GAME_INFO_URL = 'https://github.com/tobymao/18xx/wiki/22Mars'

        PLAYER_RANGE = [3, 5].freeze
      end
    end
  end
end
