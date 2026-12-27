# frozen_string_literal: true

module View
  module Game
    module ParShares
      def par_share_count(holder, corporation, available_cash, share_price)
        multiplier = corporation.price_multiplier
        cash_shares = (available_cash.to_f / share_price.price).floor
        held_shares = holder.respond_to?(:num_shares_of) ? holder.num_shares_of(corporation) : 0
        max_shares = (corporation.max_ownership_percent / 100.0) * corporation.total_shares * multiplier
        shares = [cash_shares + (held_shares * multiplier), max_shares].min
        (shares / multiplier).to_i * multiplier
      end
    end
  end
end
