# frozen_string_literal: true

require_relative 'action/buy_train'
require_relative 'entity'

module Engine
  class Depot
    include Entity

    attr_reader :trains, :upcoming, :discarded

    def initialize(trains, game)
      @game = game
      @trains = trains
      @trains.each { |train| train.owner = self }
      @upcoming = @trains.dup
      @discarded = []
    end

    def export!
      train = @upcoming.first
      @game.log << "-- Event: A #{train.name} train exports --"
      @game.remove_train(train)
      @game.phase.buying_train!(nil, train, self)
    end

    def export_all!(name, silent: false)
      @game.log << "-- Event: All #{name} trains are exported --" unless silent
      while (train = @upcoming.first)&.name == name
        @game.remove_train(train, exported: true)
        @game.phase.buying_train!(nil, train, self)
      end
    end

    def reclaim_all!(name)
      @game.log << "-- Event: All #{name} trains are discarded to the Bank Pool --"
      while (train = @upcoming.first).name == name
        reclaim_train(train)
        @game.phase.buying_train!(nil, train, self)
      end
    end

    def reclaim_train(train)
      return unless train.owner

      @game.remove_train(train)
      train.owner = self
      @discarded << train if @game.discarded_train_placement == :discard && !train.obsolete
      @depot_trains = nil
    end

    # if set, ability must be a :train_discount ability
    def min_price(corporation, ability: nil)
      available(corporation).map { |train| train.min_price(ability: ability) }.min
    end

    def min_depot_train
      depot_trains.reject { |train| @game.extra_train?(train) }.min_by(&:price)
    end

    def min_depot_price
      return 0 unless (train = min_depot_train)

      train.variants.map { |_, v| v[:price] }.min
    end

    def max_depot_price
      return 0 unless (train = depot_trains.max_by(&:price))

      train.variants.map { |_, v| v[:price] }.max
    end

    def remove_train(train, exported: false)
      delete_from_upcoming(train, exported: exported)
      @discarded.delete(train)
      @depot_trains = nil
    end

    def forget_train(train)
      @trains.delete(train)
      remove_train(train)
    end

    def delete_from_upcoming(train, exported: false)
      index = @upcoming.index(train)
      @upcoming.delete(train)
      return unless replace_unlimited?(train, index, exported)

      insert_train(train.clone_unlimited(index: next_clone_index(train)), index)
      @game.update_trains_cache
    end

    def replace_unlimited?(train, index, exported)
      index &&
        train.unlimited &&
        !exported &&
        @upcoming[index]&.name != train.name
    end

    def next_clone_index(train)
      @trains.select { |t| t.sym == train.sym }.map(&:index).max + 1
    end

    def add_train(train)
      insert_train(train, @upcoming.size)
    end

    def insert_train(train, index = 0)
      train.owner = self
      @trains << train
      @upcoming.insert(index, train)
      @depot_trains = nil
    end

    def depot_trains(clear: false)
      @depot_trains = nil if clear
      @depot_trains ||= available_upcoming_trains + @discarded.uniq(&:name)
    end

    def available_upcoming_trains
      [@upcoming.first,
       *@upcoming.select { |t| @game.phase.available?(t.available_on) }].compact.uniq(&:name)
    end

    def available(corporation)
      depot_trains + other_trains(corporation)
    end

    def other_trains(corporation)
      return [] unless @game.can_buy_train_from_others?

      all_others = @trains.reject do |train|
        !train.buyable(allow_obsolete_buys: @game.class::ALLOW_OBSOLETE_TRAIN_BUY) ||
          [corporation, self, nil].include?(train.owner)
      end

      return all_others if @game.class::ALLOW_TRAIN_BUY_FROM_OTHER_PLAYERS

      # Remove any trains owned by corporations that aren't owned by this
      # corporations owner
      all_others.select do |train|
        train.owner.owner == corporation.owner
      end
    end

    def spender
      @game.bank
    end

    def name
      'The Depot'
    end

    def empty?
      depot_trains.empty?
    end

    def player
      nil
    end

    def inspect
      "<#{self.class.name}>"
    end
  end
end
