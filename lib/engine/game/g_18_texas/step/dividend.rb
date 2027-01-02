# frozen_string_literal: true

require_relative '../../../step/dividend'

module Engine
  module Game
    module G18Texas
      module Step
        class Dividend < Engine::Step::Dividend
          DIVIDEND_TYPES = %i[payout half withhold].freeze
          include Engine::Step::HalfPay
        end
      end
    end
  end
end
