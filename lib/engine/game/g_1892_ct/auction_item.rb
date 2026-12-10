# frozen_string_literal: true

module Engine
  module Game
    module G1892CT
      class AuctionItem
        attr_reader :target, :share, :seller, :bids

        def initialize(target, share: nil, seller: nil)
          @target = target
          @share = share
          @seller = seller
          @bids = []
        end

        def add_bid(bid)
          @bids << bid
        end

        def high_bid
          @bids.max_by(&:price)
        end

        def high_bidder
          high_bid&.entity
        end

        def price
          high_bid&.price
        end

        def company?
          @target.company?
        end

        def presidents_share?
          !company? && !@share
        end

        def name
          return @target.name if company?
          return "#{@target.name} President's Share" if presidents_share?

          "#{@target.name} #{@share.percent}% Share from #{@seller.name}"
        end
      end
    end
  end
end
