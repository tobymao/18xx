# frozen_string_literal: true

module Engine
  module Game
    module G18OE
      module Scenario
        def setup
          super
          zones = self.class::TRACK_RIGHTS_ZONES
          @minor_available_regions = self.class::MINOR_TRACK_RIGHTS_CHITS.select { |zone, _| zones.include?(zone) }
        end

        def game_trains
          level_8 = self.class::LEVEL_8_CARD_UNDER
          G18OE::Game::TRAINS.map do |train|
            scenario = train.merge(num: self.class::TRAIN_COUNTS.fetch(train[:name], train[:num]))
            scenario[:events] = train[:events].reject { |event| event['type'] == 'minor_d_token' } if train[:events]
            train[:name] == '7+7' ? scenario.merge(events: [{ 'type' => 'level_8_available', 'when' => level_8 }]) : scenario
          end
        end

        def concessions?
          @optional_rules.include?(:concessions)
        end

        def starting_cash
          concessions? ? self.class::STARTING_CASH_WITH_CONCESSIONS.fetch(players.size) : super
        end

        def aggressive_game?
          two_player?
        end

        def game_companies
          packet = self.class::OPENING_PACKET
          rows = packet.each_with_index.flat_map { |syms, index| syms.map { |sym| [sym, index + 1] } }
          rows.concat(concession_rows(packet.size + 1)) if concessions?
          companies = rows.map { |sym, row| base_company(sym).merge(auction_row: row) }
          companies << base_company('MAIL') if packet.flatten.include?('K')
          companies
        end

        def game_corporations
          packet = self.class::OPENING_PACKET.flatten
          zones = self.class::TRACK_RIGHTS_ZONES
          selected = G18OE::Entities::CORPORATIONS.select do |corporation|
            if corporation[:type] == 'minor'
              packet.include?(corporation[:sym])
            else
              corporation[:type] == 'regional' && zones.include?(self.class::CORPORATIONS_TRACK_RIGHTS[corporation[:sym]])
            end
          end
          selected.map { |corporation| corporation[:sym] == 'M' ? pullman_count_for(corporation) : corporation }
        end

        private

        def concession_rows(first_row)
          first, *rest = self.class::SCENARIO_CONCESSIONS
          [[first, first_row]] + rest.each_slice(2).with_index.flat_map do |syms, index|
            syms.map { |sym| [sym, first_row + 1 + index] }
          end
        end

        def base_company(sym)
          G18OE::Entities::COMPANIES.find { |company| company[:sym] == sym }
        end

        def pullman_count_for(corporation)
          count = self.class::TRAIN_COUNTS.fetch(self.class::PULLMAN)
          corporation.merge(abilities: corporation[:abilities].map do |ability|
            ability.merge(description: ability[:description].sub('10 Pullman cars', "#{count} Pullman cars"))
          end)
        end
      end
    end
  end
end
