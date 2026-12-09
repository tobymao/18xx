# frozen_string_literal: true

require_relative '../../../round/base'

module Engine
  module Game
    module G1892CT
      module Round
        class Bank < Engine::Round::Base
          def self.short_name
            'BR'
          end

          def name
            'Bank Round'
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
