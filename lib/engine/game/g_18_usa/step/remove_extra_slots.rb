# frozen_string_literal: true

module Engine
  module Game
    module G18USA
      module Step
        module RemoveExtraSlots
          def remove_duplicate_tokens(surviving, others)
            cities = surviving.tokens.map(&:city)
            super
            remove_extra_slots(cities)
          end

          private

          def remove_extra_slots(cities)
            cities.compact.each do |city|
              city.tokens.delete_at(city.tokens.index(nil)) if city.slots > city.normal_slots && city.tokens.include?(nil)
            end
          end
        end
      end
    end
  end
end
