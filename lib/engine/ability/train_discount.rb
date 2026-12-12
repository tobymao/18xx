# frozen_string_literal: true

require_relative 'base'

module Engine
  module Ability
    class TrainDiscount < Base
      attr_accessor :discount
      attr_reader :trains, :closed_when_used_up

      def setup(discount:, trains:, closed_when_used_up: nil, round_down: nil)
        @discount = discount
        @trains = trains
        @closed_when_used_up = closed_when_used_up
        @round_down = round_down
      end

      def discounted_price(train, price)
        return price if !@trains.empty? && !@trains.include?(train.name)

        discount_value = discount.is_a?(Hash) ? discount[train.name] : discount
        return price - discount_value if discount_value > 1

        discounted = price - (price * discount_value)
        @round_down ? discounted.floor : discounted.ceil
      end
    end
  end
end
