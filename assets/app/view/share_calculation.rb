# frozen_string_literal: true

module View
  module ShareCalculation
    def num_shares_of(entity, corporation)
      return corporation.president?(entity) ? 1 : 0 if corporation.minor?

      entity.num_shares_of(corporation, ceil: false)
    end

    def par_share_count(holder, corporation, available_cash, share_price)
      multiplier = corporation.price_multiplier
      cash_shares = [(available_cash.to_f / share_price.price).floor, 0].max
      held_shares = holder.respond_to?(:num_shares_of) ? holder.num_shares_of(corporation) : 0
      held_units = held_shares * multiplier
      max_shares = (corporation.max_ownership_percent / 100.0) * corporation.total_shares * multiplier
      shares = [held_units + (cash_shares * multiplier), max_shares].min
      shares = [shares, held_units].max
      (shares / multiplier).to_i * multiplier
    end
  end
end
