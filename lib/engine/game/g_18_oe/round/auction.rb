# frozen_string_literal: true

require_relative '../../../round/auction'
require_relative 'loading_action'

module Engine
  module Round
    module G18OE
      class Auction < Engine::Round::Auction
        include LoadingAction
      end
    end
  end
end
