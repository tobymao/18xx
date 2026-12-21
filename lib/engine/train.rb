# frozen_string_literal: true

require_relative 'ownable'
require_relative 'depot'

module Engine
  class Train
    include Ownable

    attr_accessor :obsolete, :events, :variants, :obsolete_on, :rusted, :rusts_on, :index, :name,
                  :distance, :reserved, :extra, :no_local, :multiplier, :track_type
    attr_reader :available_on, :discount, :sym, :variant, :requires_token, :ever_operated, :operated, :salvage, :unlimited

    attr_writer :buyable

    def initialize(name:, distance:, price:, index: 0, **opts)
      @sym = name
      @name = name
      @distance = distance
      @price = price
      @index = index
      @rusts_on = opts[:rusts_on]
      @obsolete_on = opts[:obsolete_on]
      @available_on = opts[:available_on]
      @discount = opts[:discount]
      @salvage = opts[:salvage]
      @multiplier = opts[:multiplier]
      @no_local = opts[:no_local]
      @buyable = true
      @rusted = false
      @obsolete = false
      @operated = false
      @ever_operated = false
      @track_type = opts[:track_type] || :broad
      @events = (opts[:events] || []).select { |e| @index == (e['when'] || 1) - 1 }
      @reserved = opts[:reserved] || false
      @extra = opts[:extra] || false
      @requires_token = opts[:requires_token].nil? ? true : opts[:requires_token]
      @unlimited = opts[:unlimited] || false
      @opts = opts
      init_variants(opts[:variants])
    end

    def clone_unlimited(index: @index + 1)
      raise GameError, "Cannot clone #{self}, opts[:num] = #{@opts[:num]}" unless @unlimited

      # If there are multiple variants of this rank of train we need to clone
      # the base variant, which is always at the head of the @variants array.
      base = @variants.values.first
      self.class.new(name: base[:name], distance: base[:distance],
                     price: base[:price], index: index, **@opts)
    end

    def operated=(value)
      @ever_operated ||= value
      @operated = value
    end

    def init_variants(variants)
      @variant = {
        name: @name,
        distance: @distance,
        multiplier: @multiplier,
        price: @price,
        rusts_on: @rusts_on,
        obsolete_on: @obsolete_on,
        discount: @discount,
        salvage: @salvage,
        track_type: @track_type,
        buyable: @buyable,
        ignore_rust_obsolete_schedule: false,
      }

      # Primary variant should be at the head of the list.
      @variants = Array([@variant, *variants])
                       .group_by { |v| v[:name] }
                       .transform_values(&:first)
    end

    def variant=(new_variant)
      return unless new_variant

      @variant = @variants[new_variant]
      @variant.each { |k, v| instance_variable_set("@#{k}", v) }

      # Remove the @local variable, this to get the local? method evaluate the new variant
      remove_instance_variable(:@local) if defined?(@local)
    end

    def add_variant(new_variant)
      return if @variants.include?(new_variant[:name])

      variant = {
        **@variant,
        **new_variant,
      }
      @variants[variant[:name]] = variant
    end

    # remove unused variants, i.e., the physical train card is not allowed to be
    # flipped/rotated any more
    def remove_variants!
      @variants.select! { |name, _| @name == name }
    end

    def names_to_prices
      @variants.transform_values { |v| v[:price] }
    end

    def price(exchange_train = nil, variant: nil)
      discount = variant ? variant[:discount] : self.discount
      price = variant ? variant[:price] : @price
      price - (discount&.dig(exchange_train&.name) || 0)
    end

    def id
      "#{@sym}-#{@index}"
    end

    # if set ability must be a :train_discount ability
    def min_price(ability: nil)
      return 1 unless from_depot?

      variants.keys.map do |v|
        variant = clone
        variant.variant = v
        Array(ability).map { |a| a.discounted_price(variant, variant.price) }.min || variant.price
      end.min
    end

    def from_depot?
      owner.is_a?(Depot)
    end

    def buyable(allow_obsolete_buys: false)
      @buyable && (!@obsolete || allow_obsolete_buys)
    end

    def local?
      return false if @no_local
      return @local if defined?(@local)

      @local = if @distance.is_a?(Numeric)
                 @distance == 1
               else
                 distance_city = @distance.find { |n| n['nodes'].include?('city') }
                 distance_city['visit'] == 1 if distance_city
               end
    end

    def inspect
      "<Train: #{id}>"
    end

    def to_s
      inspect
    end
  end
end
