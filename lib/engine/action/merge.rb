# frozen_string_literal: true

require_relative 'base'

module Engine
  module Action
    class Merge < Base
      attr_reader :corporation, :minor, :price, :payer

      def initialize(entity, corporation: nil, minor: nil, price: nil, payer: nil)
        super(entity)
        @corporation = corporation
        @minor = minor
        @price = price
        @payer = payer
      end

      def self.h_to_args(h, game)
        {
          corporation: game.corporation_by_id(h['corporation']),
          minor: game.minor_by_id(h['minor']),
          price: h['price'],
          payer: game.player_by_id(h['payer']),
        }
      end

      def args_to_h
        {
          'corporation' => @corporation&.id,
          'minor' => @minor&.id,
          'price' => @price,
          'payer' => @payer&.id,
        }
      end
    end
  end
end
