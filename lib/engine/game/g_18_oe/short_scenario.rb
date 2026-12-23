# frozen_string_literal: true

module Engine
  module Game
    module G18OE
      module ShortScenario
        CERT_LIMIT = { 2 => 24, 3 => 16 }.freeze
        STARTING_CASH = { 2 => 870, 3 => 580 }.freeze
        STARTING_CASH_WITH_CONCESSIONS = { 2 => 900, 3 => 600 }.freeze
        BANK_CASH = 18_000

        TRAIN_COUNTS = { '2+2' => 10, '3' => 7, '4' => 3, '5' => 3, '6' => 2, '7+7' => 4, '8+8' => 3, 'P' => 3 }.freeze
        LEVEL_8_CARD_UNDER = 1
        MAX_FLOATED_REGIONALS = 6
        MIN_REMAINING_REGIONALS = 6
        SCENARIO_CONCESSIONS = %w[CON1 CON2 CON3].freeze
      end
    end
  end
end
