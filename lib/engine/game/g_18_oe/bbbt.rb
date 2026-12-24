# frozen_string_literal: true

module Engine
  module Game
    module G18OE
      module BBBT
        def bbbt_owner
          owner = @bbbt_private&.owner
          owner if owner&.player?
        end

        def bbbt_available?
          !!bbbt_owner && @bbbt_private.abilities.first&.type == :choose_ability
        end

        def bbbt_choices(player, company)
          return unless bbbt_available?
          return unless company == @bbbt_private
          return unless bbbt_owner == player

          choices = {}
          choices['bbbt_repar'] = 'Re-set a par value' unless reparrable_corporations(player).empty?
          choices['bbbt_custody'] = 'Reserve a share' unless reserve_custodial_corporations(player).empty?
          choices['bbbt_protect'] = 'Protect share value' unless protected_corporations.empty?
          choices unless choices.empty?
        end

        def par_marker?(corporation)
          return false if corporation.closed?

          case corporation.type
          when :regional
            corporation.ipoed
          when :major
            !corporation.always_market_price
          else
            false
          end
        end

        def par_values(corporation)
          prices = case corporation.type
                   when :regional
                     @stock_market.par_prices
                   when :major
                     @stock_market.market.flatten.compact.select { |price| price.type == :convert_range }
                   else
                     return []
                   end
          current = corporation.par_price&.price
          prices.reject { |price| price.price == current }.sort_by(&:price)
        end

        def reparrable_corporations(player)
          @corporations.select { |corporation| corporation.president?(player) && par_marker?(corporation) }
        end

        def repar_corporation!(corporation, price)
          raise GameError, "#{@bbbt_private&.name} cannot be used" unless bbbt_available?

          player = bbbt_owner
          raise GameError, "#{corporation.name} cannot be re-parred" unless
            reparrable_corporations(player).include?(corporation)
          raise GameError, "#{format_currency(price.price)} is not a valid par value for #{corporation.name}" unless
            par_values(corporation).include?(price)

          old_price = corporation.par_price.price
          @stock_market.move(corporation, price.coordinates, force: true) unless corporation.type == :major
          corporation.par_price = price if corporation.type == :major
          @log << "#{player.name} re-sets #{corporation.name}'s par value from "\
                  "#{format_currency(old_price)} to #{format_currency(price.price)}"
          use_bbbt!
          @log << "#{@bbbt_private.name} is removed from the game"
          remove_private!(@bbbt_private)
        end

        def custodial_share_for(corporation)
          return if corporation.closed? || !corporation.ipoed || !corporation.floated?

          shares = corporation.treasury_shares.reject(&:president)
          return if shares.empty?
          return if corporation.type == :regional && shares.size != 2

          unreserved_treasury_share(corporation)
        end

        def reserve_custodial_corporations(player)
          @corporations.select do |corporation|
            corporation.president?(player) && custodial_share_for(corporation)
          end
        end

        def custodial_share(corporation)
          release_custodial_share! if @custodial_share && !custodial_share_active?
          share = @custodial_share
          return unless share
          return unless share.corporation == corporation
          return unless share.owner == corporation.ipo_owner

          share
        end

        def active_custodial_share
          @custodial_share if custodial_share_active?
        end

        def custodial_share_active?
          share = @custodial_share
          return false unless share
          return true if share.owner == share.corporation.ipo_owner

          release_custodial_share!
          false
        end

        def release_custodial_share!
          clear_custodial_share!
          resolve_private_state!(@bbbt_private) if @bbbt_private
        end

        def clear_custodial_share!
          return unless (share = @custodial_share)

          @custodial_share = nil
          refresh_reserved_shares!([share])
        end

        def reserve_custodial_share!(corporation, player)
          raise GameError, "#{@bbbt_private&.name} cannot be used" unless bbbt_available?
          raise GameError, "#{player.name} does not control #{corporation.name}" unless
            corporation.president?(player)
          raise GameError, 'A share is already in custodianship' if @custodial_share

          share = custodial_share_for(corporation)
          raise GameError, "#{corporation.name} has no share to reserve" unless share

          @custodial_share = share
          refresh_reserved_shares!([share])
          @log << "#{player.name} reserves a share of #{corporation.name} with #{@bbbt_private.name}"
          use_bbbt!
          describe_custodial_share!(corporation)
          flip_private!(@bbbt_private)
        end

        def describe_custodial_share!(corporation)
          @bbbt_private.all_abilities.dup.each { |ability| @bbbt_private.remove_ability(ability) }
          @bbbt_private.desc = "Used to reserve one of #{corporation.name}'s treasury shares, which no one else may "\
                               "buy. Its owner may buy it once it is #{corporation.name}'s last non-president "\
                               'treasury share.'
        end

        def mergeable_treasury_share?(corporation, minor_owner)
          custodial = custodial_share(corporation)
          corporation.treasury_shares.any? do |share|
            !share.president && (share != custodial || minor_owner == bbbt_owner)
          end
        end

        def protectable?(corporation)
          return false unless %i[major national].include?(corporation.type)
          return false if corporation.closed?

          price = corporation.share_price
          return false unless price

          @stock_market.down(corporation, price.coordinates) != price.coordinates
        end

        def protected_corporations
          @corporations.select { |corporation| protectable?(corporation) }
        end

        def protected_corporation
          @round.protected_corporation if @round.respond_to?(:protected_corporation)
        end

        def protected_share_value?(corporation)
          protected_corporation == corporation
        end

        def protect_share_value!(corporation, player)
          raise GameError, "#{@bbbt_private&.name} cannot be used" unless bbbt_available?
          raise GameError, "#{corporation.name}'s share value cannot be protected" unless protectable?(corporation)
          raise GameError, 'Share values can only be protected during a stock round' unless
            @round.respond_to?(:protected_corporation)

          @round.protected_corporation = corporation
          @log << "#{player.name} places the #{@bbbt_private.name} marker on #{corporation.name}'s "\
                  'share value; it cannot move DOWN for the rest of this SR'
          use_bbbt!
          flip_private!(@bbbt_private)
        end

        def use_bbbt!
          ability = @bbbt_private&.abilities&.first
          raise GameError, "#{@bbbt_private&.name} has already been used" unless ability&.type == :choose_ability

          ability.use!
        end

        def bbbt_marker_status
          return if @bbbt_private.nil? || @bbbt_private.closed?
          return unless (corporation = protected_corporation)

          "Marker: #{corporation.name} share value"
        end
      end
    end
  end
end
