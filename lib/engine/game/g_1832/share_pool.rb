# frozen_string_literal: true

require_relative '../../share_pool'

module Engine
  module Game
    module G1832
      class SharePool < Engine::SharePool
        def change_president(presidents_share, swap_to, president, _previous_president = nil)
          return if presidents_share.owner == president

          super
        end

        def handle_partial(bundle, from, to)
          corporation = bundle.corporation
          difference = bundle.shares.sum(&:percent) - bundle.percent
          certificates = from.shares_of(corporation).reject(&:president)

          @game.certificates_totalling!(corporation, certificates, difference).each { |share| move_share(share, to) }
        end
      end
    end
  end
end
