# frozen_string_literal: true

require_relative '../../../round/stock'
require_relative 'loading_action'

module Engine
  module Round
    module G18OE
      class Stock < Engine::Round::Stock
        include LoadingAction
      end
    end
  end
end
