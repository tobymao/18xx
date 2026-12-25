# frozen_string_literal: true

require_relative 'base'

module Engine
  module Ability
    class TrainDiscount < Base
      attr_accessor :discount
      attr_reader :trains, :closed_when_used_up

      def setup(discount:, trains:, closed_when_used_up: nil, round_up: nil)
        @discount = discount
        @trains = trains
        @closed_when_used_up = closed_when_used_up
        @round_up = round_up
      end

      def applies_to?(train)
        @trains.empty? || @trains.include?(train.name)
      end

      def discounted_price(train, price)
        return price unless applies_to?(train)

        discount_value = discount.is_a?(Hash) ? discount[train.name] : discount
        amount = discount_value > 1 ? discount_value : price * discount_value
        price - (@round_up ? amount.ceil : amount.floor)
      end
    end
  end
end
