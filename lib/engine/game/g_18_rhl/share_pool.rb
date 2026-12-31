# frozen_string_literal: true

require_relative '../../share_pool'

module Engine
  module Game
    module G18Rhl
      class SharePool < Engine::SharePool
        def handle_partial(bundle, from, to)
          corporation = bundle.corporation
          move_share(from.shares_of(corporation).find { |share| share.percent == corporation.share_percent }, to)
        end
      end
    end
  end
end
