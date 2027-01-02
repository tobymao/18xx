# frozen_string_literal: true

require_relative '../game_error'
require_relative 'revenue_center'

module Engine
  module Part
    class City < RevenueCenter
      attr_accessor :reservations, :slot_icons
      attr_reader :tokens, :extra_tokens, :boom, :outline

      def initialize(revenue, **opts)
        super
        @slots = (opts[:slots] || 1).to_i
        @tokens = Array.new(@slots)
        # Extra tokens are tokens in a city that don't go in a city slot
        @extra_tokens = []
        @reservations = []
        @boom = opts[:boom]
        @outline = opts[:outline]
        @slot_icons = {}
      end

      def slots(all: false)
        @tokens.size + (all ? @extra_tokens.size : 0)
      end

      def normal_slots
        @slots
      end

      def remove_tokens!
        @tokens.map! { nil }
        @extra_tokens = []
      end

      def blocks?(corporation)
        return false unless corporation
        return false if tokened_by?(corporation)
        return false if @tokens.include?(nil)
        return false if @tokens.any? { |t| t&.type == :neutral }

        true
      end

      def tokened?
        !@tokens.compact.empty?
      end

      def tokened_by?(corporation, types: [])
        corp_tokens = (@tokens + @extra_tokens).select { |t| t&.corporation == corporation }
        return false if corp_tokens.empty?
        return true if types == []

        corp_tokens.map(&:type).intersect?(types)
      end

      def find_reservation(corporation)
        @reservations.find_index { |r| r && [r, r.owner].include?(corporation) }
      end

      def reserved_by?(corporation)
        !!find_reservation(corporation)
      end

      def add_reservation!(entity, slot = nil)
        if slot
          @reservations.insert(slot, entity)
        else
          @reservations << entity
        end
      end

      def remove_reservation!(entity)
        return unless (index = @reservations.index(entity))

        @reservations[index] = nil
      end

      def remove_all_reservations!
        @reservations.clear
      end

      def city?
        true
      end

      def tokenable?(corporation, free: false, tokens: corporation.tokens_by_type, cheater: false,
                     extra_slot: false, spender: nil, same_hex_allowed: false)
        tokens = Array(tokens)
        @error = :generic
        if !extra_slot && tokens.empty?
          @error = :no_tokens
          return false
        end

        tokens.any? do |t|
          if !extra_slot && !get_slot(t.corporation, cheater: cheater)
            @error = :no_slots
            next false
          end
          if !free && t.price > (spender || corporation).cash
            @error = :no_money
            next false
          end
          if !same_hex_allowed && @tile.cities.any? { |c| c.tokened_by?(t.corporation) }
            @error = :existing_token
            next false
          end
          next true if reserved_by?(corporation)

          if @tile.token_blocked_by_reservation?(corporation) && !cheater
            @error = :blocked_reservation
            next false
          end

          true
        end
      end

      def available_slots
        @tokens.each_with_index.count { |t, i| t.nil? && @reservations[i].nil? }
      end

      def get_slot(corporation, cheater: false)
        reservation = find_reservation(corporation)
        open_slot = @tokens.find_index.with_index do |t, i|
          t.nil? && @reservations[i].nil?
        end
        return open_slot || @tokens.size if cheater

        reservation || open_slot
      end

      def place_token(corporation, token, free: false, check_tokenable: true, cheater: false,
                      extra_slot: false, spender: nil, same_hex_allowed: false)
        if check_tokenable && !tokenable?(
             corporation,
             free: free,
             tokens: token,
             cheater: cheater,
             extra_slot: extra_slot,
             spender: spender,
             same_hex_allowed: same_hex_allowed
           )

          case @error
          when :no_tokens
            raise GameError, "#{corporation.name} cannot lay token - has no tokens left"
          when :existing_token
            raise GameError,
                  "#{corporation.name} cannot lay token - already has a token on #{tile.hex&.id}"
          when :blocked_reservation
            raise GameError,
                  "#{corporation.name} cannot lay token - remaining token slots are reserved on #{tile.hex&.id}"
          when :no_money
            raise GameError,
                  "#{corporation.name} cannot lay token - cannot afford token on #{tile.hex&.id}"
          when :no_slots
            raise GameError,
                  "#{corporation.name} cannot lay token - no token slots available on #{tile.hex&.id}"
          else
            raise GameError, "#{corporation.name} cannot lay token on #{id} #{tile.hex&.id}"
          end
        end

        exchange_token(token, cheater: cheater, extra_slot: extra_slot)
        tile.reservations.delete(corporation)
        remove_reservation!(corporation)
      end

      def exchange_token(token, cheater: false, extra_slot: false)
        token.place(self, extra: extra_slot, cheater: cheater)
        return @extra_tokens << token if extra_slot

        slot = get_slot(token.corporation, cheater: cheater)

        # Special case for 1858 where two private companies can have reservations
        # in the same city, which only has a single slot on its yellow tile.
        if (slot == 1) && (normal_slots == 1) && (@reservations.compact.size == 2)
          # The company with the reservation for the (not yet created) second
          # token slot is tokening this city. Put its token in the first slot.
          slot = 0
          # Switch the reservations so that the other company gets a reserved
          # slot when the tile is upgraded to green.
          @reservations.reverse!
        end

        @tokens[slot] = token
      end

      def reset!
        remove_tokens!
        @tokens = Array.new(@slots)
      end

      def remove_cheater_slot!
        while @tokens.size > normal_slots
          if @tokens.last.nil?
            break unless @reservations[@tokens.size - 1].nil?

            @tokens.pop
          else
            empty_slot = @tokens.zip(@reservations).index(&:none?)
            break unless empty_slot

            @tokens[empty_slot] = @tokens.pop
          end
          @reservations.delete_at(@tokens.size)
          @reservations << nil
        end
      end

      def delete_token!(token, remove_slot: false)
        if remove_slot
          # This can make the reservations out of sync.  Delete the reservation in the same
          # position, but add a nil to the end so it still has the correct number
          position = @tokens.index(token)
          if position
            @tokens.delete_at(position)
            @reservations.delete_at(position)
            @reservations << nil
          end

        else
          @tokens.map! { |t| t == token ? nil : t }
        end
      end
    end
  end
end
