# frozen_string_literal: true

module Engine
  module Game
    module G18OE
      module MediumScenario
        CERT_LIMIT = { 2 => 36, 3 => 24, 4 => 18 }.freeze
        STARTING_CASH = { 2 => 1300, 3 => 870, 4 => 650 }.freeze
        STARTING_CASH_WITH_CONCESSIONS = { 2 => 1350, 3 => 900, 4 => 675 }.freeze
        BANK_CASH = 27_000

        TRAIN_COUNTS = { '2+2' => 15, '3' => 10, '4' => 5, '5' => 4, '6' => 3, '7+7' => 7, '8+8' => 4, 'P' => 5 }.freeze
        LEVEL_8_CARD_UNDER = 2
        MAX_FLOATED_REGIONALS = 9
        MIN_REMAINING_REGIONALS = 9
        SCENARIO_CONCESSIONS = %w[CON1 CON2 CON3 CON4 CON5].freeze
      end
    end
  end
end
