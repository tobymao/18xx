# frozen_string_literal: true

require_relative '../../share'

module Engine
  module Game
    module G1832
      class Share < Engine::Share
        def id
          @original_id || super
        end

        def vice_president_cert?
          corporation.vice_president_certs.include?(self)
        end

        def convert_to_vice_president_cert!(system)
          holder = owner
          holder.shares_by_corporation[corporation].delete(self)
          corporation.share_holders[holder] -= percent

          @original_id = id
          @corporation = system
          @president = false
          @percent /= 2

          # the sell buttons mark a double certificate, which tells it apart from two 5% shares
          @double_cert = true

          system.share_holders[holder] += percent
          holder.shares_by_corporation[system] << self
          system.vice_president_certs << self
        end
      end
    end
  end
end
