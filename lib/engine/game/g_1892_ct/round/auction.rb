# frozen_string_literal: true

require_relative '../../../round/base'

module Engine
  module Game
    module G1892CT
      module Round
        class Auction < Engine::Round::Base
          def self.short_name
            'AR'
          end

          def name
            'Auction Round'
          end

          def select_entities
            []
          end

          def setup
            @log << "#{name} passes"
          end
        end
      end
    end
  end
end
